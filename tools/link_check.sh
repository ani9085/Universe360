#!/usr/bin/env bash
# ONLY=race 나 ONLY=duel 이면 그것만 한다.
# 프로그램 셋을 창 없이 띄워 서로 잇고, 함께 여행하기와 멀리 가기 시합을 끝까지 해 본다. 이 컴퓨터 안(127.0.0.1)에서만 잇는다.
set -u
cd "$(dirname "$0")/.."
GODOT="${GODOT:-/c/dev/_tools/godot/4.7.2/Godot_v4.7.2-stable_win64_console.exe}"
OUT="${OUT:-docs/evidence/_tmp/link}"
LIMIT="${LIMIT:-900}"
mkdir -p "$OUT"
for role in guest1 guest2; do
	timeout "$LIMIT" "$GODOT" --headless --path . -- --link=$role${ONLY:+"+$ONLY"} > "$OUT/$role.log" 2>&1 &
done
timeout "$LIMIT" "$GODOT" --headless --path . -- --link=host${ONLY:+"+$ONLY"} > "$OUT/host.log" 2>&1
wait
bad=0
for role in host guest1 guest2; do
	grep -E "^(실패|끝)|SCRIPT ERROR|Invalid" "$OUT/$role.log" | head -12
	grep -q "^끝 .* 실패 0" "$OUT/$role.log" || bad=1
done
echo "승부와 시합(셋째 줄부터는 두 컴퓨터가 같아야 한다)"
for role in host guest1; do grep -E "^(승부|시합|깃발)" "$OUT/$role.log" | sed "s/^/  $role  /"; done
a="$(grep -E '^(시합|깃발)' "$OUT/host.log")"; b="$(grep -E '^(시합|깃발)' "$OUT/guest1.log")"
[ -n "$a" ] && [ "$a" = "$b" ] || { echo "두 컴퓨터의 시합 결과가 다르다"; bad=1; }
[ $bad -eq 0 ] && echo "이어 보기 통과" || echo "이어 보기 실패"
exit $bad
