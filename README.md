# Fallout: New Vegas recompilation — iOS port

Separate iOS port target for the existing FNV recompilation project. No game executable, game data, saves, or generated recompilation output are included.

The upstream project is a C/C++ runtime with a D3D9 front end, DXVK/Vulkan renderer, and SDL2 platform backend. iOS is not a drop-in target: fixed-address guest memory, executable-memory/JIT policy, DXVK/MoltenVK compatibility, dependencies, touch input, and app packaging must all be validated.

See `docs/IOS_PORT_STATUS.md` for the verified architecture and build gates. A placeholder app or dependency-only build is not a playable FNV build.

Keep the user's legally owned game files and locally generated `gen/` output on their own machine. Never commit or upload them to this repository or CI artifacts.
