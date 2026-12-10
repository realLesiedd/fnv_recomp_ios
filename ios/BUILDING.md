# iOS build notes

This is a porting work area, not yet a complete build recipe. The upstream CMake project currently uses desktop pkg-config FFmpeg discovery and desktop DXVK shared-library naming. Those assumptions must be replaced with arm64 iOS dependency builds before the runtime can link.

## Required local inputs

- Xcode and the iOS SDK.
- arm64 iOS builds of SDL2, FFmpeg (libavcodec and libavutil), and a validated renderer/MoltenVK stack.
- The upstream source and its pinned dependency revisions.
- The user's own legally obtained Fallout: New Vegas files, kept local.
- Generated recompilation C files produced locally from those files, kept local and excluded from Git.

## Toolchain smoke-check shape

After the dependency and CMake integration work is complete, the intended invocation is:

```sh
cmake -S . -B build-ios -G Xcode \
  -DCMAKE_TOOLCHAIN_FILE=/path/to/fnv_recomp_ios/ios/cmake/ios-arm64.toolchain.cmake \
  -DCMAKE_BUILD_TYPE=Release
cmake --build build-ios --config Release
```

These are target-shape commands, not a currently working end-to-end build. iOS-specific dependency discovery, app-bundle generation, runtime compatibility changes, and signing still need implementation.

## Data protection

Do not place `FalloutNV.exe`, game `Data/`, saves, or generated `gen/` in this repository, GitHub Actions, or hosted artifacts. Keep them on the user's own Mac and use a local build step once the iOS runtime is ready.
