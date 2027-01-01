#!/usr/bin/env bash
# 처음부터 끝까지 검사를 다섯 창으로 나눠 나란히 돌린다(5분쯤).  사용: tools/smoke_split.sh [이름]
#   TOUCH, SIZE, TONGUE, EXE 는 tools/smoke.sh 와 같다. 결과: docs/evidence/_tmp/sm_<이름>_<번호>/
#   첫 묶음은 새 게임부터 차례로 이어지는 단계라 나누지 않는다. 나머지는 저마다 자리를 옮겨 시작하므로 떼어도 된다.
cd "$(dirname "$0")/.." || exit 1
NAME_="${1:-pc}"; TMP_=docs/evidence/_tmp
n=0
for part in net,earth,chart,fly,deliver,gaze,dance,hidden,outing,yard,base,album,save rocket,birth,halfway,drift,trip,fees exo,rack,relay,far,pads,light home,road,lost,mine,lines,dig,guest,stand,gate,post,watch,hear,tonight,sought,land,opening inside,follow,hall,early,inn inns hole,desk tour; do
	n=$((n + 1))
	while [ "$(jobs -rp | wc -l)" -ge "${JOBS:-5}" ]; do sleep 1; done      # 컴퓨터가 붐비면 JOBS=2 처럼 한꺼번에 띄우는 창을 줄인다
	home="$TMP_/home/${NAME_}_$n"; mkdir -p "$home"          # 창마다 저장을 따로 둔다. 함께 쓰면 서로 덮어쓴다
	( APPDATA="$(cygpath -aw "$home")" NAME="sm_${NAME_}_$n" ONLY="$part" LIMIT="${LIMIT:-600}" tools/smoke.sh > "$TMP_/sm_${NAME_}_$n.out" 2>&1 ) &
done
wait
bad=0
for k in $(seq 1 $n); do
	grep -E "^통과|^실패|SCRIPT ERROR" "$TMP_/sm_${NAME_}_$k.out"
	grep -q "^끝남 0" "$TMP_/sm_${NAME_}_$k.out" || bad=1
done
[ $bad -eq 0 ] && echo "처음부터 끝까지 통과" || echo "실패가 있다"
exit $bad
