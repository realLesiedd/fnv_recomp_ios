# iOS port status

Last updated: 2026-12-10

## Verified

- [x] iOS ARM64 app builds with the iPhoneOS SDK.
- [x] Production FNV `rt/mem.c` allocator has passed on the user's physical iPhone: 4 GiB reservation, commit, query and release.
- [x] pthread creation/join and app Documents read/write passed on the user's physical iPhone.
- [x] Native UIKit/CAMetalLayer path compiled and a synthetic BGRA frame was visibly presented on the user's iPhone.
- [x] The FNV D3D9 software-renderer sources compile for iOS ARM64.
- [x] App has separate document pickers for decrypted `FalloutNV.exe` and the game `Data` directory. Each is copied to `Documents/GameInput/` in the app container.
- [ ] Build and verify the new separate-import IPA.
- [ ] Verify importing the actual executable and Data directory from Files on a physical iPhone.
- [ ] Add a local, user-controlled game-code generation path; keep original inputs and generated code off hosted CI.
- [ ] Link generated code, start the game runtime, and route actual D3D9 software-renderer frames to Metal.
- [ ] Implement touch/controller/audio/lifecycle and verify gameplay.

## Architecture

FNV's game logic is generated ahead of time as C and compiled to ARM64. It is not a runtime Windows emulator and does not require a runtime x86 CPU JIT for translated game logic. The existing D3D9 front end has a CPU software rasterizer whose present boundary passes BGRA frames through `plat_present()`. iOS now has a native UIKit/Metal implementation of that platform boundary. The smoke app tests that boundary using a synthetic frame.

## File handling

The app has two independent imports:
1. A decrypted `FalloutNV.exe` file.
2. The game's `Data` folder.

The selected items are copied to the app's private `Documents/GameInput/FalloutNV.exe` and `Documents/GameInput/Data/` paths. Importing either does not require importing the other at the same time. Re-importing replaces that item. The app does not upload the inputs, and CI must never receive them. The app currently stores these files; it does not yet run the recompilation generator on the iPhone.

## Not yet playable

This is not yet a Fallout: New Vegas game build. The generated game code is not present or linked, and the app does not start the game. The new import workflow prepares local inputs for the later, user-controlled generation and build stage. The actual game renderer has not yet been exercised with a game frame.

## Data safety

Never commit or upload the user's original executable, game data, saves, locally generated `gen/` output, or signing credentials to GitHub or hosted CI. Keep those files in the user's local device/app or local computer workflow.
