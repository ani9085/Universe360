#!/usr/bin/env bash
# 프로그램 셋을 창 없이 띄워 서로 잇고, 함께 여행하기·놀이 하나만 하기·멀리 가기 시합·깃발 대결을 끝까지 해 본다.
# LATE=75 를 주면 인터넷처럼 말이 한쪽으로 75~110 밀리초 걸려 닿는 길로 잇는다.
# 네 가지를 저마다 다른 문(포트)으로 나란히 돌린다. ONLY=race 처럼 하나만 고를 수 있다. 이 컴퓨터 안(127.0.0.1)에서만 잇는다.
set -u
cd "$(dirname "$0")/.."
GODOT="${GODOT:-/c/dev/_tools/godot/4.7.2/Godot_v4.7.2-stable_win64_console.exe}"
OUT="${OUT:-docs/evidence/_tmp/link}"
LIMIT="${LIMIT:-900}"
PARTS="${ONLY:-trip games race duel}"
mkdir -p "$OUT"
for part in $PARTS; do
	for role in host guest1 guest2; do
		timeout "$LIMIT" "$GODOT" --headless --max-fps 120 --path . -- "--link=$role+$part" > "$OUT/$part.$role.log" 2>&1 &
	done
done
wait
bad=0
for part in $PARTS; do
	echo "== $part"
	for role in host guest1 guest2; do
		grep -E "^(실패|끝)|SCRIPT ERROR|Invalid" "$OUT/$part.$role.log" | head -12
		grep -q "^끝 .* 실패 0" "$OUT/$part.$role.log" && ! grep -q "SCRIPT ERROR" "$OUT/$part.$role.log" || bad=1
	done
	a="$(grep -E '^(승부|한판|시합|깃발)' "$OUT/$part.host.log")"; b="$(grep -E '^(승부|한판|시합|깃발)' "$OUT/$part.guest1.log")"
	# 먼저 들어온 친구가 겨루므로, 둘째 친구의 컴퓨터가 겨뤘을 수도 있다
	[ -n "$b" ] || b="$(grep -E '^(승부|한판|시합|깃발)' "$OUT/$part.guest2.log")"
	echo "$a" | sed "s/^/  /"
	[ -n "$a" ] && [ "$a" = "$b" ] || { echo "  두 컴퓨터의 결과가 다르다: $b"; bad=1; }
done
[ $bad -eq 0 ] && echo "이어 보기 통과" || echo "이어 보기 실패"
exit $bad
