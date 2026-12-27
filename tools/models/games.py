"""놀이에 쓰는 물건: 절구와 공이, 가위바위보 장갑, 딱지, 날개, 화분과 양산, 모루와 망치, 나무토막, 팽이, 굴렁쇠, 공깃돌, 얼레와 계산 종이."""
import numpy as np

from sdf import *
from heroes import part, RED, REDD, CREAM, INK, BLUE, MUSTARD, BRASS
from props import quilted

WOOD, WOODD, WHITE = '#a9764a', '#7a5138', '#fbf7ec'


def mill():
    bowl = Field(0.012)
    bowl.add(rev(smooth([(0.98, 0.0), (0.70, 0.30), (0.68, 0.52), (1.10, 1.06), (1.20, 1.46)], 4), (0, 0.0, 0), 0.07), '#c79a68', 0)
    bowl.cut(ell((0, 1.80, 0), (0.98, 0.92, 0.98)), 0.06, '#e8c79a')
    bowl.paint(cyl((0, 1.50, 0), 1.6, 0.055, 0), '#9b6a3d', 0.02)
    bowl.paint(cyl((0, 0.42, 0), 1.6, 0.05, 0), '#9b6a3d', 0.02)
    dough = Field(0.01)
    dough.add(bump(ell((0, 0, 0), (0.78, 0.30, 0.78)), 0.03, 4.2, 2.0), '#fffdf6', 0)
    pestle = Field(0.008)
    pestle.add(bend([(0, 0.20, 0), (0, 0.75, 0), (0, 1.7, 0), (0, 2.7, 0), (0, 3.25, 0)], [0.30, 0.27, 0.135, 0.15, 0.25]), WOOD, 0)
    pestle.paint(cyl((0, 1.70, 0), 0.5, 0.26, 0), '#c73429', 0.012)
    for y in (1.58, 1.82):
        pestle.paint(cyl((0, y, 0), 0.5, 0.045, 0), WHITE, 0.010)
    pestle.paint(cyl((0, 0.0, 0), 0.5, 0.26, 0), '#efd9b6', 0.03)
    return dict(parts=dict(
        bowl=part(bowl, cell=0.045, ext=1.6, ao=0.4, center=(0, 0.8, 0), ground=0.0),
        dough=part(dough, cell=0.036, ext=1.0, ao=0.2),
        pestle=part(pestle, cell=0.032, ext=2.0, ao=0.2, center=(0, 1.7, 0), pivot=(0, 0, 0))))


def glove():
    f = Field(0.006)
    f.add(cyl((0, 0.02, 0.0), 0.33, 0.15, 0.06), BLUE, 0)
    f.add(torus((0, 0.17, 0), 0.32, 0.055), RED, 0.01, 0.006)
    return f


SKIN = '#fdf8ee'
FOLD = '#dccbb2'


