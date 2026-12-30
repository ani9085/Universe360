#!/usr/bin/env bash
# 플레이 영상 찍기: 오프닝부터 달의 첫 놀이까지.  사용: tools/film.sh [이름]   결과: build/film/<이름>.mp4
#   PART=story tools/film.sh story   뒤에 나오는 이야기(지워진 편지, 둘이서 한 통, 화성의 공방, 돌아온 봉투)
#   한 장씩 그려 담으므로 컴퓨터가 바빠도 끊기지 않고, 소리는 파일에만 담긴다. TONGUE=en 으로 다른 말.
GODOT="${GODOT:-/c/dev/_tools/godot/4.7.2/Godot_v4.7.2-stable_win64_console.exe}"
cd "$(dirname "$0")/.." || exit 1
NAME_="${1:-play}"; SIZE="${SIZE:-1600x900}"
OUT="$(pwd -W)/build/film"; mkdir -p "$OUT"; touch "$OUT/.gdignore"
timeout "${LIMIT:-1500}" "$GODOT" --path . --resolution "$SIZE" --write-movie "$OUT/$NAME_.avi" --fixed-fps 30 --disable-vsync -- "--film=$OUT" "--size=$SIZE" "--tongue=${TONGUE:-ko}" ${PART:+"--only=$PART"} > "$OUT/$NAME_.log" 2>&1
echo "끝남 $?"
grep -E "통과|실패|SCRIPT ERROR|^ERROR" "$OUT/$NAME_.log" | sort | uniq -c
# 앞의 0.9초는 첫 화면에서 오프닝으로 넘어가는 어두운 틈이다. 대본이 "컷 <장>" 을 적었으면 거기부터 담는다
FROM="$(awk '/^컷/ {print $2 / 30; exit}' "$OUT/$NAME_.log")"
ffmpeg -v error -y -ss "${FROM:-0.9}" -i "$OUT/$NAME_.avi" -vf "format=yuv420p" -af "volume=6dB,alimiter=limit=0.85:level=false" -c:v libx264 -preset medium -crf "${CRF:-22}" -r 30 -movflags +faststart -c:a aac -b:a 160k -ar 48000 "$OUT/$NAME_.mp4" && rm -f "${OUT:?}/${NAME_:?}.avi"
ffprobe -v error -show_entries format=duration,size -of default=nw=1 "$OUT/$NAME_.mp4"
