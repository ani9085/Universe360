"""집배원 여섯과 함께 쓰는 물건(모자·가방·목도리·유리 헬멧·눈·입). 키는 모두 2 안팎."""
import numpy as np

from sdf import *

RED, REDD = '#cf3b2e', '#a92c21'
CREAM, INK, BLUE = '#f6eedd', '#22304d', '#2f66a8'
MUSTARD, BRASS = '#e9ad35', '#d9a441'
BLUSH = '#ee8f80'


def part(f, **kw):
    return dict(f=f, **kw)


def rig(**kw):
    return kw


# ── 함께 쓰는 물건 ──

def gear():
    cap_ = Field(0.004)
    dome = inter(ell((0, 0.0, 0), (0.44, 0.34, 0.44)), above(0.0), k=0.03)
    cap_.add(dome, RED, 0)
    cap_.add(cyl((0, 0.03, 0), 0.445, 0.055, 0.03), REDD, 0.012, 0.004)
    cap_.add(rot(inter(ell((0, 0.03, -0.38), (0.30, 0.035, 0.25)), side('z', -0.26), k=0.02), (12, 0, 0), (0, 0.03, -0.35)), INK, 0.015, 0.004)
    cap_.add(cyl((0, 0.17, -0.375), 0.085, 0.03, 0.015, axis='z'), BRASS, 0.01, 0.003)
    cap_.add(sphere((0, 0.17, -0.40), 0.04), '#f7d88a', 0.01, 0.004)

    bag = Field(0.005)
    bag.add(box((0, 0, 0), (0.25, 0.19, 0.095), 0.055), '#b5673a', 0)
    bag.add(inter(box((0, 0.045, -0.035), (0.262, 0.155, 0.095), 0.05), lambda p: -0.1 - p[:, 1] - 0.25 * np.abs(p[:, 0]) * -1.0), '#cf8248', 0.006, 0.003)
    bag.add(cyl((0, -0.065, -0.135), 0.036, 0.022, 0.012, axis='z'), BRASS, 0.004, 0.002)
    # 삐져나온 편지
    bag.add(rot(box((-0.07, 0.2, 0.01), (0.12, 0.09, 0.016), 0.01), (0, 0, 9), (-0.07, 0.2, 0)), '#fbf7ec', 0.004, 0.002)
    bag.add(rot(box((0.08, 0.19, 0.04), (0.11, 0.08, 0.014), 0.01), (0, 0, -12), (0.08, 0.19, 0)), '#dcebf4', 0.004, 0.002)

    scarf = Field(0.004)
    scarf.add(torus((0, 0, 0), 0.30, 0.095, sq=(1, 0.95)), CREAM, 0)
    a = lambda p: np.arctan2(p[:, 0], -p[:, 2])
    stripe = lambda off: (lambda p: np.abs(((a(p) * 2.2 + p[:, 1] * 3.0 + off) % 2.0) - 1.0) - 0.26)
    scarf.paint(stripe(0.0), RED, 0.05)
    scarf.paint(stripe(1.0), BLUE, 0.05)

    tail = Field(0.004)
    tail.add(rot(box((0, -0.19, 0), (0.095, 0.2, 0.03), 0.028), (8, 0, 0)), CREAM, 0)
    for i, c in enumerate((RED, BLUE, RED)):
        tail.paint(rot(box((0, -0.10 - i * 0.115, 0), (0.2, 0.028, 0.2), 0.0), (0, 0, 24), (0, -0.10 - i * 0.115, 0)), c, 0.008)

    bubble = Field(0)
    bubble.add(sphere((0, 0, 0), 1.0), '#ffffff', 0)
    collar = Field(0.003)
    collar.add(torus((0, 0, 0), 1.0, 0.115), '#dfe6ea', 0)
    collar.paint(torus((0, 0.02, 0), 1.12, 0.05), RED, 0.02)

    letter = Field(0.002)                                                                    # 봉투(가슴 주머니·손에 든 편지)
    letter.add(box((0, 0, 0), (0.5, 0.34, 0.07), 0.05), '#fbf8ee', 0)
    flap = lambda g: slab(poly2([(-0.5 - g, 0.35), (0, -0.06 - g), (0.5 + g, 0.35)]), (0, 0, -0.06), 0.03, 0.01)
    letter.add(flap(0.0), '#e6f0f6', 0.006, 0.002)
    for i in range(12):
        x = -0.46 + i * 0.0836
        letter.paint(rot(box((x, -0.305, -0.05), (0.024, 0.06, 0.05), 0.0), (0, 0, -24), (x, -0.305, 0)), RED if i % 2 else BLUE, 0.004)
    letter.add(cyl((0, -0.055, -0.095), 0.075, 0.022, 0.015, axis='z'), RED, 0.006, 0.002)

    eye = Field(0)
    eye.add(ell((0, 0, 0), (0.8, 1.0, 0.55)), '#1c1a22', 0)
    eye.paint(sphere((0.28, 0.42, -0.42), 0.27), '#ffffff', 0.05)
    eye.paint(sphere((-0.26, -0.40, -0.40), 0.14), '#b9c4d8', 0.05, 0.8)

    iris = Field(0)
    iris.add(ell((0, 0, 0), (0.92, 1.0, 0.5)), '#e9e27c', 0)
    iris.paint(ell((0, 0, -0.45), (0.92, 1.0, 0.5)), '#cfd455', 0.1, 0.5)
    iris.paint(ell((0, -0.02, -0.45), (0.56, 0.74, 0.5)), '#1b1d26', 0.05)
    iris.paint(sphere((0.26, 0.38, -0.42), 0.25), '#ffffff', 0.05)

    lamp = Field(0)
    lamp.add(ell((0, 0, 0), (0.8, 1.0, 0.4)), '#ffe08a', 0)
    lamp.paint(sphere((0.24, 0.4, -0.3), 0.24), '#ffffff', 0.08)

    def arc(r, a0, a1, w, y=0.0, n=9):
        t = np.radians(np.linspace(a0, a1, n))
        return chain([(r * np.cos(x), r * np.sin(x) + y, 0) for x in t], [w] * n)
    line = '#54342e'
    smile = Field(0).add(arc(0.62, 205, 335, 0.085, 0.42), line, 0)
    smirk = Field(0).add(bend([(0.50, 0.02, 0), (0.22, -0.20, 0), (-0.12, -0.20, 0), (-0.44, 0.02, 0), (-0.62, 0.26, 0)], [0.07, 0.085, 0.09, 0.085, 0.07]), line, 0)      # 한쪽만 올라간 입꼬리(모아)
    pout = Field(0).add(union(ell((0.02, 0.10, 0), (0.17, 0.12, 0.10)), ell((0.02, -0.10, 0), (0.15, 0.11, 0.10)), k=0.03), line, 0)      # 시치미 떼며 오므린 입
    tongue = Field(0).add(arc(0.62, 205, 335, 0.085, 0.42), line, 0)      # 메롱
    tongue.add(union(ell((-0.14, -0.40, -0.05), (0.21, 0.26, 0.09)), box((-0.14, -0.24, -0.04), (0.20, 0.10, 0.07), 0.05), k=0.04), '#ee7f83', 0.004)
    tongue.paint(box((-0.14, -0.36, -0.12), (0.012, 0.16, 0.08), 0.0), '#c95a63', 0.02)
    cat = Field(0).add(union(move(arc(0.36, 190, 350, 0.075, 0.2, 7), (-0.36, 0, 0)), move(arc(0.36, 190, 350, 0.075, 0.2, 7), (0.36, 0, 0)), k=0.03), line, 0)
    oh = Field(0).add(ell((0, 0, 0), (0.26, 0.32, 0.12)), '#7c352f', 0)
    open_ = Field(0)
    open_.add(inter(ell((0, 0.12, 0), (0.56, 0.62, 0.16)), below(0.14), k=0.09), '#7c2f2c', 0)
    open_.paint(ell((0, -0.44, -0.1), (0.36, 0.26, 0.4)), '#ee8d83', 0.03)
    sad = Field(0).add(arc(0.62, 30, 150, 0.085, -0.5), line, 0)

    # 표정: 눈을 통째로 갈아 끼운다. 크기는 눈(가로 0.8, 세로 1)에 맞춘 것이고, 앞면은 -Z.
    ink = '#1c1a22'
    front = lambda shape, z=-0.30: move(shape, (0, 0, z))
    joy = Field(0).add(front(arc(0.92, 22, 158, 0.25, -0.46)), ink, 0)                        # ^ 웃는 눈
    sly = Field(0)                                                                           # 반쯤 감고 히죽 웃는 눈
    sly.add(minus(inter(ell((0, 0, 0), (0.92, 1.0, 0.55)), below(0.34), k=0.04), sphere((0, -1.62, -0.2), 1.12), 0.05), ink, 0)      # 볼이 밀어 올린 아래 눈꺼풀
    sly.add(front(chain([(-0.98, 0.20, 0), (-0.45, 0.42, 0), (0.0, 0.48, 0), (0.45, 0.42, 0), (0.98, 0.20, 0)], [0.10, 0.15, 0.16, 0.15, 0.10]), -0.26), ink, 0)
    sly.paint(sphere((0.26, 0.10, -0.46), 0.18), '#ffffff', 0.05)
    aside = Field(0)                                                                         # 옆으로 굴린 눈
    aside.add(ell((0, 0, 0), (0.98, 1.0, 0.50)), '#fffdf6', 0)
    aside.add(front(chain([(-0.92, 0.52, 0), (0.0, 0.94, 0), (0.92, 0.52, 0)], [0.10, 0.13, 0.10]), -0.20), ink, 0)
    aside.paint(ell((-0.40, -0.02, -0.42), (0.52, 0.74, 0.5)), ink, 0.04)
    aside.paint(sphere((-0.26, 0.26, -0.48), 0.17), '#ffffff', 0.05)
    shut = Field(0).add(front(arc(0.92, 202, 338, 0.22, 0.50)), ink, 0)                       # 스르르 감은 눈
    tight = Field(0).add(front(chain([(0.78, 0.62, 0), (0.1, 0.32, 0), (-0.66, 0.0, 0), (0.1, -0.32, 0), (0.78, -0.62, 0)], [0.23] * 5)), ink, 0)      # > 질끈 감은 눈
    star_ = Field(0)
    star_.add(slab(star2(1.98, 1.08), (0, 0.02, -0.12), 0.22, 0.14), '#7a4a16', 0)          # 살빛이 비슷한 얼굴에서도 보이게 짙은 테
    star_.add(slab(star2(1.62, 0.86), (0, 0.02, -0.36), 0.26, 0.16), '#f9bd22', 0)
    star_.paint(sphere((-0.36, 0.42, -0.66), 0.28), '#fff6d2', 0.08)
    heart = Field(0)
    heart.add(slab(heart2(1.86), (0, -0.06, -0.12), 0.22, 0.14), '#8f2440', 0)
    heart.add(slab(heart2(1.54), (0, -0.04, -0.36), 0.28, 0.18), '#e9536f', 0)
    heart.paint(ell((-0.66, 0.58, -0.68), (0.26, 0.20, 0.3)), '#ffd9dc', 0.08)
    teary = Field(0)
    teary.add(ell((0, 0.04, 0), (0.92, 1.12, 0.55)), ink, 0)
    teary.paint(sphere((0.28, 0.52, -0.42), 0.34), '#ffffff', 0.05)
    teary.paint(sphere((-0.34, -0.06, -0.48), 0.17), '#ffffff', 0.05)
    teary.paint(ell((0.0, -0.72, -0.36), (0.66, 0.30, 0.4)), '#8fc7ea', 0.10)
    teary.add(ell((0.52, -1.02, -0.30), (0.26, 0.34, 0.22)), '#a9dbf5', 0.03, 0.04)
    blush = Field(0).add(ell((0, 0, 0), (1.0, 0.62, 0.20)), BLUSH, 0)

    # 머리 위에 뜨는 표시. 크기는 1 안팎
    note = Field(0)
    note.add(rot(ell((-0.36, -0.52, 0), (0.34, 0.25, 0.20)), (0, 0, 22), (-0.36, -0.52, 0)), BLUE, 0)
    note.add(cap((-0.07, -0.46, 0), (-0.07, 0.62, 0), 0.085), BLUE, 0.02)
    note.add(bend([(-0.07, 0.62, 0), (0.22, 0.42, 0), (0.42, 0.14, 0), (0.34, -0.10, 0)], [0.10, 0.13, 0.10, 0.05]), BLUE, 0.03)
    love = Field(0).add(slab(heart2(0.74), (0, 0, 0), 0.20, 0.14), '#e0506a', 0)
    love.paint(ell((-0.32, 0.30, -0.22), (0.15, 0.10, 0.2)), '#ffd9dc', 0.05)
    bang = Field(0)
    bang.add(cone((0, -0.10, 0), (0, 0.66, 0), 0.12, 0.22), RED, 0)
    bang.add(sphere((0, -0.58, 0), 0.19), RED, 0)
    ask = Field(0)
    ask.add(bend([(-0.36, 0.40, 0), (-0.22, 0.66, 0), (0.08, 0.72, 0), (0.33, 0.50, 0), (0.28, 0.20, 0), (0.04, 0.02, 0), (0.0, -0.20, 0)], [0.13] * 7), BLUE, 0)
    ask.add(sphere((0, -0.60, 0), 0.17), BLUE, 0)
    drop = Field(0)
    drop.add(ell((0, -0.20, 0), (0.36, 0.38, 0.28)), '#7fc4ea', 0)
    drop.add(cone((0, 0.02, 0), (0.05, 0.60, 0), 0.28, 0.03), '#7fc4ea', 0.10)
    drop.paint(ell((-0.15, -0.16, -0.26), (0.09, 0.16, 0.12)), '#ffffff', 0.04)
    zzz = Field(0)
    for x, y, r in ((-0.30, -0.42, 0.27), (0.30, 0.34, 0.40)):
        zzz.add(chain([(x - r, y + r, 0), (x + r, y + r, 0), (x - r, y - r, 0), (x + r, y - r, 0)], [0.075 + r * 0.06] * 4), '#6f9fd6', 0)
    spark = Field(0)
    spark.add(slab(star2(0.78, 0.26, 4), (0, 0, 0), 0.17, 0.10), '#f6b81f', 0)

    c = 0.026
    return dict(parts=dict(
        eye_joy=part(joy, cell=0.075, ext=1.5, mat='gloss'), eye_shut=part(shut, cell=0.075, ext=1.5, mat='gloss'), eye_tight=part(tight, cell=0.075, ext=1.5, mat='gloss'),
        eye_star=part(star_, cell=0.085, ext=2.3, mat='gloss'), eye_heart=part(heart, cell=0.085, ext=2.3, mat='gloss'), eye_teary=part(teary, cell=0.075, ext=1.7, mat='gloss'),
        eye_sly=part(sly, cell=0.075, ext=1.5, mat='gloss'), eye_aside=part(aside, cell=0.075, ext=1.5, mat='gloss'),
        smirk=part(smirk, cell=0.045, ext=1.0, ao=0.02), pout=part(pout, cell=0.045, ext=0.6, ao=0.02), tongue=part(tongue, cell=0.045, ext=1.0, ao=0.02),
        blush=part(blush, cell=0.09, ext=1.3, ao=0.02),
        mark_note=part(note, cell=0.06, ext=1.2, ao=0.05), mark_heart=part(love, cell=0.06, ext=1.2, ao=0.05), mark_bang=part(bang, cell=0.06, ext=1.2, ao=0.05),
        mark_ask=part(ask, cell=0.06, ext=1.2, ao=0.05), mark_drop=part(drop, cell=0.06, ext=1.1, ao=0.03), mark_zzz=part(zzz, cell=0.055, ext=1.2, ao=0.03),
        mark_spark=part(spark, cell=0.06, ext=1.2, ao=0.05),
        cap=part(cap_, cell=0.02, ext=0.8, ao=0.12), bag=part(bag, cell=0.016, ext=0.6, ao=0.09),
        letter=part(letter, cell=0.02, ext=0.8, ao=0.08), scarf=part(scarf, cell=0.02, ext=0.7, ao=0.1), scarf_tail=part(tail, cell=0.016, ext=0.6, ao=0.06),
        bubble=part(bubble, cell=0.09, ext=1.4, mat='glass'), collar=part(collar, cell=0.05, ext=1.5, ao=0.1),
        eye=part(eye, cell=0.07, ext=1.4, mat='gloss'), eye_iris=part(iris, cell=0.07, ext=1.4, mat='gloss'),
        eye_lamp=part(lamp, cell=0.08, ext=1.4, mat='glow'),
        smile=part(smile, cell=0.045, ext=1.0, ao=0.02), cat=part(cat, cell=0.045, ext=1.1, ao=0.02), oh=part(oh, cell=0.05, ext=0.7, ao=0.02),
        open=part(open_, cell=0.045, ext=0.9, ao=0.02), sad=part(sad, cell=0.045, ext=1.0, ao=0.02)))


