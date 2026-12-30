"""화면에 붙이는 물건들. 선 그림 대신 이 세계의 점토 모형을 그대로 찍어 단추와 이름표에 쓴다(tools/models/things.gd).
단위는 대략 2. 앞은 -Z."""
import numpy as np

from sdf import *
from heroes import part, RED, REDD, CREAM, INK, BLUE, MUSTARD, BRASS

WHITE, NAVY, LEATHER, LEATHERD, ROSE, GOLD = '#fbf7ec', '#24467c', '#b5673a', '#8a4a27', '#e0668a', '#f4bd3a'


def thing(f, extra=None, cell=0.030, ext=1.5):
    parts = dict(main=part(f, cell=cell, ext=ext, ao=0.22, center=(0, 0, 0)))
    for name, (g, mat) in (extra or {}).items():
        parts[name] = part(g, cell=cell * 0.8, ext=ext, ao=0.05, center=(0, 0, 0), mat=mat)
    return dict(parts=parts)


def star(at, big, deep=0.06, turn=0.0):
    return slab(star2(big, big * 0.52, 5, turn), at, deep, 0.03)


def t_map():
    """세 번 접었다 편 별 지도와 빨간 핀"""
    f = Field(0.004)
    fold = lambda x: 0.20 * (np.abs(((x + 1.95) / 1.30) % 2.0 - 1.0) * 2.0 - 1.0)

    def sheet(grow, thick):
        def dist(p):
            q = p.copy()
            q[:, 2] = q[:, 2] - fold(q[:, 0])
            return box((0, 0, 0), (0.98 + grow, 0.76 + grow, thick), 0.03)(q) * 0.86
        return dist
    f.add(sheet(0.0, 0.055), NAVY, 0)
    f.paint(minus(sheet(0.02, 0.2), sheet(-0.075, 0.4)), WHITE, 0.008)
    dots = [(-0.74, -0.42), (-0.52, -0.16), (-0.26, -0.02), (0.0, -0.14), (0.24, -0.06), (0.42, 0.10)]
    for x, y in dots:
        f.add(sphere((x, y, fold(np.array([x]))[0] - 0.055), 0.052), GOLD, 0.0, 0.01)
    f.add(sphere((-0.50, 0.36, fold(np.array([-0.5]))[0] - 0.03), 0.17), '#7fb6d9', 0.0, 0.01)
    f.add(move(rot(torus((0, 0, 0), 0.26, 0.030), (62, 0, 18)), (-0.50, 0.36, fold(np.array([-0.5]))[0] - 0.04)), WHITE, 0.0, 0.006)
    f.add(sphere((0.02, 0.40, fold(np.array([0.02]))[0] - 0.05), 0.085), '#e79a5b', 0.0, 0.01)
    f.add(cone((0.56, 0.12, fold(np.array([0.56]))[0] - 0.06), (0.60, 0.46, -0.30), 0.035, 0.13), RED, 0.02, 0.0)
    f.add(sphere((0.61, 0.56, -0.33), 0.235), RED, 0.04, 0.0)
    f.add(sphere((0.56, 0.60, -0.53), 0.075), WHITE, 0.0, 0.01)
    return thing(f)


def book(f, cover, spine, thick=0.20, wide=0.74, high=0.96):
    f.add(box((0.02, 0, 0), (wide, high, thick), 0.07), cover, 0)
    f.cut(box((wide + 0.12, 0, 0), (0.17, high + 0.2, thick - 0.075), 0.02), 0.01)
    f.add(box((0.0, 0, 0), (wide - 0.03, high - 0.07, thick - 0.075), 0.02), WHITE, 0.0, 0.0)
    f.paint(box((-wide - 0.02, 0, 0), (0.16, high + 0.1, thick + 0.1), 0), spine, 0.010)


def t_starbook():
    f = Field(0.004)
    book(f, NAVY, '#1a335e')
    dots = [(-0.30, 0.50, 0.12), (0.02, 0.28, 0.09), (0.40, 0.46, 0.14), (0.14, -0.14, 0.09), (0.36, -0.52, 0.12)]
    for a, b in ((0, 1), (1, 2), (1, 3), (3, 4)):
        f.add(cap((dots[a][0], dots[a][1], -0.20), (dots[b][0], dots[b][1], -0.20), 0.028), '#c9dcf0', 0.0, 0.006)
    for x, y, r in dots:
        f.add(star((x, y, -0.22), r * 1.35, 0.055), GOLD, 0.0, 0.006)
    return thing(f)


