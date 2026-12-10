# iOS port status

Last updated: 2026-12-10

## Upstream architecture verified

- The game logic is generated ahead of time as C (gen/funcs_*.c, gen/table.c, gen/image.c), so this project is an ARM64 static recompilation path rather than a Windows executable emulator.
- The runtime is C11/C++17. Its platform abstraction is rt/platform.h; the upstream desktop platform layer is SDL2 in rt/platform_sdl.c.
- The desktop renderer is D3D9 through DXVK/Vulkan (rt/hostd3d9.cpp). MoltenVK availability alone does not establish DXVK compatibility on iOS.
- The runtime reserves a 4 GiB guest virtual-address window in rt/mem.c, commits pages with mprotect, and releases/replaces ranges with MAP_FIXED.
- Bink playback depends on FFmpeg's Bink decoders. The iOS CI build compiles static arm64 FFmpeg libraries.
- The generated gen/ directory is intentionally absent and must be created locally from the owner's own supported FalloutNV.exe.

## Research

See [iOS recompilation research](IOS_RECOMP_RESEARCH.md) for the projects reviewed and the recommended renderer/port strategy.

The research suggests following other native iOS recompilers: build translated game code for ARM64, use UIKit/SDL for the app lifecycle and input, use a renderer designed for iOS, and keep original game inputs and generated game code local. FNV's ahead-of-time code generation means it does not need a runtime x86 CPU JIT to execute the translated game logic.

## Verified build result

- [x] iOS arm64 app bundle compiled with the iPhoneOS SDK.
- [x] SDL2 2.32.10 compiled as a static iOS library.
- [x] FFmpeg 7.0.1 Bink decoder dependencies compiled as static iOS arm64 libraries.
- [x] All current rt/*.c runtime sources compiled to iOS arm64 objects.
- [x] Smoke app links the production rt/mem.c allocator and runs a guest-memory test routine.
- [x] Unsigned IPA packaged and uploaded by GitHub Actions.
- [x] IPA archive validated; app executable is a Mach-O arm64 binary.
- [ ] Install and run the app on a physical iPhone; verify the 4 GiB guest-window, allocation, pthread, and sandbox tests at runtime.

Build: [successful GitHub Actions run](https://github.com/realLesiedd/fnv_recomp_ios/actions/runs/48457378429). Artifact: FNV-iOS-Smoke-IPA.

**Important:** this is an engineering smoke-test app, not a playable Fallout: New Vegas build. It does not include generated game code, the original executable, or game data. The runtime sources compile, but they are not yet assembled into a complete playable game app.

## Remaining port work

1. Run the smoke app on a physical device. In particular, confirm that iOS permits the production allocator's 4 GiB virtual reservation and its fixed-address release/replacement behavior under the app's actual runtime conditions.
2. Add a real renderer/presentation path. The recommended first milestone is the existing D3D9 software rasterizer feeding a native Metal layer; benchmark it before deciding whether DXVK/MoltenVK is needed.
3. Finish UIKit lifecycle, SDL event integration, touch controls, controller support, audio route changes, suspend/resume, and Files-app game-folder import.
4. Link the owner's locally generated gen/ C sources and keep all game inputs/generated output local.
5. Validate startup, rendering, audio, controls, suspend/resume, and an in-game scene on a physical device.
6. Add signing configuration and produce an installable signed build for the user's device.

## Data handling

Keep the original game executable, game data, saves, generated gen/ output, and signing credentials on the user's own machine. Do not commit or upload them to this repository, hosted CI, or build artifacts. The iOS workflow has a source-safety check and .gitignore rules for those inputs.