# ── 꼬물: 물곰 ──

def kkomul():
    skin, light, crease = '#a9cd97', '#f1efd2', '#7fae7d'
    b = Field(0.008)
    b.add(ell((0, 0.50, 0.03), (0.50, 0.36, 0.45)), skin, 0)
    b.add(ell((0, 0.78, 0.0), (0.47, 0.30, 0.42)), skin, 0.07)
    b.add(ell((0, 0.99, -0.01), (0.41, 0.26, 0.37)), skin, 0.07)
    for y, r in ((0.655, 0.505), (0.895, 0.455)):
        b.paint(torus((0, y, 0.01), r - 0.02, 0.035, sq=(1, 0.9)), crease, 0.05, 0.55)
    b.paint(ell((0, 0.66, -0.36), (0.31, 0.42, 0.2)), light, 0.10, 0.85)
    for x, y, z in ((0.335, 0.80, -0.235), (0.365, 0.575, -0.215)):       # 배 옆의 짧은 다리 두 쌍
        b.add(cone((x, y, z), (x + 0.07, y - 0.035, z - 0.135), 0.095, 0.075), skin, 0.05, mir=True)
        for i in (-1, 0, 1):
            b.add(sphere((x + 0.082 + i * 0.038, y - 0.052 - abs(i) * -0.012, z - 0.197), 0.024), '#8a5a42', 0.014, 0.004, mir=True)
    b.add(ell((0, 0.38, 0.45), (0.12, 0.09, 0.12)), skin, 0.08)          # 꼬리 같은 엉덩이

    h = Field(0.008)
    h.add(ell((0, 1.42, -0.02), (0.555, 0.485, 0.50)), skin, 0)
    h.add(cone((0, 1.31, -0.40), (0, 1.285, -0.60), 0.215, 0.16), '#dfe6bf', 0.10, 0.12)
    h.cut(ell((0, 1.285, -0.745), (0.085, 0.085, 0.07)), 0.03, '#a85c4e')
    h.add(torus((0, 1.285, -0.70), 0.088, 0.034, axis='z'), '#eef0d0', 0.02, 0.01)
    h.paint(ell((0.345, 1.30, -0.38), (0.10, 0.065, 0.14)), '#f0a08c', 0.06, 0.8, mir=True)
    h.paint(ell((0, 1.95, 0.1), (0.5, 0.2, 0.45)), crease, 0.2, 0.35)
    for x, z in ((0.17, 0.34), (0.32, 0.22)):
        h.paint(sphere((x, 1.62, z), 0.055), crease, 0.03, 0.6, mir=True)

    arm = Field(0.005)
    arm.add(cone((0.37, 1.04, -0.02), (0.60, 0.86, -0.14), 0.125, 0.105), skin, 0)
    for i in (-1, 0, 1):
        arm.add(cone((0.655 + i * 0.03, 0.80 + abs(i) * 0.012, -0.185 + i * 0.03), (0.675 + i * 0.04, 0.755 + abs(i) * 0.012, -0.205 + i * 0.04), 0.03, 0.018), '#8a5a42', 0.012, 0.004)
    leg = Field(0.005)
    leg.add(cone((0.22, 0.30, 0.0), (0.24, 0.10, -0.03), 0.165, 0.145), skin, 0)
    leg.cut(below(0.0), 0.02)
    for i in (-1, 0, 1):
        leg.add(cone((0.24 + i * 0.075, 0.05, -0.155), (0.24 + i * 0.085, 0.032, -0.205), 0.035, 0.022), '#8a5a42', 0.012, 0.004)
    return dict(parts=dict(body=part(b, pivot=(0, 0.42, 0)), head=part(h, pivot=(0, 1.12, 0), cell=0.03),
                           arm=part(arm, pivot=(0.38, 1.02, -0.02), cell=0.026), leg=part(leg, pivot=(0.22, 0.32, 0), cell=0.028)),
                rig=rig(eyes=[[0.225, 1.45, -0.468, 0.07, 'eye']], mouth=None, cap=[0, 1.80, 0.02, 0.80, -6, 7],
                        scarf=[0, 1.135, -0.01, 1.27], bag=[-0.47, 0.60, -0.10, 0.86, 62], height=1.98))


