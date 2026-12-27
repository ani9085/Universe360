#!/usr/bin/env bash
# 모든 놀이를 어려움 세 단계로 끝까지 자동으로 해 본다.  사용: tools/games_check.sh [이름,이름…]
GODOT="${GODOT:-/c/dev/_tools/godot/4.7.2/Godot_v4.7.2-stable_win64_console.exe}"
QUIET=(--audio-driver Dummy); [ -n "${SOUND:-}" ] && QUIET=()      # 검사하는 동안 소리를 내지 않는다. 들으려면 SOUND=1
cd "$(dirname "$0")/.." || exit 1
LOG="docs/evidence/_tmp/games_check.log"
mkdir -p docs/evidence/_tmp
timeout "${LIMIT:-900}" "$GODOT" "${QUIET[@]}" --path . --resolution 1280x720 -- "--games${1:+=$1}" "--tongue=${TONGUE:-ko}" > "$LOG" 2>&1
echo "끝남 $?"
grep -E "통과|짐  |실패" "$LOG"
grep -E "ERROR|WARNING|   at:" "$LOG" | grep -v "backtrace" | sort | uniq -c | sort -rn | head -14
