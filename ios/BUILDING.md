# iOS build notes

The repository now has a reproducible iOS arm64 smoke-app build and a macOS GitHub Actions workflow that packages an unsigned IPA. This is a porting milestone, not yet a playable Fallout: New Vegas app.

## What the current CI build does

The workflow in .github/workflows/ios-smoke.yml:

1. Checks that original game files and generated gen/ output are not tracked.
2. Builds FFmpeg 7.0.1 for iPhoneOS arm64 with Bink decoders.
3. Configures SDL2 2.32.10 and the FNV runtime for iPhoneOS arm64.
4. Compiles the current FNV rt/*.c runtime sources to arm64 objects.
5. Builds a UIKit smoke app that links the production rt/mem.c guest-memory allocator.
6. Packages an unsigned IPA and uploads it as the FNV-iOS-Smoke-IPA workflow artifact.

The smoke app checks a 4 GiB guest address-space reservation, a memory commit/read/release/query sequence through mem.c, pthread creation/join, and Documents sandbox read/write. These checks are displayed in the app when launched.

Latest successful run: https://github.com/realLesiedd/fnv_recomp_ios/actions/runs/48457378429

## Reproduce the smoke build on a Mac

Requirements: macOS with Xcode and its iPhoneOS SDK, CMake 3.25+, Ninja, Homebrew, and network access to fetch SDL2 and FFmpeg source.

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
- The full runtime is compiled as iOS arm64 object files, but is not yet linked as a playable game executable.
- The smoke app's guest-memory routine tests the real rt/mem.c allocator, but physical-device runtime behavior still needs to be confirmed.
- There is no finished Metal renderer or validated DXVK/MoltenVK stack yet.

## Required local inputs for a future game build

- The user's own legally obtained Fallout: New Vegas files.
- The locally generated C sources produced from those files using the upstream recompilation tools.
- A Mac with Xcode/iPhoneOS SDK.
- A completed iOS presentation/renderer path and the remaining platform integration.

Keep the original executable, Data/, saves, generated gen/ output, and signing credentials on the user's own machine. Never commit or upload them to this repository, GitHub Actions, or build artifacts.