# ── 하루: 아이 ──

def haru():
    skin, hair, suit = '#f8d2b2', '#4b2f28', '#f7efdf'
    b = Field(0.007)
    b.add(ell((0, 0.60, 0.0), (0.40, 0.33, 0.34)), suit, 0)
    b.add(ell((0, 0.86, 0.0), (0.33, 0.25, 0.29)), suit, 0.10)
    b.paint(torus((0, 0.70, 0), 0.385, 0.028, sq=(1, 0.86)), '#e2d3ba', 0.02, 0.8)
    b.add(box((0, 0.70, 0.36), (0.235, 0.255, 0.13), 0.10), RED, 0.02, 0.006)      # 우편함 배낭
    b.add(inter(cyl((0, 0.90, 0.36), 0.235, 0.13, 0.05, axis='z'), above(0.86)), RED, 0.02, 0.01)
    b.paint(box((0, 0.90, 0.52), (0.14, 0.022, 0.05), 0.01), '#5e1b15', 0.008)
    b.add(cyl((0.265, 0.92, 0.36), 0.022, 0.15, 0.01), BRASS, 0.01, 0.004)
    b.add(box((0.265, 1.05, 0.31), (0.018, 0.05, 0.085), 0.012), MUSTARD, 0.008, 0.004)

    h = Field(0.006)
    h.add(ell((0, 1.42, -0.01), (0.50, 0.475, 0.455)), skin, 0)
    # 바가지 머리: 얼굴 자리를 파내고, 앞머리 끝은 물결 모양으로 남긴다
    face = union(ell((0, 1.24, -0.52), (0.40, 0.30, 0.50)), *[sphere((x, y, -0.50), 0.135) for x, y in ((-0.235, 1.43), (0.0, 1.465), (0.235, 1.43))], k=0.03)
    bowl = minus(ell((0, 1.46, 0.03), (0.548, 0.520, 0.512)), union(face, below(1.13), k=0.06), 0.03)
    h.add(bowl, hair, 0.02, 0.006)
    for a_ in (-0.36, -0.12, 0.12, 0.36):                                                       # 결(머리카락 위에만)
        h.paint(lambda p, a_=a_: np.maximum(np.abs(p[:, 0] - a_ * (1.0 - 0.6 * np.clip(p[:, 1] - 1.45, 0, 1) / 0.55)) - 0.008,
                                            np.maximum(1.60 - p[:, 1], 0.0)), '#3a231e', 0.03, 0.45)
    h.add(bend([(0.02, 1.93, 0.05), (0.07, 2.05, 0.04), (0.17, 2.08, 0.02)], [0.045, 0.035, 0.02]), hair, 0.05)
    h.add(sphere((0, 1.345, -0.47), 0.034), '#f2bf9b', 0.025)
    h.paint(ell((0.30, 1.30, -0.36), (0.10, 0.065, 0.15)), BLUSH, 0.06, 0.65, mir=True)
    h.add(ell((0.485, 1.38, 0.02), (0.05, 0.085, 0.06)), skin, 0.02, mir=True)

    arm = Field(0.005)
    arm.add(cone((0.31, 0.93, 0.0), (0.52, 0.71, -0.05), 0.115, 0.105), suit, 0)
    arm.add(rot(torus((0.525, 0.705, -0.05), 0.085, 0.034), (0, 0, 42), (0.525, 0.705, -0.05)), BLUE, 0.012, 0.005)
    arm.add(sphere((0.575, 0.645, -0.065), 0.105), BLUE, 0.02, 0.006)
    arm.add(sphere((0.515, 0.625, -0.135), 0.045), BLUE, 0.03)
    leg = Field(0.005)
    leg.add(cone((0.17, 0.40, 0.0), (0.18, 0.20, 0.0), 0.15, 0.125), suit, 0)
    leg.add(cone((0.185, 0.10, 0.03), (0.19, 0.095, -0.10), 0.125, 0.115), BLUE, 0.02, 0.006)
    leg.add(torus((0.18, 0.205, 0.0), 0.118, 0.032), '#4c86c6', 0.012, 0.005)
    leg.cut(below(0.0), 0.015)
    return dict(parts=dict(body=part(b, pivot=(0, 0.45, 0), cell=0.027), head=part(h, pivot=(0, 1.02, 0), cell=0.027),
                           arm=part(arm, pivot=(0.31, 0.93, 0), cell=0.024), leg=part(leg, pivot=(0.17, 0.40, 0), cell=0.026)),
                rig=rig(badge=[0, 0.665, -0.315, 0.25, 6], eyes=[[0.195, 1.385, -0.445, 0.066, 'eye']], mouth=[0, 1.225, -0.452, 0.115, 'smile', 8],
                        cap=[0, 1.795, 0.035, 0.92, -4, -6], scarf=[0, 1.035, 0.0, 1.02], bag=[-0.42, 0.56, -0.05, 0.86, 66],
                        bubble=[0, 1.47, 0.0, 0.74], height=2.0))