def t_planet():
    """고리 달린 행성"""
    f = Field(0.004)
    f.add(sphere((0, 0, 0), 0.72), '#e9a45c', 0)
    for y, h, c in ((0.30, 0.09, '#f6d59c'), (-0.05, 0.12, '#cf7f42'), (-0.38, 0.08, '#f6d59c')):
        f.paint(lambda p, y=y, h=h: np.abs(p[:, 1] - y - 0.03 * np.sin(p[:, 0] * 5)) - h, c, 0.03)
    ring_ = minus(cyl((0, 0, 0), 1.24, 0.035, 0.03), cyl((0, 0, 0), 0.90, 0.2, 0.0))
    f.add(rot(ring_, (14, 0, -20)), '#7fb6d9', 0.0, 0.01)
    f.paint(rot(minus(cyl((0, 0, 0), 1.11, 0.2, 0), cyl((0, 0, 0), 1.04, 0.3, 0)), (14, 0, -20)), WHITE, 0.008)
    for k in (-1, 1):
        f.add(ell((0.0 + k * 0.21, 0.36, -0.62), (0.06, 0.088, 0.05)), INK, 0.004, 0.003)
    return thing(f)


def stamp_on(f, at, s, ink, z=-0.20):
    """물건 겉에 붙은 우표 한 장"""
    x, y = at
    f.add(box((x, y, z), (s, s * 1.14, 0.045), 0.01), WHITE, 0.0, 0.0)
    for i in range(6):
        t = -1 + (i + 0.5) / 3.0
        for k in (-1, 1):
            f.cut(cyl((x + t * s, y + k * s * 1.14, z - 0.06), s * 0.085, 0.07, 0.0, axis='z'), 0.0)
            f.cut(cyl((x + k * s, y + t * s * 1.14, z - 0.06), s * 0.085, 0.07, 0.0, axis='z'), 0.0)
    f.paint(box((x, y, z), (s * 0.76, s * 0.90, 0.3), 0), ink, 0.006)


def t_album():
    f = Field(0.004)
    book(f, RED, REDD, 0.22)
    stamp_on(f, (0.10, 0.10), 0.46, '#8fc6de', -0.24)
    f.add(sphere((0.10, 0.06, -0.20), 0.225), '#e9a45c', 0.0, 0.01)
    f.add(move(rot(minus(cyl((0, 0, 0), 0.36, 0.02, 0.015), cyl((0, 0, 0), 0.26, 0.2, 0)), (18, 0, -18)), (0.10, 0.06, -0.27)), WHITE, 0.0, 0.006)
    f.add(box((0.10, -0.68, -0.23), (0.36, 0.045, 0.03), 0.02), GOLD, 0.0, 0.004)
    return thing(f)


def t_note():
    """고무줄로 묶은 탐험 수첩과 몽당연필"""
    f = Field(0.004)
    book(f, MUSTARD, '#b9801f', 0.22)
    f.add(cyl((0.06, 0.16, -0.24), 0.40, 0.045, 0.02, axis='z'), WHITE, 0.0, 0.006)
    f.paint(minus(cyl((0.06, 0.16, -0.24), 0.345, 0.3, 0, axis='z'), cyl((0.06, 0.16, -0.24), 0.30, 0.4, 0, axis='z')), RED, 0.006)
    f.add(star((0.06, 0.15, -0.29), 0.22, 0.04), RED, 0.0, 0.005)
    f.add(box((0.52, 0, 0), (0.045, 0.99, 0.255), 0.02), '#3b5f45', 0.0, 0.006)
    a, b = (0.92, -0.86, -0.18), (0.92, 0.42, -0.18)
    f.add(cap(a, b, 0.105), '#4f8fb8', 0.0, 0.0)
    f.add(cone((0.92, 0.44, -0.18), (0.92, 0.72, -0.18), 0.105, 0.028), '#ecc99a', 0.01, 0.0)
    f.add(sphere((0.92, 0.72, -0.18), 0.036), INK, 0.01, 0.0)
    f.add(cap((0.92, -0.98, -0.18), (0.92, -0.86, -0.18), 0.108), '#e58f86', 0.01, 0.0)
    return thing(f)


