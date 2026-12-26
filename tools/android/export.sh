#!/usr/bin/env bash
# 안드로이드 앱을 만든다.
#   tools/android/export.sh          휴대폰과 태블릿에 까는 앱(arm64) → build/android/DearUniverse.apk
#   tools/android/export.sh test     이 컴퓨터의 가상 휴대폰에 까는 앱(x86_64, 기록이 자세함) → build/android/DearUniverse-test.apk
#   시험용 앱에는 emulator 표시가 붙는다. 장면 간격 조절(Swappy)이 에뮬레이터에서는 까만 화면을 만들어서 끄고, 검사 인자를 파일에서 읽는다.
# 서명은 개발용 열쇠(~/.android/debug.keystore)로 한다. 스토어에 올릴 때는 사용자의 배포 열쇠가 따로 있어야 한다.
# 사용자의 Godot 편집기 설정은 건드리지 않고, build/android/home 에 따로 둔 설정을 쓴다.
set -u
cd "$(dirname "$0")/../.." || exit 1
TOOLS="${GODOT_HOME:-/c/dev/_tools/godot/4.7.2}"
GODOT="$TOOLS/Godot_v4.7.2-stable_win64_console.exe"
SDK="$(cygpath -m "${ANDROID_HOME:-$LOCALAPPDATA/Android/Sdk}")"
JAVA="$(cygpath -m "${JAVA_HOME:-/c/Program Files/Android/Android Studio/jbr}")"
KIND="${1:-phone}"
mkdir -p build/android/home/Godot
cat > build/android/home/Godot/editor_settings-4.7.tres <<S
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/java_sdk_path = "$JAVA"
export/android/android_sdk_path = "$SDK"
S
cp export_presets.cfg build/android/presets.backup.cfg
trap 'cp build/android/presets.backup.cfg export_presets.cfg' EXIT
printf 'custom_template/debug="%s"\ncustom_template/release="%s"\n' "$(cygpath -m "$TOOLS/templates/android_debug.apk")" "$(cygpath -m "$TOOLS/templates/android_release.apk")" >> export_presets.cfg
KEY="$(cygpath -m "$HOME/.android/debug.keystore")"
export GODOT_ANDROID_KEYSTORE_DEBUG_PATH="$KEY" GODOT_ANDROID_KEYSTORE_DEBUG_USER=androiddebugkey GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD=android
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$KEY" GODOT_ANDROID_KEYSTORE_RELEASE_USER=androiddebugkey GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=android
export APPDATA="$(cygpath -w "$PWD/build/android/home")"
if [ "$KIND" = test ]; then
	sed -i 's#^architectures/arm64-v8a=true#architectures/arm64-v8a=false#; s#^architectures/x86_64=false#architectures/x86_64=true#; /^name="Android"/,/^\[preset.1.options/s#^custom_features=""#custom_features="emulator"#' export_presets.cfg
	MODE=--export-debug; OUT=build/android/DearUniverse-test.apk
else
	MODE=--export-release; OUT=build/android/DearUniverse.apk
fi
rm -f "$OUT"
timeout 400 "$GODOT" --headless --path . $MODE Android "$OUT" > build/android/export.log 2>&1
grep -iE "^(ERROR|SCRIPT ERROR|WARNING)" build/android/export.log | sort | uniq -c | head
[ -f "$OUT" ] && ls -l "$OUT" || { tail -20 build/android/export.log; exit 1; }
