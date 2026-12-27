#!/usr/bin/env bash
# 인터넷으로 같이 놀 때 쓰는 에픽 온라인 서비스 플러그인(EOSG 3.1.0, MIT)을 받아 addons 에 넣는다.
#   tools/epic/fetch.sh            정해 둔 판을 받고 지문을 맞춰 본 다음, 게임에 드는 것만 꺼낸다
#   ZIPS=<폴더> tools/epic/fetch.sh   이미 받아 둔 압축 파일을 쓴다
# 에픽의 라이브러리는 저장소에 넣지 않는다(공개 저장소라 다시 나눠 주는 셈이 된다). 없으면 '인터넷으로' 자리만 보이지 않고 게임은 그대로 열린다.
set -eu
cd "$(dirname "$0")/../.."
TAG=3.1.0
MARK=705827e9978e97994f90c3cf7cd3923047fa6a50
HERE=addons/epic-online-services-godot
ZIPS="${ZIPS:-build/epic}"
mkdir -p "$ZIPS"
one() {   # 이름 지문
	local file="$ZIPS/epic-online-services-godot-$1-$MARK.zip"
	[ -f "$file" ] || curl -fL --retry 3 -o "$file" "https://github.com/3ddelano/epic-online-services-godot/releases/download/$TAG/$(basename "$file")"
	echo "$2 *$file" | sha256sum -c - || { echo "지문이 달라요: $file"; exit 1; }
	unzip -q -o "$file" -d build/epic/open
}
rm -rf build/epic/open; mkdir -p build/epic/open
one windows 4059b3ae3f79ab3db425205dec127d8f0fbe09b568a6cb9fceb9e10a426db8b6
one android bf8ecfa2b79b1199a8ff31d60c1c2247df584906e1ebb77ebec29196bbe979a2
mkdir -p "$HERE"
FROM="build/epic/open/epic-online-services-godot/$HERE"
rm -f "$FROM"/bin/windows/*.pdb
cp -r "$FROM/bin" "$FROM/android" "$FROM/eosg.gdextension" "$FROM/android_export_plugin.gd" "$FROM/LICENSE.md" "$HERE/"
rm -rf build/epic/open
du -sh "$HERE"
echo "넣었어요. 처음 한 번은 'godot --headless --path . --import' 로 프로젝트를 읽혀 주세요."
