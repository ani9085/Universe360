#!/usr/bin/env bash
# 모형 미리보기: tools/models/preview.sh 그림이름 figures|props 이름…
cd "$(dirname "$0")/../.." || exit 1
GODOT="${GODOT:-/c/dev/_tools/godot/4.7.2/Godot_v4.7.2-stable_win64_console.exe}"
OUT="$(pwd -W 2>/dev/null || pwd)/docs/evidence/_tmp/$1.png"; shift
timeout 100 "$GODOT" --path . --resolution 1800x900 --script res://tools/models/preview.gd -- "$OUT" "$@" 2>&1 | grep -iE "error|warn" | head
