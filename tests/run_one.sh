#!/usr/bin/env bash
# 한 묶음만 빠르게 돌린다: tests/run_one.sh catalog
cd "$(dirname "$0")/.."
GODOT="${GODOT:-/c/dev/_tools/godot/4.7.2/Godot_v4.7.2-stable_win64_console.exe}"
timeout 280 "$GODOT" --headless --path . --script res://tests/run_all.gd -- "$@" 2>&1
