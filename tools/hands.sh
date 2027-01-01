#!/usr/bin/env bash
# 손으로 해 보기. 사용: tools/hands.sh start | "<누를 것>" | stop   (말은 src/dev/hands.gd 첫머리에 있다)
# 그림은 docs/evidence/_tmp/hands/<차례>.jpg
# TOUCH=phone SIZE=2400x1080 tools/hands.sh start 뒤에는 tools/hands.sh "tap=300,500"처럼 화폭 좌표로 누른다.
GODOT="${GODOT:-/c/dev/_tools/godot/4.7.2/Godot_v4.7.2-stable_win64_console.exe}"
QUIET=(--audio-driver Dummy); [ -n "${SOUND:-}" ] && QUIET=()      # 검사하는 동안 소리를 내지 않는다. 들으려면 SOUND=1
cd "$(dirname "$0")/.." || exit 1
OUT="docs/evidence/_tmp/hands"
mkdir -p "$OUT"
if [ "$1" = start ]; then
	find "$OUT" -maxdepth 1 -name '[0-9]*' -type f -delete
	echo 0 > "$OUT/turn"
	timeout "${LIMIT:-7200}" "$GODOT" "${QUIET[@]}" ${ENGINE:-} --path . --resolution "${SIZE:-1280x720}" --fixed-fps 60 --disable-vsync -- "--hands=$(pwd -W)/$OUT" ${DEMO:+--demo} "--tongue=${TONGUE:-ko}" ${TOUCH:+"--touch=$TOUCH"} ${SIZE:+"--size=$SIZE"} > "$OUT/log.txt" 2>&1 &
	turn=0
else
	turn=$(( $(cat "$OUT/turn") + 1 ))
	echo $turn > "$OUT/turn"
	name=$(printf "%04d" $turn)
	printf '%s' "$1" > "$OUT/$name.part" && mv "$OUT/$name.part" "$OUT/$name.txt"
	[ "$1" = stop ] && { echo 끔; exit 0; }
fi
name=$(printf "%04d" $turn)
for _ in $(seq 1 1100); do
	[ -s "$OUT/$name.done" ] && break
	sleep 0.1
done
if [ ! -s "$OUT/$name.done" ] || [ ! -s "$OUT/$name.jpg" ]; then
	echo "대답이나 그림이 없음: $name"
	tail -8 "$OUT/log.txt"
	exit 5
fi
cat "$OUT/$name.done"
echo "  $OUT/$name.jpg"
if grep -qE "SCRIPT ERROR|SHADER ERROR|^ERROR" "$OUT/log.txt"; then
	grep -E "SCRIPT ERROR|SHADER ERROR|^ERROR" "$OUT/log.txt" | sort | uniq -c | head -5
	exit 2
fi
