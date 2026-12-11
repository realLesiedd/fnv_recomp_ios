# iOS target

This directory contains the iOS ARM64 runtime build, native UIKit/CAMetalLayer platform implementation, the source-only import/bring-up app, and an opt-in game app target.

The app now provides two separate document-picker actions:
- Import the user's decrypted FalloutNV.exe.
- Import the user's Fallout: New Vegas Data folder.

The bring-up app copies both into its private `Documents/GameInput/` directory. They are not uploaded or synced by the project. An opt-in game app with the same bundle identifier now reads those persisted imports and starts the generated runtime. Generated C and the game IPA are kept in the user's private repository/CI under their explicit authorization. The game IPA compiled and linked, but has not yet been run on the user's iPhone; the actual menu and gameplay remain unverified.

See [build notes](BUILDING.md), [port status](../docs/IOS_PORT_STATUS.md), and [research notes](../docs/IOS_RECOMP_RESEARCH.md).
