# Development log

## 2026-12-11 — Local game-code generation and iOS runtime bootstrap

**Change**
- Validated the user's local GOG `FalloutNV.exe` 1.4.0.525 against the pinned generator metadata: all 16/16 image probes matched. Generation produced 86,608 seeds, 87,340 functions, 3,733,143 instructions, 119 unsupported instruction sites, and 219 function source files (221 generated files, about 429 MB total). The generated tree is outside this public repository.
- Added an opt-in `FNVRecompGame` iOS app target, a worker-thread runtime entry point, app-container game/user paths and runtime log, cooperative stop signaling, touch-to-Return input, and a display FPS counter.
- The user's explicit exception permits generated sources in their private `fnv_recomp_ps5` repository and private hosted macOS CI. The public `fnv_recomp_ios` repository and CI remain generated-code-free; the original executable and Data folder remain local.

**Verification and remaining gates**
- Local generation completed successfully after all 16 pinned fingerprint probes passed.
- Public source-only compile, safety checks, IPA packaging, and artifact upload passed in [Actions run #48679047687](https://github.com/realLesiedd/fnv_recomp_ios/actions/runs/48679047687). This build deliberately contains no generated game code.
- After adding the low-pointer guard and last-API return-address output, source-safety checks, iOS ARM64 smoke compilation, packaging, and upload passed in public [run #48687364551](https://github.com/realLesiedd/fnv_recomp_ios/actions/runs/48687364551). It contains no generated game code; the private game target still needs compilation.
- Private macOS run [#48679646489](https://github.com/realLesiedd/fnv_recomp_ps5/actions/runs/48679646489) first failed at link because embedded asset symbols (`g_assets`, `g_nassets`) and `CGRectZero` were missing. After adding asset embedding and replacing the CGRect reference, attempt 2 succeeded: generated code compiled, `FNVRecompGame` linked, and unsigned IPA `FNV-iOS-Menu-Private` (19.1 MB) uploaded. Artifact expires 2026-12-18.
- The first linked IPA did not provide in-app file import. A later private build with import controls was installed. The user confirms Data import works and manually imported the supported GOG EXE; it was recognized, but runtime startup crashed before rendering a frame.
- No actual main menu or gameplay has been confirmed.

## 2026-12-11 — Add imports to the game app

**Finding**
- The user installed the first private game IPA and sent a screenshot showing the game screen with `Import supported GOG EXE and Data first`, but no controls to import those files. The separate smoke app's sandbox did not supply the game app's inputs on the device.

**Change**
- Added separate in-app pickers for the supported `FalloutNV.exe` and the game `Data` folder, local staged replacement with rollback, non-empty folder validation, and background copying so large Data imports do not block the interface.
- Private run [#48683846111](https://github.com/realLesiedd/fnv_recomp_ps5/actions/runs/48683846111) compiled and packaged this app. The user confirms its Data import works. Their screenshot shows the EXE picker open, and they report that tapping an EXE does nothing; the game still reports the EXE missing.

**Follow-up in progress**
- Changed the executable picker to request a dynamic Uniform Type Identifier for the `.exe` extension (with a generic binary-data fallback), and to import a local copy from Files. This addresses providers that do not classify Windows executables as `public.item`.
- Private run [#48686711067](https://github.com/realLesiedd/fnv_recomp_ps5/actions/runs/48686711067) compiled all generated game C files but failed while compiling `GameApp/main.m`: this Objective-C SDK exposes the binary data type as `UTTypeData`, not `UTType.data`. Corrected the fallback to the Objective-C constant.
- Private run [#48687387261](https://github.com/realLesiedd/fnv_recomp_ps5/actions/runs/48687387261) then compiled/linked generated code, compiled the game app, packaged the unsigned IPA, and uploaded artifact `FNV-iOS-Menu-Private` (19.1 MB; expires 2026-12-18). It includes the corrected EXE picker and low-pointer/caller-address diagnostics.
- The public source-only CI does not compile the private `FNVRecompGame` target. The private run above is the compile/package evidence for the game app.
- Runtime startup was attempted, but no rendered frame, menu, FPS activity, or gameplay is verified.

## 2026-12-11 — Diagnose first game-runtime startup

**Device evidence**
- The user manually imported the GOG `FalloutNV.exe` and supplied `fnv.log` from the iPhone.
- The runtime recognized GOG 1.4.0.525, bound 280 imports, mapped 87,340 recompiled functions, created its D3D9 device at 3840x2160, and reached creation of a face colour target.
- It then faulted at guest address `0x28`; the last API recorded was `LeaveCriticalSection`, with guest return address `0x00a01dd5`. `rt_call_ind` writes the API name and return address before it invokes the host implementation, so this log does not prove whether the API returned. The low-pointer guard did not report an invalid low address; if this was the `LeaveCriticalSection` call, its input passed that guard. The runtime stopped with exit code 3 and presented zero frames. Exact faulting host PC is not included in this log.
- The host backtrace names guest-function frames `f_00ECC4DB`, `f_0086A850`, `f_00702250`, `f_00709FD0`, and `f_0070ADB0` after the face colour target log. Local generated C shows `f_0070ADB0` calls helper `f_00A01B00` at guest address `0x70af72`; the helper's code calls `LeaveCriticalSection` at `0x00a01dcf` and would continue at `0x00a01dd5` if the host call returns, then return to `0x70af77`. This narrows the path but does not establish that the API returned or identify the faulting instruction.
- `Fallout_default.ini` and `VeryHigh.ini` are also missing from the imported game root, but the runtime continued past those warnings. Their role in this crash is not established.

**v64 diagnostic build ready; device retest pending**
- Private run [#48687387261](https://github.com/realLesiedd/fnv_recomp_ps5/actions/runs/48687387261) compiled and packaged the low-pointer guard and API-entry return-address diagnostic. The log rules out only a low argument reaching that guard; it does not prove that the API returned or rule out a fault inside its host implementation.
- Added v64 diagnostics to report the signal code and exact host PC at the fault, with a symbol and offset when available. Apple's `ucontext.h` requires `_XOPEN_SOURCE`; the first public/private builds exposed this and the iOS feature-test definition fixed it.
- Corrected public source-only run [#48694933077](https://github.com/realLesiedd/fnv_recomp_ios/actions/runs/48694933077) passed source/game-data safety, iOS ARM64 compilation, packaging, and upload. It contains no generated game code.
- Private run [#48694978512](https://github.com/realLesiedd/fnv_recomp_ps5/actions/runs/48694978512) checked out public source commit `28f78d1e2843f94ca565bb289ca49838d1f44357`, compiled and linked all generated game sources, compiled the game app, packaged the unsigned IPA, and uploaded artifact `FNV-iOS-Menu-Private` (19.1 MB; ID 16478946097; expires 2026-12-18 02:04 UTC).
- The EXE picker uses an extension-specific Uniform Type Identifier and imports a local copy; the same private build contains this update.
- This IPA was installed and tested; it recognizes the EXE but still presents no game frame. No main menu is verified.

## 2026-12-11 — Correct startup fault diagnosis and add host-PC logging

**Finding**
- The latest device log from private build #48687387261 reports a guest fault at `0x28`; `LeaveCriticalSection` is the last API recorded and its return address is `0x00a01dd5`. Since the runtime stores those values on API entry, the log does not prove the call returned. The low-pointer guard did not report a low argument, and the exact faulting host instruction was absent.

**Change**
- Bumped the runtime log version to v64 and added iOS signal code and host program-counter reporting, with `dladdr` symbol/offset data when available.
- Corrected README, roadmap, changelog, and iOS status to remove the unsupported lock-pointer inference and state that no frame/menu has been reached.

**Verification pending**
- Then have the user install the private artifact and capture the new `fnv.log`. Original game files remain local; generated game code stays only in the private repository/build path.

**GitHub tracking**
- The source fix and status will be recorded on public PR #2 without generated sources. Private CI build artifacts remain in the private repository.

## 2026-12-11 — Log the host API active at a fault

**Finding and change**
- Source review confirmed `rt_call_ind` stores the last API name and guest return address before it calls the host implementation. Those fields cannot prove that the call returned.
- The runtime already tracks the outer host API in `g_in_api` while it executes, but `rt_fatal` did not print it. Bumped the log version to v65 and added the active API state to fatal diagnostics alongside signal code and host PC.

**Build verification passed; device retest pending**
- Public source-only run [#48790018948](https://github.com/realLesiedd/fnv_recomp_ios/actions/runs/48790018948) passed safety checks, iOS ARM64 compilation, packaging, and upload; no generated game code is present.
- Private run [#48790064048](https://github.com/realLesiedd/fnv_recomp_ps5/actions/runs/48790064048) checked out public source commit `2649e280e862e00645e3c16de339fb1461c26cf9`, compiled and linked generated game code, compiled the iOS game app, and uploaded unsigned artifact `FNV-iOS-Menu-Private` (19.1 MB; ID 16525326280; SHA-256 `a8c7fe83550850f5a1e87ffdde91052cd8bacdf6ec921cde8b2a8d291efc153c`; expires 2026-12-18 13:17 UTC).
- Install and test v65 on the iPhone. Keep original game files local and generated code limited to the user's private repo/build path.

This is the chronological engineering record for the iOS port. Entries state what changed, why, how it was tested, and what remains unverified. The Git commit history is the definitive source for exact diffs.

## 2026-12-10 — Confirm separate game-file imports and persistence on physical iPhone

**Verification**
- The user supplied a screenshot from the physical iPhone showing `FalloutNV.exe` imported locally (15.3 MB) and the game `Data` folder imported locally (two top-level items).
- The app displayed 5/5 platform checks passing, including the synthetic Metal bring-up surface. The user then confirmed both imports remained present after force-quitting and reopening the app.
- This verifies the import UI and persistence only; it is not evidence of generated-code startup, a game-rendered frame, or gameplay.
- Independent replacement behavior remains untested under [Issue #3](https://github.com/realLesiedd/fnv_recomp_ios/issues/3).
- No game files were accessed by the development environment or uploaded to GitHub/CI as part of recording this device result.

**Remaining**
- Test independent replacement of the executable and Data folder.
- Continue local generation/runtime work; do not describe the build as playable until actual gameplay is tested.

## 2026-12-10 — Add local-only game-code generation command

**Change**
- Added `tools/generate_game_local.py`, which calls the audited upstream generator and `fnv_decomp` checkouts at pinned revisions without downloading or vendoring either repository.
- The command checks Python/dependency versions, both exact checkout revisions and the audited blob hashes for the generator and metadata files, the supported executable's name/size, JSON metadata, and the 16-probe manifest. The upstream generator requires at least 12 matching probes.
- Generation writes to a staging directory and only replaces existing output after successful generation when the user passes `--replace`. Default output is the ignored repository-root `gen/`; custom output within the repository is refused. Replacement preserves the prior generated tree as an ignored backup.
- Added ignore and CI source-safety rules for interrupted staging/backup directories. Documented the local Mac invocation, storage estimates, cancellation/recovery behavior, and remaining integration gap.
- Added opt-in `fnv_generated_ios` object compilation in the iOS CMake project. It validates that generated function/table/image sources exist and compiles them as ARM64 objects; it is disabled for hosted CI and does not link them into the smoke app.
- Chose the user's own Mac as the generation/build host so the supported iOS ARM64 compiler is available and generated sources remain on the same local machine; the phone will only import files and run signed builds.

**Verification**
- Reviewed the source paths against the upstream v63 generator at [`6f718f9`](https://github.com/realLesiedd/fnv_recomp_ps5/commit/6f718f9feaa766abd4c8ee3c5ed5246b7dc9f57b) and `fnv_decomp` metadata snapshot [`091be58`](https://github.com/momusdigital/fnv_decomp/commit/091be58e3187654bc499bb8827dd26da43e92f06).
- GitHub Actions run [#48665816304](https://github.com/realLesiedd/fnv_recomp_ios/actions/runs/48665816304) passed the source-safety job, iOS ARM64 compile, unsigned smoke IPA packaging, and artifact upload (`FNV-iOS-Smoke-IPA`). This build does not compile generated game code.
- No proprietary game inputs or generated files were used. The command has not been run against a supported executable; generated output and iOS compilation remain unverified. No gameplay test was performed.

**Remaining**
- Run locally with the supported executable and pinned checkouts; observe the upstream fingerprint result and generation output.
- Add generated ARM64 compilation to a local iOS build without exposing it to hosted CI.

## 2026-12-10 — Audit runtime lifecycle entry points

**Findings**
- `rt/main.c` currently performs all setup and calls the guest PE entry point synchronously from process `main()`.
- `rt_exit()` calls `_exit()` on iOS/Unix builds, which is unsuitable for a UIKit app lifecycle.
- The iOS platform layer's `plat_pump()` and `plat_quit_requested()` are placeholders. `rt/user32.c` invokes them from guest message polling, but there is no UIKit input queue or pause/resume coordination.
- D3D9 software frames call `plat_present()` on the caller's runtime thread; the current Metal view mutates drawable state and waits for completion. A thread-safe presentation handoff is still needed.

**Verification**
- Read the existing `rt/main.c`, `rt/api.c`, `rt/user32.c`, `rt/d3d9.c`, `rt/platform.h`, `ios/platform_ios.m`, and `ios/SmokeApp/FNVMetalView.m` call paths.
- Audit only; no runtime/game code was launched and no gameplay or game-rendered frame was tested.

**Remaining**
- Add explicit worker start/stop and app-container path configuration after local generated code can be built.
- Replace process termination with cooperative runtime shutdown and define the lifecycle behavior for suspend/resume.
- Implement UIKit input/event handoff and safe Metal presentation from the runtime worker.

## 2026-12-10 — Reject unsupported Steam executable imports

**Change**
- The executable picker now checks the imported file size against upstream's supported DRM-free GOG 1.4.0.525 size and explains why the encrypted Steam executable is unsupported. The separate Steam `Data/` import remains available.
- The import status distinguishes a size match from full fingerprint validation; matching size alone is not treated as proof that the executable is supported.

**Verification**
- Source change only; no user executable was read, imported, fingerprinted, or uploaded. The source-only iOS IPA build is pending. No physical importer test or gameplay test was performed.

**Remaining**
- Build the updated smoke IPA and test the GOG executable rejection/acceptance path on a physical iPhone. Actual generator fingerprint validation remains the authoritative compatibility check.

## 2026-12-10 — Audit local game-code generator inputs

**Change**
- Inspected the upstream `fnv_recomp_ps5` v63 source snapshot and documented the exact generator prerequisites: PC executable 1.4.0.525 from DRM-free GOG, `fnv_decomp/build/units.json`, `fnv_decomp/build/image_check.json`, Python 3.10+, `capstone==5.0.3`, and `pefile`.
- Recorded the upstream restriction that Steam's `FalloutNV.exe` is encrypted and cannot be used to generate code, while a Steam `Data/` folder is accepted.
- Recorded upstream estimates of about 370 MB generated C and 20 CPU-minutes to compile on the documented Linux setup. These figures are not measurements for iPhone or Apple Silicon.
- Clarified that this checkout currently lacks the generator and metadata; the app importer does not validate compatibility or generate code, and the iOS target does not link generated code.

**Verification**
- Read the upstream [README](https://github.com/realLesiedd/fnv_recomp_ps5/blob/main/README.md), [build guide](https://github.com/realLesiedd/fnv_recomp_ps5/blob/main/docs/BUILDING.md), and `tools/recomp.py` at snapshot commit [`6f718f9`](https://github.com/realLesiedd/fnv_recomp_ps5/commit/6f718f9feaa766abd4c8ee3c5ed5246b7dc9f57b).
- This was a documentation/source audit only; no game file or generated output was used as an audit input. No generated game code was run, built, committed, or uploaded. No build or gameplay test was performed.

**Remaining**
- Choose a supported host workflow and obtain the supported executable and exact upstream metadata locally.
- Add safe local generation and validation, then compile generated C into the local iOS app without exposing it to CI.
- The Steam executable transfer cannot serve as generator input; it remains potentially useful for its `Data/` folder only.

## 2026-12-10 — Preserve existing imports during replacement

**Change**
- Changed the importer to copy a selected item to a unique temporary path beside its destination before touching the current import.
- Once the staged copy succeeds, the existing item is moved to a unique backup path and the staged item is moved into place. If installation fails, the importer attempts to restore the backup and reports the backup path if restoration also fails.
- Executable and Data imports remain independent and private to the app container.

**Verification**
- GitHub Actions run [#48647884390](https://github.com/realLesiedd/fnv_recomp_ios/actions/runs/48647884390) passed source safety, iOS ARM64 compilation, IPA packaging, and artifact upload. Artifact: `FNV-iOS-Smoke-IPA`.
- No physical-device import, persistence, or replacement test was run.
- No game inputs or generated code were used.

**Remaining**
- Exercise failed-copy and successful-replacement behavior, persistence, and separate imports on a physical iPhone using the user's local files.

## 2026-12-10 — CI scope and project tracking

**Change**
- Limited automatic iOS build workflow triggers to changes in iOS/runtime source, tools, CMake, workflow, and protected-file rules. Documentation-only commits still appear in Git history but do not queue expensive iOS builds.
- Added the canonical changelog, roadmap, dated engineering log, architecture decision record, and contribution rules.
- Added pull-request and task templates requiring acceptance criteria, verification evidence, and game-file safety checks.
- Updated the root README and status page to link the canonical records.
- Created GitHub issues #3, #4, and #5 for importer device QA, local ARM64 generation, and runtime/lifecycle integration.

**Verification**
- Tracking documents and templates are committed to `ios/port-foundation`.
- Build-input workflow still includes a manual `workflow_dispatch` path.
- Latest importer app build remains [Actions run #48562332071](https://github.com/realLesiedd/fnv_recomp_ios/actions/runs/48562332071).
- Active implementation PR: [#2](https://github.com/realLesiedd/fnv_recomp_ios/pull/2).

**Ongoing rule**
Every future source, build, fix, and test change must have a GitHub commit, with changelog/development-log/roadmap updates where applicable. Original proprietary game inputs stay local. Generated sources and builds may be handled only in the user's private repository/private CI under the explicit exception; they must never enter this public repository or its CI.

## 2026-12-10 — GitHub project tracking established

**Change**
- Added `CHANGELOG.md`, `ROADMAP.md`, and this dated engineering log as maintained project records.
- Added `docs/ARCHITECTURE_DECISIONS.md` for the ARM64 static-recompilation direction, Metal presentation strategy, local-only game-input handling, separate imports, and GitHub change-tracking rules.
- Added `CONTRIBUTING.md` and pull-request/task templates that require build/device evidence and proprietary-file safety checks.
- Updated the root README and iOS status page with current build evidence and links to tracking documents.
- Created GitHub issues #3, #4, and #5 for importer device QA, local code generation, and runtime/lifecycle integration.

**Verification**
- Documentation and templates are committed to `ios/port-foundation`.
- The active implementation is tracked in [PR #2](https://github.com/realLesiedd/fnv_recomp_ios/pull/2).
- Latest importer IPA build remains [Actions run #48562332071](https://github.com/realLesiedd/fnv_recomp_ios/actions/runs/48562332071).

**Ongoing rule**
Every future source, build, fix, and test change must have a GitHub commit, with corresponding changelog/development-log/roadmap updates where applicable. Original proprietary game inputs stay local. Generated sources and builds may be handled only in the user's private repository/private CI under the explicit exception; they must never enter this public repository or its CI.

## 2026-12-10 — Separate local game-file import

**Change**
- Added independent iOS Files pickers for a decrypted `FalloutNV.exe` file and the game's `Data` folder.
- Both selections are copied into the app-private `Documents/GameInput/` directory.
- Added import status display and validation for the expected executable filename, regular-file selection, and non-empty Data folder.
- Re-importing an item replaces the existing imported item.

**Build/fix loop**
- First CI compile found that the chosen `UTType.item` and `UTType.folder` properties were unavailable in the selected SDK. Replaced them with identifier-based Uniform Type Identifiers.
- The next link exposed the missing `UniformTypeIdentifiers` framework. Added it to the app link dependencies.
- Latest app build then compiled and packaged successfully.

**Verification**
- Successful build: [GitHub Actions #48562332071](https://github.com/realLesiedd/fnv_recomp_ios/actions/runs/48562332071).
- Artifact: `FNV-iOS-Smoke-IPA`, uploaded at 2026-12-10 14:00 UTC.
- The IPA artifact was downloaded and archive-checked; app executable is ARM64.
- The new importer UI is compiled into the IPA.
- **Still pending:** user must test selecting their own decrypted EXE and Data folder on a physical iPhone. This log does not claim that the new import workflow has been device-tested.

**GitHub tracking**
- [Issue #3 — Verify separate imports on a physical iPhone](https://github.com/realLesiedd/fnv_recomp_ios/issues/3).
- [PR #2 — iOS ARM64 Metal platform and separate local game-file import](https://github.com/realLesiedd/fnv_recomp_ios/pull/2).

## 2026-12-10 — Native Metal presentation

**Change**
- Added `ios/platform_ios.m` implementing the runtime platform interface with UIKit and `CAMetalLayer`.
- Added BGRA upload into a Metal texture and drawable presentation.
- Added a synthetic colour-bar/checkerboard frame test to the bring-up app.
- Kept this as a test of the platform presentation boundary; it is not evidence of a game-rendered frame.

**Verification**
- Build: [GitHub Actions #48521673127](https://github.com/realLesiedd/fnv_recomp_ios/actions/runs/48521673127).
- The user installed and ran this Metal-enabled build on their physical iPhone and supplied a screenshot showing the expected test pattern.
- The screenshot also showed the guest-memory and pthread tests passing.

**Remaining**
- Route an actual FNV D3D9 software-renderer frame into `plat_present()`.
- Implement input, audio, and app lifecycle integration.

## 2026-12-10 — Initial physical-device runtime smoke test

**Change**
- Added a UIKit bring-up app and linked the production `rt/mem.c` guest-memory allocator.
- Added checks for the guest address window, commit/query/release operations, pthread creation/join, and app Documents read/write.

**Verification**
- First iOS ARM64 smoke build: [GitHub Actions #48457378429](https://github.com/realLesiedd/fnv_recomp_ios/actions/runs/48457378429).
- The user supplied a screenshot from an iPhone running iOS 27.0.1 showing 4/4 checks passing.
- The production allocator successfully reserved and operated on the 4 GiB guest memory window in that test.

**Remaining**
- This validates the tested memory operations and basic app services only. It does not prove that the full game runtime, renderer, or generated game code works.

## Standing privacy/build constraint

The user's original/decrypted game executable, game Data folder, generated `gen/` source output, saves, and signing credentials must never be committed to GitHub or uploaded as GitHub Actions artifacts. Hosted CI builds source-only smoke apps. Any game-code generation and final game build must run in a user-controlled local workflow.