# ── 모아: 양갈래 머리 아이 ──

def moa():
    # 시안(PR 12)의 남보라 머리는 멀리서 하루와 헷갈려, 금발에 분홍 소품으로 바꾸었다
    skin, hair, line, brow, suit = '#f9d3bd', '#f3b548', '#cf8a2c', '#a8692a', '#f7efdf'
    glove, cuff, tie = '#ec7fa3', '#f8b4c8', '#e76a94'
    b = Field(0.007)
    b.add(ell((0, 0.60, 0.0), (0.40, 0.33, 0.34)), suit, 0)
    b.add(ell((0, 0.86, 0.0), (0.33, 0.25, 0.29)), suit, 0.10)
    b.add(box((0, 0.74, 0.35), (0.245, 0.265, 0.135), 0.11), RED, 0.02, 0.006)                 # 둥근 책가방
    b.add(box((0, 0.62, 0.475), (0.17, 0.115, 0.045), 0.045), REDD, 0.012, 0.006)
    b.add(bend([(-0.08, 0.985, 0.35), (-0.06, 1.045, 0.35), (0.06, 1.045, 0.35), (0.08, 0.985, 0.35)], [0.022] * 4), REDD, 0.01, 0.004)
    b.paint(box((0, 0.835, 0.49), (0.18, 0.012, 0.05), 0.01), '#7f1f17', 0.008)

    h = Field(0.006)
    h.add(ell((0, 1.42, -0.01), (0.50, 0.475, 0.455)), skin, 0)
    # 앞머리는 가지런히 자르고 가운데만 살짝 갈라진다. 뺨 옆머리는 귀를 덮고 턱 높이까지 내려온다
    face = union(ell((0, 1.235, -0.53), (0.405, 0.30, 0.50)), ell((0, 1.42, -0.56), (0.365, 0.165, 0.36)),
                 cone((0.095, 1.545, -0.49), (0.05, 1.70, -0.465), 0.088, 0.012), cone((-0.215, 1.525, -0.46), (-0.165, 1.675, -0.445), 0.080, 0.012), k=0.010)
    bowl = minus(ell((0, 1.455, 0.045), (0.556, 0.535, 0.532)), union(face, below(1.10), k=0.03), 0.018)
    h.add(bowl, hair, 0.012, 0.005)
    for a_ in (-0.40, -0.13, 0.13, 0.40):
        h.paint(lambda p, a_=a_: np.maximum(np.abs(p[:, 0] - a_ * (1.0 - 0.6 * np.clip(p[:, 1] - 1.45, 0, 1) / 0.55)) - 0.007,
                                            np.maximum(1.62 - p[:, 1], 0.0)), line, 0.03, 0.45)
    h.paint(ell((0.30, 1.275, -0.36), (0.115, 0.075, 0.15)), BLUSH, 0.06, 0.6, mir=True)
    h.add(chain([(-0.135, 1.492, -0.432), (-0.190, 1.522, -0.424), (-0.245, 1.540, -0.404)], [0.013, 0.019, 0.019]), brow, 0.004)       # 슬쩍 올린 한쪽 눈썹
    h.add(chain([(0.222, 1.432, -0.446), (0.262, 1.462, -0.420)], [0.014, 0.010]), '#1c1a22', 0.003)       # 반대쪽 눈꼬리

    tail = Field(0.006)                                                                       # 작은 달처럼 둥글게 묶은 머리
    tail.add(sphere((0.590, 1.125, 0.03), 0.152), hair, 0)
    tail.add(rot(torus((0.512, 1.243, 0.02), 0.098, 0.046), (0, 0, 38), (0.512, 1.243, 0.02)), tie, 0.012, 0.005)
    tail.paint(lambda p: np.maximum(np.abs(p[:, 2] - 0.03) - 0.006, np.maximum(1.13 - p[:, 1], 0.0)), line, 0.02, 0.35)

    arm = Field(0.005)
    arm.add(cone((0.31, 0.93, 0.0), (0.52, 0.71, -0.05), 0.115, 0.105), suit, 0)
    arm.add(sphere((0.565, 0.655, -0.062), 0.118), glove, 0.015, 0.006)
    arm.add(sphere((0.505, 0.635, -0.142), 0.046), glove, 0.03)
    leg = Field(0.005)
    leg.add(cone((0.17, 0.40, 0.0), (0.18, 0.20, 0.0), 0.15, 0.125), suit, 0)
    leg.add(cone((0.185, 0.10, 0.03), (0.19, 0.095, -0.10), 0.128, 0.118), glove, 0.02, 0.006)
    leg.add(torus((0.18, 0.205, 0.0), 0.118, 0.034), cuff, 0.012, 0.005)
    leg.cut(below(0.0), 0.015)
    return dict(parts=dict(body=part(b, pivot=(0, 0.45, 0), cell=0.027), head=part(h, pivot=(0, 1.02, 0), cell=0.025), ear=part(tail, pivot=(0.48, 1.29, 0.03), cell=0.024),
                           arm=part(arm, pivot=(0.31, 0.93, 0), cell=0.024), leg=part(leg, pivot=(0.17, 0.40, 0), cell=0.026)),
                rig=rig(badge=[0, 0.665, -0.315, 0.25, 6], eyes=[[0.185, 1.372, -0.448, 0.069, 'eye']], mouth=[0, 1.222, -0.452, 0.115, 'smirk', 8],
                        cap=[0.02, 1.825, 0.035, 0.94, -6, 9], scarf=[0, 1.035, 0.0, 1.02], bag=[-0.42, 0.56, -0.05, 0.86, 66],
                        bubble=[0, 1.44, 0.0, 0.83], height=2.02))


