#!/usr/bin/env bash
# 윈도우 게임을 만든다 → build/windows/DearUniverse.exe (에픽 플러그인이 있으면 DLL 세 개가 옆에 함께 생긴다. 옮길 때는 폴더째로)
#   tools/windows/export.sh demo   체험판을 만든다 → build/demo/DearUniverseDemo.exe (지구, 달, 화성, 금성. src/core/demo.gd). 인터넷으로 놀지 않으므로 에픽 열쇠는 담지 않는다
# 내려받아 둔 공식 내보내기 틀을 쓴다. 틀을 Godot 에 설치했다면 README 의 한 줄 명령으로도 된다.
set -u
cd "$(dirname "$0")/../.." || exit 1
TOOLS="${GODOT_HOME:-/c/dev/_tools/godot/4.7.2}"
GODOT="$TOOLS/Godot_v4.7.2-stable_win64_console.exe"
DEMO="${1:-}"
OUT=build/windows/DearUniverse.exe
[ "$DEMO" = demo ] && OUT=build/demo/DearUniverseDemo.exe
DIR="$(dirname "$OUT")"
mkdir -p "$DIR"
cp export_presets.cfg build/presets.windows.cfg
trap 'cp build/presets.windows.cfg export_presets.cfg' EXIT
sed -i "s#^\[preset.0.options\]#&\n\ncustom_template/release=\"$(cygpath -m "$TOOLS/templates/windows_release_x86_64.exe")\"#" export_presets.cfg
if [ "$DEMO" = demo ]; then
  # 첫 번째 틀(Windows x64)에만 demo 표시를 붙인다
  sed -i '0,/^custom_features=""/s//custom_features="demo"/; 0,/epic_keys.txt"/s/,epic_keys.txt"/"/; 0,/^application\/product_name="Dear Universe"/s//application\/product_name="Dear Universe Demo"/' export_presets.cfg
fi
rm -f "${OUT:?}" "${DIR:?}"/*.dll
timeout "${LIMIT:-300}" "$GODOT" --headless --path . --export-release "Windows x64" "$OUT" > build/windows.export.log 2>&1
grep -E "^(ERROR|SCRIPT ERROR|WARNING)" build/windows.export.log | sort | uniq -c | head
[ -f "$OUT" ] && ls -l "$OUT" "$DIR"/*.dll 2>/dev/null || { tail -20 build/windows.export.log; exit 1; }
