# Architecture decision record

This file records the decisions that shape the FNV iOS port. Revisit a decision only with source evidence, a build/test result, and a replacement rationale.

## ADR-001 — Use ahead-of-time ARM64 recompilation, not a Windows emulator

**Status:** Accepted

FNV's game logic is generated as C source and compiled at build time. The iOS target should compile this translated code for ARM64 rather than attempt to run the Windows executable under a general-purpose Windows compatibility layer.

**Consequences**
- The source generator and generated code must be part of the local build workflow.
- No runtime x86 CPU JIT is required for the translated game functions.
- The original executable remains a private local input to generation and runtime initialization where required.
- Generate `gen/` locally. Under the user's explicit authorization, generated sources may be stored only in their private recompilation repository and private macOS CI; never include them in this public repository or its CI.

## ADR-002 — Prefer the D3D9 software-renderer output into native Metal as the first graphics route

**Status:** Accepted for initial bring-up; performance not yet accepted

The existing D3D9 front end contains a CPU software rasterizer. Its BGRA presentation boundary calls `plat_present()`. iOS implements this with UIKit and `CAMetalLayer`.

**Consequences**
- First connect actual game-rendered BGRA frames to Metal.
- Benchmark the CPU renderer on physical hardware.
- If performance is inadequate, evaluate a native Metal D3D9 backend.
- Do not assume that adding MoltenVK makes the current DXVK route compatible with iOS.

## ADR-003 — Keep user-owned game files and generated output local

**Status:** Accepted, with a user-authorized private-CI exception for generated code

The decrypted `FalloutNV.exe`, game `Data/`, saves, and signing credentials remain on the user's device or personal computer. On 2026-12-11 the user explicitly authorized generated `gen/` output and compiled game artifacts in their private `fnv_recomp_ps5` repository and private macOS CI so a Windows-only user can receive an iOS build.

**Consequences**
- The app copies imports into its private sandbox.
- Public hosted CI uses source-only/synthetic inputs. Private game-code CI is limited to the user's private repository and artifacts.
- Never add the original EXE, Data, saves, signing material, or credentials to GitHub or CI.
- Generated sources and game artifacts must never enter the public repository, public CI, public issues, or public artifacts.

## ADR-004 — Keep executable and Data imports separate

**Status:** Accepted

The app exposes independent document-picker actions for the decrypted `FalloutNV.exe` and the game's `Data` directory. This allows either input to be added or replaced without reimporting the other.

**Consequences**
- Canonical private paths are `Documents/GameInput/FalloutNV.exe` and `Documents/GameInput/Data/`.
- Validation and status are tracked separately.
- Persistence and replacement must be tested on a physical iPhone before marking this workflow device-verified.

## ADR-005 — GitHub is the canonical project record

**Status:** Accepted

Implementation changes, decisions, defects, test evidence, and progress are recorded in this repository.

**Consequences**
- Code changes use commits and pull requests.
- Work items have GitHub issues and acceptance criteria.
- User-visible changes and fixes go in `CHANGELOG.md`.
- Dated engineering work and CI/device evidence go in `docs/DEVELOPMENT_LOG.md`.
- Milestone status goes in `ROADMAP.md` and `docs/IOS_PORT_STATUS.md`.
- PRs record the tested build and explicitly list what is not yet verified.
