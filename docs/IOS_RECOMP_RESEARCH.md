# iOS recompilation research and FNV implementation choices

Research snapshot: 2026-12-10

## Executive finding

The most useful precedents are other static-recompilation projects that already maintain native iOS build paths. They compile translated game code for ARM64, port the host runtime to UIKit/iOS, use an iOS-capable renderer, and package the result as an iOS application. That is the model to follow for FNV; running the Windows executable through Wine is not the target architecture.

## Relevant projects reviewed

### Need for Speed: Most Wanted Recompiled (NFSMW Recompiled)

Repository: https://github.com/bep1s69/nfsmw-ios

The iOS tree contains a dedicated CMake target, iOS presets, an Info.plist, a UIKit app target, touch-control assets, and an IPA package target. Its build uses an ARM64 iOS SDK and a native iOS app layer, with a Vulkan/MoltenVK graphics route.

Lessons for FNV:
- Make iOS a first-class CMake target rather than reuse the desktop executable target unchanged.
- Keep generated game code separate from public source and compile it locally from the owner's game executable.
- Treat the app bundle, frameworks, signing, file import, and IPA packaging as part of the port.
- Build a probe app first, but label it honestly; a probe is not a playable game.
- Do not assume Vulkan availability proves an existing desktop Vulkan renderer is compatible with iOS.

### Ship of Harkinian / HarkinianPad

Repository: https://github.com/chrissotraidis/harkinianpad

Its iOS feasibility report audits the real dependency tree instead of assuming desktop SDL will work unchanged. It identifies existing iOS support in libultraship, a Metal rendering backend, UIKit lifecycle integration, iOS dependency recipes, and macOS CI for an unsigned device app. It also distinguishes GPU shader compilation from CPU JIT: Metal shader compilation is a normal iOS GPU feature, while executable CPU-memory generation and loading native code dynamically is a different and more restricted capability.

Lessons for FNV:
- Audit every dependency and platform-specific call in the actual pinned source tree.
- Use UIKit and native Metal where desktop SDL assumptions do not apply.
- Test on a macOS runner with the iPhoneOS SDK; a Linux cross-build is not proof of an iOS app.
- Keep game inputs and generated output out of public CI and repository history.

### LASRecomp

Repository: https://github.com/peiikai/LASRecomp

This project maintains an iOS platform layer, iOS SDK support files, dependency-build scripts, app packaging tools, and tests for its iOS runtime. Its iOS implementation measures address-space availability and reserves guest virtual address ranges using Apple VM APIs. This is directly relevant to FNV's 4 GiB guest-memory window.

Lessons for FNV:
- Measure iOS virtual-address-space behavior on physical devices and OS versions instead of assuming a large fixed reservation will succeed.
- Memory entitlements and physical-memory pressure are separate from whether a virtual range can be reserved.
- Adapt file access, logs, saves, and user data to the app sandbox and Files app.
- A native iOS build needs a reproducible dependency and packaging pipeline, not just compiler flags.

## FNV source audit

Upstream source: https://github.com/realLesiedd/fnv_recomp_ps5

Verified characteristics:
- Game logic is generated as C (gen/funcs_*.c, gen/table.c, gen/image.c) and linked ahead of time. This fits ARM64 static recompilation and avoids needing a runtime x86 CPU JIT for game code.
- The runtime's 4 GiB guest address space is implemented in rt/mem.c using virtual reservation, page commitment, and fixed-address replacement.
- The D3D9 front end includes a CPU software rasterizer in rt/d3d9_swr.inc.
- The D3D9 software-renderer present path in rt/d3d9.c passes its BGRA backbuffer to plat_present().
- The desktop platform layer uses SDL2 to receive and present frames. MoltenVK alone does not prove DXVK compatibility: the existing DXVK feature, surface, synchronization, and shader requirements still need validation.
- The runtime includes Linux/PS5-oriented signal sampling and x86-specific pause instructions. The iOS build uses architecture-specific spin hints and disables diagnostic-only x86 register sampling.
- Bink playback depends on FFmpeg's Bink video/audio decoders, which are built as static iOS ARM64 libraries.

