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
- [x] User confirmed on a physical iPhone that the executable (15.3 MB) and `Data` folder (two top-level items) import successfully and remain present after force-quit/relaunch; the screenshot showed 5/5 platform checks passing.
- [x] Local GOG executable 1.4.0.525 passed all 16 pinned generation probes; 219 function source files were produced (about 429 MB total generated output).
- [ ] Compile/link generated game sources and the new opt-in game app target in private macOS CI.
- [x] Generated C and runtime compile reached the linker in private CI; first link identified missing embedded-asset definitions and a CGRect symbol. Fix is in source; private rerun pending.
- [ ] Install and run the game app on iPhone; verify the actual menu options and on-screen FPS.
- [ ] Verify independent replacement of the executable and Data imports.

## Build and app behavior

The latest verified app exposes two separate Files import actions:
1. Select a regular file named `FalloutNV.exe` (the user's decrypted executable).
2. Select the game's `Data` folder.

Each is copied into the app's private container:
- `Documents/GameInput/FalloutNV.exe`
- `Documents/GameInput/Data/`

The staged replacement update passed hosted iOS ARM64 compilation and IPA packaging in [Actions run #48647884390](https://github.com/realLesiedd/fnv_recomp_ios/actions/runs/48647884390). The user has confirmed successful executable and Data imports on a physical iPhone, including persistence after force-quit/relaunch. Independent replacement behavior remains to be tested. The executable size-validation source update passed hosted iOS ARM64 compilation and IPA packaging in [Actions run #48668718933](https://github.com/realLesiedd/fnv_recomp_ios/actions/runs/48668718933). The importer stores inputs only; it does not yet run the generator or game.

## Architecture

FNV game logic is generated ahead of time as C and compiled to ARM64. It is not a runtime Windows emulator and does not require a runtime x86 CPU JIT for the translated game logic.

The runtime's 4 GiB guest-memory window is implemented in `rt/mem.c`. The D3D9 front end includes a CPU software rasterizer; its BGRA output reaches `plat_present()`. iOS now has a UIKit/Metal implementation of that presentation boundary. The Metal test currently uses a synthetic frame, not a frame rendered by the game.

The runtime lifecycle is not connected to UIKit yet. `rt/main.c` performs initialization and enters guest code synchronously, `rt_exit()` terminates the process, and the current iOS `plat_pump()` stub does not process UIKit input. A worker lifecycle, cooperative shutdown, and safe main-thread input/presentation handoff are still required before the real renderer can be exercised.

DXVK/MoltenVK is not assumed to work merely because MoltenVK exists. First connect the software-renderer framebuffer and benchmark it on-device. Only then decide whether a dedicated Metal D3D9 backend or another route is needed.

## Local generator audit

The audited upstream v63 generator supports PC executable 1.4.0.525 from the DRM-free GOG release and consumes matching `fnv_decomp` `units.json` and `image_check.json` metadata. Upstream documents that Steam's executable is encrypted and unusable for generation, although its `Data/` folder is usable. A local-only staging command now checks the audited upstream and metadata revisions, required files, and fingerprints before generating into ignored `gen/`; an opt-in CMake target is available to compile generated ARM64 objects locally. Neither generation nor generated-source compilation has been run with supported game inputs, and the generated objects are not linked into the app. See [iOS build notes](../ios/BUILDING.md#local-game-code-generation) and [the research audit](IOS_RECOMP_RESEARCH.md#local-generator-audit-2026-12-10).

## Remaining milestones

1. **Importer QA:** test both file imports, persistence, replacement, and useful validation on the physical iPhone. Track in [Issue #3](https://github.com/realLesiedd/fnv_recomp_ios/issues/3).
2. **Local ARM64 generation:** run the new staging command with the supported executable and pinned local checkouts, then compile generated C for iOS ARM64 through a local-only target. The original executable, Data folder, and generated `gen/` output must never go to GitHub Actions. Track in [Issue #4](https://github.com/realLesiedd/fnv_recomp_ios/issues/4).
3. **Runtime bootstrap:** replace desktop `main()` assumptions with an iOS lifecycle-safe start/stop path, set app-container paths, and connect actual software-renderer output to Metal. Track in [Issue #5](https://github.com/realLesiedd/fnv_recomp_ios/issues/5).
4. **Playability:** touch/controller input, audio, suspend/resume, saves, renderer performance, and repeatable gameplay validation.
5. **Distribution:** user's own signing setup and a signed device-installable build.

See [ROADMAP.md](../ROADMAP.md) for the detailed milestone checklist and [DEVELOPMENT_LOG.md](DEVELOPMENT_LOG.md) for evidence.

## Data safety

The original/decrypted executable, game Data folder, saves, generated `gen/` output, and signing credentials must remain on the user's device or personal computer. Never commit, attach to GitHub issues, or upload these files to hosted CI or artifacts.