def hands():
    paper = glove()
    paper.add(ell((0, 0.58, 0), (0.44, 0.44, 0.21)), SKIN, 0.06, 0.008)
    for x, h in ((-0.33, 1.28), (-0.115, 1.46), (0.115, 1.46), (0.33, 1.30)):
        paper.add(cap((x * 0.86, 0.80, 0), (x * 1.32, h, -0.02), 0.118), SKIN, 0.05, 0.01)
    paper.add(cap((0.30, 0.42, -0.02), (0.76, 0.74, -0.06), 0.125), SKIN, 0.07, 0.01)
    for a, b in (((-0.26, 0.52, -0.22), (0.10, 0.62, -0.23)), ((-0.20, 0.36, -0.21), (0.16, 0.42, -0.22))):
        paper.paint(cap(a, b, 0.018), FOLD, 0.012, 0.8)

    scissors = glove()
    scissors.add(ell((0, 0.56, 0), (0.42, 0.42, 0.23)), SKIN, 0.06, 0.008)
    for s in (-1, 1):
        scissors.add(cap((s * 0.13, 0.80, 0), (s * 0.40, 1.52, -0.02), 0.128), SKIN, 0.05, 0.01)
    for x in (-0.29, -0.08):
        scissors.add(chain([(x, 0.72, -0.10), (x + 0.01, 0.76, -0.27), (x + 0.02, 0.56, -0.28)], [0.115, 0.118, 0.105]), SKIN, 0.03, 0.01)
    scissors.add(cap((0.34, 0.44, -0.10), (0.02, 0.50, -0.38), 0.112), SKIN, 0.04, 0.01)

    rock = glove()
    rock.add(ell((0, 0.62, 0.02), (0.47, 0.42, 0.33)), SKIN, 0.06, 0.008)
    for x in (-0.33, -0.115, 0.115, 0.33):
        rock.add(chain([(x, 0.90, 0.02), (x * 0.98, 0.94, -0.22), (x * 0.94, 0.66, -0.34)], [0.12, 0.135, 0.115]), SKIN, 0.03, 0.01)
    rock.add(cap((0.42, 0.46, -0.10), (-0.04, 0.46, -0.40), 0.125), SKIN, 0.04, 0.01)
    parts = {}
    for name, f in dict(paper=paper, scissors=scissors, rock=rock).items():
        parts[name] = part(f, cell=0.026, ext=1.15, ao=0.2, center=(0, 0.75, 0))
    return dict(parts=parts)


def folded(main, light):
    f = Field(0.006)
    f.add(box((0, 0.075, 0), (0.78, 0.055, 0.78), 0.05), light, 0)
    # 네 귀를 접어 끼운 바람개비 무늬
    for k in range(4):
        tri = poly2([(-0.70, -0.70), (0.70, -0.70), (0.0, 0.02)])
        wedge = rot(rot(slab(tri, (0, 0, 0), 0.014, 0.012), (90, 0, 0)), (0, 90 * k, 0))
        f.add(move(wedge, (0, 0.135, 0)), main if k % 2 == 0 else light, 0.006, 0.006)
    f.paint(cyl((0, 0.15, 0), 0.10, 0.1, 0), INK, 0.012)
    # 뒷면은 흰 종이에 별 도장
    f.paint(below(0.05), '#fdfaf2', 0.01)
    f.paint(inter(rot(slab(star2(0.40, 0.17), (0, 0, 0), 0.3), (90, 0, 0)), below(0.05)), MUSTARD, 0.012)
    return part(f, cell=0.030, ext=1.0, ao=0.14, center=(0, 0.08, 0))


def ddakji():
    return dict(parts=dict(red=folded(RED, '#fbe4d6'), blue=folded(BLUE, '#dbe8f4')))


def wings():
    f = Field(0.004)
    skin = poly2([(0.0, 0.16), (0.9, 0.62), (1.75, 0.70), (2.35, 0.36), (1.95, 0.10), (1.6, -0.22), (1.15, -0.18), (0.8, -0.46), (0.42, -0.30), (0.0, -0.34)])
    f.add(slab(skin, (0, 0, 0), 0.020, 0.018), '#fdf8ee', 0)
    for a, b in (((0, 0.12, 0), (0.95, 0.62, 0)), ((0.95, 0.62, 0), (1.78, 0.70, 0)), ((1.78, 0.70, 0), (2.36, 0.36, 0)),
                 ((0.95, 0.62, 0), (0.80, -0.44, 0)), ((1.45, 0.67, 0), (1.60, -0.20, 0)), ((1.78, 0.70, 0), (1.97, 0.10, 0)), ((0.55, 0.42, 0), (0.42, -0.28, 0))):
        f.add(cap(a, b, 0.045), WOOD, 0.012, 0.01)
    # 날개 끝의 항공 줄무늬
    f.paint(lambda p: np.maximum(np.abs(((p[:, 0] * 2.4 + p[:, 1] * 1.4) % 1.0) - 0.25) - 0.13, 1.42 - p[:, 0]), RED, 0.012, 0.95)
    f.paint(lambda p: np.maximum(np.abs(((p[:, 0] * 2.4 + p[:, 1] * 1.4) % 1.0) - 0.75) - 0.13, 1.42 - p[:, 0]), BLUE, 0.012, 0.95)
    f.add(sphere((0, 0, 0), 0.11), BRASS, 0.02, 0.01)
    return dict(parts=dict(wing=part(f, cell=0.027, ext=1.5, ao=0.12, center=(1.15, 0.1, 0))))


