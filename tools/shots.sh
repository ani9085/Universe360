#!/usr/bin/env bash
# 개발용 화면 찍기.  사용: tools/shots.sh <폴더 이름> <이름,이름,…>   결과: docs/evidence/_tmp/<폴더>/
# 접는 휴대폰을 놀던 중에 편 모습: TOUCH=phone FOLD=pad (펴 있다가 접은 모습은 TOUCH=pad FOLD=phone)
# 휴대폰과 태블릿으로 보기: TOUCH=phone SIZE=2400x1080, TOUCH=pad SIZE=1920x1200. 안드로이드의 그리기 방식으로 보려면 ENGINE="--rendering-method mobile"
GODOT="${GODOT:-/c/dev/_tools/godot/4.7.2/Godot_v4.7.2-stable_win64_console.exe}"
QUIET=(--audio-driver Dummy); [ -n "${SOUND:-}" ] && QUIET=()      # 검사하는 동안 소리를 내지 않는다. 들으려면 SOUND=1
cd "$(dirname "$0")/.." || exit 1
OUT="$(pwd -W)/docs/evidence/_tmp/$1"
mkdir -p "$OUT"; rm -f "$OUT"/*.png
timeout "${LIMIT:-240}" "$GODOT" "${QUIET[@]}" ${ENGINE:-} --path . --resolution "${SIZE:-1920x1080}" --disable-vsync --max-fps 60 -- "--shots=$OUT:$2" "--tongue=${TONGUE:-ko}" "--size=${SIZE:-1920x1080}" ${TOUCH:+"--touch=$TOUCH"} "--seed=${SEED:-360}" ${DEMO:+--demo} ${STEP:+"--step=$STEP"} ${FOLD:+"--fold=$FOLD"} > "$OUT.log" 2>&1
code=$?
expected=$(awk -F, '{print NF}' <<< "$2")
shopt -s nullglob
pictures=("$OUT"/*.png)
if [ "$code" = 0 ]; then
  if [ "$expected" -lt 1 ] || [ "${#pictures[@]}" != "$expected" ] || [ "$(grep -c '^찍음 ' "$OUT.log")" != "$expected" ]; then
    echo "그림 수가 맞지 않다. ${#pictures[@]}장 / $expected장"; code=5
  elif grep -qE 'SCRIPT ERROR|SHADER ERROR|ERROR: (Lambda capture|찍기용)|Failed to link|모형( 조각)?이 없습니다' "$OUT.log"; then
    code=2
  fi
fi
echo "끝남 $code"
grep -E "찍음" "$OUT.log"
grep -E "ERROR|WARNING|   at:" "$OUT.log" | grep -v "backtrace" | sort | uniq -c | sort -rn | head -14
exit "$code"
