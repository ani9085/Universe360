#!/usr/bin/env bash
# 한 묶음만 빠르게 돌린다: tests/run_one.sh catalog   (컴퓨터가 붐비면 LIMIT=900 처럼 기다릴 초를 늘린다)
cd "$(dirname "$0")/.."
GODOT="${GODOT:-/c/dev/_tools/godot/4.7.2/Godot_v4.7.2-stable_win64_console.exe}"
timeout "${LIMIT:-280}" "$GODOT" --headless --path . --script res://tests/run_all.gd -- "$@" 2>&1
