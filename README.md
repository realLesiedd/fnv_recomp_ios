# Fallout: New Vegas recompilation — iOS port

A dedicated iOS ARM64 port of the existing Fallout: New Vegas static recompilation project.

**Current build:** the latest packaged private game IPA is in [macOS Actions run #48687387261](https://github.com/realLesiedd/fnv_recomp_ps5/actions/runs/48687387261), artifact `FNV-iOS-Menu-Private` (19.1 MB; expires 2026-12-18). The user's log from this build recognizes GOG 1.4.0.525, maps 87,340 functions, and creates the D3D device, but crashes before the first frame. It reports a guest fault at `0x28` after `LeaveCriticalSection` returned at guest address `0x00a01dd5`; the critical-section low-pointer guard did not fire, so the previous suspected invalid lock pointer was incorrect. A new private diagnostic build is being prepared to log the exact host fault PC and signal code. The actual menu remains unverified.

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

The target is the actual New Vegas main menu with its options visible. Local generation passed all 16 pinned fingerprints and produced 219 function source files (about 429 MB total). Compilation, linking, and packaging passed in private runs #48679646489, #48683846111, and #48687387261. The device log confirms D3D device creation but no frame; the fault occurs after `LeaveCriticalSection` returns, and the exact host PC is not yet logged. A v64 diagnostic build is in progress. Generated code remains only in the user's private repository; original game files remain local.

## Technical direction

The upstream game logic is generated ahead of time as C and compiled for ARM64. The iOS route is therefore native static recompilation, not a general Windows emulator. The current direction is to use the existing D3D9 CPU software renderer and pass its BGRA output through an iOS-native Metal presentation layer. DXVK/MoltenVK compatibility is not assumed.

The local generator audit found that upstream requires a DRM-free GOG `FalloutNV.exe` 1.4.0.525 and matching pinned `fnv_decomp` metadata; the Steam executable is documented as encrypted and unusable for generation. The local command passed its pinned fingerprint check and generated the game C sources. The new runtime source also compiled in public source-only [Actions run #48679047687](https://github.com/realLesiedd/fnv_recomp_ios/actions/runs/48679047687). See [the audit](docs/IOS_RECOMP_RESEARCH.md#local-generator-audit-2026-12-10).

## Protected game inputs

The user's executable and Data folder, saves, and signing credentials remain local. Under the user's explicit exception, generated `gen/` output and game build artifacts may be stored only in their private recompilation repository and private CI artifacts. Never place them in this public repository, its CI, or public issues. See [CONTRIBUTING.md](CONTRIBUTING.md).