# ── 보리: 강아지 ──

def bori():
    fur, light, dark = '#e2ae6c', '#fdf3e0', '#b67b43'
    b = Field(0.009)
    b.add(ell((0, 0.58, 0.02), (0.40, 0.36, 0.36)), fur, 0)
    b.add(ell((0, 0.85, 0.0), (0.33, 0.24, 0.30)), fur, 0.10)
    b.paint(ell((0, 0.64, -0.34), (0.27, 0.36, 0.2)), light, 0.07)
    b.add(ell((0, 0.90, -0.22), (0.20, 0.15, 0.12)), light, 0.07, 0.03)

    h = Field(0.007)
    h.add(ell((0, 1.40, 0.0), (0.52, 0.45, 0.455)), fur, 0)
    h.add(ell((0.30, 1.27, -0.20), (0.21, 0.17, 0.20)), light, 0.08, 0.08, mir=True)
    h.add(ell((0, 1.255, -0.43), (0.205, 0.145, 0.19)), light, 0.07, 0.07)
    h.paint(ell((0, 1.66, -0.40), (0.075, 0.30, 0.25)), light, 0.05)
    h.paint(ell((0.215, 1.60, -0.40), (0.07, 0.045, 0.15)), light, 0.03, 0.95, mir=True)          # 눈썹 점
    h.add(ell((0, 1.315, -0.60), (0.072, 0.052, 0.045)), '#2a2226', 0.012, 0.004)
    h.paint(ell((0.36, 1.27, -0.36), (0.09, 0.055, 0.13)), BLUSH, 0.06, 0.55, mir=True)
    ear = lambda s: rot(ell((s * 0.50, 1.36, 0.04), (0.11, 0.285, 0.17)), (0, 0, s * 16), (s * 0.44, 1.60, 0.04))
    h.add(ear(1), dark, 0.05, 0.03)
    h.add(cone((-0.33, 1.66, 0.02), (-0.45, 1.93, 0.02), 0.17, 0.055), dark, 0.05, 0.03)                                  # 선 귀
    h.cut(ell((-0.405, 1.80, -0.125), (0.075, 0.135, 0.07)), 0.03, '#f0c9a4')

    arm = Field(0.006)
    arm.add(cone((0.30, 0.90, 0.0), (0.47, 0.66, -0.08), 0.12, 0.11), fur, 0)
    arm.paint(sphere((0.50, 0.61, -0.10), 0.15), light, 0.03)
    leg = Field(0.006)
    leg.add(cone((0.18, 0.36, 0.0), (0.19, 0.15, 0.0), 0.165, 0.13), fur, 0)
    leg.add(ell((0.195, 0.085, -0.055), (0.13, 0.09, 0.165)), light, 0.03, 0.02)
    leg.cut(below(0.0), 0.015)
    tail = Field(0.008)
    t = np.radians(np.linspace(-60, 250, 9))
    tail.add(chain([(0, 0.70 + 0.17 * np.sin(a), 0.47 - 0.15 * np.cos(a) + 0.02) for a in t], list(np.linspace(0.115, 0.07, 9))), fur, 0)
    tail.paint(ell((0, 0.68, 0.62), (0.2, 0.18, 0.14)), light, 0.08, 0.8)
    return dict(parts=dict(body=part(b, pivot=(0, 0.45, 0)), head=part(h, pivot=(0, 1.02, 0), cell=0.03),
                           arm=part(arm, pivot=(0.30, 0.90, 0), cell=0.027), leg=part(leg, pivot=(0.18, 0.36, 0), cell=0.027),
                           tail=part(tail, pivot=(0, 0.60, 0.36), cell=0.027)),
                rig=rig(eyes=[[0.205, 1.43, -0.420, 0.068, 'eye']], mouth=[0, 1.205, -0.605, 0.085, 'cat', 14], tail='wag',
                        cap=[0.02, 1.755, 0.02, 0.88, -4, -5], scarf=[0, 1.02, 0.0, 1.06], bag=[-0.41, 0.56, -0.06, 0.86, 66],
                        bubble=[0, 1.47, -0.02, 0.80], height=2.05))


