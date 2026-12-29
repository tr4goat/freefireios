#!/usr/bin/env bash
set -euo pipefail

./setup_deps.sh

SDK_PATH="$(xcrun --sdk iphoneos --show-sdk-path)"
OUT_DIR="build"
mkdir -p "$OUT_DIR"

IMGUI_DIR="external/imgui"

xcrun --sdk iphoneos clang++ \
    -arch arm64 \
    -isysroot "$SDK_PATH" \
    -miphoneos-version-min=14.0 \
    -std=c++20 \
    -O2 \
    -fobjc-arc \
    -dynamiclib \
    -install_name "@executable_path/Frameworks/FreeFireMenu.dylib" \
    -Isrc \
    -I"$IMGUI_DIR" \
    -I"$IMGUI_DIR/backends" \
    src/Entry.mm \
    src/Il2CppResolver.mm \
    src/GameBridge.mm \
    src/OverlayMenu.mm \
    "$IMGUI_DIR/imgui.cpp" \
    "$IMGUI_DIR/imgui_draw.cpp" \
    "$IMGUI_DIR/imgui_tables.cpp" \
    "$IMGUI_DIR/imgui_widgets.cpp" \
    "$IMGUI_DIR/backends/imgui_impl_metal.mm" \
    -framework Foundation \
    -framework UIKit \
    -framework Metal \
    -framework MetalKit \
    -framework QuartzCore \
    -o "$OUT_DIR/FreeFireMenu.dylib"

echo "Built $OUT_DIR/FreeFireMenu.dylib"
