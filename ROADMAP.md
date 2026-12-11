# iOS port roadmap

Last updated: 2026-12-11. This roadmap is maintained in GitHub alongside the code. Work is not marked complete until the relevant build or device test has actually passed.

## Current milestone — Import-ready iOS bring-up app

**Build produced.** The latest source-only unsigned iOS ARM64 smoke IPA built and uploaded in [Actions run #48679047687](https://github.com/realLesiedd/fnv_recomp_ios/actions/runs/48679047687). It compiles the new runtime bootstrap, passes the source safety check, and does not include generated game code.

| Work item | Status | Evidence / tracking |
|---|---|---|
| iOS ARM64 app target and packaging | Complete | [Actions run #48562332071](https://github.com/realLesiedd/fnv_recomp_ios/actions/runs/48562332071) |
| Production guest-memory test | Passed on device (previous build) | [Development log](docs/DEVELOPMENT_LOG.md) |
| Native Metal presentation test | Passed on device (previous build) | [Development log](docs/DEVELOPMENT_LOG.md) |
| Separate executable / Data import UI | Built; both imports and persistence after relaunch confirmed by user on a physical iPhone | [Development log](docs/DEVELOPMENT_LOG.md), [Issue #3](https://github.com/realLesiedd/fnv_recomp_ios/issues/3) |
| Stage replacement before install and preserve prior import on copy/install failure | Built in [Actions run #48647884390](https://github.com/realLesiedd/fnv_recomp_ios/actions/runs/48647884390); device test pending | [Issue #3](https://github.com/realLesiedd/fnv_recomp_ios/issues/3) |
| Confirm local import persistence and replacement on device | Persistence passed; independent replacement behavior still pending | [Issue #3](https://github.com/realLesiedd/fnv_recomp_ios/issues/3) |

## Next milestones

### 1. Verify game-file imports on device
- [x] Import executable separately; user screenshot shows 15.3 MB imported locally.
- [x] Import the game's `Data` folder separately; user screenshot shows two top-level items imported locally.
- [x] Confirm status display and persistence after relaunch.
- [ ] Confirm independent replacement behavior.
- [ ] Confirm the files remain in the app's private container.
- Tracking: [#3 — Verify separate imports on a physical iPhone](https://github.com/realLesiedd/fnv_recomp_ios/issues/3).

### 2. Local ARM64 game-code generation
- [x] Pin upstream generator and metadata snapshots; require PC executable 1.4.0.525 (DRM-free GOG), both `fnv_decomp` JSON inputs, Python 3.10+, `capstone==5.0.3`, and `pefile`. Steam's executable is encrypted and unsupported. [Audit](docs/IOS_RECOMP_RESEARCH.md#local-generator-audit-2026-12-10)
- [x] Add a local generation command with input checks, fingerprint metadata validation, staging, and explicit replacement.
- [x] Add an opt-in local iOS CMake object target for generated game C; the default/hosted build leaves it disabled.
- [x] Run the command with the supported local executable and pinned checkouts; all 16 of 16 fingerprint probes passed and 219 function files were generated (about 429 MB total output).
- [x] Keep the original executable and Data folder local. Under the user's explicit exception, generated code may be sent only to a private repository and private hosted macOS CI; it must never enter this public repository or its CI.
- [ ] Compile the generated C sources for iOS ARM64 through the opt-in game app target in private CI. Public source-only runtime/app compile passed in [run #48679047687](https://github.com/realLesiedd/fnv_recomp_ios/actions/runs/48679047687).
- [x] Compile generated C sources: first private run completed compilation and exposed two final link issues (assets and CGRect); fixes added, rerun pending.
- [ ] Link the generated objects into the actual iOS game app and package an IPA.
- [ ] Document validation, storage size, progress, cancellation, and recovery.
- Note: upstream estimates about 370 MB of generated C and about 20 CPU-minutes to compile on its Linux development setup; no Apple Silicon/iPhone timing is available. The generated source has not yet compiled or linked in the iOS app.
- Tracking: [#4 — Local game-code generation workflow](https://github.com/realLesiedd/fnv_recomp_ios/issues/4).

### 3. Reach the actual game menu
- [x] Add an iOS-safe runtime entry point and configure game/user paths in the app container (source added; build validation pending).
- [ ] Compile and link generated game code into an opt-in app target using private macOS CI.
- [ ] Start the runtime on a worker thread and present actual D3D9 software-rendered frames through the existing Metal view (source added; build/device validation pending).
- [ ] Reach the New Vegas main menu on a physical iPhone and verify the menu options are visible.
- Tracking: [#4 local ARM64 generation](https://github.com/realLesiedd/fnv_recomp_ios/issues/4), [#5 runtime/lifecycle](https://github.com/realLesiedd/fnv_recomp_ios/issues/5).

### 4. Runtime lifecycle and playability
- [x] Add an iOS-safe runtime start/stop entry point, app-container paths, a worker thread, a touch-to-Return bridge, and an FPS counter (implementation added; compile/device validation pending).
- [ ] Feed actual D3D9 software-renderer BGRA frames to `plat_present()` and confirm menu options on a physical iPhone.
- [ ] Implement app pause/resume and verify orderly shutdown on device.
- Tracking: [#5 — Connect runtime entry point to iOS lifecycle](https://github.com/realLesiedd/fnv_recomp_ios/issues/5).

- [ ] Implement touch controls and map keyboard/mouse input.
- [ ] Add controller support using the iOS game-controller APIs.
- [ ] Implement audio output and route changes.
- [ ] Benchmark the CPU software renderer on the physical iPhone.
- [ ] If software rendering is too slow, evaluate a purpose-built Metal D3D9 backend before taking on DXVK/MoltenVK.
- [ ] Validate startup, menus, a repeatable in-game scene, saves, suspend/resume, and stability.

### 5. Distribution
- [ ] Establish signing with the user's own Apple development identity.
- [ ] Produce a signed installable test build.
- [ ] Keep original game inputs, saves, and signing credentials local. Generated code/build artifacts may be stored only in the user's private repository and private CI artifacts under the explicit exception; never place them in this public repository/CI.

## Project rules
- Update this roadmap when work starts, changes status, or is blocked.
- Record every change in [CHANGELOG.md](CHANGELOG.md) and [docs/DEVELOPMENT_LOG.md](docs/DEVELOPMENT_LOG.md).
- Link implementation commits, CI runs, and GitHub issues where available.
- Never mark a feature complete based only on code compiling if it needs physical-device validation.
- The decrypted executable, Data folder, saves, and signing credentials remain local to the user. Generated `gen/` output and game builds may be stored only in the user's private repository and private CI under the explicit exception; never put them in this public repository/CI.
