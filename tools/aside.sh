#!/usr/bin/env bash
# 검사 창을 따로 만든 바탕 화면에서 띄우는 Godot. 사용자가 같은 컴퓨터로 일하는 동안 창이 앞을 가리지 않는다.
#   GODOT="$(pwd)/tools/aside.sh" tools/smoke_split.sh 이름        (까닭과 하는 일은 aside.py)
exec python "$(cygpath -w "$(dirname "${BASH_SOURCE[0]}")/aside.py")" "$(cygpath -w "${REAL_GODOT:-/c/dev/_tools/godot/4.7.2/Godot_v4.7.2-stable_win64_console.exe}")" "$@"
