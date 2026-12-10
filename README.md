# Fallout: New Vegas recompilation — iOS port

A dedicated iOS ARM64 port of the existing Fallout: New Vegas static recompilation project.

**Current build:** an unsigned iOS ARM64 bring-up app with native Metal presentation testing and separate local import actions for the user's decrypted `FalloutNV.exe` and game `Data` folder. It is not yet a playable game.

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

The latest source-only smoke IPA was built and uploaded in [GitHub Actions run #48665816304](https://github.com/realLesiedd/fnv_recomp_ios/actions/runs/48665816304), artifact `FNV-iOS-Smoke-IPA`. It validates the iOS bring-up/import app and does not contain generated game code. It includes:
- Native UIKit/`CAMetalLayer` BGRA presentation test.
- Production FNV guest-memory allocator smoke test.
- Separate Files pickers for decrypted `FalloutNV.exe` and the game's `Data` folder.
- Local storage at `Documents/GameInput/`.

The import flow, including staged replacement that attempts to restore the previous import if installation fails, compiled and packaged in [Actions run #48647884390](https://github.com/realLesiedd/fnv_recomp_ios/actions/runs/48647884390). Physical-device import and relaunch persistence are now confirmed; independent replacement behavior still needs testing.

The user has now confirmed on a physical iPhone that their executable and `Data` folder import successfully and remain present after force-quitting and reopening the app. The app displayed the executable as 15.3 MB, two top-level Data items, and 5/5 platform checks passing. Independent replacement behavior remains unverified; see the [development log](docs/DEVELOPMENT_LOG.md).

## Technical direction

The upstream game logic is generated ahead of time as C and compiled for ARM64. The iOS route is therefore native static recompilation, not a general Windows emulator. The current direction is to use the existing D3D9 CPU software renderer and pass its BGRA output through an iOS-native Metal presentation layer. DXVK/MoltenVK compatibility is not assumed.

The local generator audit found that upstream requires a DRM-free GOG `FalloutNV.exe` 1.4.0.525 and matching pinned `fnv_decomp` metadata; the Steam executable is documented as encrypted and unusable for generation. A local-only staging command is now documented in [iOS build notes](ios/BUILDING.md#local-game-code-generation). Its end-to-end run with the supported executable and its connection to the iOS app remain pending. See [the audit](docs/IOS_RECOMP_RESEARCH.md#local-generator-audit-2026-12-10).

## Protected game inputs

The user's legally owned executable, Data folder, saves, generated `gen/` output, and signing credentials must remain local. Never commit or upload them to this repository, GitHub Issues, hosted CI, or build artifacts. See [CONTRIBUTING.md](CONTRIBUTING.md).
