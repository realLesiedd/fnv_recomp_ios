# iOS port roadmap

Last updated: 2026-12-10. This roadmap is maintained in GitHub alongside the code. Work is not marked complete until the relevant build or device test has actually passed.

## Current milestone — Import-ready iOS bring-up app

**Build produced.** The latest source-only unsigned iOS ARM64 smoke IPA built and uploaded in [Actions run #48665816304](https://github.com/realLesiedd/fnv_recomp_ios/actions/runs/48665816304). It does not include generated game code.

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
- [ ] Run the command with the supported local executable and pinned checkouts; confirm the upstream fingerprints pass and inspect generated output locally.
- [x] Keep generation and ARM64 compilation on the user's own Mac so the game inputs and generated C stay together locally; no on-device generation is planned.
- [ ] Compile the generated C sources for iOS ARM64 through the local CMake target without committing or uploading `gen/`.
- [ ] Link the generated objects into the actual iOS game app after the runtime bootstrap is ready.
- [ ] Document validation, storage size, progress, cancellation, and recovery.
- Note: upstream estimates about 370 MB of generated C and about 20 CPU-minutes to compile on its Linux development setup; no Apple Silicon/iPhone timing is available. The iOS app still does not link or compile generated sources.
- Tracking: [#4 — Local game-code generation workflow](https://github.com/realLesiedd/fnv_recomp_ios/issues/4).

### 3. Runtime bootstrap and actual rendering
- [ ] Expose an iOS-safe runtime start/stop entry point rather than invoking desktop `main()` unchanged. Current audit: `rt/main.c` runs initialization/guest entry synchronously and `rt_exit()` terminates the process; iOS `plat_pump()` has no event handling yet.
- [ ] Configure executable, game-data, save, settings, and log paths inside the app container.
- [ ] Initialize runtime subsystems and guest threads in a controlled worker.
- [ ] Hand input and Metal presentation safely between UIKit's main thread and the runtime worker, then feed an actual D3D9 software-renderer BGRA frame to `plat_present()`.
- [ ] Implement app pause/resume and orderly shutdown.
- Tracking: [#5 — Connect runtime entry point to iOS lifecycle](https://github.com/realLesiedd/fnv_recomp_ios/issues/5).

### 4. Playability and performance
- [ ] Implement touch controls and map keyboard/mouse input.
- [ ] Add controller support using the iOS game-controller APIs.
- [ ] Implement audio output and route changes.
- [ ] Benchmark the CPU software renderer on the physical iPhone.
- [ ] If software rendering is too slow, evaluate a purpose-built Metal D3D9 backend before taking on DXVK/MoltenVK.
- [ ] Validate startup, menus, a repeatable in-game scene, saves, suspend/resume, and stability.

### 5. Distribution
- [ ] Establish signing with the user's own Apple development identity.
- [ ] Produce a signed installable test build.
- [ ] Keep game inputs, generated code, saves, and signing credentials out of GitHub and hosted CI artifacts.

## Project rules
- Update this roadmap when work starts, changes status, or is blocked.
- Record every change in [CHANGELOG.md](CHANGELOG.md) and [docs/DEVELOPMENT_LOG.md](docs/DEVELOPMENT_LOG.md).
- Link implementation commits, CI runs, and GitHub issues where available.
- Never mark a feature complete based only on code compiling if it needs physical-device validation.
- The decrypted executable, Data folder, generated `gen/` output, saves, and signing credentials remain local to the user.
