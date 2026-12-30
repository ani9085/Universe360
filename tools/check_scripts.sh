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
  # 문법 오류로 멈출 때도, 엔진이 켜지지 않거나 결과를 내기 전에 꺼질 때도 통과가 아니다.
  if [ "$code" -eq 124 ]; then
    bad="$bad ${LIMIT:-60}초 안에 끝나지 않음"
  elif [ "$code" -ne 0 ]; then
    bad="$bad 검사 프로그램이 코드 $code 로 끝남"
  elif [ -z "$out" ]; then
    bad="검사 프로그램이 아무 기록도 남기지 않음"
  fi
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
