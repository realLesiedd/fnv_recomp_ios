#!/usr/bin/env python3
"""Run the audited upstream FNV generator using local-only inputs.

This script is never called by GitHub Actions. It intentionally accepts paths
to the user's executable and local upstream checkouts instead of downloading
game data, generator source, or metadata.
"""

from __future__ import annotations

import argparse
import importlib.metadata
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile


UPSTREAM_REVISION = "6f718f9feaa766abd4c8ee3c5ed5246b7dc9f57b"
METADATA_REVISION = "091be58e3187654bc499bb8827dd26da43e92f06"
GENERATOR_BLOB_SHA = "a82aa18b0e6c7f6442c445c46c514b0a8dc9651a"
UNITS_BLOB_SHA = "19d0beca63a0f8307f61712dad90eb165773a5c0"
IMAGE_CHECK_BLOB_SHA = "6e609dcaa849c65bca8e21982cadb05f584ae058"
SUPPORTED_EXE_SIZE = 16_084_808
EXPECTED_PROBE_COUNT = 16
REQUIRED_CAPSTONE = "5.0.3"


class GenerationError(Exception):
    pass


def _inside(path: Path, parent: Path) -> bool:
    try:
        path.relative_to(parent)
        return True
    except ValueError:
        return False


def _read_json(path: Path, description: str):
    try:
        with path.open("r", encoding="utf-8") as source:
            return json.load(source)
    except (OSError, UnicodeError, json.JSONDecodeError) as exc:
        raise GenerationError(f"Cannot read {description} as JSON: {path} ({exc})") from exc


def _git_blob_sha(checkout: Path, path: Path) -> str:
    """Return the pinned Git blob id while rejecting semantic worktree edits.

    Git for Windows may check JSON/text files out with CRLF line endings. Hashing
    those working-tree bytes directly would reject a clean checkout even though
    the object in the pinned commit is unchanged.
    """
    try:
        relative = path.relative_to(checkout).as_posix()
        blob = subprocess.run(
            ["git", "-C", str(checkout), "rev-parse", f"HEAD:{relative}"],
            check=True,
            capture_output=True,
            text=True,
        ).stdout.strip()
        status = subprocess.run(
            ["git", "-C", str(checkout), "status", "--porcelain", "--", relative],
            check=True,
            capture_output=True,
            text=True,
        ).stdout
    except (OSError, subprocess.CalledProcessError) as exc:
        raise GenerationError(f"Cannot verify pinned Git input {path}: {exc}") from exc
    if status:
        raise GenerationError(f"Pinned input has local modifications: {path}")
    return blob


def _check_dependencies() -> None:
    if sys.version_info < (3, 10):
        raise GenerationError("Python 3.10 or newer is required.")
    try:
        capstone_version = importlib.metadata.version("capstone")
    except importlib.metadata.PackageNotFoundError as exc:
        raise GenerationError(
            "Missing Python dependency 'capstone'. Install the audited local requirements: "
            "python3 -m pip install capstone==5.0.3 pefile"
        ) from exc
    if capstone_version != REQUIRED_CAPSTONE:
        raise GenerationError(
            f"capstone {REQUIRED_CAPSTONE} is required; this Python has {capstone_version}."
        )
    try:
        import capstone  # noqa: F401 - verify the pinned package imports in this interpreter
        importlib.metadata.version("pefile")
        import pefile  # noqa: F401 - fail here with a clear local dependency error
    except importlib.metadata.PackageNotFoundError as exc:
        raise GenerationError(
            "Missing Python dependency 'pefile'. Install it with: python3 -m pip install pefile"
        ) from exc
    except ImportError as exc:
        raise GenerationError(f"A required generator dependency failed to import: {exc}") from exc


def _check_upstream(upstream: Path) -> Path:
    generator = upstream / "tools" / "recomp.py"
    if not generator.is_file():
        raise GenerationError(f"Missing upstream generator: {generator}")
    if _git_blob_sha(upstream, generator) != GENERATOR_BLOB_SHA:
        raise GenerationError(
            f"The upstream generator file has local modifications or does not match the audited snapshot: {generator}"
        )
    try:
        revision = subprocess.run(
            ["git", "-C", str(upstream), "rev-parse", "HEAD"],
            check=True,
            capture_output=True,
            text=True,
        ).stdout.strip()
    except (OSError, subprocess.CalledProcessError) as exc:
        raise GenerationError(f"Cannot read the upstream checkout revision at {upstream}: {exc}") from exc
    if revision != UPSTREAM_REVISION:
        raise GenerationError(
            "The audited generator revision is required for reproducibility.\n"
            f"Expected: {UPSTREAM_REVISION}\nFound:    {revision}\n"
            f"In the local upstream checkout, run: git -C \"{upstream}\" checkout {UPSTREAM_REVISION}"
        )
    return generator


