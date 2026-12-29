#!/usr/bin/env bash
# 체험판으로 세 통을 전하고 끈 다음, 다시 켜고, 정식 게임으로 이어받아 네 번째 편지를 전하는지 본다. 사람마다 폴더가 나뉘는지도 본다.
# 사용: tools/takeover_check.sh        내보낸 두 실행 파일로 (build/demo, build/windows)
#       PACK=1 tools/takeover_check.sh  체험판 실행 파일이 켜지지 않을 때, 그 안에 담긴 자료를 Godot 으로 열어서
GODOT="${GODOT:-/c/dev/_tools/godot/4.7.2/Godot_v4.7.2-stable_win64_console.exe}"
cd "$(dirname "$0")/.." || exit 1
ROOT="$(pwd)"
OUT="$ROOT/docs/evidence/_tmp/takeover"
FULL="$ROOT/build/windows/DearUniverse.exe"
DEMO="$ROOT/build/demo/DearUniverseDemo.exe"
rm -rf "${OUT:?}"; mkdir -p "$OUT/person1" "$OUT/person2" "$OUT/empty"
# 실행 <기록 이름> <사람> <정식|체험> [더 붙일 말].  마지막 폴더 이름(take)이 같으면 같은 저장을 쓴다
go() {
	local name=$1 who=$2 kind=$3; shift 3
	local run=("$FULL")
	if [ "$kind" = 체험 ]; then
		run=("$DEMO")
		[ -n "${PACK:-}" ] && run=("$GODOT" --main-pack "$DEMO") && set -- "$@" --demo
	fi
	local shots="$OUT/$name/take"; mkdir -p "$shots"
	( cd "$OUT/empty" && APPDATA="$(cygpath -aw "$OUT/$who")" timeout "${LIMIT:-300}" "${run[@]}" --audio-driver Dummy --resolution 1280x720 -- "--smoke=$(cygpath -am "$shots")" --size=1280x720 "$@" > "$OUT/$name.log" 2>&1 )
	local ended=$?
	echo "[$name] 끝난 코드 $ended"
	[ -f "$shots/result.txt" ] || { echo "  게임이 켜지지 않았다"; return 1; }
	grep -E "실패|통과 [0-9]|■" "$shots/result.txt" | sed 's/^/  /'
	if grep -q "SCRIPT ERROR" "$OUT/$name.log"; then grep -m 5 -A 1 "SCRIPT ERROR" "$OUT/$name.log"; return 1; fi
	return $ended
}
go 1_체험판_세_통 person1 체험 || exit 1
go 2_체험판_다시_켜기 person1 체험 --only=takeover || exit 1
go 3_정식_네_번째 person1 정식 --only=takeover || exit 1
go 4_다른_사람 person2 정식 --only=takeover || exit 1
echo "이어받기 확인함"
