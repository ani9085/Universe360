#!/usr/bin/env bash
# 안드로이드 앱을 만든다.
#   tools/android/export.sh          휴대폰과 태블릿에 까는 앱(arm64) → build/android/DearUniverse.apk
#   tools/android/export.sh test     이 컴퓨터의 가상 휴대폰에 까는 앱(x86_64, 기록이 자세함) → build/android/DearUniverse-test.apk
#   tools/android/export.sh bench    진짜 휴대폰이나 패드에서 재는 앱(arm64, 사람에게 주는 것과 같은 틀에 검사 인자만 읽음) → build/android/DearUniverse-bench.apk
#   시험용 앱에는 emulator 표시가 붙는다. 장면 간격 조절(Swappy)이 에뮬레이터에서는 까만 화면을 만들어서 끄고, 검사 인자를 파일에서 읽는다.
# 에픽 플러그인(tools/epic/fetch.sh)이 있으면 Gradle 로 묶는다. 처음 한 번은 구글과 메이븐 저장소에서 라이브러리를 받는다.
#   플러그인이 없으면 미리 만들어진 틀에 담는다(인터넷으로 같이 놀기가 빠진다).
# 서명은 개발용 열쇠(~/.android/debug.keystore)로 한다. 스토어에 올릴 때는 사용자의 배포 열쇠가 따로 있어야 한다.
# 사용자의 Godot 편집기 설정은 건드리지 않고, build/android/home 에 따로 둔 설정을 쓴다.
#   Godot 은 다 만들고 나면 adb 를 꺼서 다른 프로그램이 쓰던 기기 연결까지 끊는다. 그러지 않게 해 둔다(shutdown_adb_on_exit).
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
export/android/shutdown_adb_on_exit = false
S
cp export_presets.cfg build/android/presets.backup.cfg
trap 'cp build/android/presets.backup.cfg export_presets.cfg' EXIT

if [ -f addons/epic-online-services-godot/eosg.gdextension ]; then
	# Godot 공식 틀(android_source.zip)을 build 안에 풀고, 이 컴퓨터에 있는 Gradle 과 NDK 를 쓰게 고친다. SDK 부품은 새로 받지 않는다.
	BUILD=build/android/gradle/build
	if [ ! -f "$BUILD/build.gradle" ]; then
		mkdir -p "$BUILD"
		unzip -q "$TOOLS/templates/android_source.zip" -d "$BUILD" || exit 1
		echo -n "4.7.2.stable" > build/android/gradle/.build_version
		touch build/android/.gdignore
	fi
	NDK="$(ls "$SDK/ndk" 2>/dev/null | sort -V | tail -1)"
	[ -n "$NDK" ] && sed -i "s#ndkVersion         : '[^']*'#ndkVersion         : '$NDK'#" "$BUILD/config.gradle"
	sed -i "s#gradle-[0-9.]*-[a-z]*\.zip#${GRADLE:-gradle-8.14.3-all}.zip#" "$BUILD/gradle/wrapper/gradle-wrapper.properties"
	grep -q sdkDownload "$BUILD/gradle.properties" || printf '\nandroid.builder.sdkDownload=false\norg.gradle.daemon=false\n' >> "$BUILD/gradle.properties"
	sed -i 's#^gradle_build/use_gradle_build=false#gradle_build/use_gradle_build=true\ngradle_build/gradle_build_directory="res://build/android/gradle"#' export_presets.cfg
	CLIENT="$(sed -n 's/^ *client_id *= *"\{0,1\}\([^" \r]*\).*/\1/p' epic_keys.txt 2>/dev/null)"
	printf 'epic_online_services/client_id="%s"\n' "$CLIENT" >> export_presets.cfg
else
	printf 'custom_template/debug="%s"\ncustom_template/release="%s"\n' "$(cygpath -m "$TOOLS/templates/android_debug.apk")" "$(cygpath -m "$TOOLS/templates/android_release.apk")" >> export_presets.cfg
fi

KEY="$(cygpath -m "$HOME/.android/debug.keystore")"
export GODOT_ANDROID_KEYSTORE_DEBUG_PATH="$KEY" GODOT_ANDROID_KEYSTORE_DEBUG_USER=androiddebugkey GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD=android
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$KEY" GODOT_ANDROID_KEYSTORE_RELEASE_USER=androiddebugkey GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=android
export APPDATA="$(cygpath -w "$PWD/build/android/home")"
if [ "$KIND" = test ]; then
	sed -i 's#^architectures/arm64-v8a=true#architectures/arm64-v8a=false#; s#^architectures/x86_64=false#architectures/x86_64=true#; /^name="Android"/,/^\[preset.1.options/s#^custom_features=""#custom_features="emulator"#' export_presets.cfg
	MODE=--export-debug; OUT=build/android/DearUniverse-test.apk
elif [ "$KIND" = bench ]; then
	sed -i '/^name="Android"/,/^\[preset.1.options/s#^custom_features=""#custom_features="bench"#' export_presets.cfg
	MODE=--export-release; OUT=build/android/DearUniverse-bench.apk
else
	MODE=--export-release; OUT=build/android/DearUniverse.apk
fi
rm -f "$OUT"
timeout "${LIMIT:-1500}" "$GODOT" --headless --path . $MODE Android "$OUT" > build/android/export.log 2>&1
grep -iE "^(ERROR|SCRIPT ERROR|WARNING)|FAILURE|What went wrong" -A2 build/android/export.log | sort | uniq -c | sort -rn | head -12
[ -f "$OUT" ] && ls -l "$OUT" || { tail -30 build/android/export.log; exit 1; }
