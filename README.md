# FreeFireMenu iOS (1.135.1 / 2019121487)

Standalone iOS ARM64 `.dylib` (Metal + ImGui pass-through overlay, ESP, and Aimbot) targeting `com.dts.freefireth` `1.135.1` (`2019121487`).

## Verified Symbols
All class, method, and field names in `src/Config.hpp` were verified against `global-metadata.dat` (IL2CPP v31) from `C:\Users\7\Downloads\freefire (2)\Payload\FreeFire.app`.

## Build (macOS / Non-Jailbreak `.dylib`)
```bash
chmod +x setup_deps.sh build_dylib.sh
./build_dylib.sh
```
Output: `build/FreeFireMenu.dylib`. Inject into `FreeFire.app` using `insert_dylib`, Sideloadly, or ESign.

## Build (Theos / Jailbreak `.deb`)
```bash
./setup_deps.sh
make package
```
