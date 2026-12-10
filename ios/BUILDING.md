# iOS build notes

The repository now has a reproducible iOS ARM64 smoke-app build and a macOS GitHub Actions workflow that packages an unsigned IPA. This is a porting milestone, not yet a playable Fallout: New Vegas app.

## What the current CI build does

The workflow in .github/workflows/ios-smoke.yml:

1. Checks that original game files and generated gen/ output are not tracked.
2. Builds FFmpeg 7.0.1 for iPhoneOS ARM64 with Bink decoders.
3. Configures an iPhoneOS ARM64 build of the FNV runtime.
4. Compiles current FNV runtime C sources, including the D3D9 front end and CPU software rasterizer, to ARM64 objects.
5. Builds a native UIKit/CAMetalLayer implementation of rt/platform.h. This provides the BGRA presentation path used by rt/d3d9.c when the DXVK backend is inactive.
6. Builds a smoke app that links the production rt/mem.c guest-memory allocator and tests native Metal presentation through plat_present().
7. Packages an unsigned IPA and uploads it as the FNV-iOS-Smoke-IPA workflow artifact.

The app checks: a 4 GiB guest address-space reservation; a commit/write/read/page-replacement operation; the production mem.c allocation/query/release path; pthread creation/join; a synthetic BGRA frame uploaded and presented through the native Metal platform layer; and Documents sandbox read/write. The UI reports five grouped platform checks.

Latest successful run: https://github.com/realLesiedd/fnv_recomp_ios/actions/runs/48521673127

## Reproduce the smoke build on a Mac

Requirements: macOS with Xcode and its iPhoneOS SDK, CMake 3.25+, Ninja, Homebrew, and network access to fetch FFmpeg source.

```sh
brew install cmake ninja

tools/build_ffmpeg_ios.sh "$PWD/.build/ffmpeg-ios"

cmake -S ios -B .build/ios-arm64 -G Ninja \
  -DCMAKE_SYSTEM_NAME=iOS \
  -DCMAKE_OSX_SYSROOT=iphoneos \
  -DCMAKE_OSX_ARCHITECTURES=arm64 \
  -DCMAKE_OSX_DEPLOYMENT_TARGET=16.0 \
  -DCMAKE_BUILD_TYPE=Release \
  -DFFMPEG_ROOT="$PWD/.build/ffmpeg-ios"

cmake --build .build/ios-arm64 --parallel 4

bash tools/package_ios_smoke.sh .build/ios-arm64 .build/ios-dist
```

The output is .build/ios-dist/FNV-iOS-Smoke.ipa. This IPA is unsigned. Sign it with the user's own Apple development signing setup before installing it on a device.

## What this build does not do

- It does not contain the user's original FalloutNV.exe, game Data folder, saves, or generated gen/ code.
- It does not yet launch Fallout: New Vegas or render gameplay.
- The full FNV runtime is compiled as iOS ARM64 object files but is not linked as a complete game executable.
- The Metal test presents a synthetic BGRA frame through the same rt/platform.h interface used by the D3D9 software-renderer present path. It does not prove that the game renderer has drawn a frame.
- The platform's touch, controller, and audio functions are still placeholders.

## Required local inputs for a future game build

- The user's own legally obtained Fallout: New Vegas files.
- The locally generated C sources produced from those files using the upstream recompilation tools.
- A Mac with Xcode/iPhoneOS SDK.
- The completed app entry point, lifecycle/input/audio integration, and performance-validated render path.

Keep the original executable, Data/, saves, generated gen/ output, and signing credentials on the user's own machine. Never commit or upload them to this repository, GitHub Actions, or build artifacts.
