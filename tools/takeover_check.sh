#!/usr/bin/env bash
# 체험판으로 세 통을 전하고 끈 다음, 다시 켜고, 정식 게임으로 이어받아 네 번째 편지를 전하는지 본다. 사람마다 폴더가 나뉘는지도 본다.
# 사용: tools/takeover_check.sh        내보낸 두 실행 파일로 (build/demo, build/windows)
#       PACK=1 tools/takeover_check.sh  체험판 실행 파일이 켜지지 않을 때, 옆에 있는 자료(.pck)를 Godot 으로 열어서
#       DEMO_EXE, FULL_EXE 로 검사할 파일을, OUT 으로 기록을 둘 폴더를 정할 수 있다.
set -u
GODOT="${GODOT:-/c/dev/_tools/godot/4.7.2/Godot_v4.7.2-stable_win64_console.exe}"
cd "$(dirname "$0")/.." || exit 1
ROOT="$(pwd)"
BASE=$(cygpath -au "${OUT:-$ROOT/docs/evidence/_tmp/takeover}") || exit 1
FULL=$(cygpath -au "${FULL_EXE:-$ROOT/build/windows/DearUniverse.exe}") || exit 1
DEMO=$(cygpath -au "${DEMO_EXE:-$ROOT/build/demo/DearUniverseDemo.exe}") || exit 1
for one in "$FULL" "$DEMO"; do [ -s "$one" ] && [ -s "${one%.exe}.pck" ] || { echo "확인할 게임이 없다(.exe 와 .pck 가 함께 있어야 한다): $one"; exit 1; }; done
mkdir -p "$BASE" || exit 1
OUT=$(mktemp -d "$BASE/run.XXXXXX") || exit 1
echo "이번 검사 기록 $OUT"
mkdir -p "$OUT/person1" "$OUT/person2" "$OUT/empty" || exit 1
# 실행 <기록 이름> <사람> <정식|체험> [더 붙일 말].  마지막 폴더 이름(take)이 같으면 같은 저장을 쓴다
go() {
	local name=$1 who=$2 kind=$3; shift 3
	local run=("$FULL")
	if [ "$kind" = 체험 ]; then
		run=("$DEMO")
		# --demo 로 강제로 켜면, 체험판 표시를 빠뜨린 빌드까지 통과한다.
		[ -n "${PACK:-}" ] && run=("$GODOT" --main-pack "${DEMO%.exe}.pck")
	fi
	local shots="$OUT/$name/take" home report
	mkdir -p "$shots" || return 1
	home=$(cygpath -aw "$OUT/$who") && report=$(cygpath -am "$shots") || return 1
	( cd "$OUT/empty" && APPDATA="${home:?}" timeout "${LIMIT:-300}" "${run[@]}" --audio-driver Dummy --resolution 1280x720 -- "--smoke=${report:?}" --size=1280x720 "$@" > "$OUT/$name.log" 2>&1 )
	local ended=$?
	echo "[$name] 끝난 코드 $ended"
	[ -f "$shots/result.txt" ] || { echo "  게임이 켜지지 않았다"; return 1; }
	grep -E "실패|통과 [0-9]|■" "$shots/result.txt" | sed 's/^/  /'
	if grep -qE 'SCRIPT ERROR|SHADER ERROR|ERROR: Lambda capture|모형( 조각)?이 없습니다' "$OUT/$name.log"; then echo "실행 오류가 있다"; return 1; fi
	[ "$ended" = 0 ] && grep -qE '^통과 [1-9][0-9]*, 실패 0$' "$shots/result.txt" || return 1
	if [ "$#" = 0 ]; then
		grep -q '^■ 체험판$' "$shots/result.txt"
	else
		grep -q '^■ 이어받기' "$shots/result.txt" && grep -qF "(${1#--only=})" "$shots/result.txt"
	fi
}
go 1_체험판_세_통 person1 체험 || exit 1
go 2_체험판_다시_켜기 person1 체험 --only=takeover_demo || exit 1
go 3_정식_네_번째 person1 정식 --only=takeover_full || exit 1
go 4_정식_다시_켜기 person1 정식 --only=takeover_saved || exit 1
go 5_다른_사람 person2 정식 --only=takeover_empty || exit 1
echo "이어받기 확인함"
