#!/usr/bin/env bash
# 에픽 등록이 제대로 됐는지 진짜 에픽에 방을 하나 열었다 닫아 본다(10초쯤). 열쇠를 채운 다음에 돌린다: docs/epic-setup.md
#   EXE=build/windows/DearUniverse.exe tools/epic/check.sh    내보낸 게임으로 본다
cd "$(dirname "$0")/../.." || exit 1
GODOT="${GODOT:-/c/dev/_tools/godot/4.7.2/Godot_v4.7.2-stable_win64_console.exe}"
OUT=docs/evidence/_tmp/epic_check.log; mkdir -p "$(dirname "$OUT")"
if [ -n "${EXE:-}" ]; then
	timeout 90 "$EXE" --headless -- --epic=check > "$OUT" 2>&1
else
	timeout 90 "$GODOT" --headless --path . -- --epic=check > "$OUT" 2>&1
fi
CODE=$?
grep -E "^(됨|안 됨|점검|       )" "$OUT" || { echo "점검이 끝나지 않았어요. 기록: $OUT"; exit 1; }
exit $CODE
