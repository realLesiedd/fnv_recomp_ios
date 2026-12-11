# iOS port status

Last updated: 2026-12-11

## Current verified build

- [x] iOS ARM64 bring-up app compiles using the iPhoneOS SDK.
- [x] Native UIKit/`CAMetalLayer` implementation of the runtime's BGRA presentation boundary compiles.
- [x] The previous Metal-enabled build was launched by the user on a physical iPhone; the supplied screenshot showed the expected synthetic colour-bar/checkerboard output.
- [x] Production FNV `rt/mem.c` guest allocator passed on the user's physical iPhone: 4 GiB reservation, page commit, query and release.
- [x] pthread create/join and app Documents read/write passed on the user's physical iPhone.
- [x] FNV runtime C sources and D3D9 software-renderer source compile for iOS ARM64.
- [x] Separate picker UI for decrypted `FalloutNV.exe` and game `Data` folder is included in the latest successful IPA.
- [x] Latest importer build packaged and uploaded successfully: [GitHub Actions #48562332071](https://github.com/realLesiedd/fnv_recomp_ios/actions/runs/48562332071).
- [x] Staged replacement implementation compiled and packaged in [GitHub Actions #48647884390](https://github.com/realLesiedd/fnv_recomp_ios/actions/runs/48647884390).
- [x] Latest source-only iOS ARM64 smoke IPA, including executable-size validation, built and uploaded in [GitHub Actions #48668718933](https://github.com/realLesiedd/fnv_recomp_ios/actions/runs/48668718933); it does not include generated game code.
- [x] Runtime bootstrap, game app source, and public source-safety checks compiled/packaged in source-only [GitHub Actions #48679047687](https://github.com/realLesiedd/fnv_recomp_ios/actions/runs/48679047687); the artifact contains no generated game code.
- [x] Latest source-only documentation/build run [#48681669961](https://github.com/realLesiedd/fnv_recomp_ios/actions/runs/48681669961) passed safety checks, iOS compilation, IPA packaging, and upload; it contains no generated game code.
- [x] Latest iOS target documentation/comment build [#48682214383](https://github.com/realLesiedd/fnv_recomp_ios/actions/runs/48682214383) passed all source-only checks and artifact upload; it contains no generated game code.
- [x] User confirmed on a physical iPhone that the executable (15.3 MB) and `Data` folder (two top-level items) import successfully and remain present after force-quit/relaunch; the screenshot showed 5/5 platform checks passing.
- [x] Local GOG executable 1.4.0.525 passed all 16 pinned generation probes; 219 function source files were produced (about 429 MB total generated output).
- [x] Generated game C compiled and linked with the runtime; unsigned `FNV-iOS-Menu-Private` IPA packaged in private [run #48679646489](https://github.com/realLesiedd/fnv_recomp_ps5/actions/runs/48679646489); artifact expires 2026-12-18.
- [ ] Add direct EXE and Data folder import controls to the game app. The user confirmed the first IPA showed no import option and reported the files missing; fix is in progress.
- [ ] Install and run the game app on iPhone; verify the actual menu options and on-screen FPS.
- [ ] Verify independent replacement of the executable and Data imports.

## Build and app behavior

The latest verified app exposes two separate Files import actions:
1. Select a regular file named `FalloutNV.exe` (the user's decrypted executable).
2. Select the game's `Data` folder.

Each is copied into the app's private container:
- `Documents/GameInput/FalloutNV.exe`
- `Documents/GameInput/Data/`

The staged replacement update passed hosted iOS ARM64 compilation and IPA packaging in [Actions run #48647884390](https://github.com/realLesiedd/fnv_recomp_ios/actions/runs/48647884390). The user has confirmed successful executable and Data imports on a physical iPhone, including persistence after force-quit/relaunch. Independent replacement behavior remains to be tested. Source-only builds #48668718933, #48679047687 and #48680420489 passed; they contain no generated game code. The private game app compiled, linked, and packaged in #48679646489, but has not yet been run on device.

## Architecture

FNV game logic is generated ahead of time as C and compiled to ARM64. It is not a runtime Windows emulator and does not require a runtime x86 CPU JIT for the translated game logic.

The runtime's 4 GiB guest-memory window is implemented in `rt/mem.c`. The D3D9 front end includes a CPU software rasterizer; its BGRA output reaches `plat_present()`. iOS now has a UIKit/Metal implementation of that presentation boundary. The Metal test currently uses a synthetic frame, not a frame rendered by the game.

The iOS game target starts the runtime on a worker, routes view taps as Return, supports a stop request, and hands BGRA presentation to UIKit's main thread. This implementation compiles and links; full pause/resume, input, audio, and device behavior still need validation.

DXVK/MoltenVK is not assumed to work merely because MoltenVK exists. First connect the software-renderer framebuffer and benchmark it on-device. Only then decide whether a dedicated Metal D3D9 backend or another route is needed.

## Local generator audit

The audited upstream v63 generator supports PC executable 1.4.0.525 from the DRM-free GOG release and consumes matching `fnv_decomp` metadata. The user's local executable passed all 16 fingerprint probes; generated ARM64 code compiled and linked with the iOS app in private CI. Original EXE and Data remain local, and generated sources/artifacts remain only in the private repository/CI. See [iOS build notes](../ios/BUILDING.md#local-game-code-generation) and [the research audit](IOS_RECOMP_RESEARCH.md#local-generator-audit-2026-12-10).

## Remaining milestones

1. **Importer QA:** test both file imports, persistence, replacement, and useful validation on the physical iPhone. Track in [Issue #3](https://github.com/realLesiedd/fnv_recomp_ios/issues/3).
2. **ARM64 generation:** generated C has compiled and linked in private CI. The original executable and Data folder remain local; generated code/artifacts stay private. Track in [Issue #4](https://github.com/realLesiedd/fnv_recomp_ios/issues/4).
3. **Menu test:** install the private IPA on iPhone and verify actual menu options and the FPS counter; track runtime follow-up in [Issue #5](https://github.com/realLesiedd/fnv_recomp_ios/issues/5).
4. **Playability:** touch/controller input, audio, suspend/resume, saves, renderer performance, and repeatable gameplay validation.
5. **Distribution:** user's own signing setup and a signed device-installable build.

See [ROADMAP.md](../ROADMAP.md) for the detailed milestone checklist and [DEVELOPMENT_LOG.md](DEVELOPMENT_LOG.md) for evidence.

## Data safety

The original/decrypted executable, game Data folder, saves, and signing credentials remain local. Under the user's explicit exception, generated `gen/` output and the compiled game artifact are permitted only in their private repository and private CI artifacts; never put them in the public iOS repository, its CI, or public issues.
