#!/usr/bin/env bash
# 모형을 빚고(파이썬) 삼각형을 줄여(파이썬) 굽는다(Godot).  사용: tools/models/make.sh [이름 일부 …]
cd "$(dirname "$0")/../.." || exit 1
GODOT="${GODOT:-/c/dev/_tools/godot/4.7.2/Godot_v4.7.2-stable_win64_console.exe}"
PYTHONIOENCODING=utf-8 python tools/models/build.py "$@" || exit 1
PYTHONIOENCODING=utf-8 OPENBLAS_NUM_THREADS=1 python tools/models/thin.py "$@" || exit 1
timeout 300 "$GODOT" --headless --path . --script res://tools/models/bake.gd -- "$@" 2>&1 | grep -v "^$" | tail -4