def garden():
    pot = Field(0.01)
    pot.add(rev([(0.42, 0.0), (0.62, 0.62), (0.62, 0.70)], (0, 0, 0), 0.05), '#c9704a', 0)
    pot.add(torus((0, 0.70, 0), 0.62, 0.095), '#dd8a60', 0.02, 0.01)
    pot.add(ell((0, 0.68, 0), (0.55, 0.10, 0.55)), '#5b3d33', 0.01, 0.01)
    for x in (-0.17, 0.17):
        pot.add(ell((x, 0.42, -0.565), (0.045, 0.060, 0.03)), INK, 0.004, 0.003)
        pot.paint(ell((x * 1.75, 0.31, -0.54), (0.075, 0.05, 0.2)), '#f2a58c', 0.03, 0.9)
    pot.paint(minus(ell((0, 0.35, -0.57), (0.085, 0.06, 0.12)), ell((0, 0.385, -0.57), (0.10, 0.06, 0.2))), INK, 0.006)
    LEAF, LEAFL = '#4a3357', '#83608f'

    def leaf(f, base, tip, w):
        base, tip = np.array(base, float), np.array(tip, float)
        mid = (base + tip) / 2
        f.add(chain([tuple(base), tuple(mid + np.array([0, 0.05, 0])), tuple(tip)], [0.045, w, 0.03]), LEAF, 0.03, 0.01)
        f.paint(cap(tuple(mid + np.array([0, w * 0.8, 0])), tuple(tip), w * 0.45), LEAFL, 0.06, 0.8)
    sprout, bush, bloom = Field(0.006), Field(0.008), Field(0.008)
    sprout.add(cap((0, 0, 0), (0, 0.34, 0), 0.05), '#6f8f4e', 0)
    leaf(sprout, (0, 0.30, 0), (0.36, 0.52, 0), 0.11)
    leaf(sprout, (0, 0.30, 0), (-0.36, 0.52, 0), 0.11)
    for f, high, n in ((bush, 0.72, 6), (bloom, 1.02, 7)):
        f.add(cap((0, 0, 0), (0, high, 0), 0.07), '#6f8f4e', 0)
        for k in range(n):
            t = k / n * 2 * np.pi * 1.618 * 2
            y = 0.18 + (high - 0.26) * k / n
            leaf(f, (0, y, 0), (np.cos(t) * 0.58, y + 0.26, np.sin(t) * 0.58), 0.14)
    leaf(bush, (0, 0.70, 0), (0.10, 1.05, 0), 0.10)
    for k in range(7):
        t = k / 7 * 2 * np.pi
        bloom.add(ell((np.cos(t) * 0.24, 1.10 + np.sin(t) * 0.24, -0.06), (0.17, 0.17, 0.075)), '#ffb36b', 0.02, 0.008)
    bloom.add(sphere((0, 1.10, -0.10), 0.145), '#fff0bd', 0.01, 0.008)
    shade = Field(0.006)
    shade.add(cap((0, -1.5, 0), (0, 0.42, 0), 0.05), WOOD, 0.02)
    shade.add(minus(inter(ell((0, -0.12, 0), (1.15, 0.62, 1.15)), above(0.0), k=0.02), ell((0, -0.20, 0), (1.12, 0.60, 1.12)), 0.02), RED, 0.01, 0.01)
    shade.paint(lambda p: np.maximum((np.abs(((np.arctan2(p[:, 0], p[:, 2]) / (2 * np.pi) * 8) % 1.0) - 0.5) - 0.25) * 0.6, -0.04 - p[:, 1]), '#fbf1de', 0.015)
    shade.add(sphere((0, 0.52, 0), 0.085), BRASS, 0.02, 0.01)
    return dict(parts=dict(
        pot=part(pot, cell=0.030, ext=0.9, ao=0.25, center=(0, 0.4, 0), ground=0.0),
        sprout=part(sprout, cell=0.024, ext=0.6, ao=0.15, center=(0, 0.3, 0)),
        bush=part(bush, cell=0.030, ext=0.95, ao=0.22, center=(0, 0.55, 0)),
        bloom=part(bloom, cell=0.030, ext=1.0, ao=0.22, center=(0, 0.7, 0)),
        shade=part(shade, cell=0.040, ext=1.35, ao=0.3, center=(0, -0.45, 0))))


