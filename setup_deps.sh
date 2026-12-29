#!/usr/bin/env bash
set -euo pipefail

IMGUI_TAG="v1.91.8"
DEST="external/imgui"

if [ -d "$DEST" ]; then
    echo "ImGui already present at $DEST"
    exit 0
fi

mkdir -p external
git clone --depth 1 --branch "$IMGUI_TAG" https://github.com/ocornut/imgui.git "$DEST"
echo "Cloned ImGui $IMGUI_TAG into $DEST"