def t_home():
    f = Field(0.006)
    f.add(box((0, -0.34, 0), (0.70, 0.52, 0.60), 0.09), CREAM, 0)
    f.add(slab(poly2([(-1.02, 0), (0, 0.86), (1.02, 0)]), (0, 0.12, 0), 0.78, 0.09, grow=0.04), RED, 0.03, 0.0)
    f.add(box((0.46, 0.66, 0.1), (0.13, 0.26, 0.13), 0.04), '#c9b28c', 0.02, 0.01)
    f.add(box((-0.02, -0.52, -0.60), (0.21, 0.32, 0.06), 0.05), LEATHER, 0.0, 0.01)
    f.add(cyl((-0.02, -0.22, -0.60), 0.21, 0.06, 0.04, axis='z'), LEATHER, 0.0, 0.01)
    f.add(sphere((0.09, -0.48, -0.68), 0.035), BRASS, 0, 0.004)
    f.add(cyl((0.0, 0.36, -0.80), 0.17, 0.05, 0.03, axis='z'), '#ffe39a', 0.0, 0.01)
    f.add(minus(cyl((0.0, 0.36, -0.80), 0.23, 0.06, 0.03, axis='z'), cyl((0.0, 0.36, -0.80), 0.165, 0.3, 0, axis='z')), WHITE, 0.0, 0.01)
    f.add(box((0, -0.90, -0.05), (0.92, 0.08, 0.80), 0.05), '#8cb35f', 0.02, 0.01)
    return thing(f)


def t_bag():
    """집배원 가방"""
    f = Field(0.006)
    f.add(rot(box((-0.20, 0.52, 0.06), (0.36, 0.34, 0.035), 0.02), (0, 0, 10), (-0.2, 0.3, 0)), WHITE, 0.0, 0.0)
    f.add(rot(box((0.28, 0.50, 0.12), (0.32, 0.32, 0.035), 0.02), (0, 0, -13), (0.28, 0.3, 0)), '#cfe4f2', 0.0, 0.0)
    f.add(box((0, -0.22, 0), (0.86, 0.60, 0.32), 0.17), LEATHER, 0.0, 0.0)
    flap = inter(box((0, -0.02, -0.10), (0.89, 0.42, 0.31), 0.15), lambda p: -0.20 - p[:, 1] + 0.30 * np.abs(p[:, 0]))
    f.add(flap, '#cf8248', 0.012, 0.008)
    f.paint(inter(lambda p: np.abs(-0.13 - p[:, 1] + 0.30 * np.abs(p[:, 0])) - 0.016, side('z', -0.30)), WHITE, 0.006, 0.85)
    f.add(cyl((0, -0.26, -0.42), 0.13, 0.05, 0.03, axis='z'), BRASS, 0.0, 0.006)
    f.add(star((0, -0.265, -0.47), 0.085, 0.03), '#fff0c2', 0.0, 0.003)
    f.add(inter(torus((0, 0.22, 0.05), 0.80, 0.062, axis='z'), above(0.20)), LEATHERD, 0.03, 0.01)
    return thing(f)


def skyletter():
    """밀랍으로 봉한 항공 봉투"""
    f = Field(0.004)
    f.add(box((0, 0, 0), (1.02, 0.70, 0.085), 0.05), WHITE, 0)
    edge = minus(box((0, 0, 0), (1.2, 0.9, 0.3), 0), box((0, 0, 0), (0.92, 0.60, 0.4), 0))
    f.paint(edge, BLUE, 0.006)
    f.paint(inter(edge, lambda p: np.abs((p[:, 0] + p[:, 1]) / 0.36 % 1.0 - 0.5) - 0.32), WHITE, 0.006)
    f.paint(inter(edge, lambda p: np.abs((p[:, 0] + p[:, 1]) / 0.36 % 1.0 - 0.5) - 0.16), RED, 0.006)
    flap = slab(poly2([(-0.95, 0.63), (0.95, 0.63), (0, -0.16)]), (0, 0, -0.085), 0.035, 0.03)
    f.add(flap, '#dfeaf1', 0.0, 0.012)
    f.add(bump(cyl((0, -0.10, -0.14), 0.235, 0.055, 0.04, axis='z'), 0.018, 9.0, 1.0), RED, 0.0, 0.006)
    f.add(star((0, -0.10, -0.19), 0.135, 0.03), '#e2574a', 0.0, 0.004)
    return thing(f, cell=0.022)


