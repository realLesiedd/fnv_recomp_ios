# Changelog

All notable project changes are recorded here. Entries distinguish code/build milestones from physical-device verification.

## [0.2.0-dev] — 2026-12-10

### In progress — 2026-12-11
- Local generation passed all 16 pinned executable probes and produced 219 function source files (about 429 MB total). Generated code remains outside the public repository.
- Added an opt-in iOS game app target with a worker-thread runtime bootstrap, app-container paths, touch-to-Return input, and an on-screen presentation FPS counter. Generated-code compilation/linking passed in private CI; physical-device startup and the actual menu remain unverified.
- With the user's explicit authorization, the generated sources may be staged only in their private repository for private macOS CI. The original executable and Data folder remain local.
- The updated public source-only iOS build passed safety checks, runtime/app compilation, IPA packaging, and artifact upload in [Actions run #48679047687](https://github.com/realLesiedd/fnv_recomp_ios/actions/runs/48679047687). This IPA contains no generated game code.
- After adding the embedded assets and CGRect link fix, public source-only run [#48680420489](https://github.com/realLesiedd/fnv_recomp_ios/actions/runs/48680420489) also passed; its artifact contains no generated game code.
- The latest public docs/status update passed source-safety checks, iOS compilation, and IPA packaging in [run #48681669961](https://github.com/realLesiedd/fnv_recomp_ios/actions/runs/48681669961); the artifact remains source-only.
- The iOS target documentation/comment update passed source-safety checks, iOS compilation, IPA packaging, and upload in [run #48682214383](https://github.com/realLesiedd/fnv_recomp_ios/actions/runs/48682214383); the artifact remains source-only.
- The first private generated-code link exposed missing embedded asset definitions and a UIKit CGRect reference; added upstream asset embedding and replaced the CGRect constant.
- Private macOS run [#48679646489](https://github.com/realLesiedd/fnv_recomp_ps5/actions/runs/48679646489) then compiled and linked the generated game app and packaged unsigned artifact `FNV-iOS-Menu-Private` (19.1 MB; expires 2026-12-18). Physical iPhone startup and the main menu remain unverified.
- Private macOS run [#48683846111](https://github.com/realLesiedd/fnv_recomp_ps5/actions/runs/48683846111) rebuilt that game app with direct EXE/Data import buttons. On device, Data import works, but the user reported that tapping the EXE in Files does not select it. The picker now requests an EXE-specific document type and imports a local copy; the corrected build is recorded below and device retest is pending.
- Public source-only run [#48683639667](https://github.com/realLesiedd/fnv_recomp_ios/actions/runs/48683639667) passed source safety, iOS ARM64 compilation, IPA packaging, and upload. It contains no generated game code.
- Public source-only run [#48687364551](https://github.com/realLesiedd/fnv_recomp_ios/actions/runs/48687364551) passed source safety, iOS ARM64 compilation, IPA packaging, and upload after adding runtime caller-address diagnostics. It contains no generated game code.
- The user manually imported the GOG EXE and started the game app. The log confirms version 1.4.0.525, 87,340 recompiled functions, and D3D device creation, followed by a guest memory fault at `0x28` while `LeaveCriticalSection` was the last recorded API, before any frame. Added a low-pointer guard and API-entry caller-address logging for diagnosis.
- Private run [#48686711067](https://github.com/realLesiedd/fnv_recomp_ps5/actions/runs/48686711067) compiled the generated game sources but caught an Objective-C UTType fallback error in the new picker. Replaced `UTType.data` with `UTTypeData`; corrected private rebuild is pending.
- Corrected private run [#48687387261](https://github.com/realLesiedd/fnv_recomp_ps5/actions/runs/48687387261) passed generated C compilation/linking, game-app compilation, unsigned IPA packaging, and artifact upload. It includes the EXE-specific picker and critical-section caller diagnostics; artifact `FNV-iOS-Menu-Private` is 19.1 MB and expires 2026-12-18. Device retest is pending.
- The user's log from that IPA records `LeaveCriticalSection` with guest return address `0x00a01dd5`, then reports a guest memory fault at `0x28`. The runtime records the API and return address before calling its host implementation, so the log does not prove whether that call returned. The low-pointer guard did not report an invalid low address; the faulting host PC is needed to locate the fault. No frame was presented.
- Added v64 iOS fault diagnostics for signal code and exact host PC, with symbol/offset when available. Apple's `ucontext.h` requires `_XOPEN_SOURCE`; added the iOS feature-test definition after the first compile exposed this.
- Corrected public source-only run [#48694933077](https://github.com/realLesiedd/fnv_recomp_ios/actions/runs/48694933077) passed safety checks, iOS ARM64 compilation, IPA packaging, and upload; it contains no generated game code.
- Private run [#48694978512](https://github.com/realLesiedd/fnv_recomp_ps5/actions/runs/48694978512) compiled/linked generated game code and packaged the v64 unsigned IPA `FNV-iOS-Menu-Private` (19.1 MB; artifact ID 16478946097; expires 2026-12-18 02:04 UTC). It pins public source commit `28f78d1e2843f94ca565bb289ca49838d1f44357`. Device retest is pending; no menu is verified.
- `rt_call_ind` records the last API and guest return address before invoking the host function; the fatal log did not say whether an API was still executing. v65 now also prints the active host API at fault time. Public source-only run [#48790018948](https://github.com/realLesiedd/fnv_recomp_ios/actions/runs/48790018948) passed safety checks, iOS compilation, packaging, and upload. Private run [#48790064048](https://github.com/realLesiedd/fnv_recomp_ps5/actions/runs/48790064048) compiled/linked the generated game and uploaded unsigned artifact `FNV-iOS-Menu-Private` (19.1 MB; ID 16525326280; expires 2026-12-18 13:17 UTC). Device retest is pending; no main menu is verified.

### Project status
- Added a local generation command that checks pinned upstream/metadata revisions and supported executable size, validates required metadata and dependencies, stages output, and preserves the old output unless replacement is explicitly requested. The supported executable passed all 16 probes; generated sources compile/link in private CI.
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