def _check_metadata(metadata: Path) -> tuple[Path, Path]:
    try:
        revision = subprocess.run(
            ["git", "-C", str(metadata), "rev-parse", "HEAD"],
            check=True,
            capture_output=True,
            text=True,
        ).stdout.strip()
    except (OSError, subprocess.CalledProcessError) as exc:
        raise GenerationError(f"Cannot read the fnv_decomp checkout revision at {metadata}: {exc}") from exc
    if revision != METADATA_REVISION:
        raise GenerationError(
            "The audited fnv_decomp metadata revision is required for reproducibility.\n"
            f"Expected: {METADATA_REVISION}\nFound:    {revision}\n"
            f"In the local metadata checkout, run: git -C \"{metadata}\" checkout {METADATA_REVISION}"
        )
    units = metadata / "build" / "units.json"
    image_check = metadata / "build" / "image_check.json"
    if not units.is_file():
        raise GenerationError(f"Missing function metadata: {units}")
    if not image_check.is_file():
        raise GenerationError(f"Missing executable fingerprint metadata: {image_check}")
    if _git_blob_sha(metadata, units) != UNITS_BLOB_SHA:
        raise GenerationError(f"Function metadata does not match the audited snapshot: {units}")
    if _git_blob_sha(metadata, image_check) != IMAGE_CHECK_BLOB_SHA:
        raise GenerationError(f"Executable fingerprints do not match the audited snapshot: {image_check}")
    units_data = _read_json(units, "function metadata")
    if not isinstance(units_data, (dict, list)) or not units_data:
        raise GenerationError(f"Function metadata is empty or has an unsupported shape: {units}")
    check_data = _read_json(image_check, "executable fingerprint metadata")
    probes = check_data.get("probes") if isinstance(check_data, dict) else None
    if not isinstance(probes, list) or len(probes) != EXPECTED_PROBE_COUNT:
        raise GenerationError(
            f"Expected {EXPECTED_PROBE_COUNT} executable fingerprints in {image_check}; "
            "use the matching fnv_decomp metadata checkout."
        )
    for index, probe in enumerate(probes, start=1):
        if (
            not isinstance(probe, list)
            or len(probe) != 3
            or not isinstance(probe[0], str)
            or not isinstance(probe[1], int)
            or probe[1] <= 0
            or not isinstance(probe[2], str)
        ):
            raise GenerationError(f"Malformed executable fingerprint probe {index} in {image_check}.")
    return units, image_check


def _validate_paths(exe: Path, upstream: Path, metadata: Path, output: Path, repo: Path) -> None:
    if not exe.is_file():
        raise GenerationError(f"Executable does not exist or is not a regular file: {exe}")
    if exe.name.lower() != "falloutnv.exe":
        raise GenerationError("Select the supported FalloutNV.exe file, not the Steam game folder.")
    if exe.stat().st_size != SUPPORTED_EXE_SIZE:
        raise GenerationError(
            "This is not the supported DRM-free GOG FalloutNV.exe 1.4.0.525 "
            f"(expected {SUPPORTED_EXE_SIZE:,} bytes; found {exe.stat().st_size:,}). "
            "The Steam executable is encrypted and cannot be used."
        )

    lexical_output = Path(os.path.abspath(output))
    if lexical_output.exists() and lexical_output.is_symlink():
        raise GenerationError(f"Refusing to replace a symlink as the output directory: {lexical_output}")
    if lexical_output.exists() and not lexical_output.is_dir():
        raise GenerationError(f"Output path exists but is not a directory: {lexical_output}")
    canonical_output = lexical_output.parent.resolve() / lexical_output.name
    canonical_repo = repo.resolve()
    if _inside(lexical_output, canonical_repo) or _inside(canonical_output, canonical_repo):
        if lexical_output != canonical_repo / "gen" or canonical_output != lexical_output:
            raise GenerationError(
                "Generated output inside this repository is allowed only at the ignored repository-root gen/ path."
            )
        ignore_file = canonical_repo / ".gitignore"
        try:
            ignored = "gen/" in ignore_file.read_text(encoding="utf-8").splitlines()
        except OSError as exc:
            raise GenerationError(f"Cannot verify the generated-code ignore rule: {exc}") from exc
        if not ignored:
            raise GenerationError("The repository must ignore gen/ before local generation is allowed there.")

    protected_paths = (exe.resolve(), upstream.resolve(), metadata.resolve())
    for protected in protected_paths:
        if _inside(canonical_output, protected) or _inside(protected, canonical_output):
            raise GenerationError(
                f"Output directory overlaps a protected input or source checkout: {canonical_output}"
            )


