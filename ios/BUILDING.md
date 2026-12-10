# iOS build notes

The repository builds an unsigned iOS ARM64 bring-up IPA using a macOS GitHub Actions runner.

## Current app features

- Native UIKit/CAMetalLayer BGRA presentation test.
- Production FNV guest-memory allocator smoke test.
- Separate document-picker actions for the user's decrypted `FalloutNV.exe` and game `Data` folder.
- Copies selected inputs into the app's private `Documents/GameInput/` directory:
  - `Documents/GameInput/FalloutNV.exe`
  - `Documents/GameInput/Data/`
- Displays whether each input has been imported and its basic file count/size.
- The selected files remain local to the app. They are not uploaded to GitHub, CI, or a server.

The executable picker expects the supported file to be named `FalloutNV.exe`. The Data folder is selected independently. Both can be imported in separate steps and replaced by selecting them again.

## Build

Requirements: macOS with Xcode/iPhoneOS SDK, CMake 3.25+, Ninja, Homebrew, and network access to fetch FFmpeg source.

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

The output is an unsigned IPA. Sign it with the user's own Apple development signing setup before installing it.

## Current limitations

This is still a bring-up/import build, not a playable game:
- The app does not yet generate the translated `gen/` C sources on device.
- It does not yet link the generated game image or start the FNV game runtime.
- The Metal view is tested with a synthetic BGRA pattern, not an in-game frame.
- Touch controls, controller support, game audio, suspend/resume, and game startup remain incomplete.

The user's decrypted executable and Data folder are imported separately and kept in the app's private container. They are not sent to CI. The game-code generation/build stage must be designed to run locally on the user's own Mac or in an explicitly local workflow; do not upload proprietary inputs or generated game code to hosted CI.

## Generator inputs and executable compatibility

The upstream [generator and build guide](https://github.com/realLesiedd/fnv_recomp_ps5/blob/main/docs/BUILDING.md) were audited on 2026-12-10. They require the exact PC executable version 1.4.0.525 from the DRM-free GOG release, plus `fnv_decomp/build/units.json` and `fnv_decomp/build/image_check.json`. The upstream specifically says the Steam `FalloutNV.exe` is encrypted and cannot be used; Steam `Data/` is accepted. The generator uses Python 3.10+, `capstone==5.0.3`, and `pefile`, and emits around 370 MB of C files. These are upstream Linux/development estimates, not iPhone measurements.

This iOS checkout currently does not include the generator or `fnv_decomp` metadata, and no local generation command exists yet. The current picker only stores the selected executable and Data folder; it does not establish compatibility or generate code. The iOS CMake target intentionally does not include `gen/`, and no generated files have been compiled into the app. Do not try to generate from the Steam executable transfer. See [the audit record](../docs/IOS_RECOMP_RESEARCH.md#local-generator-audit-2026-12-10).