# ── 나비: 고양이 ──

def nabi():
    fur, light = '#3b3c4a', '#fbf6ec'
    b = Field(0.006)
    b.add(ell((0, 0.57, 0.02), (0.355, 0.35, 0.33)), fur, 0)
    b.add(ell((0, 0.85, 0.0), (0.285, 0.24, 0.265)), fur, 0.10)
    b.paint(ell((0, 0.72, -0.30), (0.20, 0.38, 0.2)), light, 0.04)

    h = Field(0.006)
    h.add(ell((0, 1.38, 0.0), (0.535, 0.43, 0.445)), fur, 0)
    h.add(ell((0.30, 1.25, -0.16), (0.23, 0.17, 0.21)), fur, 0.08, mir=True)
    h.paint(union(ell((0, 1.16, -0.44), (0.30, 0.215, 0.26)), ell((0, 1.38, -0.46), (0.085, 0.34, 0.24)), k=0.08), light, 0.035)
    h.add(ell((0.075, 1.225, -0.435), (0.105, 0.078, 0.075)), light, 0.03, mir=True)
    h.add(slab(poly2([(-0.042, 0.02), (0.042, 0.02), (0, -0.03)]), (0, 1.283, -0.495), 0.022, 0.012), '#e58d86', 0.01, 0.004)
    ears = rot(cone((0.335, 1.66, 0.0), (0.42, 1.96, 0.01), 0.165, 0.035), (0, 0, 0))
    h.add(ears, fur, 0.05, mir=True)
    h.cut(ell((0.392, 1.80, -0.125), (0.075, 0.14, 0.075)), 0.02, '#e9a39a', mir=True)
    w = Field(0)                                                                             # 수염
    for y, rz in ((1.245, 9), (1.19, -5)):
        w.add(rot(cone((0.27, y, -0.415), (0.62, y, -0.36), 0.009, 0.004), (0, 0, rz), (0.27, y, -0.40)), '#fffaf0', 0, mir=True)

    arm = Field(0.005)
    arm.add(cone((0.26, 0.90, 0.0), (0.42, 0.65, -0.07), 0.10, 0.092), fur, 0)
    arm.paint(sphere((0.445, 0.61, -0.085), 0.13), light, 0.015)
    leg = Field(0.005)
    leg.add(cone((0.16, 0.36, 0.0), (0.165, 0.14, 0.0), 0.145, 0.11), fur, 0)
    leg.add(ell((0.17, 0.08, -0.05), (0.112, 0.083, 0.15)), light, 0.02, 0.012)
    leg.cut(below(0.0), 0.015)
    tail = Field(0.005)
    pts = [(0, 0.44, 0.30), (0, 0.42, 0.50), (0, 0.54, 0.67), (0, 0.76, 0.72), (0, 0.98, 0.68), (0, 1.14, 0.74), (0, 1.22, 0.86)]
    tail.add(chain(pts, [0.075, 0.075, 0.074, 0.073, 0.072, 0.07, 0.066]), fur, 0)
    tail.paint(sphere((0, 1.24, 0.86), 0.17), light, 0.02)
    return dict(parts=dict(body=part(b, pivot=(0, 0.45, 0), cell=0.03), head=part(h, pivot=(0, 1.02, 0), cell=0.026),
                           arm=part(arm, pivot=(0.26, 0.90, 0), cell=0.025), leg=part(leg, pivot=(0.16, 0.36, 0), cell=0.025),
                           tail=part(tail, pivot=(0, 0.44, 0.30), cell=0.027), whiskers=part(w, pivot=(0, 1.02, 0), cell=0.008, ext=0.7, center=(0, 1.2, -0.38), ao=0.01)),
                rig=rig(eyes=[[0.235, 1.425, -0.400, 0.098, 'eye_iris']], mouth=[0, 1.215, -0.512, 0.075, 'cat', 10], tail='sway',
                        on_head=['whiskers'], cap=[0, 1.735, 0.03, 0.80, -4, 6], scarf=[0, 1.01, 0.0, 0.96], bag=[-0.36, 0.56, -0.05, 0.82, 66],
                        bubble=[0, 1.47, -0.01, 0.82], height=2.0))


