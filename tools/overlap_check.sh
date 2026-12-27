#!/usr/bin/env bash
# 모든 세계에서 모형끼리 파고들거나 땅에 묻힌 곳을 잰다.  사용: tools/overlap_check.sh [할 일+할 일…] [세계+세계…]
GODOT="${GODOT:-/c/dev/_tools/godot/4.7.2/Godot_v4.7.2-stable_win64_console.exe}"
QUIET=(--audio-driver Dummy); [ -n "${SOUND:-}" ] && QUIET=()      # 검사하는 동안 소리를 내지 않는다. 들으려면 SOUND=1
cd "$(dirname "$0")/.." || exit 1
OUT="$(pwd -W)/docs/evidence/_tmp/${NAME:-overlap}"
mkdir -p "$OUT"
timeout "${LIMIT:-900}" "$GODOT" "${QUIET[@]}" --path . --resolution 1280x720 -- "--overlap=$OUT${1:+:$1}${2:+:$2}" --size=1280x720 "--seed=${SEED:-360}" > "$OUT/log.txt" 2>&1
echo "끝남 $?"
grep -E "SCRIPT ERROR|ERROR:|   at:" "$OUT/log.txt" | grep -v "backtrace\|Unreferenced\|string_name" | sort | uniq -c | sort -rn | head -12
cat "$OUT/overlap.txt" 2>/dev/null
