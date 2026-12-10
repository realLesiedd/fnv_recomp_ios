# iOS target

This directory contains the iOS ARM64 runtime build, native UIKit/CAMetalLayer platform implementation, and the FNV iOS bring-up app.

The app now provides two separate document-picker actions:
- Import the user's decrypted FalloutNV.exe.
- Import the user's Fallout: New Vegas Data folder.

Both are copied into the app's private Documents/GameInput directory. They are not uploaded, synced by this project, or included in CI artifacts. The app currently verifies platform capabilities and local file import; it does not yet execute the translated game or render gameplay.

See [build notes](BUILDING.md), [port status](../docs/IOS_PORT_STATUS.md), and [research notes](../docs/IOS_RECOMP_RESEARCH.md).
