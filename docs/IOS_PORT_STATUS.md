# iOS port status

Last updated: 2026-12-10

## Upstream architecture verified

- Game logic is generated ahead of time as C (gen/funcs_*.c, gen/table.c, gen/image.c), so the intended iPhone build is an ARM64 static recompilation rather than a Windows executable emulator.
- The runtime is C11/C++17. Its cross-platform display/input/audio contract is rt/platform.h.
- The D3D9 front end includes a CPU software rasterizer in rt/d3d9_swr.inc. With the DXVK backend inactive, its present path reaches be_platform_present() in rt/d3d9.c and calls plat_present() with the BGRA backbuffer.
- The desktop GPU route is D3D9 through DXVK/Vulkan. MoltenVK availability alone does not establish DXVK compatibility on iOS.
- The runtime reserves a 4 GiB guest virtual-address window in rt/mem.c, commits pages with mprotect, and releases/replaces ranges with MAP_FIXED.
- Bink playback depends on FFmpeg's Bink decoders. The iOS CI build compiles static arm64 FFmpeg libraries.
- The generated gen/ directory is intentionally absent and must be created locally from the owner's own supported FalloutNV.exe.

## Research

See [iOS recompilation research](IOS_RECOMP_RESEARCH.md) for the projects reviewed and the recommended renderer/port strategy.

The useful precedent is native iOS static recompilation: compile translated game code for ARM64, implement the host platform with UIKit/native graphics, and keep original game inputs and generated code local. FNV's ahead-of-time code generation means it does not need a runtime x86 CPU JIT to execute translated game logic.

## Verified build result

Latest build: [successful iOS ARM64 Metal smoke build](https://github.com/realLesiedd/fnv_recomp_ios/actions/runs/48521673127).

- [x] iPhoneOS ARM64 app bundle compiled with Xcode's iPhoneOS SDK.
- [x] FFmpeg 7.0.1 Bink decoder dependencies compiled as static iOS ARM64 libraries.
- [x] Current FNV runtime C sources, including rt/d3d9.c and its software rasterizer, compile to iOS ARM64 objects.
- [x] Native iOS platform library implements rt/platform.h using UIKit and CAMetalLayer; it does not depend on SDL or request a Vulkan window.
- [x] The platform smoke app links the production rt/mem.c guest-memory allocator.
- [x] The platform smoke app sends a synthetic BGRA frame through plat_present(), uploads it to a Metal texture, and presents it through CAMetalLayer.
- [x] Unsigned IPA packaged, uploaded, downloaded, and archive-checked; app executable is Mach-O ARM64.
- [x] The previous build was launched on a physical iPhone running iOS 27.0.1 and passed its four then-current memory, threading, and sandbox checks.
- [ ] Run this newer Metal-enabled build on a physical iPhone and verify all five checks, especially the Metal presentation result.

**Important:** this is an engineering smoke-test app, not a playable Fallout: New Vegas build. It does not include generated game code, the original executable, or game data. The D3D9 software renderer and native Metal presentation boundary are compiled, but the app has not yet linked the generated game image or rendered an actual game frame.

## Remaining port work

1. Install and run the Metal-enabled IPA on a physical iPhone; confirm the BGRA frame preview and all five platform checks.
2. Turn the already-matching D3D9 software-renderer to plat_present path into a running game path by linking the locally generated gen/ C sources and adding an iOS app entry point. Keep all game inputs and generated output local.
3. Add app lifecycle/suspend-resume handling, touch controls, controller support, audio output, and Files-app game-folder import. The present platform stubs do not yet provide these features.
4. Benchmark the CPU software renderer on device. If it is too slow, evaluate a dedicated Metal D3D9 backend; investigate DXVK/MoltenVK only after the software path has a real game baseline.
5. Validate startup, in-game rendering, audio, controls, suspend/resume, and a repeatable game scene on a physical device; then produce a signed device build.

## Data handling

Keep the original game executable, game data, saves, generated gen/ output, and signing credentials on the user's own machine. Do not commit or upload them to this repository, hosted CI, or build artifacts. The iOS workflow checks that proprietary inputs and generated code are not tracked.
