#!/usr/bin/env bash
# 모든 GDScript 를 파싱만 해서 오류를 모은다.  사용: tools/check_scripts.sh [godot 실행 파일]
# 파일마다 따로 켜야 해서, 한꺼번에 JOBS 개씩 나란히 돌린다(기본 8).
# 컴퓨터가 붐벼 시간이 모자란 파일만 다시 볼 때: ONLY="scenes/a.gd tests/b.gd" LIMIT=240 tools/check_scripts.sh
export GODOT="${1:-/c/dev/_tools/godot/4.7.2/Godot_v4.7.2-stable_win64_console.exe}"
cd "$(dirname "$0")/.." || exit 1
check_one() {
  out=$(timeout "${LIMIT:-60}" "$GODOT" --headless --path . --check-only --script "res://$1" 2>&1)
  code=$?
  bad=$(echo "$out" | grep -E "SCRIPT ERROR|Parse Error|Compile Error|at: GDScript" | grep -v "Failed to compile depended")
  # 문법이 틀리면 엔진이 끝나지 않을 때가 있다. 시간이 다 된 것도 틀린 것으로 본다
  [ $code -eq 124 ] && bad="$bad ${LIMIT:-60}초 안에 끝나지 않음"
  if [ -n "$bad" ]; then echo "### $1"; echo "$bad"; else echo "ok"; fi
}
export -f check_one
all=$(if [ -n "${ONLY:-}" ]; then printf '%s\n' $ONLY; else find src scenes tests tools -name '*.gd' 2>/dev/null | sort; fi)
made=$(echo "$all" | xargs -P "${JOBS:-8}" -I{} bash -c 'check_one "$1"' _ {})
echo "$made" | grep -v "^ok$"
good=$(echo "$made" | grep -c "^ok$")
total=$(echo "$all" | wc -l)
[ "$good" -eq "$total" ] && echo "모든 스크립트 파싱 통과 ($total개)" && exit 0
echo "$((total - good))개가 통과하지 못함 (모두 $total개)"
exit 1