def puffed(outline_, half, rim, grow=0.0):
    """평면 무늬를 앞뒤로 볼록하게 부풀린 것. 테두리에서 rim 만큼 안으로 들어가면 두께가 half 쯤 되고, 가운데는 더 볼록하다."""
    def dist(p):
        flat = np.maximum(outline_(p[:, 0], p[:, 1]) - grow + rim, 0)
        deep = half * (1.22 - 0.42 * np.minimum((p[:, 0] ** 2 + p[:, 1] ** 2) / 0.7, 1.0))
        near = np.sqrt((flat / rim) ** 2 + (p[:, 2] / deep) ** 2)                 # 타원의 겉에서 1. 기울기로 나눠 진짜 거리에 가깝게 한다(그늘이 거리로 정해진다)
        return near * (near - 1.0) / np.maximum(np.sqrt((flat / rim ** 2) ** 2 + (p[:, 2] / deep ** 2) ** 2), 1e-6)
    return dist


def t_heart():
    f = Field(0.004)
    f.add(puffed(heart2(0.92), 0.42, 0.30), ROSE, 0)
    f.paint(ell((-0.36, 0.40, -0.36), (0.17, 0.10, 0.25)), '#ffd3dd', 0.03, 0.9)
    return thing(f)


def starface():
    f = Field(0.004)
    f.add(puffed(star2(1.02, 0.56), 0.40, 0.34, 0.06), GOLD, 0)
    f.paint(ell((-0.20, 0.36, -0.36), (0.14, 0.09, 0.25)), '#fff0c2', 0.03, 0.9)
    return thing(f)


def t_fuel():
    """별빛을 담은 병"""
    f = Field(0.004)
    body = rev(smooth([(0.60, -0.92), (0.67, -0.62), (0.685, -0.26), (0.66, 0.08), (0.43, 0.38), (0.34, 0.66)], 4), (0, 0, 0), 0.05)
    f.add(inter(scale(body, 0.93), below(0.02)), '#f4bd3a', 0.0, 0.0)
    f.add(star((0, -0.36, -0.635), 0.34, 0.08), '#fff3cf', 0.02, 0.01)
    f.add(cyl((0, 0.70, 0), 0.36, 0.055, 0.04), BRASS, 0.0, 0.0)
    f.add(cyl((0, 0.86, 0), 0.27, 0.13, 0.05), '#c99a62', 0.0, 0.0)
    f.add(inter(body, above(0.02)), '#d8eaf0', 0.0, 0.0)
    f.paint(inter(ell((-0.40, 0.02, -0.50), (0.09, 0.32, 0.3)), side('z', -0.2)), '#ffffff', 0.03, 0.85)
    return thing(f)


def t_crate():
    """널빤지 상자"""
    f = Field(0.004)
    f.add(box((0, 0, 0), (0.80, 0.70, 0.62), 0.04), '#cf9a5c', 0)
    for y in (-0.23, 0.23):
        f.cut(box((0, y, 0), (1.0, 0.018, 1.0), 0.0), 0.006)
    for x in (-0.68, 0.68):
        f.add(box((x, 0, 0), (0.15, 0.74, 0.67), 0.03), '#a8713a', 0.0, 0.004)
    f.add(slab(poly2([(-0.54, -0.56), (-0.40, -0.64), (0.54, 0.56), (0.40, 0.64)]), (0, 0, -0.64), 0.05, 0.02), '#a8713a', 0.0, 0.004)
    for x in (-0.68, 0.68):
        for y in (-0.56, 0.56):
            f.add(sphere((x, y, -0.67), 0.045), '#5d3a17', 0.0, 0.004)
    f.add(box((0, 0.72, 0), (0.84, 0.05, 0.66), 0.03), '#dcae72', 0.0, 0.004)
    return thing(f)


