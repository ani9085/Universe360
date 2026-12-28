"""예고편 음악 50초. 오프닝 곡(songs.py)의 가락을 스무 마디로 다시 엮는다. 한 마디가 2.5초라서 장면이 마디에 맞춰 바뀐다.

  python tools/music/trailer.py        build/film/trailer.ogg 를 만든다. 게임에는 담기지 않는다.
"""
import os

import bake
from songs import B, G, H, K, P, R, S, SONGS, T

BASE = SONGS["opening"]
FORM = {letter: layers for letter, layers in BASE["form"]}
SONGS["trailer"] = dict(BASE, chords=dict(BASE["chords"], **{"7": "1 4-2 5s-5", "8": "4-1/3 2-5 4-5"}), tunes=dict(BASE["tunes"], **{
    "7": "5..3.51'.....|6..5.64.....|5..6.72'.....",               # 둘이 함께 논다: 같은 부름을 두 악기가 주고받는다
    "8": "1'..6.1'3'.....|2'..1'.65.....|6..1'.67..5..",            # 나란히 앉아 별을 본다
}), form=[
    ("1", FORM["1"]),                                                # 0초 달 위를 달린다
    ("2", FORM["2"]),                                                # 7.5초 봉투를 건네고, 첫 낱말을 안다
    ("3", FORM["3"]),                                                # 15초 달에서 멀리 뛴다
    ("4", FORM["4"]),                                                # 22.5초 화성, 이오, 타이탄이 한 마디씩
    ("7", [T("clarinet", 72, loud=0.6), H("oboe", 72, loud=0.5), T("pizz", 72, trim=-5), G("horn", 57, loud=0.5), R("guitar", "0..x.x0..x.x", 48), P("cellos+violas", 57, loud=0.36), B("basses", "r.....f.....", 31, loud=0.5), S("glock", "4..3..4..3..", 84, loud=0.4), K(rim="x.,o.,x.,o.,", tomlo="x.....o.....", hat="...o.....o..")]),
    ("8", FORM["5"]),                                                # 37.5초 별 보기
    ("6", FORM["6"]),                                                # 45초 봉투가 닫히고 제목
])

if __name__ == "__main__":
    print("\n".join(bake.clashes("trailer")) or "화음과 부딪치는 센 박 없음")
    bake.OUT = os.path.join(bake.ROOT, "build", "film")
    print(bake.bake("trailer")[1:])
