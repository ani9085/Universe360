#!/usr/bin/env bash
# 모든 GDScript 를 파싱만 해서 오류를 모은다.  사용: tools/check_scripts.sh [godot 실행 파일]
GODOT="${1:-/c/dev/_tools/godot/4.7.2/Godot_v4.7.2-stable_win64_console.exe}"
cd "$(dirname "$0")/.." || exit 1
status=0
for file in $(find src scenes tests -name '*.gd' 2>/dev/null | sort); do
  out=$(timeout 60 "$GODOT" --headless --path . --check-only --script "res://$file" 2>&1 | grep -E "SCRIPT ERROR|Parse Error|Compile Error|at: GDScript" | grep -v "Failed to compile depended" )
  if [ -n "$out" ]; then echo "### $file"; echo "$out"; status=1; fi
done
[ $status -eq 0 ] && echo "모든 스크립트 파싱 통과"
exit $status
