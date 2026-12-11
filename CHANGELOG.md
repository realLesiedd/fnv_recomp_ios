# Changelog

All notable project changes are recorded here. Entries distinguish code/build milestones from physical-device verification.

## [0.2.0-dev] — 2026-12-10

### In progress — 2026-12-11
- Local generation passed all 16 pinned executable probes and produced 219 function source files (about 429 MB total). Generated code remains outside the public repository.
- Added an opt-in iOS game app target with a worker-thread runtime bootstrap, app-container paths, touch-to-Return input, and an on-screen presentation FPS counter. Compilation with generated code and physical-device startup have not yet been verified; no gameplay or menu claim is made.
- With the user's explicit authorization, the generated sources may be staged only in their private repository for private macOS CI. The original executable and Data folder remain local.
- The updated public source-only iOS build passed safety checks, runtime/app compilation, IPA packaging, and artifact upload in [Actions run #48679047687](https://github.com/realLesiedd/fnv_recomp_ios/actions/runs/48679047687). This IPA contains no generated game code.
- The first private generated-code compile completed and identified missing embedded asset definitions and a UIKit CGRect link reference. The next source update adds upstream asset embedding to the game app target and uses a literal CGRect initializer; private build rerun is pending.

### Project status
- Added a local-only generation command that checks pinned upstream/metadata revisions and supported executable size, validates required metadata and dependencies, stages output, and preserves the old output unless replacement is explicitly requested. A successful game-code generation remains unverified and generated sources are not linked into the iOS app.
- Added an opt-in iOS ARM64 CMake object target for local generated game sources; hosted CI keeps it disabled.
- Audited the runtime lifecycle boundary and recorded the worker-thread, event-pump, presentation handoff, and cooperative-shutdown work still needed before starting guest code from UIKit.
- Audited upstream local code-generation prerequisites and recorded the Steam executable limitation, required GOG executable version and `fnv_decomp` metadata, host dependencies, and output-size estimate.

### Verified
- Source-safety checks, iOS ARM64 compilation, unsigned smoke IPA packaging, and artifact upload passed in [GitHub Actions run #48665816304](https://github.com/realLesiedd/fnv_recomp_ios/actions/runs/48665816304). Artifact: `FNV-iOS-Smoke-IPA`. This is the bring-up/import app and contains no generated game code.
- The executable size-validation source update also passed source-safety checks, iOS ARM64 compilation, unsigned smoke IPA packaging, and artifact upload in [GitHub Actions run #48668718933](https://github.com/realLesiedd/fnv_recomp_ios/actions/runs/48668718933). It still contains no generated game code.
- User confirmed the executable and `Data` folder import successfully on a physical iPhone and remain present after force-quit/relaunch. The screenshot showed 15.3 MB for the executable, two top-level Data items, and 5/5 platform checks passing. Independent replacement remains unverified.

### Project tracking
- Scoped automatic iOS CI runs to source, build-script, CMake, and workflow changes; documentation-only commits remain logged without triggering redundant app rebuilds.
- Added the canonical roadmap, changelog, dated engineering log, architecture decision record, and contribution rules.
- Added pull-request and task issue templates so future changes include acceptance criteria, verification evidence, and data-safety checks.
- Opened GitHub issues #3, #4, and #5 for physical import QA, local ARM64 game-code generation, and runtime/lifecycle integration.

### Added
- Native iOS UIKit and `CAMetalLayer` platform implementation for the runtime's BGRA `plat_present()` boundary.
- Metal smoke test that draws a synthetic colour-bar/checkerboard frame.
- Separate Files document pickers for the decrypted `FalloutNV.exe` and the game's `Data` folder.
- Local app-container storage under `Documents/GameInput/`.
- Import status display showing executable size and Data folder item count.
- GitHub Actions iOS ARM64 workflow that builds the runtime and packages an unsigned IPA.
- Project changelog, dated development log, roadmap, and GitHub issue tracking.

### Fixed
- The executable importer now rejects files whose size does not match the supported DRM-free GOG 1.4.0.525 executable, explains that Steam's encrypted executable is unsupported, and leaves Steam `Data/` import available. The fingerprint check is still required before generation.
- Import replacement now copies into a temporary sibling path before swapping it into place, preserving the previous import when the incoming copy fails and attempting restoration if installation fails.
- iOS compile issues in the separate import flow by using Uniform Type Identifiers supported by the target SDK.
- iOS link failure by linking the `UniformTypeIdentifiers` framework.
- Executable picker validation so it rejects a folder and requires the expected `FalloutNV.exe` filename.

### Verified
- iOS ARM64 runtime and app compile succeeded in GitHub Actions run [#48562332071](https://github.com/realLesiedd/fnv_recomp_ios/actions/runs/48562332071).
- Unsigned IPA packaged and uploaded as artifact `FNV-iOS-Smoke-IPA`.
- Earlier Metal-enabled build was run by the user on a physical iPhone and visibly presented the synthetic Metal test pattern.
- Earlier physical-device run passed the then-current guest-memory, threading, and sandbox checks.
- Staged replacement implementation compiled and packaged in GitHub Actions run [#48647884390](https://github.com/realLesiedd/fnv_recomp_ios/actions/runs/48647884390); artifact `FNV-iOS-Smoke-IPA` was uploaded.

### Not yet verified / not included
- Staged import replacement has not yet been exercised on a physical iPhone.
- New separate file-import flow has not yet been confirmed on the physical iPhone.
- App stores the user's files locally; it does not yet generate the translated game code or launch FNV.
- The Metal test is synthetic; no actual game-rendered frame has been shown.
- Current app is a bring-up/import app, not a playable Fallout: New Vegas build.

## [0.1.0-dev] — 2026-12-10

### Added
- Initial iOS ARM64 CMake and toolchain foundation.
- Imported upstream runtime and D3D9 software-renderer sources required for porting.
- Guest-memory smoke test linked against the production `rt/mem.c` allocator.
- macOS GitHub Actions build and unsigned IPA packaging workflow.

### Verified
- First iOS ARM64 smoke IPA built and was installed/run on the user's iPhone.
- Production FNV guest-memory allocator passed a 4 GiB reserve/commit/query/release test on device.
- pthread creation/join and app Documents read/write passed on device.

---

The canonical project history is the Git commit history on `ios/port-foundation` and the linked pull request. Add a dated entry here for every user-visible build milestone.
