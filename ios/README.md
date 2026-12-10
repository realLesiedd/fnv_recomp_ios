# iOS target

This directory contains the iOS ARM64 runtime build, a native UIKit/CAMetalLayer implementation of rt/platform.h, and the Metal-enabled smoke app.

The latest successful build compiles the FNV D3D9 software-renderer sources and packages an unsigned IPA. The app exercises the production guest-memory allocator and presents a synthetic BGRA frame through the new Metal platform layer. It is an engineering test, not a playable Fallout: New Vegas build.

See [the tested build instructions](BUILDING.md), [the port status](../docs/IOS_PORT_STATUS.md), and [the research notes](../docs/IOS_RECOMP_RESEARCH.md).
