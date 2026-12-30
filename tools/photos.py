"""행성 카드에 넣을 진짜 사진을 내려받아 엽서 크기로 다듬는다.

    python tools/photos.py list     # 무엇을 어디서 받는지, 크기와 이용 조건 (내려받지 않는다)
    python tools/photos.py small    # 엽서 회전대에 꽂을 작은 사진을 assets/photos/small/ 에 굽는다. 이미 있는 사진만 쓰고 내려받지 않는다
    python tools/photos.py get      # 내려받아 assets/photos/ 에 넣는다. 사용자가 허락한 뒤에만 돌린다. 뒤에 이름을 적으면 그것만 다시 받는다

카드 글(words)과 찍은 이(credit)는 data/worlds/cards.json 의 photo 에 있다. 파일이 없으면 게임은 그린 그림을 쓰고 그림이라고 밝힌다.
"""
import io
import json
import os
import sys
import urllib.request

NASA = "https://images-assets.nasa.gov/image/%s/%s~%s.jpg"
HUBBLE = "https://cdn.esahubble.org/archives/images/screen/%s.jpg"
ESO = "https://cdn.eso.org/images/screen/%s.jpg"
FREE = "NASA 자료(미국 저작권 보호 대상이 아님, 출처를 밝힌다)"
BY = "CC BY 4.0"
SIZE = (1040, 624)          # 카드의 사진 칸 520×312 의 두 배
SMALL = 232                 # 엽서 회전대의 그림 칸. 큰 사진을 회전대를 펼 때마다 읽으면 한 장에 6~11 ms 씩 걸린다
OUT = "assets/photos"


def nasa(name, kind="medium"):
    return NASA % (name, name, kind)


# 카드: (파일, 주소, 소개 쪽, 이용 조건, 담는 법)  whole 은 통째로 담고 남는 곳을 까맣게 둔다, cover 는 칸을 가득 채운다
PHOTOS = {
    "sol.earth": ("earth", nasa("as17-148-22727"), "https://images.nasa.gov/details/as17-148-22727", FREE, "whole"),
    "sol.earth.moon": ("moon", nasa("PIA14011"), "https://science.nasa.gov/photojournal/nearside-spectacular/", FREE, "whole"),
    "sol.mercury": ("mercury", nasa("PIA11364"), "https://images.nasa.gov/details/PIA11364", FREE, "whole"),
    "sol.venus": ("venus", nasa("PIA23791", "orig"), "https://science.nasa.gov/photojournal/venus-from-mariner-10/", FREE, "whole"),
    "sol.mars": ("mars", nasa("PIA00407"), "https://science.nasa.gov/photojournal/global-color-views-of-mars/", FREE, "whole"),
    "sol.jupiter": ("jupiter", nasa("PIA02873", "orig"), "https://images.nasa.gov/details/PIA02873", FREE, "whole"),
    "sol.jupiter.io": ("io", nasa("PIA02308"), "https://science.nasa.gov/photojournal/global-image-of-io-true-color/", FREE, "whole"),
    "sol.jupiter.europa": ("europa", nasa("PIA19048"), "https://images.nasa.gov/details/PIA19048", FREE, "whole"),
    "sol.saturn": ("saturn", nasa("PIA06193", "large"), "https://images.nasa.gov/details/PIA06193", FREE, "whole"),
    "sol.saturn.titan": ("titan", nasa("PIA14602", "orig"), "https://science.nasa.gov/photojournal/hazy-orange-orb/", FREE, "whole"),
    "sol.uranus": ("uranus", nasa("PIA18182"), "https://science.nasa.gov/photojournal/uranus-as-seen-by-nasas-voyager-2/", FREE, "whole"),
    "sol.neptune": ("neptune", nasa("PIA01492"), "https://images.nasa.gov/details/PIA01492", FREE, "whole"),
    "sol.pluto": ("pluto", nasa("PIA19952"), "https://images.nasa.gov/details/PIA19952", FREE, "whole"),
    "proxima.b": ("proxima", HUBBLE % "potw1343a", "https://esahubble.org/images/potw1343a/", BY, "cover"),
    "sirius.isle": ("sirius", HUBBLE % "heic0516a", "https://esahubble.org/images/heic0516a/", BY, "cover"),
    "pleiades.isle": ("pleiades", HUBBLE % "opo0420a", "https://esahubble.org/images/opo0420a/", BY, "cover"),
    "andromeda.library": ("andromeda", HUBBLE % "heic1502a", "https://esahubble.org/images/heic1502a/", BY, "cover"),
    "betelgeuse.isle": ("betelgeuse", ESO % "potw1726a", "https://www.eso.org/public/images/potw1726a/", BY, "cover"),
    "sgra": ("sgra", ESO % "eso2208-eht-mwa", "https://www.eso.org/public/images/eso2208-eht-mwa/", BY, "cover"),
    "m87": ("m87", ESO % "eso1907a", "https://www.eso.org/public/images/eso1907a/", BY, "cover"),
}


