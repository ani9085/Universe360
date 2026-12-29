#!/usr/bin/env bash
# 여행마다 땅이 다르다. 고른 놀이를 여러 세계에서 쉬움으로 한 판씩 끝까지 해 보고, 주인공이 언덕에 가리거나 끝나지 않는 세계를 찾는다.
# 사용: tools/games_seeds.sh moonjump,hoop 1 24     (JOBS=5 로 한꺼번에 띄우는 창의 수, TIERS=3 으로 세 단계 모두)
#   결과: docs/evidence/_tmp/seeds/<세계 번호>.log
GODOT="${GODOT:-/c/dev/_tools/godot/4.7.2/Godot_v4.7.2-stable_win64_console.exe}"
cd "$(dirname "$0")/.." || exit 1
[ $# -eq 3 ] || { echo "사용: tools/games_seeds.sh <놀이,…> <처음 세계> <끝 세계>"; exit 1; }
OUT=docs/evidence/_tmp/seeds; mkdir -p "$OUT"
for seed in $(seq "$2" "$3"); do
	while [ "$(jobs -rp | wc -l)" -ge "${JOBS:-5}" ]; do sleep 0.3; done
	home="docs/evidence/_tmp/home/s_$seed"; mkdir -p "$home"
	( APPDATA="$(cygpath -aw "$home")" timeout "${LIMIT:-600}" "$GODOT" --audio-driver Dummy --path . --resolution 960x540 -- "--games=$1" "--seed=$seed" "--tiers=${TIERS:-1}" > "$OUT/$seed.log" 2>&1; echo "끝남 $?" >> "$OUT/$seed.log" ) &
done
wait
bad=0; pass=0
for seed in $(seq "$2" "$3"); do
	log="$OUT/$seed.log"
	n=$(sed -nE 's/.*놀이 검사 끝: 통과 ([0-9]+),.*/\1/p' "$log"); pass=$((pass + ${n:-0}))
	if ! grep -aq "^끝남 0" "$log" || grep -aqE "SCRIPT ERROR|실패  " "$log"; then
		bad=$((bad + 1)); echo "[세계 $seed]"; grep -aE "실패  |SCRIPT ERROR|   at: .*gd|^끝남 [1-9]" "$log" | sort | uniq -c | head -6
	fi
done
echo "세계 $(($3 - $2 + 1))곳, 통과 ${pass}판, 걸린 세계 $bad곳"
[ $bad -eq 0 ]
