# iOS recompilation research and FNV implementation choices

Research snapshot: 2026-12-10

## Executive finding

The most useful precedents are other static-recompilation projects that already maintain native iOS build paths. They do not simply run a Windows executable through Wine. They compile translated game code for ARM64, port the host runtime to UIKit/iOS, use an iOS-capable renderer, and package the result as an iOS application. That is the model to follow for FNV.

## Relevant projects reviewed

### Need for Speed: Most Wanted Recompiled (NFSMW Recompiled)

Repository: https://github.com/bep1s69/nfsmw-ios

The iOS tree contains a dedicated CMake target, iOS presets, an Info.plist, a UIKit app target, touch-control assets, and a package target for an IPA. Its build is based on an ARM64 iOS SDK and a native SDL/UIKit application. The iOS build has explicit separation between a probe-only app and the build that includes the user's locally generated game code. It packages the native runtime and renderer libraries into the app bundle and uses MoltenVK for the Vulkan path.

Useful lessons for FNV:
- Make iOS a first-class CMake target rather than trying to reuse the desktop executable target unchanged.
- Keep generated game code separate from public source and compile it locally from the owner's game executable.
- Treat the app bundle, frameworks, signing, file import, and IPA packaging as part of the port.
- Build a probe/smoke app first, but label it honestly; a probe is not a playable game.
- Do not assume that a Vulkan renderer is automatically compatible with iOS just because MoltenVK exists.

### Ship of Harkinian / HarkinianPad

Repository: https://github.com/chrissotraidis/harkinianpad

Its iOS feasibility report is particularly useful because it audits the real dependency tree instead of assuming that a desktop SDL build will work. It identifies existing iOS support in libultraship, a Metal rendering backend, UIKit lifecycle integration, iOS dependency recipes, and a macOS CI job that builds an unsigned device app. It also emphasizes the distinction between GPU shader compilation and CPU JIT: runtime Metal shader compilation is a normal iOS GPU feature, while executable CPU-memory generation and loading native code dynamically is a different and much more restricted capability.

Useful lessons for FNV:
- Audit every dependency and every platform-specific call in the actual pinned source tree.
- Use UIKit and Metal-native code where the iOS SDL backend does not provide a desktop equivalent.
- Test on a macOS runner with the real iPhoneOS SDK; a Linux cross-build is not proof of an iOS app.
- Keep ROM/game inputs and generated output out of public CI and repository history.

### LASRecomp

Repository: https://github.com/peiikai/LASRecomp

This project maintains a dedicated iOS platform layer, iOS SDK support files, iOS dependency-build scripts, app packaging tools, and tests for its iOS runtime. Its iOS implementation explicitly measures and reports address-space availability, checks memory entitlements, and reserves guest virtual address ranges using Apple VM APIs. This is directly relevant to FNV's 4 GiB guest-memory window.

Useful lessons for FNV:
- iOS virtual-address-space layout must be measured on real devices and OS versions; do not assume a large fixed reservation will succeed.
- Memory entitlements and physical-memory pressure are separate from whether a virtual range can be reserved.
- File access, logs, saves, and user data need to be adapted to the app sandbox and Files app.
- A native iOS build needs a reproducible dependency and packaging pipeline, not only compiler flags.

## FNV source audit

Upstream source: https://github.com/realLesiedd/fnv_recomp_ps5

Verified characteristics of the FNV recomp runtime:
- The game logic is generated as C source (gen/funcs_*.c, gen/table.c, gen/image.c) and linked ahead of time. This is a strong fit for ARM64 static recompilation and avoids needing a CPU JIT to execute game code.
- The runtime has a 4 GiB guest address-space reservation in rt/mem.c, with page commitment and fixed-address replacement. This is the first platform assumption that must be tested on an iPhone.
- The D3D9 front end has a software rasterizer (rt/d3d9_swr.inc). The D3D9 API path can therefore be explored without DXVK as the first renderer milestone.
- The current desktop platform layer sends a BGRA frame buffer to plat_present. That is a useful boundary for a native iOS presentation bridge.
- The current desktop GPU route is D3D9 -> DXVK -> Vulkan. MoltenVK alone does not prove this route works: DXVK's Vulkan feature, surface, synchronization, and shader requirements still need validation.
- The runtime includes Linux/PS5-oriented signal sampling and x86-specific pause instructions. The iOS build needs architecture-specific implementations or disabled diagnostic-only features; it must not compile x86 register-layout assumptions on ARM64.
- Bink playback depends on FFmpeg's Bink video/audio decoders; those libraries need an iOS ARM64 static build.

## Recommended FNV sequence

1. Build a minimal arm64 iOS app and prove UIKit launch, sandbox Documents access, pthread creation, and the 4 GiB guest-window reserve/commit test.
2. Compile all portable FNV runtime C sources for iOS ARM64, with iOS-specific stubs for x86-only diagnostic sampling and architecture-neutral spin hints.
3. Implement the first visible renderer as the existing D3D9 software rasterizer feeding a native Metal presentation layer. This avoids making DXVK/MoltenVK the first critical path. Benchmark it before committing to it as the final renderer.
4. Bring up SDL controller/audio and UIKit lifecycle handling; add touch controls and Files-app game-folder import.
5. Add a real iOS app entry point and link the locally generated FNV game code. Keep the user's executable, Data folder, generated gen/ output, saves, and signing material local.
6. Only investigate DXVK/MoltenVK after a working software-rendered game path exists, if the software renderer is too slow.

## Current validation status

The repository has a macOS/iOS CI workflow that:
- checks that proprietary game inputs and generated code are not tracked;
- builds the required FFmpeg Bink decoder libraries for iOS ARM64;
- configures an iPhoneOS CMake build;
- compiles the FNV runtime objects and a clearly labelled smoke app;
- packages an unsigned IPA for platform testing.

A successful smoke IPA proves only the tests shown in that app. It does not prove that FNV launches or is playable. The actual game still requires locally generated code, a real iOS presentation path, and device testing.