def smithy():
    a = Field(0.012)
    a.add(cyl((0, 0.32, 0), 0.62, 0.32, 0.08), WOODD, 0)
    a.paint(cyl((0, 0.52, 0), 0.9, 0.05, 0), '#c9a77f', 0.02)
    a.add(box((0, 0.77, 0), (0.42, 0.19, 0.34), 0.08), '#5f6b78', 0.02, 0.01)          # 받침에 조금 박혀야 틈이 뜨지 않는다
    a.add(box((0, 1.10, 0), (0.86, 0.17, 0.42), 0.08), '#6d7986', 0.05, 0.01)
    a.add(cone((-0.80, 1.14, 0), (-1.42, 1.18, 0), 0.20, 0.05), '#6d7986', 0.06, 0.01)
    a.paint(above(1.235), '#95a1ac', 0.02)
    h = Field(0.008)
    h.add(cap((0, 0, 0), (0, 1.35, 0), 0.085), WOOD, 0)
    h.add(box((0, 1.42, 0), (0.42, 0.20, 0.21), 0.08), '#56616d', 0.02, 0.01)
    h.paint(union(side('x', 0.34, -1), side('x', -0.34, 1)), '#8d99a5', 0.02)
    return dict(parts=dict(
        anvil=part(a, cell=0.036, ext=1.6, ao=0.3, center=(-0.2, 0.7, 0), ground=0.0),
        hammer=part(h, cell=0.028, ext=1.0, ao=0.2, center=(0, 0.75, 0))))


def cube():
    f = Field(0.008)
    f.add(box((0, 0.5, 0), (0.475, 0.475, 0.475), 0.10), '#f3e7d2', 0)
    return dict(parts=dict(main=part(f, cell=0.05, ext=0.7, ao=0.2, center=(0, 0.5, 0))))


def spokes(count, turn=0.0, half=0.25):
    """위에서 보면 도는 것이 보이는 부채꼴 줄무늬."""
    return lambda p: (np.abs(((np.arctan2(p[:, 0], p[:, 2]) / (2 * np.pi) + turn) * count) % 1.0 - 0.5) - half) * 0.4


