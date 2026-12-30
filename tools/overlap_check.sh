#!/usr/bin/env bash
# 모든 세계에서 모형끼리 파고들거나 땅에 묻힌 곳을 잰다.  사용: tools/overlap_check.sh [할 일+할 일…] [세계+세계…]
GODOT="${GODOT:-/c/dev/_tools/godot/4.7.2/Godot_v4.7.2-stable_win64_console.exe}"
QUIET=(--audio-driver Dummy); [ -n "${SOUND:-}" ] && QUIET=()      # 검사하는 동안 소리를 내지 않는다. 들으려면 SOUND=1
cd "$(dirname "$0")/.." || exit 1
OUT="$(pwd -W)/docs/evidence/_tmp/${NAME:-overlap}"
mkdir -p "$OUT" || exit 1
timeout "${LIMIT:-900}" "$GODOT" "${QUIET[@]}" --path . --resolution 1280x720 -- "--overlap=$OUT${1:+:$1}${2:+:$2}" --size=1280x720 "--seed=${SEED:-360}" ${HERO:+"--hero=$HERO"} > "$OUT/log.txt" 2>&1
code=$?
# 지난번에 만든 overlap.txt만 남아 있어도 이번 검사가 끝난 것처럼 보이지 않게 한다.
if ! grep -aq '^겹침 검사: 눈에 띄는 것' "$OUT/log.txt" || [ ! -s "$OUT/overlap.txt" ] || grep -aqE '^실패  |SCRIPT ERROR|SHADER ERROR|Failed to link|ERROR: Lambda capture' "$OUT/log.txt"; then
	[ "$code" = 0 ] && code=1
fi
echo "끝남 $code"
grep -E "SCRIPT ERROR|ERROR:|   at:" "$OUT/log.txt" | grep -v "backtrace\|Unreferenced\|string_name" | sort | uniq -c | sort -rn | head -12
if [ "$code" -ne 0 ]; then
	grep -aE '^실패  |^놀이 검사 끝:' "$OUT/log.txt" | head -12
	exit "$code"
fi
cat "$OUT/overlap.txt"
