# iOS port status

Last updated: 2026-12-10

## Upstream architecture verified

- The source runtime is C11/C++17 and builds from generated `gen/funcs_*.c`, `gen/table.c`, and `gen/image.c`.
- The platform abstraction is `rt/platform.h`; the current SDL2 implementation is `rt/platform_sdl.c`.
- Rendering is D3D9 through DXVK/Vulkan (`rt/hostd3d9.cpp`), not native Metal.
- The upstream CMake configuration discovers FFmpeg through desktop pkg-config and links desktop DXVK shared libraries.
- The generated `gen/` directory is intentionally absent and is generated locally from the user's own supported FalloutNV.exe.

## Research

See [iOS recompilation research](IOS_RECOMP_RESEARCH.md) for prior art and the recommended implementation sequence.

## Required iOS work

1. Implement and validate an iOS platform layer: UIKit lifecycle, SDL2 integration, touch controls, controller support, audio route changes, and suspend/resume.
2. Prove the exact DXVK/D3D9 stack works with MoltenVK and SDL's iOS Vulkan surface, or implement a replacement renderer. Vulkan availability by itself does not prove DXVK compatibility.
3. Audit fixed-address mappings, executable-memory protection changes, signal handlers, and context switching against iOS memory/JIT policy.
4. Build arm64 iOS variants of SDL2, FFmpeg (libavcodec/libavutil), the renderer, and MoltenVK; replace desktop pkg-config and shared-library assumptions.
5. Add a genuine Xcode app target, signing configuration, bundle layout, and local game-data directory handling.
6. Link locally generated game code and verify startup, rendering, audio, controls, suspend/resume, and a repeatable in-game scene on a physical device.

## Build gates

- [x] Separate iOS repository created.
- [x] Upstream runtime, platform interface, SDL backend, and CMake build inspected.
- [ ] iOS dependency toolchain.
- [ ] iOS app target and platform lifecycle integration.
- [ ] Working renderer on iOS.
- [ ] Fixed-address memory and JIT compatibility.
- [ ] Local generated game code linked.
- [ ] Signed IPA built and installed.
- [ ] Actual gameplay verified on device.

No IPA or playable build has been produced yet. A placeholder app or dependency-only build must not be called a Fallout: New Vegas test build.

## Data handling

Keep the original game executable, game data, saves, and generated `gen/` output on the user's own machine. Do not commit or upload them to this repository, hosted CI, or build artifacts.
