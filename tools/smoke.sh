#!/usr/bin/env bash
# 진짜 창에서 처음부터 끝까지 눌러 보는 검사.  사용: tools/smoke.sh   결과: docs/evidence/_tmp/smoke/
#   EXE=build/windows/DearUniverse.exe tools/smoke.sh   내보낸 실행 파일로 검사한다.
#   TONGUE=en tools/smoke.sh                          영어로 해 보며 남은 우리말과 잘린 글도 찾는다.
#   ONLY=halfway,far tools/smoke.sh                    고른 단계만 해 본다(net earth chart fly deliver gaze dance hidden outing yard base album save halfway drift trip exo relay far home lost light birth mine lines dig guest stand gate post watch hear tonight inside follow hall inn inns rack fees sought land opening pads tour).
#   TOUCH=phone SIZE=2400x1080 tools/smoke.sh          휴대폰(태블릿은 TOUCH=pad SIZE=1920x1200)의 화면에서 모든 단추를 손가락으로 누른다.
#   ENGINE="--rendering-method mobile" ONLY=tour tools/smoke.sh   안드로이드의 그리기 방식으로 해 본다.
#   FPS=9 ONLY=inn tools/smoke.sh                    아주 느린 기기처럼 초당 아홉 장으로 해 본다.
#   SEED=102583 ONLY=land tools/smoke.sh               같은 지형에서 다리를 다시 건넌다.
#   SEED=755524 ONLY=earth tools/smoke.sh              화면 밖 이웃이 가리던 풀밭을 누른다.
#   SEED=948939 ONLY=exo tools/smoke.sh                같은 외계행성 마을에서 차례로 이웃을 만난다.
GODOT="${GODOT:-/c/dev/_tools/godot/4.7.2/Godot_v4.7.2-stable_win64_console.exe}"
QUIET=(--audio-driver Dummy); [ -n "${SOUND:-}" ] && QUIET=()      # 검사하는 동안 소리를 내지 않는다. 들으려면 SOUND=1
cd "$(dirname "$0")/.." || exit 1
OUT="$(pwd -W)/docs/evidence/_tmp/${NAME:-smoke}"
mkdir -p "$OUT"; rm -f "$OUT"/*.png "$OUT"/result.txt
MORE=(); [ -n "$ONLY" ] && MORE=("--only=$ONLY")
[ -n "$SEED" ] && MORE+=("--seed=$SEED")
if [ -n "$EXE" ]; then
	timeout "${LIMIT:-900}" "$EXE" "${QUIET[@]}" --resolution "${SIZE:-1920x1080}" -- "--smoke=$OUT" "--tongue=${TONGUE:-ko}" "--size=${SIZE:-1920x1080}" "${MORE[@]}" ${DEMO:+--demo} ${TOUCH:+"--touch=$TOUCH"} ${FPS:+"--fps=$FPS"} > "$OUT.log" 2>&1
else
	timeout "${LIMIT:-900}" "$GODOT" "${QUIET[@]}" ${ENGINE:-} --path . --resolution "${SIZE:-1920x1080}" -- "--smoke=$OUT" "--tongue=${TONGUE:-ko}" "--size=${SIZE:-1920x1080}" "${MORE[@]}" ${DEMO:+--demo} ${TOUCH:+"--touch=$TOUCH"} ${FPS:+"--fps=$FPS"} > "$OUT.log" 2>&1
fi
CODE=$?
if [ -f "$OUT/result.txt" ]; then grep -E "실패|통과|■" "$OUT/result.txt"; fi
# 말 바꾸기만 새 프로그램으로 다시 켜면서 끝난다. 나머지는 끝까지 간 기록이 있어야 한다.
if [ "${ONLY:-}" != tongue ] && ! grep -qsE '^통과 [1-9][0-9]*, 실패 0$' "$OUT/result.txt"; then
	echo "실패  검사를 마친 기록이 없거나 통과하지 못했다"
	[ "$CODE" = 0 ] && CODE=5
fi
grep -E "ERROR|WARNING|   at:" "$OUT.log" | grep -v backtrace | sort | uniq -c | sort -rn | head -12
# 스크립트 오류로 단계가 중간에 끊기면 실패 수에 잡히지 않으므로 따로 본다.
if grep -qE "SCRIPT ERROR|ERROR: Lambda capture" "$OUT.log"; then echo "스크립트 오류가 있어 실패로 본다"; [ "$CODE" = 0 ] && CODE=2; fi
# 내보낸 앱에서 모형이 빠져도 단추는 다 눌리므로 이것도 따로 본다.
if grep -q "SHADER ERROR\|Shader compilation failed\|Failed to link" "$OUT.log"; then echo "그림 코드(셰이더)가 깨져 실패로 본다"; [ "$CODE" = 0 ] && CODE=4; fi
if grep -q "모형이 없습니다\|모형 조각이 없습니다" "$OUT.log"; then echo "모형이 빠져 실패로 본다"; [ "$CODE" = 0 ] && CODE=3; fi
echo "끝남 $CODE"
exit $CODE