def t_clock():
    f = Field(0.004)
    f.add(cyl((0, -0.06, 0), 0.80, 0.24, 0.09, axis='z'), '#4f8fb8', 0)
    f.add(cyl((0, -0.06, -0.24), 0.64, 0.03, 0.02, axis='z'), WHITE, 0.0, 0.006)
    f.add(cap((0, -0.06, -0.29), (0, 0.34, -0.29), 0.045), INK, 0.0, 0.004)
    f.add(cap((0, -0.06, -0.29), (0.28, -0.16, -0.29), 0.045), INK, 0.0, 0.004)
    f.add(sphere((0, -0.06, -0.30), 0.075), RED, 0.0, 0.004)
    for k in (-1, 1):
        f.add(sphere((k * 0.46, 0.76, 0), 0.24), BRASS, 0.02, 0.01)
        f.add(cap((k * 0.48, -0.72, 0), (k * 0.62, -0.95, 0), 0.085), BRASS, 0.02, 0.01)
    return thing(f)


def t_dance():
    """항공 줄무늬 테를 두른 탬버린과 금빛 음표"""
    f = Field(0.004)
    f.add(minus(cyl((-0.12, -0.10, 0), 0.92, 0.24, 0.06, axis='z'), cyl((-0.12, -0.10, 0), 0.76, 0.6, 0.02, axis='z')), WHITE, 0)
    for k in range(12):
        a = 2 * np.pi * k / 12
        c = (-0.12 + 0.92 * np.cos(a), -0.10 + 0.92 * np.sin(a), 0)
        f.paint(move(rot(box((0, 0, 0), (0.20, 0.13, 0.5), 0.02), (0, 0, np.degrees(a))), c), RED if k % 2 else BLUE, 0.006)
    f.add(cyl((-0.12, -0.10, -0.14), 0.78, 0.045, 0.03, axis='z'), CREAM, 0.0, 0.004)
    for k in range(4):
        a = 2 * np.pi * (k + 0.5) / 4
        c = (-0.12 + 1.0 * np.cos(a), -0.10 + 1.0 * np.sin(a), 0)
        for z in (-0.10, 0.10):
            f.add(cyl((c[0], c[1], z), 0.17, 0.035, 0.02, axis='z'), BRASS, 0.0, 0.004)
    # 두 음을 이은 음표
    f.add(move(rot(ell((0, 0, 0), (0.21, 0.15, 0.10)), (0, 0, 24)), (-0.36, -0.42, -0.30)), GOLD, 0.0, 0.006)
    f.add(move(rot(ell((0, 0, 0), (0.21, 0.15, 0.10)), (0, 0, 24)), (0.30, -0.28, -0.30)), GOLD, 0.0, 0.006)
    f.add(cap((-0.18, -0.36, -0.30), (-0.18, 0.40, -0.30), 0.055), GOLD, 0.02, 0.006)
    f.add(cap((0.48, -0.22, -0.30), (0.48, 0.54, -0.30), 0.055), GOLD, 0.02, 0.006)
    f.add(cap((-0.18, 0.38, -0.30), (0.48, 0.52, -0.30), 0.10), GOLD, 0.02, 0.006)
    return thing(f)


def t_lock():
    f = Field(0.004)
    f.add(inter(torus((0, 0.18, 0), 0.40, 0.105, axis='z'), above(0.0)), '#9fb0bf', 0, 0)
    f.add(box((0, -0.36, 0), (0.66, 0.52, 0.26), 0.14), BRASS, 0.0, 0.0)
    f.add(cyl((0, -0.28, -0.26), 0.13, 0.03, 0.01, axis='z'), INK, 0.0, 0.0)
    f.add(cap((0, -0.30, -0.26), (0, -0.56, -0.26), 0.055), INK, 0.0, 0.0)
    return thing(f)