# 사진 둘레의 빈 테두리를 잘라 낸다: 남길 네모 (왼쪽, 위, 오른쪽, 아래), 0~1
KEEP = {"pleiades": (0.030, 0.0, 0.970, 1.0)}


def ask(address, method):
    return urllib.request.urlopen(urllib.request.Request(address, method=method, headers={"User-Agent": "photo-tool/1.0"}), timeout=60)


def trim(picture, way, keep=None):
    """엽서 칸에 맞춘다. 천체의 비율은 그대로 둔다."""
    from PIL import Image
    picture = picture.convert("RGB")
    if keep:
        picture = picture.crop((round(picture.width * keep[0]), round(picture.height * keep[1]), round(picture.width * keep[2]), round(picture.height * keep[3])))
    ratios = (SIZE[0] / picture.width, SIZE[1] / picture.height)
    scale = max(ratios) if way == "cover" else min(ratios)
    picture = picture.resize((max(round(picture.width * scale), 1), max(round(picture.height * scale), 1)), Image.LANCZOS)
    board = Image.new("RGB", SIZE, (0, 0, 0))
    board.paste(picture, ((SIZE[0] - picture.width) // 2, (SIZE[1] - picture.height) // 2))
    return board


def shrink():
    """큰 사진의 가운데 네모를 엽서 크기로 줄인다."""
    from PIL import Image
    os.makedirs(os.path.join(OUT, "small"), exist_ok=True)
    total = 0
    for name, *_rest in PHOTOS.values():
        picture = Image.open(os.path.join(OUT, name + ".jpg")).convert("RGB")
        left = (picture.width - picture.height) // 2
        made = os.path.join(OUT, "small", name + ".jpg")
        picture.crop((left, 0, left + picture.height, picture.height)).resize((SMALL, SMALL), Image.LANCZOS).save(made, quality=88, optimize=True)
        total += os.path.getsize(made)
    print("작은 사진 %d장, %.2f MB" % (len(PHOTOS), total / 1e6))


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    cards = json.load(io.open("data/worlds/cards.json", encoding="utf-8"))["cards"]
    wrong = [key for key in PHOTOS if cards[key].get("photo", {}).get("file") != PHOTOS[key][0] + ".jpg"]
    assert not wrong, "cards.json 의 photo.file 과 다르다: %s" % wrong
    want = sys.argv[1] if len(sys.argv) > 1 else "list"
    only = sys.argv[2:]
    if want == "small":
        return shrink()
    total = 0
    if want == "get":
        from PIL import Image
        os.makedirs(OUT, exist_ok=True)
        rows = []
    for key, (name, address, page, terms, way) in PHOTOS.items():
        if want == "get":
            made = os.path.join(OUT, name + ".jpg")
            if not only or name in only:
                data = ask(address, "GET").read()
                trim(Image.open(io.BytesIO(data)), way, KEEP.get(name)).save(made, quality=88, optimize=True)
            total += os.path.getsize(made)
            rows.append("| %s.jpg | %s | %s | <%s> |" % (name, cards[key]["photo"]["credit"], terms, page))
            print(made, os.path.getsize(made))
        else:
            size = int(ask(address, "HEAD").headers.get("Content-Length", 0))
            total += size
            print("%-18s %7d  %s  [%s]  %s" % (key, size, address, terms, cards[key]["photo"]["credit"]))
    if want == "get":
        shrink()
        text = "# 행성 카드의 사진\n\n`python tools/photos.py get` 으로 받아 칸 크기에 맞게 줄이고, 남는 곳은 까맣게 채웠습니다. 플레이아데스 사진은 양옆의 빈 테두리를 잘랐습니다. 색은 손대지 않았습니다. `small/`에는 엽서 회전대에 꽂으려고 가운데를 네모로 잘라 줄인 것이 있습니다(`python tools/photos.py small`).\n허블과 ESO 사진의 이용 조건: <https://creativecommons.org/licenses/by/4.0/deed.ko>\n\n| 파일 | 찍은 이 | 이용 조건 | 소개 쪽 |\n|---|---|---|---|\n"
        io.open(os.path.join(OUT, "README.md"), "w", encoding="utf-8", newline="\n").write(text + "\n".join(rows) + "\n")
    print("모두 %d장, %.1f MB" % (len(PHOTOS), total / 1e6))


if __name__ == "__main__":
    main()