def tops():
    prof = [(0.05, 0.0), (0.12, 0.08), (0.50, 0.58), (0.64, 0.84), (0.61, 1.00), (0.22, 1.09)]
    band = lambda y, h: (lambda p: np.abs(p[:, 1] - y) - h)
    mine = Field(0.005)
    mine.add(rev(prof, (0, 0, 0), 0.04), CREAM, 0)
    mine.paint(band(0.86, 0.085), RED, 0.012)
    mine.paint(band(0.62, 0.050), BLUE, 0.012)
    mine.paint(band(0.42, 0.030), RED, 0.012)
    mine.paint(inter(spokes(4), above(1.0)), RED, 0.012)
    mine.paint(below(0.15), '#8a5a35', 0.02)
    mine.add(cyl((0, 1.15, 0), 0.085, 0.11, 0.04), BRASS, 0.02, 0.006)
    mine.add(sphere((0, 1.30, 0), 0.115), BLUE, 0.01, 0.006)
    theirs = Field(0.005)
    theirs.add(rev(prof, (0, 0, 0), 0.04), '#f6e6c6', 0)
    for y, h, c in ((0.92, 0.055, '#dba169'), (0.70, 0.075, '#b8623f'), (0.48, 0.045, '#dba169'), (0.30, 0.035, '#b8623f')):
        theirs.paint(lambda p, y=y, h=h: np.abs(p[:, 1] - y + 0.022 * np.sin(np.arctan2(p[:, 0], p[:, 2]) * 5)) - h, c, 0.02)
    theirs.paint(ell((0.0, 0.70, -0.60), (0.20, 0.105, 0.2)), '#f6e6c6', 0.02)
    theirs.paint(ell((0.0, 0.70, -0.60), (0.145, 0.070, 0.2)), '#cf4632', 0.015)
    theirs.paint(inter(spokes(3), above(1.0)), '#dba169', 0.012)
    theirs.paint(below(0.15), '#7a5138', 0.02)
    theirs.add(cyl((0, 1.15, 0), 0.085, 0.11, 0.04), '#3f7389', 0.02, 0.006)
    theirs.add(sphere((0, 1.30, 0), 0.115), '#e9ad35', 0.01, 0.006)
    storm = Field(0.008)                                                                             # 떠다니는 작은 소용돌이
    pts, rad = [], []
    for i in range(30):
        t = i / 29
        a = t * 2.1 * 2 * np.pi
        q = 0.66 * (1 - t) ** 0.8 + 0.01
        pts.append((np.cos(a) * q, 0.10 + 0.14 * t, np.sin(a) * q))
        rad.append(0.055 + 0.10 * min(1.0, t * 4) * (1 - t * 0.55))
    storm.add(chain(pts, rad), '#3f8f98', 0)
    storm.paint(above(0.205), '#f4fffb', 0.035)
    whip = Field(0.004)
    whip.add(cap((0, -0.15, 0), (0, 1.15, 0), 0.050), WOOD, 0)
    whip.add(cap((0, -0.18, 0), (0, 0.12, 0), 0.066), RED, 0.01, 0.004)
    whip.add(bend([(0, 1.13, 0), (0.05, 1.08, -0.35), (-0.05, 0.80, -0.70), (0.06, 0.42, -0.92), (0.0, 0.15, -1.18)], [0.040, 0.034, 0.030, 0.028, 0.022]), CREAM, 0.01, 0.004)
    return dict(parts=dict(mine=part(mine, cell=0.028, ext=0.95, ao=0.18, center=(0, 0.68, 0)), theirs=part(theirs, cell=0.028, ext=0.95, ao=0.18, center=(0, 0.68, 0)),
                           storm=part(storm, cell=0.030, ext=0.95, ao=0.16, center=(0, 0.15, 0)), whip=part(whip, cell=0.022, ext=1.1, ao=0.12, center=(0, 0.5, -0.5))))