def t_nose():
    """유리 연료 로켓의 코. 오른쪽(+X)을 본다"""
    f = Field(0.004)
    f.add(rot(rev([(0.78, 0.0), (0.80, 0.20), (0.76, 0.45), (0.64, 0.85), (0.42, 1.22), (0.16, 1.48), (0.06, 1.54)], (0, 0, 0), 0.05), (0, 0, -90)), RED, 0.0, 0.0)
    f.add(cyl((-0.06, 0, 0), 0.92, 0.15, 0.05, axis='x'), CREAM, 0.0, 0.0)
    f.add(cyl((-0.24, 0, 0), 0.97, 0.06, 0.03, axis='x'), BRASS, 0.0, 0.0)
    f.add(cap((1.5, 0, 0), (1.84, 0, 0), 0.05), BRASS, 0.02, 0.0)
    f.add(sphere((1.90, 0, 0), 0.13), MUSTARD, 0.02, 0.0)
    return thing(f, ext=2.4, cell=0.034)


def t_tail():
    """유리 연료 로켓의 꼬리. 파란 날개 셋과 놋쇠 불구멍"""
    f = Field(0.004)
    f.add(rot(rev([(0.50, 0.0), (0.68, 0.40), (0.78, 1.05)], (0, 0, 0), 0.05), (0, 0, -90)), RED, 0.0, 0.0)
    f.add(cyl((1.04, 0, 0), 0.92, 0.12, 0.05, axis='x'), CREAM, 0.0, 0.0)
    f.add(cyl((1.19, 0, 0), 0.97, 0.06, 0.03, axis='x'), BRASS, 0.0, 0.0)
    f.add(cyl((-0.12, 0, 0), 0.44, 0.16, 0.05, axis='x'), '#7f8c99', 0.0, 0.0)
    for k in (-1, 1):
        fin = slab(poly2([(-0.62, k * 1.42), (-0.30, k * 1.40), (0.78, k * 0.72), (0.30, k * 0.48)] if k > 0 else [(0.30, -0.48), (0.78, -0.72), (-0.30, -1.40), (-0.62, -1.42)]), (0, 0, 0), 0.10, 0.06, grow=0.03)
        f.add(fin, BLUE, 0.03, 0.0)
    f.add(box((0.16, 0, -0.78), (0.42, 0.085, 0.24), 0.07), BLUE, 0.04, 0.0)
    return thing(f, ext=2.2, cell=0.034)


# 손가락으로 노는 기기에서 화면에 놓이는 단추 넷(scenes/ui/thumb*.gd). 위에서 내려다보게 찍는다.

def t_bell():
    """접수대의 놋쇠 종. 꼭지를 누르면 땡"""
    f = Field(0.004)
    f.add(cyl((0, -0.34, 0), 1.12, 0.13, 0.08), NAVY, 0)
    f.add(torus((0, -0.21, 0), 1.03, 0.045), BRASS, 0.0, 0.006)
    f.add(inter(ell((0, -0.24, 0), (0.92, 0.72, 0.92)), above(-0.20), k=0.03), GOLD, 0.0, 0.008)
    f.add(torus((0, -0.17, 0), 0.90, 0.055), BRASS, 0.03, 0.004)
    f.add(cyl((0, 0.50, 0), 0.15, 0.09, 0.03), BRASS, 0.03, 0.004)
    f.add(ell((0, 0.68, 0), (0.30, 0.17, 0.30)), RED, 0.0, 0.006)
    return thing(f)


def t_knob():
    """도장의 둥근 나무 손잡이. 꼭대기에 빨간 별 우표 무늬를 박아 넣었다"""
    f = Field(0.004)
    f.add(cyl((0, -0.30, 0), 0.90, 0.16, 0.10), '#a9703a', 0)
    f.add(ell((0, -0.06, 0), (0.94, 0.42, 0.94)), '#e0a565', 0.06, 0.004)
    f.paint(lambda p: np.abs(np.sin(np.hypot(p[:, 0] - 0.10, p[:, 2] + 0.06) * 13.0 + 0.7 * np.sin(p[:, 0] * 3.0))) * 0.055 - 0.008, '#cf9150', 0.030)
    f.add(cyl((0, 0.31, 0), 0.52, 0.045, 0.03), CREAM, 0.0, 0.010)
    f.paint(minus(cyl((0, 0.31, 0), 0.47, 0.2, 0), cyl((0, 0.31, 0), 0.42, 0.3, 0)), RED, 0.006)
    f.paint(rot(slab(star2(0.31, 0.155, 5, 0.0), (0, 0, 0.31), 0.3, 0.0), (-90, 0, 0)), RED, 0.006)
    return thing(f)


