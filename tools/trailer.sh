#!/usr/bin/env bash
# 상점 예고편 50초 만들기.  tools/trailer.sh [말]     결과: build/film/trailer_<말>.mp4   (기본 ko)
#   tools/trailer.sh look [장면,…]    녹화하지 않고 장면마다 네 장씩 찍어 본다: docs/evidence/_tmp/trailer/
#   tools/trailer.sh post [파일 이름]   별도로 달 배달 5초만 찍는다. build/film/DearUniverse_night_5s.mp4 (무음)
# 장면 열둘을 네 창씩 함께 찍은 다음(소리는 파일에만 담긴다) tools/music/trailer.py 가 구운 음악에 맞춰 이어 붙인다. ONLY="hand gaze" 로 고른 장면만 다시 찍는다.
GODOT="${GODOT:-/c/dev/_tools/godot/4.7.2/Godot_v4.7.2-stable_win64_console.exe}"
cd "$(dirname "$0")/.." || exit 1
ALL="run words hand jump mars io titan mail race gaze title"
SIZE="${SIZE:-1920x1080}"; JOBS="${JOBS:-4}"
export GODOT SIZE
if [ "${1:-}" = post ]; then
	# 긴 예고편의 순서와 소리, 원래 창 크기 설정을 건드리지 않는다.
	set -eu -o pipefail
	name="${2:-DearUniverse_night_5s}"
	[[ "$name" =~ ^[[:alnum:]_-]+$ ]] || { echo "확장자를 뺀 파일 이름을 적어 주세요."; exit 1; }
	dest="build/film/$name.mp4"
	[ ! -e "$dest" ] || { echo "$dest 파일이 있어요. 다른 이름을 적어 주세요."; exit 1; }
	mkdir -p build/film docs/evidence/_tmp
	one=$(mktemp -d docs/evidence/_tmp/post.XXXXXXXX)
	mkdir "$one/save"
	echo "촬영 기록 $one"
	here=$(cygpath -am "$one")
	APPDATA=$(cygpath -aw "$one/save")
	export APPDATA
	timeout "${LIMIT:-520}" "$GODOT" --path . --audio-driver Dummy --resolution 1280x720 --disable-vsync \
		--fixed-fps 60 --write-movie "$here/post.avi" -- "--trailer=$here:post" --size=1280x720 --tongue=ko --seed=360 > "$one/post.log" 2>&1
	if grep -aE 'SCRIPT ERROR|SHADER ERROR|Failed to link|모형( 조각)?이 없습니다' "$one/post.log"; then exit 1; fi
	read -r from to < <(awk '/^컷 post /{print $3, $4 + 0}' "$one/post.log")
	(( to - from >= 300 )) || { echo "다섯 초를 다 찍지 못했어요."; exit 1; }
	# 마디 끝이 한 장 더 찍힐 수 있다. 시작 장부터 정확히 300장을 쓴다.
	timeout 240 ffmpeg -nostdin -v error -n -ss "$(awk -v f="$from" 'BEGIN{print f / 60}')" -i "$one/post.avi" \
		-frames:v 300 -an -vf scale=1280:720:flags=lanczos -c:v libx264 -threads 4 -preset medium -crf 16 -pix_fmt yuv420p -movflags +faststart "$dest"
	count=$(timeout 60 ffprobe -v error -count_frames -select_streams v:0 -show_entries stream=nb_read_frames -of csv=p=0 "$dest")
	[ "$count" = 300 ] || { echo "저장한 영상이 300장이 아니에요."; exit 1; }
	rm -f "$one/post.avi"
	echo "$dest (5초, 300장)"
	exit 0
