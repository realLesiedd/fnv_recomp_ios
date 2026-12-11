# iOS port roadmap

Last updated: 2026-12-11. This roadmap is maintained in GitHub alongside the code. Work is not marked complete until the relevant build or device test has actually passed.

## Current milestone — Reach the actual New Vegas menu

**Latest source-only build passed.** The unsigned iOS ARM64 smoke IPA built and uploaded in [Actions run #48694933077](https://github.com/realLesiedd/fnv_recomp_ios/actions/runs/48694933077). Its safety job passed, and the artifact contains no generated game code.

The latest v64 private IPA is [run #48694978512](https://github.com/realLesiedd/fnv_recomp_ps5/actions/runs/48694978512), artifact `FNV-iOS-Menu-Private` (19.1 MB; expires 2026-12-18 02:04 UTC). It compiled/linked generated game code and packaged successfully using public source commit `28f78d1`. v64 reports signal code and exact host fault PC, with symbol/offset when available. It needs a physical-device retest; the previous run faulted before its first frame, and the main menu remains unverified.

| Work item | Status | Evidence / tracking |
|---|---|---|
| iOS ARM64 app target and packaging | Complete | [Actions run #48562332071](https://github.com/realLesiedd/fnv_recomp_ios/actions/runs/48562332071) |
| Production guest-memory test | Passed on device (previous build) | [Development log](docs/DEVELOPMENT_LOG.md) |
| Native Metal presentation test | Passed on device (previous build) | [Development log](docs/DEVELOPMENT_LOG.md) |
| Separate executable / Data import UI | Data import works; manual EXE import works; EXE-specific picker built in [run #48687387261](https://github.com/realLesiedd/fnv_recomp_ps5/actions/runs/48687387261), device retest pending | [Development log](docs/DEVELOPMENT_LOG.md), [Issue #3](https://github.com/realLesiedd/fnv_recomp_ios/issues/3) |
| Stage replacement before install and preserve prior import on copy/install failure | Built in [Actions run #48647884390](https://github.com/realLesiedd/fnv_recomp_ios/actions/runs/48647884390); device test pending | [Issue #3](https://github.com/realLesiedd/fnv_recomp_ios/issues/3) |
| Confirm local import persistence and replacement on device | Smoke-app persistence passed; game-app EXE import and replacement remain pending | [Issue #3](https://github.com/realLesiedd/fnv_recomp_ios/issues/3) |

## Next milestones

### 1. Verify game-file imports on device
- [x] Import the game's `Data` folder in the game app; user confirms it works.
- [x] Manually import the supported GOG executable; runtime log recognizes version 1.4.0.525.
- [ ] Retest the extension-specific EXE picker in the game app using private build [#48687387261](https://github.com/realLesiedd/fnv_recomp_ps5/actions/runs/48687387261).
- [ ] Confirm game-app import persistence after relaunch.
- [ ] Confirm independent replacement behavior.
- [ ] Confirm the files remain in the app's private container.
- Tracking: [#3 — Verify separate imports on a physical iPhone](https://github.com/realLesiedd/fnv_recomp_ios/issues/3).

### 2. Local ARM64 game-code generation
- [x] Pin upstream generator and metadata snapshots; require PC executable 1.4.0.525 (DRM-free GOG), both `fnv_decomp` JSON inputs, Python 3.10+, `capstone==5.0.3`, and `pefile`. Steam's executable is encrypted and unsupported. [Audit](docs/IOS_RECOMP_RESEARCH.md#local-generator-audit-2026-12-10)
- [x] Add a local generation command with input checks, fingerprint metadata validation, staging, and explicit replacement.
- [x] Add an opt-in local iOS CMake object target for generated game C; the default/hosted build leaves it disabled.
- [x] Run the command with the supported local executable and pinned checkouts; all 16 of 16 fingerprint probes passed and 219 function files were generated (about 429 MB total output).
- [x] Keep the original executable and Data folder local. Under the user's explicit exception, generated code may be sent only to a private repository and private hosted macOS CI; it must never enter this public repository or its CI.
- [x] Compile generated C for iOS ARM64 through the opt-in target in private run [#48679646489](https://github.com/realLesiedd/fnv_recomp_ps5/actions/runs/48679646489).
- [x] Link generated code with the runtime and package the unsigned game IPA `FNV-iOS-Menu-Private` in private run [#48679646489](https://github.com/realLesiedd/fnv_recomp_ps5/actions/runs/48679646489); artifact expires 2026-12-18.
- [ ] Document validation, storage size, progress, cancellation, and recovery.
- Note: upstream estimates about 370 MB of generated C and about 20 CPU-minutes to compile on Linux; generated C compiled and linked in private macOS CI, but no iPhone runtime test is complete.
- Tracking: [#4 — Local game-code generation workflow](https://github.com/realLesiedd/fnv_recomp_ios/issues/4).

### 3. Reach the actual game menu
- [x] Add an iOS-safe runtime entry point, app-container paths, and worker-thread startup; compiled in public/private macOS builds.
- [x] Compile/link generated game code into the opt-in iOS app and package an unsigned IPA in private macOS CI.
- [x] Add separate executable and Data folder import controls to the game app; included in private run [#48683846111](https://github.com/realLesiedd/fnv_recomp_ps5/actions/runs/48683846111).
- [x] Compile/package the EXE-specific picker and caller-address diagnostics in private run [#48687387261](https://github.com/realLesiedd/fnv_recomp_ps5/actions/runs/48687387261).
- [x] Compile and package v64 diagnostics with the generated game app in private run [#48694978512](https://github.com/realLesiedd/fnv_recomp_ps5/actions/runs/48694978512).
- [ ] Install v64 and retest startup; previous log records `LeaveCriticalSection` as the last API before the `0x28` guest fault, but does not show whether the API returned. No frame was presented.
- [ ] Verify actual D3D9-rendered frames through the Metal view.
- [ ] Reach the New Vegas main menu on a physical iPhone and verify the menu options are visible.
- Tracking: [#4 local ARM64 generation](https://github.com/realLesiedd/fnv_recomp_ios/issues/4), [#5 runtime/lifecycle](https://github.com/realLesiedd/fnv_recomp_ios/issues/5).

### 4. Runtime lifecycle and playability
- [x] Add and compile the iOS runtime start/stop entry point, app-container paths, worker thread, touch-to-Return bridge, and FPS counter; device behavior is pending.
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
- [ ] Install the private unsigned IPA on the iPhone and verify that the actual New Vegas main menu options appear.
- [ ] Keep original game inputs, saves, and signing credentials local. Generated code/build artifacts may be stored only in the user's private repository and private CI artifacts under the explicit exception; never place them in this public repository/CI.

## Project rules
- Update this roadmap when work starts, changes status, or is blocked.
- Record every change in [CHANGELOG.md](CHANGELOG.md) and [docs/DEVELOPMENT_LOG.md](docs/DEVELOPMENT_LOG.md).
- Link implementation commits, CI runs, and GitHub issues where available.
- Never mark a feature complete based only on code compiling if it needs physical-device validation.
- The decrypted executable, Data folder, saves, and signing credentials remain local to the user. Generated `gen/` output and game builds may be stored only in the user's private repository and private CI under the explicit exception; never put them in this public repository/CI.