def t_inkpad():
    """동그란 잉크판. 양철 테 안에 파란 솜"""
    f = Field(0.004)
    f.add(minus(cyl((0, 0, 0), 1.30, 0.16, 0.07), cyl((0, 0.22, 0), 1.12, 0.20, 0.03)), '#dfe8ee', 0)
    f.paint(minus(cyl((0, 0, 0), 1.6, 0.09, 0), cyl((0, 0, 0), 1.20, 0.4, 0)), RED, 0.006)
    f.add(cyl((0, -0.02, 0), 1.10, 0.11, 0.05), '#5f93c4', 0.0, 0.010)
    return thing(f)


def t_puck():
    """방향이 새겨진 동그란 나무 도장. 화살표는 화면에서 얹는다"""
    f = Field(0.004)
    f.add(cyl((0, -0.10, 0), 1.05, 0.20, 0.10), '#c98a4b', 0)
    f.paint(lambda p: np.abs(np.sin(p[:, 2] * 9.0 + 0.8 * np.sin(p[:, 0] * 2.2))) * 0.06 - 0.010, '#b87a3e', 0.03)
    f.add(cyl((0, 0.10, 0), 0.86, 0.05, 0.04), CREAM, 0.0, 0.010)
    return thing(f)


# ── 가마에 넣는 재료 ──

def _crystals(f, spots, color, light, sides=6):
    for x, z, h, r, tilt, turn in spots:
        def shape(p, h=h, r=r):
            a = np.arctan2(p[:, 2], p[:, 0])
            wedge = np.cos((a + np.pi / sides) % (2 * np.pi / sides) - np.pi / sides) * np.hypot(p[:, 0], p[:, 2])
            return np.maximum(np.maximum(wedge - r, (p[:, 1] - h) * 0.75 + (wedge - r * 0.15) * 0.62), -p[:, 1] - 0.3) - 0.02
        f.add(move(rot(shape, (tilt * np.cos(turn), 0, tilt * np.sin(turn))), (x, -0.62, z)), color, 0.02, 0.02)
    f.fade(light, -0.1, 0.95, 0.85)


def t_clay():
    f = Field(0.010)
    f.add(bump(ell((-0.12, -0.28, 0.05), (0.86, 0.50, 0.66)), 0.05, 2.6, 1.0), '#c4744c', 0.04, 0.02)
    f.add(bump(ell((0.52, -0.40, -0.44), (0.44, 0.34, 0.38)), 0.04, 3.4, 4.0), '#b5653f', 0.05, 0.02)
    f.add(bump(ell((-0.22, 0.22, 0.02), (0.44, 0.32, 0.40)), 0.03, 3.4, 2.0), '#cf8259', 0.08, 0.02)
    for x, y in ((-0.44, -0.10), (-0.20, -0.02), (0.05, -0.08)):
        f.cut(ell((x, y, -0.62), (0.10, 0.15, 0.10)), 0.06)
    return thing(f)


def t_sand():
    f = Field(0.006)
    f.add(lambda p: (p[:, 1] + 0.62 - 1.12 * np.exp(-(p[:, 0] ** 2 * 1.5 + p[:, 2] ** 2 * 2.0)) - 0.035 * np.sin(p[:, 0] * 9 + p[:, 2] * 5 + np.sin(p[:, 2] * 4))) * 0.55, '#ecc987', 0)
    f.cut(lambda p: 1.02 - np.hypot(p[:, 0], p[:, 2] * 1.15), 0.10)
    f.cut(below(-0.72), 0.02)
    f.speck('#c99a55', 9.0, 0.55, 0.6, 2.0)
    return thing(f)