# ── 달그락: 로봇 ──

def dalgrak():
    shell_, panel, rust, dark = '#efe5cf', '#27324b', '#d9743c', '#5d6470'
    b = Field(0.003)
    b.add(box((0, 0.66, 0.0), (0.34, 0.27, 0.27), 0.12), shell_, 0)
    b.paint(box((0, 0.485, 0), (0.6, 0.05, 0.6), 0.0), rust, 0.008)
    b.add(cyl((0, 0.96, 0.0), 0.13, 0.07, 0.03), dark, 0.02, 0.006)
    for a in (-1, 1):
        b.add(sphere((a * 0.25, 0.865, -0.235), 0.026), '#b9a886', 0.006, 0.003)
    panel_ = rot(box((0, 0.98, 0.42), (0.52, 0.022, 0.20), 0.015), (-32, 0, 0), (0, 0.92, 0.30))    # 등에 진 태양 전지판
    b.add(panel_, '#d8d2c2', 0.006, 0.003)
    for i in range(4):
        for j in range(2):
            b.paint(rot(box((-0.375 + i * 0.25, 1.0, 0.33 + j * 0.18), (0.108, 0.05, 0.075), 0.01), (-32, 0, 0), (0, 0.92, 0.30)), '#2a4c86', 0.006)
    b.add(cyl((0, 0.86, 0.30), 0.045, 0.10, 0.02), dark, 0.02, 0.006)

    h = Field(0.003)
    h.add(box((0, 1.38, 0.0), (0.47, 0.33, 0.33), 0.17), shell_, 0)
    h.add(inter(box((0, 1.37, -0.09), (0.40, 0.245, 0.285), 0.13), side('z', -0.20)), panel, 0.012, 0.004)
    h.add(cyl((0.485, 1.38, 0.0), 0.12, 0.05, 0.03, axis='x'), rust, 0.012, 0.004, mir=True)
    h.add(cyl((0.525, 1.38, 0.0), 0.05, 0.035, 0.015, axis='x'), BRASS, 0.008, 0.003, mir=True)
    h.add(bend([(0.30, 1.66, 0.08), (0.33, 1.84, 0.09), (0.31, 1.95, 0.08)], [0.024, 0.02, 0.02]), dark, 0.02, 0.006)
    h.add(sphere((0.31, 1.99, 0.08), 0.06), RED, 0.01, 0.004)
    h.paint(ell((0.255, 1.255, -0.40), (0.075, 0.04, 0.2)), '#e58a7c', 0.03, 0.75, mir=True)

    arm = Field(0.003)
    arm.add(sphere((0.37, 0.84, 0.0), 0.10), rust, 0)
    for i in range(4):
        t = i / 3.0
        arm.add(sphere((0.42 + 0.12 * t, 0.77 - 0.15 * t, -0.03 * t), 0.066), dark, 0.012)
    arm.add(sphere((0.575, 0.575, -0.045), 0.105), shell_, 0.015, 0.005)
    arm.cut(box((0.60, 0.50, -0.05), (0.028, 0.09, 0.2), 0.01), 0.02, '#8f8672')
    leg = Field(0.003)
    leg.add(cone((0.19, 0.42, 0.0), (0.20, 0.22, 0.0), 0.085, 0.07), dark, 0)
    leg.add(cyl((0.205, 0.135, 0.0), 0.135, 0.085, 0.045, axis='x'), '#3a4150', 0.012, 0.004)
    leg.add(cyl((0.205, 0.135, 0.0), 0.075, 0.10, 0.02, axis='x'), rust, 0.008, 0.003)
    leg.add(box((0.20, 0.28, 0.0), (0.105, 0.05, 0.10), 0.04), shell_, 0.012, 0.004)
    return dict(parts=dict(body=part(b, pivot=(0, 0.45, 0), cell=0.024), head=part(h, pivot=(0, 1.0, 0), cell=0.021),
                           arm=part(arm, pivot=(0.36, 0.84, 0), cell=0.024), leg=part(leg, pivot=(0.19, 0.42, 0), cell=0.024)),
                rig=rig(eyes=[[0.175, 1.40, -0.385, 0.078, 'eye_lamp']], mouth=[0, 1.24, -0.392, 0.085, 'smile', 0, '#ffe08a'], walk='roll', badge=[0, 0.70, -0.265, 0.33, 0],
                        cap=[-0.05, 1.70, 0.02, 0.76, -2, 8], scarf=[0, 1.01, 0.0, 0.86], bag=[-0.41, 0.56, -0.06, 0.82, 66], height=2.05))


MODELS = dict(gear=gear, kkomul=kkomul, haru=haru, bori=bori, nabi=nabi, dalgrak=dalgrak, moa=moa)