def hoopset():
    r = Field(0.004)
    around = lambda p: (np.arctan2(p[:, 1], p[:, 2]) / (2 * np.pi)) % 1.0
    r.add(torus((0, 0, 0), 1.0, 0.075, axis='x'), CREAM, 0)
    r.paint(lambda p: (np.abs((around(p) * 6) % 1.0 - 0.20) - 0.145) * 0.8, RED, 0.012)
    r.paint(lambda p: (np.abs((around(p) * 6) % 1.0 - 0.70) - 0.145) * 0.8, BLUE, 0.012)
    for k in range(3):                                                                               # 구르면 딸랑거리는 쇠방울
        t = k / 3 * 2 * np.pi + 0.5
        r.add(sphere((0, np.sin(t) * 0.86, np.cos(t) * 0.86), 0.085), BRASS, 0.02, 0.006)
    s = Field(0.004)
    s.add(cap((0, 0, 0), (0, 0, 1.55), 0.045), WOOD, 0)
    s.add(cap((0, 0, 1.25), (0, 0, 1.62), 0.062), RED, 0.01, 0.004)
    s.add(bend([(0, 0, 0.02), (0.13, 0, -0.03), (0.15, 0, -0.20)], [0.045, 0.043, 0.040]), '#6d7986', 0.012, 0.004)
    s.add(bend([(0, 0, 0.02), (-0.13, 0, -0.03), (-0.15, 0, -0.20)], [0.045, 0.043, 0.040]), '#6d7986', 0.012, 0.004)
    return dict(parts=dict(ring=part(r, cell=0.030, ext=1.25, ao=0.12, center=(0, 0, 0)), stick=part(s, cell=0.022, ext=1.05, ao=0.10, center=(0, 0, 0.7))))


def gonggi():
    """공깃돌 다섯. 천왕성의 큰 달 다섯(미란다·아리엘·움브리엘·티타니아·오베론)에서 이름과 무늬를 땄다."""
    base = lambda seed: bump(box((0, 0, 0), (0.30, 0.235, 0.28), 0.19), 0.022, 4.0, seed)
    a = Field(0.004).add(base(1.0), '#f6ead0', 0)                                                     # 미란다: 갈매기 무늬
    for k in range(3):
        a.paint(lambda p, k=k: np.abs(p[:, 1] - 0.10 + 0.13 * k - np.abs(p[:, 0]) * 0.8) - 0.028, '#e0806a', 0.010)
        a.paint(inter(lambda p, k=k: np.abs(p[:, 2] - 0.12 + 0.15 * k - np.abs(p[:, 0]) * 0.8) - 0.030, above(0.16)), '#e0806a', 0.010)
    b = Field(0.004).add(base(2.0), '#a6dcd6', 0)                                                     # 아리엘: 골짜기
    b.paint(lambda p: np.abs(p[:, 0] * 0.75 + p[:, 1] * 0.35 + p[:, 2] * 0.55 - 0.04 + 0.05 * np.sin(p[:, 2] * 9)) - 0.035, '#3f8f98', 0.010)
    b.paint(lambda p: np.abs(p[:, 0] * -0.55 + p[:, 1] * 0.35 + p[:, 2] * 0.75 + 0.14 + 0.05 * np.sin(p[:, 0] * 9)) - 0.028, '#3f8f98', 0.010)
    c = Field(0.004).add(base(3.0), '#566a8c', 0)                                                     # 움브리엘: 꼭대기의 밝은 고리
    c.paint(inter(lambda p: np.abs(np.sqrt(p[:, 0] ** 2 + p[:, 2] ** 2) - 0.135) - 0.038, above(0.10)), '#f8f1e1', 0.010)
    d = Field(0.004).add(base(4.0), '#e88f79', 0)                                                     # 티타니아: 긴 틈
    d.paint(lambda p: np.abs(p[:, 0] - 0.05 * np.sin(p[:, 2] * 8 + p[:, 1] * 6)) - 0.036, '#fbeee0', 0.010)
    d.paint(lambda p: np.abs(p[:, 2] - 0.05 * np.sin(p[:, 0] * 8)) - 0.024, '#fbeee0', 0.010)
    e = Field(0.004).add(base(5.0), '#f0c46a', 0)                                                     # 오베론: 구덩이
    for x, y, z, q in ((0.10, 0.24, -0.08, 0.075), (-0.13, 0.24, 0.10, 0.060), (0.28, 0.02, 0.08, 0.07), (-0.16, 0.02, -0.28, 0.065), (0.12, 0.05, 0.28, 0.05), (-0.30, -0.04, 0.0, 0.055)):
        e.paint(sphere((x, y, z), q), '#a8633a', 0.012)
    m = Field(0.01)                                                                                  # 돌을 펼치는 조각보
    cloth = bump(box((0, 0.13, 0), (3.55, 0.13, 2.45), 0.12), 0.03, 1.4, 6.0)
    m.add(cloth, '#f8f1e1', 0)
    quilted(m, cloth, 0.78, (0, 2), seed=3)
    m.paint(lambda p: np.maximum(3.22 - np.maximum(np.abs(p[:, 0]), np.abs(p[:, 2]) + 1.10), cloth(p) - 0.05), '#4f9ba3', 0.03)
    parts = {n: part(f, cell=0.022, ext=0.48, ao=0.10, center=(0, 0, 0)) for n, f in dict(miranda=a, ariel=b, umbriel=c, titania=d, oberon=e).items()}
    parts['mat'] = part(m, cell=0.055, ext=3.8, ao=0.2, center=(0, 0.1, 0), ground=0.0)
    return dict(parts=parts)


