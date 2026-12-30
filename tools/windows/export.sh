#!/usr/bin/env bash
# 윈도우 게임을 만든다 → build/windows/DearUniverse.exe 와 DearUniverse.pck (에픽 플러그인이 있으면 DLL 세 개도 옆에 생긴다. 옮길 때는 폴더째로)
#   tools/windows/export.sh demo   체험판을 만든다 → build/demo/DearUniverseDemo.exe 와 .pck (인터넷으로 놀지 않으므로 에픽 플러그인과 열쇠를 담지 않는다)
# 게임 자료(.pck)를 실행 파일 안에 넣지 않는다. 넣으면 만들 때마다 세상에 처음 나온, 서명 없는 프로그램이 되어 백신이 가둔다(docs/verification.md).
# 따로 두면 실행 파일은 이미 널리 쓰이는 Godot 공식 파일 그대로다. 그래서 만든 다음에 정말 같은지 견준다.
# 내려받아 둔 공식 내보내기 틀을 쓴다. 틀을 Godot 에 설치했다면 README 의 한 줄 명령으로도 된다.
set -eu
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
  sed -i '0,/^exclude_filter="/s@^exclude_filter="@exclude_filter="addons/epic-online-services-godot/*,@' export_presets.cfg
  # 첫 번째 틀(Windows x64)에만 demo 표시를 붙인다
  sed -i '0,/^custom_features=""/s//custom_features="demo"/; 0,/epic_keys.txt"/s/,epic_keys.txt"/"/; 0,/^application\/product_name="Dear Universe"/s//application\/product_name="Dear Universe Demo"/' export_presets.cfg
fi
PACK="${OUT%.exe}.pck"
rm -f "${OUT:?}" "${PACK:?}" "${DIR:?}"/*.dll
# 사용자의 Godot 편집기 설정 대신 따로 둔 설정을 쓴다. 그대로 쓰면 다 만든 다음 adb 를 꺼서, 다른 프로그램이 쓰던 기기 연결까지 끊는다.
mkdir -p build/windows.home/Godot && touch build/windows.home/.gdignore
printf '[gd_resource type="EditorSettings" format=3]\n\n[resource]\nexport/android/shutdown_adb_on_exit = false\n' > build/windows.home/Godot/editor_settings-4.7.tres
code=0
APPDATA="$(cygpath -w "$PWD/build/windows.home")" timeout "${LIMIT:-300}" "$GODOT" --headless --path . --export-release "Windows x64" "$OUT" > build/windows.export.log 2>&1 || code=$?
grep -E "^(ERROR|SCRIPT ERROR|WARNING)" build/windows.export.log | sort | uniq -c | head
[ "$code" = 0 ] && [ -s "$OUT" ] && [ -s "$PACK" ] || { tail -20 build/windows.export.log; exit 1; }
cmp -s "$OUT" "$TOOLS/templates/windows_release_x86_64.exe" || { echo "실행 파일이 Godot 공식 파일과 다르다"; exit 1; }
shopt -s nullglob
libs=("$DIR"/*.dll)
if [ "$DEMO" = demo ]; then
  if [ "${#libs[@]}" -ne 0 ] || grep -qE 'res://(addons/epic-online-services-godot/|epic_keys.txt)' build/windows.export.log; then
    echo "체험판에 인터넷 연결 파일이 들어갔다"; exit 1
  fi
elif [ -f addons/epic-online-services-godot/eosg.gdextension ] && [ "${#libs[@]}" -eq 0 ]; then
  echo "정식판에 에픽 연결 파일이 없다"; exit 1
fi
cp assets/fonts/OFL.txt "$DIR/Fonts-OFL.txt"                    # 나눠 줄 때 함께 보내야 하는 글
cp tools/windows/notices/*.txt "$DIR/"
ls -l "$OUT" "$PACK" "${libs[@]}"
