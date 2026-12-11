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

The latest public IPA remains a bring-up/import build. The private game IPA has compiled and packaged and its Data import has been tested on device. The user manually imported the EXE and started the runtime; it recognized the supported version and created the D3D device, then faulted at guest address `0x28` with `LeaveCriticalSection` as the last recorded API. The log does not show whether that API returned. No frame, menu, or gameplay is verified. Touch-to-Return is only initial menu input; full touch controls, controller support, game audio, suspend/resume, and gameplay remain incomplete.

The latest packaged private game build is v65 in [Actions run #48790064048](https://github.com/realLesiedd/fnv_recomp_ps5/actions/runs/48790064048). Download `FNV-iOS-Menu-Private` from its Artifacts section. The artifact is 19.1 MB (SHA-256 `a8c7fe83550850f5a1e87ffdde91052cd8bacdf6ec921cde8b2a8d291efc153c`), private, and expires 2026-12-18 13:17 UTC; it is unsigned and must be installed through the user's signing/sideloading workflow. It logs the active host API along with exact host PC and signal code. The previous device run faulted before the first frame; v65 needs a device retest. The latest public source-only build is [run #48790018948](https://github.com/realLesiedd/fnv_recomp_ios/actions/runs/48790018948); it contains no generated game code.

The original decrypted executable and Data folder stay local and are not sent to CI. The user explicitly authorized a narrow exception for generated game code: it may be placed in their private `fnv_recomp_ps5` repository and processed by private GitHub Actions/macOS CI there. Never place generated code or game artifacts in this public iOS repository or its CI. This exception does not cover the original executable, Data folder, saves, or credentials.

## Local game-code generation

The upstream [generator and build guide](https://github.com/realLesiedd/fnv_recomp_ps5/blob/main/docs/BUILDING.md) require the exact PC executable version 1.4.0.525 from the DRM-free GOG release, plus `fnv_decomp/build/units.json` and `fnv_decomp/build/image_check.json`. The upstream specifically says the Steam `FalloutNV.exe` is encrypted and cannot be used; Steam `Data/` is accepted. The generator uses Python 3.10+, `capstone==5.0.3`, and `pefile`, and emits around 370 MB of C files. These are upstream Linux/development estimates, not iPhone measurements.

The repository does not vendor the generator or metadata. Obtain local checkouts of `realLesiedd/fnv_recomp_ps5` and `momusdigital/fnv_decomp`, then use the audited revisions and a Python virtual environment on your Mac:

```sh
python3 -m venv "$HOME/.venvs/fnv-generator"
"$HOME/.venvs/fnv-generator/bin/python" -m pip install capstone==5.0.3 pefile
git -C /path/to/fnv_recomp_ps5 checkout 6f718f9feaa766abd4c8ee3c5ed5246b7dc9f57b
git -C /path/to/fnv_decomp checkout 091be58e3187654bc499bb8827dd26da43e92f06
"$HOME/.venvs/fnv-generator/bin/python" tools/generate_game_local.py \
  --exe "/path/to/GOG Fallout New Vegas/FalloutNV.exe" \
  --upstream /path/to/fnv_recomp_ps5 \
  --metadata /path/to/fnv_decomp
```

The command checks Python/dependency versions, exact local checkout revisions and audited file hashes, executable name and size, JSON metadata shape, and all 16 fingerprint manifest entries. The upstream generator then verifies the executable fingerprints before writing. Its output is first staged beside the destination; failures or cancellation leave any current output in place. The default destination is repository-root `gen/`, which is gitignored. If it already exists, pass `--replace` to install a new tree after generation succeeds; the previous tree remains in an ignored `.gen.backup-*` folder until you remove it. If the process is forcibly terminated during the directory swap, inspect `.gen.backup-*` and restore it to `gen/` if needed. Keep the original EXE and Data local. Generated C may be transferred only to the user's private repository and private CI under the authorization above.

Upstream estimated about 370 MB for generated C and about 20 CPU-minutes to compile on Linux. The actual local run produced 219 function C files and 221 files total, about 429 MB. The original game inputs remain local. The iOS CMake target defaults to excluding `gen/`; the opt-in target compiles generated sources and the game app target links them. The supported GOG executable passed 16/16 fingerprints; do not try to generate from the Steam executable. See [the audit record](../docs/IOS_RECOMP_RESEARCH.md#local-generator-audit-2026-12-10).

### Compile generated sources for iOS ARM64

After generation and building FFmpeg, configure a separate build with the opt-in enabled. Private macOS CI may use the generated tree under the user's authorization; keep it out of this public repository and its CI:

```sh
cmake -S ios -B .build/ios-game-arm64 -G Ninja \
  -DCMAKE_SYSTEM_NAME=iOS \
  -DCMAKE_OSX_SYSROOT=iphoneos \
  -DCMAKE_OSX_ARCHITECTURES=arm64 \
  -DCMAKE_OSX_DEPLOYMENT_TARGET=16.0 \
  -DCMAKE_BUILD_TYPE=Release \
  -DFFMPEG_ROOT="$PWD/.build/ffmpeg-ios" \
  -DFNV_COMPILE_GENERATED_GAME=ON \
  -DFNV_BUILD_LOCAL_GAME_APP=ON \
  -DFNV_GENERATED_DIR=/path/to/private/gen
cmake --build .build/ios-game-arm64 --target FNVRecompGame --parallel 4
```

This compiles the `funcs_*.c`, `table.c`, and `image.c` files for ARM64, links the runtime and game app, and produces `FNVRecompGame.app`. To package it, pass the app and IPA names to the shared packager:

```sh
bash tools/package_ios_smoke.sh .build/ios-game-arm64 .build/ios-dist FNVRecompGame FNV-iOS-Menu
```

The output is unsigned and requires the user's normal signing/installation workflow. Source-only CI keeps both game options off.
