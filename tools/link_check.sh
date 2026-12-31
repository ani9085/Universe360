#!/usr/bin/env bash
# 프로그램 셋을 창 없이 띄워 서로 잇고, 함께 여행하기·선장의 행성 구경하기·함께 블랙홀에 떨어지기·놀이 하나만 하기·멀리 가기 시합·깃발 대결을 끝까지 해 본다.
# LATE=75 를 주면 인터넷처럼 말이 한쪽으로 75~110 밀리초 걸려 닿는 길로 잇는다.
# 여섯 가지를 저마다 다른 문(포트)으로 나란히 돌린다. ONLY=race 처럼 하나만 고를 수 있다. 이 컴퓨터 안(127.0.0.1)에서만 잇는다.
# 역할마다 저장·캐시·오류 기록을 따로 둔다. 시작도 못 했을 때는 역할별 종료 번호를 본다.
set -u
cd "$(dirname "$0")/.."
GODOT="${GODOT:-/c/dev/_tools/godot/4.7.2/Godot_v4.7.2-stable_win64_console.exe}"
OUT="${OUT:-docs/evidence/_tmp/link}"
LIMIT="${LIMIT:-900}"
PARTS="${ONLY:-trip mine hole games race duel}"
mkdir -p "$OUT" || exit 1
declare -A used=()
for part in $PARTS; do
	case "$part" in trip|mine|hole|games|race|duel) ;; *) echo "모르는 연결 시험: $part"; exit 1;; esac
	[ -z "${used[$part]:-}" ] || { echo "연결 시험이 겹친다: $part"; exit 1; }
	used[$part]=1
done
(( ${#used[@]} > 0 )) || { echo "연결 시험이 없다"; exit 1; }
for part in $PARTS; do
	for role in host guest1 guest2; do
		home="$OUT/home/$part.$role"
		mkdir -p "$home" || exit 1
		(
			export APPDATA="$(cygpath -aw "$home")"
			more=()
			if [[ "$role+$part" == host+trip && -n "${SEED:-}" ]]; then more=("--seed=$SEED"); fi
			timeout "$LIMIT" "$GODOT" --headless --audio-driver Dummy --max-fps 120 --path . -- "--link=$role+$part" "${more[@]}"
			echo "종료 $?"
		) > "$OUT/$part.$role.log" 2>&1 &
	done
done
wait
bad=0
for part in $PARTS; do
	echo "== $part"
	for role in host guest1 guest2; do
		log="$OUT/$part.$role.log"
		grep -aE "^(실패|끝)|SCRIPT ERROR|Invalid|ERROR: The multiplayer instance" "$log" | head -12
		if ! grep -aq "^종료 0[[:space:]]*$" "$log" || ! grep -aqE "^끝 +$role +통과 [1-9][0-9]*, 실패 0[[:space:]]*$" "$log" || grep -aqE "^실패|SCRIPT ERROR|ERROR: Lambda capture|ERROR: The multiplayer instance" "$log"; then
			echo "연결 시험 실패 $part $role. 마지막 기록 $(tail -1 "$log")"
			bad=1
		fi
	done
	a="$(grep -E '^(승부|한판|시합|깃발|꾸밈|선)' "$OUT/$part.host.log")"; b="$(grep -E '^(승부|한판|시합|깃발|꾸밈|선)' "$OUT/$part.guest1.log")"
	# 먼저 들어온 친구가 겨루므로, 둘째 친구의 컴퓨터가 겨뤘을 수도 있다
	[ -n "$b" ] || b="$(grep -E '^(승부|한판|시합|깃발|꾸밈|선)' "$OUT/$part.guest2.log")"
	echo "$a" | sed "s/^/  /"
	[ -n "$a" ] && [ "$a" = "$b" ] || { echo "  두 컴퓨터의 결과가 다르다: $b"; bad=1; }
done
[ $bad -eq 0 ] && echo "이어 보기 통과" || echo "이어 보기 실패"
exit $bad
