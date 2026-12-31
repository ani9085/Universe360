#!/usr/bin/env bash
# 겹침 점검을 세계별로 나눠 나란히 돌리고 한데 모은다.  사용: tools/overlap_split.sh [할 일+할 일…]   (GROUPS_=6 으로 묶음 수, 컴퓨터가 바쁘면 줄인다)
# 할 일: things(물건끼리) stand(땅에 묻힘·뜸, 다가감) base(기지를 가장 크게 지어 놓고 재기, things 와 함께) walk(돌아다니기) folk(노닐기) trip dance(춤).  자세(pose)와 놀이(games)는 세계와 상관없으므로 overlap_check.sh 로 돌린다
cd "$(dirname "$0")/.." || exit 1
WORK="${1:-things+stand}"
N="${GROUPS_:-6}"
mapfile -t ALL < <(python -c "import json; [print(w['id']) for w in json.load(open('data/worlds/worlds.json', encoding='utf-8'))['worlds']]" | tr -d '\r')
[ "${#ALL[@]}" -gt 20 ] || { echo "세계 이름을 읽지 못함"; exit 1; }
ALL+=("maker.desk" "exo~Kepler-186_f" "exo~HD_189733_b" "exo~TOI-700_d" "exo~55_Cnc_e")
for ((i = 0; i < N; i++)); do
  part=""
  for ((k = i; k < ${#ALL[@]}; k += N)); do part="$part${part:++}${ALL[k]}"; done
  home="docs/evidence/_tmp/home/overlap_$i"; mkdir -p "$home"       # 저장 폴더를 같이 쓰면 서로의 여행을 지운다
  APPDATA="$(cygpath -aw "$home")" NAME="overlap_$i" tools/overlap_check.sh "$WORK" "$part" > "docs/evidence/_tmp/overlap_$i.txt" 2>&1 &
done
wait
bad=0
for ((i = 0; i < N; i++)); do
  grep -q "^끝남 0" "docs/evidence/_tmp/overlap_$i.txt" && grep -q "겹침 검사:" "docs/evidence/_tmp/overlap_$i.txt" || { echo "묶음 $i: 끝나지 않음"; bad=1; }
done
echo "세계 ${#ALL[@]}곳, $WORK"
for ((i = 0; i < N; i++)); do grep -E " m +[0-9]+번 " "docs/evidence/_tmp/overlap_$i.txt"; done | sort -k2,2rn
exit $bad