def _install_output(staging: Path, output: Path, replace: bool) -> None:
    if output.exists() and not replace:
        raise GenerationError(
            f"Output already exists: {output}. Rebuild with --replace to replace the generated tree."
        )
    backup = None
    if output.exists():
        backup = Path(tempfile.mkdtemp(prefix=f".{output.name}.backup-", dir=output.parent))
        backup.rmdir()
        os.replace(output, backup)
    try:
        os.replace(staging, output)
    except BaseException as exc:
        if backup is not None and backup.exists() and not output.exists():
            try:
                os.replace(backup, output)
            except OSError as restore_error:
                raise GenerationError(
                    f"Could not install new output ({exc}) or restore the previous output; "
                    f"the previous tree is preserved at {backup} ({restore_error})."
                ) from exc
        raise
    if backup is not None:
        print(f"Previous generated output is preserved at {backup}; remove it after confirming the new output.")


def main() -> int:
    repo = Path(__file__).resolve().parents[1]
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--exe", required=True, type=Path, help="local supported FalloutNV.exe")
    parser.add_argument("--upstream", required=True, type=Path, help="local fnv_recomp_ps5 checkout")
    parser.add_argument("--metadata", required=True, type=Path, help="local fnv_decomp checkout")
    parser.add_argument(
        "--out", type=Path, default=repo / "gen", help="generated output directory (default: ignored repo gen/ or an external local path)"
    )
    parser.add_argument("--replace", action="store_true", help="replace an existing generated output after successful generation")
    args = parser.parse_args()

    exe = args.exe.expanduser().absolute()
    upstream = args.upstream.expanduser().resolve()
    metadata = args.metadata.expanduser().resolve()
    output = Path(os.path.abspath(args.out.expanduser()))

    try:
        _check_dependencies()
        generator = _check_upstream(upstream)
        units, image_check = _check_metadata(metadata)
        _validate_paths(exe, upstream, metadata, output, repo)
        if output.exists() and not args.replace:
            raise GenerationError(
                f"Output already exists: {output}. Rebuild with --replace to replace the generated tree."
            )
        output.parent.mkdir(parents=True, exist_ok=True)
        staging = Path(tempfile.mkdtemp(prefix=f".{output.name}.staging-", dir=output.parent))
        try:
            command = [
                sys.executable,
                str(generator),
                "--exe",
                str(exe),
                "--units",
                str(units),
                "--image-check",
                str(image_check),
                "--out",
                str(staging),
            ]
            print("Running the audited local generator. The executable, metadata, and output stay on this computer.", flush=True)
            subprocess.run(command, check=True)
            required = [staging / "table.c", staging / "image.c"]
            functions = list(staging.glob("funcs_*.c"))
            missing = [path.name for path in required if not path.is_file()]
            if missing or not functions:
                detail = ", ".join(missing) if missing else "funcs_*.c"
                raise GenerationError(f"Generator completed without expected output ({detail}); existing output was not changed.")
            print(f"Generated {len(functions)} function source files in staging; installing at {output}.", flush=True)
            _install_output(staging, output, args.replace)
        finally:
            if staging.exists():
                shutil.rmtree(staging, ignore_errors=True)
        print(f"Generated C files are ready at {output}. They are local-only and must not be committed or uploaded.")
        return 0
    except (GenerationError, OSError, subprocess.CalledProcessError, KeyboardInterrupt) as exc:
        if isinstance(exc, KeyboardInterrupt):
            print("Generation cancelled; the previous output, if any, was preserved.", file=sys.stderr)
            return 130
        print(f"Local generation failed: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
