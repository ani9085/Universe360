#!/usr/bin/env bash
# 놀이 서른여덟 가지(어려움 세 단계), 둘이, 셋이, 시범, 둘이서 한 통, 시합, 깃발 대결을 여러 창으로 나눠 나란히 끝까지 해 본다.
# 사용: tools/games_split.sh   (JOBS=5 로 한꺼번에 띄우는 창의 수, LIMIT=900 으로 창 하나의 시간 제한, SEED=7 로 세계를 정하고, TIERS=1 로 쉬운 것만, ONLY="demo1 race" 로 묶음만)
#   결과: docs/evidence/_tmp/games/<묶음>.log
GODOT="${GODOT:-/c/dev/_tools/godot/4.7.2/Godot_v4.7.2-stable_win64_console.exe}"
QUIET=(--audio-driver Dummy); [ -n "${SOUND:-}" ] && QUIET=()
cd "$(dirname "$0")/.." || exit 1
OUT=docs/evidence/_tmp/games; mkdir -p "$OUT"
mapfile -t ALL < <(python tools/games_list.py | tr -d '\r')
[ "${#ALL[@]}" -gt 30 ] || { echo "놀이 이름을 읽지 못함"; exit 1; }
N=8; PARTS=(demo1 demo2 demo3 demo4 demo5 demo6)              # 오래 걸리는 것을 앞에 둔다
for ((i = 0; i < N; i++)); do
	part=""
	for ((k = i; k < ${#ALL[@]}; k += N)); do part="$part${part:+,}${ALL[k]}"; done
	PARTS+=("$part")
done
PARTS+=(duo1 duo2 duo3 duo4 team pairmail race flag)
[ -n "${ONLY:-}" ] && read -r -a PARTS <<< "$ONLY"
for part in "${PARTS[@]}"; do
	while [ "$(jobs -rp | wc -l)" -ge "${JOBS:-5}" ]; do sleep 1; done
	name="${part%%,*}"
	home="docs/evidence/_tmp/home/g_$name"; mkdir -p "$home"          # 저장 자리를 함께 쓰면 지난 여행을 보관하는 순간이 서로 부딪힌다
	( APPDATA="$(cygpath -aw "$home")" timeout "${LIMIT:-900}" "$GODOT" "${QUIET[@]}" --path . --resolution 960x540 -- "--games=$part" "--tongue=${TONGUE:-ko}" ${SEED:+"--seed=$SEED"} ${TIERS:+"--tiers=$TIERS"} > "$OUT/$name.log" 2>&1; echo "끝남 $?" >> "$OUT/$name.log" ) &
done
wait
bad=0; pass=0
for part in "${PARTS[@]}"; do
	log="$OUT/${part%%,*}.log"
	line=$(grep -a "놀이 검사 끝" "$log" | tail -n 1)
	if ! grep -aq "^끝남 0" "$log" || grep -aqE "SCRIPT ERROR|실패  " "$log" || [ -z "$line" ]; then
		bad=1; echo "[${part}] $line  $(grep -a "^세계 번호" "$log" | head -n 1)"; grep -aE "실패  |SCRIPT ERROR|   at: .*gd" "$log" | sort | uniq -c | head -8
	fi
	n=$(sed -nE 's/.*통과 ([0-9]+),.*/\1/p' <<< "$line"); pass=$((pass + ${n:-0}))
done
echo "묶음 ${#PARTS[@]}개, 통과 $pass"
[ $bad -eq 0 ] && echo "놀이 모두 통과" || echo "실패가 있다"
exit $bad