def t_iron():
    f = Field(0.004)
    f.add(slab(poly2([(-0.92, -0.62), (0.52, -0.62), (0.38, -0.12), (-0.78, -0.12)]), (0, 0, 0.18), 0.42, 0.04), '#8d99a6', 0)
    f.add(slab(poly2([(-0.40, -0.12), (0.92, -0.12), (0.78, 0.36), (-0.26, 0.36)]), (0, 0, -0.02), 0.40, 0.04), '#a5b0bb', 0.0, 0.006)
    f.fade('#d5dde4', 0.18, 0.40, 0.6)
    f.speck('#a4552f', 3.6, 0.62, 0.55, 5.0)
    return thing(f)


def t_olivine():
    f = Field(0.006)
    f.add(bump(ell((0, -0.60, 0), (0.86, 0.24, 0.70)), 0.05, 3.0, 1.0), '#5c564f', 0, 0.03)
    _crystals(f, ((-0.05, 0.0, 1.30, 0.34, 4, 0.5), (0.50, -0.20, 0.95, 0.25, 24, 4.2), (-0.52, -0.14, 1.02, 0.26, 22, 1.9), (0.10, -0.46, 0.60, 0.20, 26, 3.1)), '#7da626', '#d3e67a', 4)
    return thing(f)


def t_quartz():
    f = Field(0.006)
    f.add(bump(ell((0, -0.60, 0), (0.86, 0.24, 0.70)), 0.05, 3.0, 1.0), '#6f6a7c', 0, 0.03)
    _crystals(f, ((0.0, 0.0, 1.50, 0.26, 4, 0.5), (0.46, -0.22, 1.02, 0.19, 24, 4.2), (-0.46, -0.16, 1.14, 0.20, 22, 1.9), (0.12, -0.48, 0.70, 0.16, 26, 3.1), (-0.30, 0.42, 0.80, 0.17, 26, 0.9)), '#8f7fc0', '#e4dbfa')
    return thing(f)


def t_obsidian():
    f = Field(0.0)
    cuts = ((0.62, 0.30, -0.72, 0.60), (-0.70, 0.40, -0.55, 0.62), (0.10, 0.92, -0.35, 0.60), (0.75, 0.55, 0.30, 0.66), (-0.45, 0.80, 0.35, 0.62), (0.15, -0.30, -0.95, 0.52), (-0.95, -0.15, 0.10, 0.80), (0.95, -0.20, -0.10, 0.84))
    def rock(p):
        d = ell((0, 0, 0), (1.05, 0.85, 0.85))(p)
        for x, y, z, w in cuts:
            n = np.array([x, y, z]) / np.linalg.norm([x, y, z])
            d = np.maximum(d, p @ n - w)
        return d
    f.add(rock, '#2b2838', 0)
    f.fade('#6a6385', 0.10, 0.75, 0.75)
    for x, y, z, r in ((0.80, -0.52, -0.42, 0.24), (-0.72, -0.56, -0.50, 0.20)):
        f.add(box((x, y, z), (r, r * 0.6, r * 0.8), 0.02), '#38344a', 0.0, 0.004)
    f.cut(below(-0.70), 0.0)
    return thing(f)


def t_ice():
    f = Field(0.006)
    for x, y, z, s, a in ((-0.30, -0.22, 0.05, 0.44, 14), (0.52, -0.34, -0.20, 0.32, -22), (0.02, 0.44, 0.02, 0.27, 38)):
        f.add(rot(box((x, y, z), (s, s, s), 0.09), (0, a, 0), (x, y, z)), '#a9d8ee', 0.02, 0.02)
        f.paint(box((x, y + s, z), (s * 0.8, 0.05, s * 0.8), 0.02), '#ffffff', 0.06, 0.9)
    return thing(f)


MODELS = {name: globals()[name] for name in
          ['t_map', 't_starbook', 't_planet', 't_album', 't_note', 't_home', 't_bag', 'skyletter', 't_heart', 'starface', 't_fuel', 't_clock', 't_crate', 't_lock', 't_nose', 't_tail', 't_dance',
           't_bell', 't_knob', 't_inkpad', 't_puck',
           't_clay', 't_sand', 't_ice', 't_quartz', 't_olivine', 't_iron', 't_obsidian']}
