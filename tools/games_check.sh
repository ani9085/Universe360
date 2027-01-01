#!/usr/bin/env bash
# 모든 놀이를 어려움 세 단계로 끝까지 자동으로 해 본다.  사용: SEED=7 HERO=haru TIERS=1 tools/games_check.sh [이름,이름…]
GODOT="${GODOT:-/c/dev/_tools/godot/4.7.2/Godot_v4.7.2-stable_win64_console.exe}"
QUIET=(--audio-driver Dummy); [ -n "${SOUND:-}" ] && QUIET=()      # 검사하는 동안 소리를 내지 않는다. 들으려면 SOUND=1
cd "$(dirname "$0")/.." || exit 1
LOG="docs/evidence/_tmp/games_check.log"
mkdir -p docs/evidence/_tmp
if (( $# > 1 )) || [[ $# == 1 && -z "$1" ]]; then echo "놀이 이름은 쉼표로 잇는다"; exit 1; fi
timeout "${LIMIT:-900}" "$GODOT" "${QUIET[@]}" ${ENGINE:-} --path . --resolution 1280x720 -- "--games${1:+=$1}" "--tongue=${TONGUE:-ko}" ${SEED:+"--seed=$SEED"} ${HERO:+"--hero=$HERO"} ${TIERS:+"--tiers=$TIERS"} > "$LOG" 2>&1
code=$?
grep -E "^세계 번호|통과|짐  |실패" "$LOG"
grep -E "ERROR|WARNING|   at:" "$LOG" | grep -v "backtrace" | sort | uniq -c | sort -rn | head -14
read -r n l f < <(sed -nE 's/^놀이 검사 끝: 통과 ([0-9]+), 짐 ([0-9]+), 실패 ([0-9]+).*/\1 \2 \3/p' "$LOG")
if [ "$f" != 0 ] || (( n + l == 0 )) || grep -aqE "SCRIPT ERROR|SHADER ERROR|Failed to link|ERROR: Lambda capture|실패  " "$LOG"; then
	echo "실패하거나 마친 판이 없다"
	[ "$code" = 0 ] && code=1
fi
echo "끝남 $code"
exit "$code"
