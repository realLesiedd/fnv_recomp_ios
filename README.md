# Fallout: New Vegas recompilation — iOS port

A dedicated iOS ARM64 port of the existing Fallout: New Vegas static recompilation project.

**Latest packaged build:** v64 private game IPA [run #48694978512](https://github.com/realLesiedd/fnv_recomp_ps5/actions/runs/48694978512), artifact `FNV-iOS-Menu-Private` (19.1 MB; expires 2026-12-18 02:04 UTC). It adds host-PC and signal-code diagnostics and compiled/packaged with generated game code in private CI. v65 is in progress; it also logs which host API was still active at the fault, so the crash log can distinguish an in-progress `LeaveCriticalSection` from later guest execution. The previous device log reached D3D setup but faulted before its first frame. The main menu remains unverified.

## Project tracking

GitHub is the source of truth for all implementation work and project status.

- [Roadmap](ROADMAP.md) — milestones, statuses, priorities, and linked tasks.
- [Changelog](CHANGELOG.md) — user-visible features and fixes by version.
- [Development log](docs/DEVELOPMENT_LOG.md) — dated technical work, build failures/fixes, and verification evidence.
- [iOS port status](docs/IOS_PORT_STATUS.md) — verified capabilities and remaining gates.
- [Architecture decisions](docs/ARCHITECTURE_DECISIONS.md) — recorded technical choices and rationale.
- [Development rules](CONTRIBUTING.md) — how changes and test results are recorded.
- [Architecture decisions](docs/ARCHITECTURE_DECISIONS.md) — recorded choices and trade-offs.
- [Open GitHub issues](https://github.com/realLesiedd/fnv_recomp_ios/issues).
- [Active implementation PR](https://github.com/realLesiedd/fnv_recomp_ios/pull/2).

## Latest build

The latest source-only smoke IPA was built and uploaded in [GitHub Actions run #48687364551](https://github.com/realLesiedd/fnv_recomp_ios/actions/runs/48687364551), artifact `FNV-iOS-Smoke-IPA`. It validates the iOS bring-up/import app and does not contain generated game code. It includes:
- Native UIKit/`CAMetalLayer` BGRA presentation test.
- Production FNV guest-memory allocator smoke test.
- Separate Files pickers for decrypted `FalloutNV.exe` and the game's `Data` folder.
- Local storage at `Documents/GameInput/`.

The import flow, including staged replacement that attempts to restore the previous import if installation fails, compiled and packaged in [Actions run #48647884390](https://github.com/realLesiedd/fnv_recomp_ios/actions/runs/48647884390). Physical-device import and relaunch persistence are now confirmed; independent replacement behavior still needs testing.

In the earlier source-only smoke app, the user confirmed the executable (15.3 MB) and `Data` folder (two top-level items) imported and persisted after relaunch, with 5/5 platform checks passing. That confirmation does not cover the separate game app. In the game app, Data import works; EXE selection failed in the previous build, and the picker fix is now awaiting device retest.

## First game-menu milestone

The target is the actual New Vegas main menu with its options visible. Local generation passed all 16 pinned fingerprints and produced 219 function source files (about 429 MB total). The v64 runtime diagnostics and generated game app compiled, linked, and packaged in private run #48694978512. v65 adds the host API-in-progress state to the fault log and is being built. The previous device log confirms D3D device creation but no frame. Generated code remains only in the user's private repository; original game files remain local.

## Technical direction

The upstream game logic is generated ahead of time as C and compiled for ARM64. The iOS route is therefore native static recompilation, not a general Windows emulator. The current direction is to use the existing D3D9 CPU software renderer and pass its BGRA output through an iOS-native Metal presentation layer. DXVK/MoltenVK compatibility is not assumed.

The local generator audit found that upstream requires a DRM-free GOG `FalloutNV.exe` 1.4.0.525 and matching pinned `fnv_decomp` metadata; the Steam executable is documented as encrypted and unusable for generation. The local command passed its pinned fingerprint check and generated the game C sources. The new runtime source also compiled in public source-only [Actions run #48679047687](https://github.com/realLesiedd/fnv_recomp_ios/actions/runs/48679047687). See [the audit](docs/IOS_RECOMP_RESEARCH.md#local-generator-audit-2026-12-10).

## Protected game inputs

The user's executable and Data folder, saves, and signing credentials remain local. Under the user's explicit exception, generated `gen/` output and game build artifacts may be stored only in their private recompilation repository and private CI artifacts. Never place them in this public repository, its CI, or public issues. See [CONTRIBUTING.md](CONTRIBUTING.md).
