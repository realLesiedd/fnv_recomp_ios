# iOS target

This directory contains the iOS arm64 build target and the UIKit smoke app.

A smoke-test IPA has been built successfully by GitHub Actions. It compiles the FNV runtime sources for ARM64 and links the production guest-memory allocator into the smoke app. The app is an engineering test, not a playable Fallout: New Vegas build.

See [the tested build instructions](BUILDING.md), [the port status](../docs/IOS_PORT_STATUS.md), and [the research notes](../docs/IOS_RECOMP_RESEARCH.md).