## Local generator audit (2026-12-10)

The upstream generator snapshot was inspected at commit [`6f718f9`](https://github.com/realLesiedd/fnv_recomp_ps5/commit/6f718f9feaa766abd4c8ee3c5ed5246b7dc9f57b) (fnv_recomp v63); the matching `fnv_decomp` snapshot is [`091be58`](https://github.com/momusdigital/fnv_decomp/commit/091be58e3187654bc499bb8827dd26da43e92f06). Its [README](https://github.com/realLesiedd/fnv_recomp_ps5/blob/main/README.md) and [build guide](https://github.com/realLesiedd/fnv_recomp_ps5/blob/main/docs/BUILDING.md) specify:

- Supported input is the PC executable version 1.4.0.525, specifically the DRM-free GOG `FalloutNV.exe` (16,084,808 bytes). The upstream documents the Steam executable as encrypted and unusable for recompilation. A Steam `Data/` folder is accepted.
- Generator inputs are `fnv_decomp/build/units.json` and `fnv_decomp/build/image_check.json`. The pinned manifest contains 16 probes; upstream requires at least 12 matches before generation continues.
- The generator is `tools/recomp.py`, with `pefile` and `capstone==5.0.3` on Python 3.10 or newer. Invocation: `python3 tools/recomp.py --exe <game>/FalloutNV.exe --units <fnv_decomp>/build/units.json --image-check <fnv_decomp>/build/image_check.json --out <local-gen-dir>`.
- It writes `funcs_*.c`, `table.c`, and `image.c`; upstream estimates about 370 MB of generated C and roughly 90 seconds for generation on its documented development machine. Those figures are not iPhone or Apple Silicon measurements. Its Linux build guide reports about 20 CPU-minutes to compile the generated files.

  The iOS checkout does not vendor `tools/recomp.py` or `fnv_decomp` metadata. `tools/generate_game_local.py` invokes pinned checkouts, validates inputs and output safety, and stages generated files in the ignored repository-root `gen/` (or a user-selected path outside the repository). On 2026-12-11 the user's local GOG executable passed all 16 probes and generated 219 function source files. Under the user's explicit authorization, this generated tree may be staged only in their private upstream repository and private macOS CI; the original executable and Data stay local, and the public iOS repository/CI stays code-free. The iOS CMake defaults to the source-only smoke app; an opt-in game target compiles and links the generated C. Compilation and runtime remain unverified. A Steam executable transfer cannot satisfy the generator's executable requirement; this is independent of whether the Steam `Data/` folder can be used.

## FNV iOS implementation progress

The new native platform library in ios/platform_ios.m implements the rt/platform.h display contract using UIKit and CAMetalLayer. Its plat_present() receives the same BGRA frame format produced by the existing D3D9 software-renderer present path, uploads that frame to a Metal texture, and presents it through the layer.

The current smoke app exercises this platform boundary with a synthetic BGRA test frame. This proves compilation and provides a physical-device test for Metal presentation; it does not yet show a frame rendered by FNV's D3D9 software renderer.

The app also links the production rt/mem.c allocator. The previous version was run on a physical iPhone with iOS 27.0.1 and passed the four then-current memory, thread, and sandbox checks. The Metal-enabled IPA awaits the corresponding physical-device run.

## Recommended next steps

1. Verify the five-check Metal-enabled IPA on a physical iPhone, including the framebuffer preview.
2. Add the iOS app entry point and link the owner's locally generated game code to the FNV runtime, leaving the executable, Data folder, generated gen/ output, and saves local.
3. Complete lifecycle/suspend-resume, file import, touch controls, controller support, and audio.
4. Benchmark the software renderer. If performance is inadequate, add a native Metal D3D9 backend; investigate DXVK/MoltenVK only if the Metal software-present route is not sufficient.
5. Verify a repeatable in-game scene on a physical iPhone before calling it playable.
