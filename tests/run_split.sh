#!/usr/bin/env bash
# 헤드리스 테스트 전부를 묶음별로 나란히 돌린다(1분쯤).  사용: tests/run_split.sh [기록 폴더]
cd "$(dirname "$0")/.."
OUT="${1:-docs/evidence/_tmp/suites}"
mkdir -p "$OUT"
export OUT
one() { n=$1; shift; tests/run_one.sh "$@" > "$OUT/$n.log" 2>&1; }
one files core integration playthrough envelope &
one moves moves &
one games games &
one link link duel together ranks &
one world starroad surface scenery screens &
one rules catalog navigation drift colony autonomy bond outing yard &
one words alien content exo dances &
one tongue tongue &
one sound sound opening &
wait
pass=0; fail=0; bad=0
for n in files moves games link world rules words tongue sound; do
  line=$(grep "^통과" "$OUT/$n.log")
  if [ -z "$line" ]; then echo "$n: 끝나지 않음"; bad=1; continue; fi
  pass=$((pass + $(echo "$line" | grep -o "[0-9]*" | sed -n 1p)))
  fail=$((fail + $(echo "$line" | grep -o "[0-9]*" | sed -n 2p)))
  grep "✗" "$OUT/$n.log"
  # 스크립트 오류는 실패 수에 잡히지 않으므로 따로 본다
  if grep -m 3 "SCRIPT ERROR" "$OUT/$n.log"; then bad=1; fi
done
echo "통과 $pass · 실패 $fail"
[ "$fail" -eq 0 ] && [ "$bad" -eq 0 ]