fi
if [ "${1:-}" = look ]; then
	OUT="$(pwd -W)/docs/evidence/_tmp/trailer"; mkdir -p "$OUT"; export OUT
	one() {
		mkdir -p docs/evidence/_tmp/home/tr_$1
		APPDATA="$(cygpath -aw docs/evidence/_tmp/home/tr_$1)" timeout "${LIMIT:-90}" "$GODOT" --audio-driver Dummy --path . --resolution 1280x720 --disable-vsync --max-fps 60 -- "--trailer=$OUT:$1" --stills "--tongue=${TONGUE:-ko}" --size=1280x720 --seed="${SEED:-360}" > "$OUT/$1.log" 2>&1
		echo "$1 $(grep -c 'SCRIPT ERROR' "$OUT/$1.log") $(grep 컷 "$OUT/$1.log")"
	}
	export -f one
	PICK="${2:-}"; printf '%s\n' ${PICK//,/ } $([ -z "$PICK" ] && echo $ALL) | xargs -P "$JOBS" -I{} bash -c 'one {}'
	exit 0
fi
SAY="${1:-ko}"; FPS="${FPS:-60}"
OUT="$(pwd -W)/build/film/trailer_$SAY"; mkdir -p "$OUT"; touch "$OUT/../.gdignore"; export OUT SAY FPS
film() {
	mkdir -p docs/evidence/_tmp/home/tr_$1
	APPDATA="$(cygpath -aw docs/evidence/_tmp/home/tr_$1)" timeout "${LIMIT:-600}" "$GODOT" --path . --resolution "$SIZE" --write-movie "$OUT/$1.avi" --fixed-fps "$FPS" --disable-vsync -- "--trailer=$OUT:$1" "--tongue=$SAY" "--size=$SIZE" --seed="${SEED:-360}" > "$OUT/$1.log" 2>&1
	read -r _ _ from to < <(grep '^컷' "$OUT/$1.log")
	[ -n "$to" ] || { echo "$1: 찍지 못함"; return 1; }
	ffmpeg -v error -y -ss "$(awk "BEGIN{print $from/$FPS}")" -i "$OUT/$1.avi" -frames:v $((to - from)) -t "$(awk "BEGIN{print ($to-$from)/$FPS}")" -c:v libx264 -preset fast -crf 12 -pix_fmt yuv420p -c:a pcm_s16le "$OUT/$1.mov" && rm -f "${OUT:?}/$1.avi"
	echo "$1 $((to - from))장 $(grep -c 'SCRIPT ERROR' "$OUT/$1.log")"
}
export -f film
# 녹화하는 크기는 --resolution 이 아니라 프로젝트의 창 크기를 따른다. 찍는 동안만 덮어쓰는 파일을 둔다
printf 'display/window/size/window_width_override=%s\ndisplay/window/size/window_height_override=%s\n' "${SIZE%x*}" "${SIZE#*x}" > override.cfg
trap 'rm -f override.cfg' EXIT
printf '%s\n' ${ONLY:-$ALL} | xargs -P "$JOBS" -I{} bash -c 'film {}'
MUSIC="$(pwd -W)/build/film/trailer.ogg"
[ -f "$MUSIC" ] || { echo "먼저 python tools/music/trailer.py 로 음악을 굽습니다"; exit 1; }
for name in $ALL; do echo "file '$OUT/$name.mov'"; done > "$OUT/list.txt"
# 게임 소리는 음악 아래에 작게 깔고, 끝은 마지막 울림과 함께 어두워진다
ffmpeg -v error -y -f concat -safe 0 -i "$OUT/list.txt" -i "$MUSIC" -filter_complex "[0:v]fade=t=in:d=0.4,tpad=stop_mode=clone:stop_duration=2,fade=t=out:st=51:d=1[v];[0:a]volume=${FOLEY:-0.5},apad=pad_dur=2[a];[1:a]volume=3dB[m];[m][a]amix=inputs=2:duration=first:normalize=0,alimiter=limit=0.85:level=false,afade=t=out:st=51:d=1[s]" \
	-map "[v]" -map "[s]" -t 52 -c:v libx264 -preset slow -crf "${CRF:-17}" -pix_fmt yuv420p -r "$FPS" -movflags +faststart -c:a aac -b:a 192k -ar 48000 "$OUT.mp4"
ffprobe -v error -show_entries format=duration,size -of default=nw=1 "$OUT.mp4"