def kiteset():
    r = Field(0.004)                                                                                 # 얼레(가로 축을 쥐고 감는다)
    r.add(cap((-0.92, 0, 0), (0.50, 0, 0), 0.050), WOODD, 0)
    r.add(cap((-0.92, 0, 0), (-0.60, 0, 0), 0.070), RED, 0.01, 0.004)
    for x in (-0.34, 0.34):
        for k in range(4):
            t = k * np.pi / 2 + np.pi / 4
            r.add(cap((x, 0, 0), (x, np.sin(t) * 0.40, np.cos(t) * 0.40), 0.036), WOOD, 0.012, 0.004)
    for k in range(4):
        t = k * np.pi / 2 + np.pi / 4
        r.add(cap((-0.42, np.sin(t) * 0.40, np.cos(t) * 0.40), (0.42, np.sin(t) * 0.40, np.cos(t) * 0.40), 0.042), WOOD, 0.012, 0.004)
    r.add(cyl((0, 0, 0), 0.335, 0.27, 0.08, axis='x'), WHITE, 0.0, 0.010)
    r.paint(inter(lambda p: np.abs((p[:, 0] * 9.0) % 1.0 - 0.5) - 0.16, cyl((0, 0, 0), 0.40, 0.27, 0.0, axis='x')), '#c9d6e4', 0.02, 0.8)
    f = Field(0.003)                                                                                 # 바람에 날아간 계산 종이
    bend = lambda p: 0.13 * np.sin(p[:, 0] * 2.6 + 0.5) + 0.07 * np.sin(p[:, 1] * 3.1)

    def curled(shape):
        def g(p):
            q = p.copy()
            q[:, 2] = p[:, 2] - bend(p)
            return shape(q) * 0.85
        return g
    f.add(curled(box((0, 0, 0), (0.50, 0.66, 0.022), 0.018)), '#fdfaf2', 0)
    for k in range(4):
        f.paint(curled(box((-0.04, 0.44 - k * 0.115, 0), (0.34 - 0.06 * (k % 3), 0.016, 0.2), 0)), '#3f7fc6', 0.006)
    for q, c in ((0.27, '#24508f'), (0.17, '#24508f')):
        f.paint(curled(slab(lambda x, y, q=q: np.maximum(np.abs(np.sqrt((x + 0.02) ** 2 + ((y + 0.30) * 1.35) ** 2) - q) - 0.016, -10), (0, 0, 0), 0.2)), c, 0.006)
    f.paint(curled(slab(circle2(0.055), (0.24, -0.27, 0), 0.2)), '#d9503c', 0.006)
    return dict(parts=dict(reel=part(r, cell=0.024, ext=0.95, ao=0.14, center=(-0.2, 0, 0)), paper=part(f, cell=0.022, ext=0.85, ao=0.06, center=(0, 0, 0))))


MODELS = dict(tops=tops, hoopset=hoopset, gonggi=gonggi, kiteset=kiteset, mill=mill, hands=hands, ddakji=ddakji, wings=wings, garden=garden, smithy=smithy, cube=cube)
