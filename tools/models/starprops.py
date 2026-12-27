"""유명한 별 마을 일곱 곳의 집·상징물·소품. 단위는 인형과 같다(사람 키 2). 문은 앞(-Z)을 본다."""
import numpy as np

from sdf import *
from heroes import part, RED, REDD, CREAM, INK, BLUE, MUSTARD, BRASS
from props import house, small, big, door, glass, leafball, sectors, WOOD, WOODD, WHITE, GLOW

SNOW = '#f7fafc'


def bend(points, radii, steps=7):
    """점들을 부드럽게 이은 관. chain 은 마디가 각져 보인다."""
    P, R = np.array(points, float), np.array(radii, float)
    out, rad = [], []
    for i in range(len(P) - 1):
        a, b, c, d = P[max(i - 1, 0)], P[i], P[i + 1], P[min(i + 2, len(P) - 1)]
        for k in range(steps):
            t = k / steps
            out.append(tuple(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3)))
            rad.append(float(R[i] + (R[i + 1] - R[i]) * t))
    out.append(tuple(P[-1]))
    rad.append(float(R[-1]))
    return chain(out, rad)


def lattice(g, xs, y, w, h):
    """창호지 창의 문살을 그린다."""
    for x in xs:
        for d in (-w * 0.34, w * 0.34):
            g.paint(lambda p, c=x + d: np.abs(p[:, 0] - c) - 0.026, WOODD, 0.012)
        for d in (-h * 0.34, h * 0.34):
            g.paint(lambda p, x=x, c=y + d: np.maximum(np.abs(p[:, 1] - c) - 0.026, np.abs(p[:, 0] - x) - w - 0.05), WOODD, 0.012)


# ── 시리우스: 줄다리기 마당 ──

def balance():
    """윗접시저울. 커다란 해 모형과 콩알 같은 아우별이 나란히 맞먹는다."""
    f = Field(0.016)
    f.add(cyl((0, 0.16, 0), 1.45, 0.16, 0.10), '#5d7fa6', 0)
    f.add(cyl((0, 0.42, 0), 1.05, 0.12, 0.08), '#e6edf2', 0.03, 0.02)
    f.add(rev([(0.42, 0.0), (0.24, 0.55), (0.17, 1.6), (0.17, 4.1), (0.26, 4.6), (0.16, 4.9)], (0, 0.5, 0), 0.04), BRASS, 0.05, 0.03)
    for y in (1.7, 3.2, 4.4):
        f.add(torus((0, y, 0), 0.20, 0.075), '#c98f3c', 0.02, 0.02)
    f.add(cap((-2.75, 5.35, 0), (2.75, 5.35, 0), 0.125), BRASS, 0.05, 0.03)
    f.add(sphere((0, 5.42, 0), 0.33), '#c98f3c', 0.05, 0.02)
    f.add(slab(star2(0.62, 0.27), (0, 6.18, 0), 0.10, 0.06), '#eaf4ff', 0.04, 0.02)
    f.add(slab(poly2([(-0.075, 0.0), (0, -1.15), (0.075, 0.0)]), (0, 5.10, -0.30), 0.03, 0.02), RED, 0.0, 0.01)
    f.add(slab(lambda x, y: np.maximum(np.abs(np.sqrt(x * x + y * y) - 1.15) - 0.05, y + 0.72), (0, 5.10, -0.27), 0.035, 0.02), '#e6edf2', 0.0, 0.01)
    for s_ in (-1, 1):
        x = 2.72 * s_
        f.add(sphere((x, 5.35, 0), 0.20), '#c98f3c', 0.03, 0.02)
        for k in range(3):
            a = k / 3 * 2 * np.pi + 0.5
            f.add(cap((x, 5.25, 0), (x + np.cos(a) * 1.02, 2.62, np.sin(a) * 1.02), 0.062), '#8b6a34', 0.0, 0.01)
        f.add(minus(inter(ell((x, 2.72, 0), (1.18, 0.50, 1.18)), below(2.72), k=0.03), ell((x, 2.86, 0), (1.08, 0.47, 1.08)), 0.02), BRASS, 0.02, 0.02)
        f.add(torus((x, 2.70, 0), 1.13, 0.065), '#c98f3c', 0.01, 0.02)
    f.add(bump(sphere((-2.72, 3.28, 0), 0.88), 0.012, 5.0), '#f3c14a', 0.0, 0.03)                      # 해만큼 무거운 공
    f.paint(sphere((-2.95, 3.72, -0.55), 0.42), '#ffe9a8', 0.25, 0.8)
    f.cut(below(-0.2), 0.0)
    g = Field(0.0).add(sphere((2.72, 3.02, 0), 0.20), '#ffffff', 0)                                   # 지구만 한 아우별
    g.add(slab(star2(0.66, 0.085, 4), (2.72, 3.02, 0), 0.045, 0.03), '#dff0ff', 0.0, 0.01)
    return big(f, ext=4.2, cell=0.085, h=6.8, extra=dict(dwarf=(g, 'glow')))


def wolfden():
    """귀가 쫑긋한 둥근 굴집."""
    snow, sky, deep = '#eaf2f7', '#9cbedd', '#4f749f'
    f = Field(0.016)
    f.add(bump(ell((0, 0.35, 0.15), (2.05, 2.25, 1.85)), 0.03, 2.2), sky, 0)
    f.paint(ell((0, 2.30, 0.30), (1.75, 1.10, 1.70)), snow, 0.22, 0.95)
    for s_ in (-1, 1):                                                                                 # 두 귀
        ear = inter(cone((0.98 * s_, 1.85, 0.15), (1.42 * s_, 3.35, 0.15), 0.62, 0.10), box((1.15 * s_, 2.5, 0.15), (1.0, 1.3, 0.30), 0.15), k=0.08)
        f.add(ear, sky, 0.14, 0.06)
        f.paint(ell((1.14 * s_, 2.42, -0.20), (0.27, 0.56, 0.22)), '#f0b9b4', 0.05, 0.95)
        f.paint(inter(ear, above(2.98)), deep, 0.05)
    f.add(inter(cyl((0, 0.86, -1.52), 0.98, 0.42, 0.10, axis='z'), above(0.0)), snow, 0.10, 0.04)
    f.cut(inter(cyl((0, 0.86, -1.95), 0.70, 0.30, 0.05, axis='z'), above(0.0)), 0.03, deep)
    f.add(inter(cyl((0, 0.84, -1.70), 0.74, 0.07, 0.03, axis='z'), above(0.02)), deep, 0.0, 0.01)       # 둥근 문
    f.add(slab(star2(0.26, 0.11), (0, 1.00, -1.80), 0.05, 0.02), '#ffe9a8', 0.0, 0.01)
    f.add(sphere((0.42, 0.72, -1.80), 0.065), BRASS, 0.0, 0.01)
    f.add(sphere((0, 1.98, -1.62), 0.17), INK, 0.03, 0.02)                                              # 문 위의 코
    for i in range(7):                                                                                   # 발치의 털
        a = np.pi * (0.10 + 0.80 * i / 6)
        x, z = -np.cos(a) * 2.05, 0.15 - np.sin(a) * 1.80
        if abs(x) > 0.95:
            f.add(cone((x * 0.92, 0.42, z * 0.92), (x * 1.10, 0.04, z * 1.10), 0.26, 0.08), snow, 0.10, 0.05)
    f.cut(below(-0.16), 0.0)
    g = glass(sphere((1.32, 1.42, -1.12), 0.24), sphere((-1.32, 1.42, -1.12), 0.24))
    return house(f, ext=2.6, h=3.8, extra=dict(glass=(g, 'glow')))


def silvertree():
    """잎이 은빛인 자작나무."""
    f = Field(0.010)
    f.add(chain([(0, 0, 0), (0.05, 0.8, 0), (-0.02, 1.7, 0), (0.02, 2.5, 0)], [0.15, 0.115, 0.095, 0.06]), '#eef1f2', 0)
    for y, x in ((0.45, 0.10), (0.85, -0.06), (1.22, 0.08), (1.62, -0.07)):
        f.paint(ell((x, y, -0.10), (0.09, 0.028, 0.08)), '#54617a', 0.010)
    f.add(cap((0, 1.35, 0), (0.42, 1.75, 0.06), 0.050), '#eef1f2', 0.04)
    f.add(cap((0, 1.55, 0), (-0.40, 1.92, -0.06), 0.046), '#eef1f2', 0.04)
    leafball(f, (0, 2.62, 0), 0.60, '#a9c6d8', '#e9f3f8', 1.0)
    leafball(f, (0.50, 2.02, 0.05), 0.42, '#9bbbd1', '#dcebf3', 2.0)
    leafball(f, (-0.48, 2.14, -0.05), 0.44, '#9bbbd1', '#dcebf3', 3.0)
    f.cut(below(-0.12), 0.0)
    return small(f, ext=1.75, cell=0.045, h=3.2)


def ropepost():
    """줄다리기 줄을 감아 둔 말뚝."""
    f = Field(0.006)
    f.add(cyl((0, 0.55, 0), 0.20, 0.55, 0.06), '#7a5138', 0)
    f.add(cyl((0, 1.10, 0), 0.27, 0.07, 0.05), '#5d7fa6', 0.02, 0.01)
    for i in range(5):
        f.add(rot(torus((0, 0.30 + i * 0.125, 0), 0.265, 0.074), (4 - 2 * (i % 2) * 4, 0, 5), (0, 0.3 + i * 0.125, 0)), '#e3cf9f' if i % 2 else '#d6bd86', 0.0, 0.01)
    f.add(chain([(0.26, 0.32, -0.05), (0.52, 0.10, -0.10), (0.80, 0.07, 0.10), (0.92, 0.07, 0.40), (0.62, 0.07, 0.56), (0.42, 0.07, 0.36)], [0.070] * 6), '#e3cf9f', 0.01, 0.01)
    f.cut(below(-0.10), 0.0)
    return small(f, ext=1.05, cell=0.031, h=1.3)


def teamflag():
    """청군 백군 깃발."""
    f = Field(0.005)
    f.add(cyl((0, 0.05, 0), 0.26, 0.07, 0.04), '#5d7fa6', 0)
    f.add(cap((0, 0.05, 0), (0, 2.30, 0), 0.040), '#e6edf2', 0.02, 0.01)
    f.add(sphere((0, 2.36, 0), 0.085), BRASS, 0.01, 0.01)
    wave = lambda p: 0.085 * np.sin(p[:, 0] * 5.2 + 0.4) * np.clip(p[:, 0] * 1.4, 0, 1)
    flag = slab(poly2([(0.03, 2.20), (1.12, 2.02), (0.90, 1.78), (1.12, 1.52), (0.03, 1.36)]), (0, 0, 0), 0.030, 0.02)
    def waved(p):
        q = p.copy()
        q[:, 2] -= wave(p)
        return flag(q) * 0.85
    f.add(waved, '#3f6ea6', 0.0, 0.01)
    f.paint(lambda p: np.maximum(slab(star2(0.24, 0.10), (0.46, 1.78, 0), 0.5)(p), 0.1 - p[:, 0]), '#ffffff', 0.012)
    f.cut(below(-0.10), 0.0)
    return small(f, ext=1.35, cell=0.032, h=2.5)


# ── 북극성: 길잡이 쉼터 ──

def signpost():
    """갈림길 푯말. 화살표마다 다른 천체로 가는 길을 그려 두었다."""
    f = Field(0.018)
    f.add(bend([(0, 0, 0), (0.05, 2.4, 0), (-0.04, 5.0, 0), (0.0, 6.9, 0)], [0.34, 0.27, 0.23, 0.18]), WOODD, 0)
    f.add(bump(ell((0, 0.02, 0), (1.45, 0.42, 1.25)), 0.04, 3.0), SNOW, 0.12, 0.05)
    b = Field(0.010)                                                                                      # 널판은 그림이 또렷하도록 촘촘히 뜬다
    boards = ((6.05, 1, 8, 2.35, '#d9503c'), (5.18, -1, -14, 2.55, '#e9ad35'), (4.34, 1, -22, 2.15, '#4f8ab8'), (3.50, -1, 18, 2.40, '#f3e6cf'), (2.68, 1, 12, 1.95, '#5f9b6f'))
    for i, (y, s_, turn, w, col) in enumerate(boards):
        shape = poly2([(-0.50 * s_, 0.33), (w * 0.80 * s_, 0.33), (w * s_, 0.0), (w * 0.80 * s_, -0.33), (-0.50 * s_, -0.33)][::s_])
        tilt = lambda q, y=y, turn=turn, i=i: rot(q, (0, turn, 3.0 * (-1) ** i), (0, y, 0))
        board = tilt(slab(shape, (0, y, -0.32), 0.085, 0.035, grow=0.02))
        b.add(board, col, 0.0, 0.008)
        ink = INK if i == 3 else '#fffaf0'
        cx = w * 0.40 * s_                                                                              # 그림: 별 고리 달 두별 소용돌이
        mark = lambda g, dx=0.0, cx=cx, y=y: tilt(slab(g, (cx + dx, y, -0.40), 0.10))
        if i == 0:
            b.paint(mark(star2(0.25, 0.11)), ink, 0.010)
        elif i == 1:
            b.paint(mark(circle2(0.145)), ink, 0.010)
            b.paint(mark(lambda x, z: np.abs(np.sqrt(x * x + ((z + x * 0.25) * 2.8) ** 2) - 0.32) * 0.5 - 0.022), ink, 0.010)
        elif i == 2:
            b.paint(mark(lambda x, z: np.maximum(np.sqrt(x * x + z * z) - 0.22, 0.19 - np.sqrt((x - 0.11) ** 2 + (z - 0.06) ** 2))), ink, 0.010)
        elif i == 3:
            for dx in (-0.19, 0.19):
                b.paint(mark(circle2(0.13), dx), ink, 0.010)
        else:
            turnx = [(np.cos(a) * 0.024 * a, np.sin(a) * 0.024 * a) for a in np.linspace(1.0, 10.2, 40)]
            b.paint(mark(lambda x, z, turnx=turnx: np.min([np.sqrt((x - u) ** 2 + (z - v) ** 2) for u, v in turnx], axis=0) - 0.030), ink, 0.010)
        b.add(tilt(inter(slab(shape, (0, y, -0.32), 0.125, 0.05, grow=0.055), above(y + 0.285), k=0.04)), SNOW, 0.02, 0.008)          # 눈 모자
        b.add(sphere((0, y, -0.43), 0.075), BRASS, 0.0, 0.008)
    f.add(slab(star2(0.80, 0.34), (0, 7.55, 0), 0.14, 0.10), '#f3c14a', 0.05, 0.03)
    f.add(bend([(0.10, 1.95, -0.1), (0.75, 2.05, -0.35), (0.86, 1.86, -0.40)], [0.060, 0.055, 0.050]), WOODD, 0.02, 0.01)
    for y in (1.72, 1.02):
        f.add(cyl((0.86, y, -0.40), 0.28, 0.05, 0.03), WOODD, 0.0, 0.01)
    f.cut(below(-0.25), 0.0)
    g = Field(0.0).add(cyl((0.86, 1.37, -0.40), 0.235, 0.30, 0.10), GLOW, 0)
    made = big(f, ext=4.3, cell=0.080, h=8.4, extra=dict(lantern=(g, 'glow')))
    made['parts']['boards'] = part(b, cell=0.046, ext=2.9, ao=0.35, center=(0, 4.4, 0))
    return made


def lodge():
    """눈 덮인 주막."""
    f = Field(0.016)
    f.add(box((0, 0.16, 0), (2.05, 0.16, 1.65), 0.10), '#b9a88c', 0)
    f.add(box((0, 1.15, 0.05), (1.72, 0.95, 1.30), 0.12), '#f1e3c4', 0.03, 0.03)
    for x in (-1.66, -0.72, 0.72, 1.66):
        f.add(cap((x, 0.3, -1.28), (x, 2.05, -1.28), 0.105), WOODD, 0.02, 0.02)
    f.add(cap((-1.75, 2.02, -1.28), (1.75, 2.02, -1.28), 0.11), WOODD, 0.02, 0.02)
    roof = inter(ell((0, 1.72, 0.05), (2.75, 1.62, 2.25)), above(1.98), k=0.18)
    f.add(roof, '#c9a562', 0.04, 0.03)
    for i in range(-5, 6):                                                                             # 이엉 골
        f.paint(lambda p, i=i: np.maximum(np.abs(p[:, 0] - i * 0.48) - 0.035, 1.9 - p[:, 1]), '#a27f42', 0.03, 0.8)
    f.add(bump(inter(ell((0, 1.80, 0.05), (2.58, 1.72, 2.10)), above(2.46), k=0.10), 0.04, 2.6, 2.0), SNOW, 0.05, 0.03)
    for x, h in ((-1.9, 0.34), (-1.25, 0.24), (1.35, 0.30), (2.0, 0.22)):                                # 고드름
        f.add(cone((x, 2.02, -1.55 + 0.30 * abs(x) * 0.3), (x, 2.02 - h, -1.55 + 0.30 * abs(x) * 0.3), 0.075, 0.018), '#dcebf4', 0.02, 0.01)
    door(f, 0, -1.28, 0.42, 1.30, '#8a4b32', y=0.3)
    f.add(box((0, 0.10, -1.95), (0.95, 0.10, 0.36), 0.06), '#d8cdb8', 0.02, 0.02)                      # 댓돌
    for x in (-0.24, 0.24):
        f.add(ell((x, 0.25, -1.98), (0.12, 0.07, 0.20)), '#4f8ab8', 0.02, 0.01)
    f.add(bend([(1.72, 2.00, -1.35), (2.15, 2.18, -1.55), (2.30, 1.98, -1.62)], [0.060, 0.055, 0.050]), WOODD, 0.02, 0.01)
    for y in (1.78, 1.02):
        f.add(cyl((2.30, y, -1.62), 0.20, 0.045, 0.02), WOODD, 0.0, 0.01)
    f.cut(below(-0.14), 0.0)
    g = glass(box((-1.14, 1.28, -1.30), (0.30, 0.34, 0.09), 0.03), box((1.14, 1.28, -1.30), (0.30, 0.34, 0.09), 0.03), ell((2.30, 1.40, -1.62), (0.27, 0.35, 0.27)))
    lattice(g, (-1.14, 1.14), 1.28, 0.30, 0.34)
    return house(f, ext=3.0, h=3.8, extra=dict(glass=(g, 'glow')))


def snowfir():
    """눈을 인 전나무."""
    f = Field(0.010)
    f.add(cap((0, 0, 0), (0, 0.6, 0), 0.13), WOODD, 0)
    for i, (y, r, h) in enumerate(((0.42, 0.98, 0.86), (0.98, 0.80, 0.78), (1.50, 0.60, 0.70), (1.98, 0.40, 0.62))):
        f.add(lambda p, y=y, r=r, h=h, i=i: (np.maximum((np.sqrt(p[:, 0] ** 2 + p[:, 2] ** 2) * (1.0 + 0.07 * np.cos(np.arctan2(p[:, 2], p[:, 0]) * 8 + i))) - r * (1 - np.clip((p[:, 1] - y) / h, 0, 1)), np.maximum(y - p[:, 1], p[:, 1] - y - h))) * 0.62 - 0.035,
              '#3f7a63', 0.02, 0.01)
        f.add(lambda p, y=y, r=r, h=h, i=i: (np.maximum((np.sqrt(p[:, 0] ** 2 + p[:, 2] ** 2) * (1.0 + 0.12 * np.cos(np.arctan2(p[:, 2], p[:, 0]) * 5 + i * 2.0))) - r * 0.90 * (1 - np.clip((p[:, 1] - y - 0.10) / h, 0, 1)), np.maximum(y + 0.24 - p[:, 1], p[:, 1] - y - h - 0.04))) * 0.62 - 0.045,
              SNOW, 0.02, 0.01)
    f.add(sphere((0, 2.62, 0), 0.075), SNOW, 0.04, 0.01)
    f.cut(below(-0.12), 0.0)
    return small(f, ext=1.5, cell=0.042, h=2.7)


def stonecairn():
    """지나는 사람마다 하나씩 얹은 돌탑."""
    f = Field(0.010)
    rng = np.random.RandomState(8)
    y = 0.0
    for i, (r, h) in enumerate(((0.62, 0.20), (0.54, 0.17), (0.47, 0.17), (0.40, 0.14), (0.33, 0.14), (0.25, 0.12), (0.17, 0.10))):
        col = ('#9aa3ab', '#b7bcbf', '#87919b', '#c4c0b6')[i % 4]
        f.add(bump(ell((rng.uniform(-0.05, 0.05), y + h, rng.uniform(-0.05, 0.05)), (r, h * 1.12, r * 0.92)), 0.018, 4.5, i), col, 0.0, 0.01)
        y += h * 1.80
    f.add(inter(lambda p: np.sqrt(p[:, 0] ** 2 + p[:, 2] ** 2) - 0.20, lambda p, y=y: np.abs(p[:, 1] - y + 0.02) - 0.05, k=0.05), SNOW, 0.05, 0.02)
    f.add(bump(ell((0.05, 0.02, 0), (0.95, 0.13, 0.85)), 0.02, 4.0), SNOW, 0.08, 0.03)
    f.cut(below(-0.10), 0.0)
    return small(f, ext=1.15, cell=0.034, h=2.0)


def silklantern():
    """길가의 청사초롱."""
    f = Field(0.005)
    f.add(bend([(0, 0, 0), (0.02, 1.4, 0), (0.0, 2.05, 0), (0.26, 2.28, 0), (0.46, 2.16, 0)], [0.055, 0.048, 0.045, 0.042, 0.036]), WOODD, 0)
    f.add(ell((0, 0.02, 0), (0.34, 0.13, 0.30)), SNOW, 0.05, 0.02)
    f.add(cap((0.46, 2.16, 0), (0.46, 1.98, 0), 0.016), '#5e1b15', 0.0, 0.006)
    for y, r in ((1.95, 0.15), (1.04, 0.13)):
        f.add(cyl((0.46, y, 0), r, 0.04, 0.02), '#3a2a22', 0.0, 0.008)
    f.add(chain([(0.46, 1.0, 0), (0.45, 0.80, 0.01), (0.47, 0.62, 0)], [0.034, 0.030, 0.012]), '#d9503c', 0.0, 0.008)
    f.cut(below(-0.10), 0.0)
    g = Field(0.0).add(ell((0.46, 1.50, 0), (0.285, 0.43, 0.285)), '#e2574c', 0)
    g.paint(below(1.50), '#4f7fc0', 0.02)
    g.paint(lambda p: np.abs(p[:, 1] - 1.50) - 0.035, '#fff1cf', 0.01)
    return small(f, ext=1.05, cell=0.030, h=2.4, extra=dict(silk=(g, 'glow')))


# ── 베텔게우스: 숨 고르는 언덕 ──

def bigcake():
    """천만 살 생일 케이크. 초 하나가 백만 살이다."""
    cream, orange, rust, white = '#fbe9cd', '#f0924a', '#c8482b', '#fffaf0'
    f = Field(0.018)
    f.add(cyl((0, 0.14, 0), 3.35, 0.14, 0.10), '#e8b45e', 0)
    y = 0.28
    for i, (r, h, col) in enumerate(((2.75, 0.92, orange), (2.02, 0.80, cream), (1.28, 0.70, rust))):
        f.add(cyl((0, y + h, 0), r, h, 0.16), col, 0.0, 0.02)
        drip = lambda p, r=r, y=y, h=h, i=i: np.maximum(np.abs(np.sqrt(p[:, 0] ** 2 + p[:, 2] ** 2) - r) - 0.12,
                                                        -(p[:, 1] - (y + 2 * h - 0.42 - 0.24 * np.sin(np.arctan2(p[:, 2], p[:, 0]) * (9 - i * 2) + i) - 0.10 * np.sin(np.arctan2(p[:, 2], p[:, 0]) * (17 - i * 3)))) * 0.75)
        f.add(inter(drip, below(y + 2 * h + 0.03), k=0.06), white, 0.06, 0.02)                            # 흘러내린 크림
        f.add(cyl((0, y + 2 * h, 0), r + 0.02, 0.09, 0.07), white, 0.05, 0.02)
        n = (18, 13, 8)[i]
        for k in range(n):                                                                                # 단마다 두른 방울 크림
            a = k / n * 2 * np.pi
            f.add(sphere((np.cos(a) * (r + 0.10), y + 0.13, np.sin(a) * (r + 0.10)), 0.24 - 0.02 * i), white if i != 1 else '#f6b56a', 0.05, 0.02)
        y += 2 * h + 0.03
    flames = Field(0.0)
    spots = [(0.0, 0.0, y)] + [(np.cos(a) * 0.86, np.sin(a) * 0.86, y) for a in np.arange(5) / 5 * 2 * np.pi + 0.3] + \
            [(np.cos(a) * 1.68, np.sin(a) * 1.68, y - 1.40) for a in np.arange(4) / 4 * 2 * np.pi + 0.8]
    for i, (x, z, at) in enumerate(spots):
        h = 1.15 if i == 0 else 0.80
        f.add(cap((x, at, z), (x, at + h, z), 0.115 if i == 0 else 0.092), (white, '#7fc0cf', '#f3c14a', '#e88f79')[i % 4], 0.02, 0.02)
        flames.add(cone((x, at + h + 0.26, z), (x, at + h + 0.58, z), 0.165, 0.030), '#ffd257', 0.02)
    f.cut(below(-0.20), 0.0)
    return big(f, ext=3.8, cell=0.076, h=7.4, extra=dict(flames=(flames, 'glow')))


def baskethouse():
    """열기구 바구니 집."""
    wicker, dark, red = '#cf9a57', '#9a6a35', '#d9503c'
    f = Field(0.012)
    side_ = cyl((0, 0.98, 0), 1.50, 0.98, 0.18, r2=1.72)
    weave = lambda p: 0.030 * np.sign(np.sin(np.arctan2(p[:, 2], p[:, 0]) * 14)) * np.sin(p[:, 1] * 15.0) * (np.sqrt(p[:, 0] ** 2 + p[:, 2] ** 2) > 1.3)
    f.add(lambda p: side_(p) + weave(p) * 0.9, wicker, 0)
    f.paint(lambda p: np.maximum(np.sqrt(p[:, 0] ** 2 + p[:, 2] ** 2) - 1.5, 1.85 - p[:, 1]), '#b98a4c', 0.04)
    for y in (0.10, 1.02, 1.96):
        ring_ = torus((0, y, 0), 1.52 + y * 0.12, 0.13)
        f.add(minus(ring_, box((0, y, -1.75), (0.60, 0.4, 0.6)), 0.02) if y < 1.5 else ring_, dark, 0.03, 0.02)
    door(f, 0, -1.70, 0.44, 1.28, red, '#fbe9cd')
    f.add(box((0, 0.70, -1.55), (0.50, 0.66, 0.16), 0.03), '#fbe9cd', 0.02, 0.01)
    door(f, 0, -1.70, 0.44, 1.28, red, '#fbe9cd')
    for k in range(6):
        a = (k + 0.5) / 6 * 2 * np.pi
        f.add(cap((np.cos(a) * 1.68, 1.95, np.sin(a) * 1.68), (np.cos(a) * 0.92, 3.10, np.sin(a) * 0.92), 0.050), '#fbf3e4', 0.01, 0.01)
    f.add(torus((0, 3.10, 0), 0.92, 0.085), dark, 0.02, 0.02)
    f.add(ell((0, 4.62, 0), (1.78, 1.72, 1.78)), red, 0.0, 0.02)                                           # 풍선
    f.add(cone((0, 3.35, 0), (0, 3.95, 0), 0.86, 1.30), red, 0.25, 0.05)
    f.paint(lambda p: np.maximum(sectors(8)(p), 3.05 - p[:, 1]), '#ffd9a0', 0.03)
    f.paint(lambda p: np.abs(p[:, 1] - 4.62) - 0.17, '#f0924a', 0.03)
    f.add(sphere((0, 6.36, 0), 0.16), BRASS, 0.05, 0.02)
    for x, z in ((1.78, 0.15), (-1.72, 0.55), (-1.70, -0.30)):                                             # 모래주머니
        f.add(ell((x, 1.45, z), (0.17, 0.25, 0.17)), '#8fb0a8', 0.02, 0.01)
    f.cut(below(-0.14), 0.0)
    g = glass(sphere((1.19, 1.42, -1.27), 0.235), sphere((-1.19, 1.42, -1.27), 0.235))
    return house(f, ext=3.35, cell=0.066, h=6.5, extra=dict(glass=(g, 'glow')))


def balloontree():
    """풍선이 열리는 나무."""
    f = Field(0.008)
    f.add(chain([(0, 0, 0), (0.05, 0.55, 0), (-0.02, 1.05, 0)], [0.12, 0.085, 0.060]), '#8a5a3a', 0)
    rows = ((0.0, 2.30, 0.0, 0.46, '#e2574c'), (0.62, 1.88, 0.10, 0.38, '#f0924a'), (-0.60, 1.94, -0.08, 0.40, '#ffd27a'), (0.24, 1.72, -0.50, 0.33, '#fbe9cd'), (-0.22, 1.66, 0.46, 0.35, '#c8482b'), (0.36, 2.52, 0.38, 0.30, '#ffd27a'))
    for x, y, z, r, col in rows:
        f.add(chain([(0, 0.98, 0), (x * 0.45, 0.6 + y * 0.42, z * 0.45), (x, y - r * 0.98, z)], [0.030, 0.022, 0.018]), '#fbf3e4', 0.01, 0.006)
        f.add(ell((x, y, z), (r, r * 1.10, r)), col, 0.0, 0.006)
        f.add(cone((x, y - r * 1.20, z), (x, y - r * 1.04, z), 0.055, 0.02), col, 0.02, 0.006)
        f.paint(ell((x - r * 0.38, y + r * 0.45, z - r * 0.72), (r * 0.24, r * 0.17, r * 0.25)), '#fff4df', 0.03, 0.9)
    f.cut(below(-0.12), 0.0)
    return small(f, ext=1.6, cell=0.038, h=3.0)


def matchstick():
    """땅에 꽂힌 커다란 성냥."""
    f = Field(0.006)
    for x, z, h, lean in ((0, 0, 1.70, 0.05), (0.34, 0.16, 1.15, 0.16), (-0.28, 0.20, 0.86, -0.20)):
        f.add(rot(box((x, h * 0.5, z), (0.085, h * 0.5, 0.085), 0.02), (0, 25 * x, -np.degrees(lean)), (x, 0, z)), '#e9cf9c', 0.0, 0.006)
        top = (x + np.sin(lean) * h, np.cos(lean) * h + 0.04, z)
        f.add(ell(top, (0.150, 0.205, 0.150)), '#c8482b', 0.02, 0.01)
        f.paint(sphere((top[0] - 0.05, top[1] + 0.09, top[2] - 0.12), 0.055), '#f0924a', 0.02)
    f.add(bump(ell((0, 0.0, 0.05), (0.62, 0.13, 0.50)), 0.02, 5.0), '#8a5a4a', 0.05, 0.02)
    f.cut(below(-0.10), 0.0)
    return small(f, ext=1.05, cell=0.030, h=2.0)


def bubblestone():
    """부글부글 굳은 돌."""
    f = Field(0.012)
    rng = np.random.RandomState(12)
    f.add(bump(ell((0, 0.28, 0), (0.80, 0.46, 0.68)), 0.03, 3.0), '#a4513a', 0)
    for i in range(17):
        a, q = i * 2.399, 0.72 * np.sqrt((i + 0.6) / 17)
        r = rng.uniform(0.13, 0.30)
        x, z = np.cos(a) * q, np.sin(a) * q * 0.85
        f.add(sphere((x, 0.62 * np.sqrt(max(0.05, 1 - q * q)) + 0.02, z), r), ('#d97a45', '#c25a37', '#eda45f')[i % 3], 0.035, 0.02)
    f.cut(below(-0.14), 0.0)
    return small(f, ext=1.15, cell=0.036, h=1.1)


# ── 직녀성: 별빛 베틀 마을 ──

# 파장(nm)마다 눈에 보이는 색과 수소의 네 줄. 줄 자리는 실제 파장이다.
SPECTRUM = ((400, (0.33, 0.16, 0.58)), (430, (0.20, 0.22, 0.74)), (465, (0.10, 0.42, 0.84)), (492, (0.10, 0.66, 0.72)), (520, (0.24, 0.72, 0.34)),
            (555, (0.66, 0.80, 0.22)), (578, (0.98, 0.84, 0.22)), (600, (0.96, 0.58, 0.18)), (625, (0.86, 0.26, 0.16)), (680, (0.62, 0.10, 0.12)))
HYDROGEN = (410.17, 434.05, 486.13, 656.28)


def rainbow(f, shape, axis, violet, red, soft=0.05):
    """한 축을 따라 violet 자리에서 red 자리까지 무지개를 칠하고 수소의 검은 줄을 긋는다."""
    i = 'xyz'.index(axis)
    at = lambda nm: violet + (red - violet) * (nm - 400.0) / 280.0
    for k in range(len(SPECTRUM)):
        nm, col = SPECTRUM[k]
        lo = at(nm if k == 0 else (nm + SPECTRUM[k - 1][0]) / 2)
        hi = at(nm if k == len(SPECTRUM) - 1 else (nm + SPECTRUM[k + 1][0]) / 2)
        lo, hi = min(lo, hi), max(lo, hi)
        f.paint(lambda p, lo=lo, hi=hi: np.maximum(np.maximum(lo - p[:, i], p[:, i] - hi), shape(p) - 0.03), np.array(col), soft)
    for nm in HYDROGEN:
        f.paint(lambda p, x=at(nm): np.maximum(np.abs(p[:, i] - x) - abs(red - violet) * 0.011, shape(p) - 0.03), '#161a26', 0.012)


def bigloom():
    """직녀의 베틀. 짜던 천에 직녀성의 무지개와 검은 줄이 보인다."""
    wood, dark = '#b98a55', '#7a5138'
    f = Field(0.016)
    for x in (-2.35, 2.35):
        f.add(box((x, 2.75, 0.55), (0.17, 2.75, 0.20), 0.07), wood, 0.0, 0.02)
        f.add(box((x, 1.05, -1.25), (0.16, 1.05, 0.18), 0.07), wood, 0.0, 0.02)
        f.add(box((x, 0.28, -0.35), (0.19, 0.18, 1.55), 0.07), dark, 0.03, 0.02)
        f.add(cap((x, 5.30, 0.55), (x, 2.05, -1.25), 0.115), wood, 0.03, 0.02)
        f.add(sphere((x, 5.62, 0.55), 0.24), BRASS, 0.03, 0.02)
    for y, z, r, col in ((5.15, 0.55, 0.20, dark), (1.72, -1.28, 0.24, dark)):
        f.add(cyl((0, y, z), r, 2.62, 0.05, axis='x'), col, 0.02, 0.02)
    f.add(box((0, 0.95, -2.10), (1.35, 0.10, 0.36), 0.06), wood, 0.0, 0.02)                                                 # 앉을깨
    for x in (-1.1, 1.1):
        f.add(cap((x, 0.05, -2.10), (x, 0.90, -2.10), 0.10), dark, 0.02, 0.02)
    f.add(minus(cyl((1.9, 0.42, -2.6), 0.55, 0.42, 0.08), cyl((1.9, 0.60, -2.6), 0.45, 0.42, 0.05), 0.02), '#cf9a57', 0.02, 0.02)     # 실타래 바구니
    for x, z, col in ((1.70, -2.70, '#f0b3bd'), (2.12, -2.55, '#a9c3ea'), (1.86, -2.38, '#f3f1ea')):
        f.add(sphere((x, 0.86, z), 0.24), col, 0.0, 0.01)
    f.cut(below(-0.20), 0.0)
    c = Field(0.004)                                                                                                         # 짜던 천
    lean = lambda q: rot(q, (-27.5, 0, 0), (0, 3.42, -0.36))
    cloth = lean(box((0, 3.42, -0.36), (1.96, 1.92, 0.070), 0.03))
    c.add(cloth, '#fbf7ec', 0.0, 0.006)
    rainbow(c, cloth, 'x', 1.96, -1.96)
    c.paint(lambda p: np.maximum(np.maximum(4.02 - p[:, 1], cloth(p) - 0.03), 0.040 - np.abs(((p[:, 0] * 4.6) % 1.0) - 0.5) * 0.2), '#fbf7ec', 0.010, 0.9)         # 아직 짜지 않은 날실
    c.add(lean(box((0, 4.08, -0.36), (2.14, 0.115, 0.17), 0.06)), wood, 0.0, 0.01)                                             # 바디
    c.add(lean(ell((-0.85, 3.72, -0.52), (0.50, 0.115, 0.13))), RED, 0.0, 0.01)                                                # 북
    c.add(lean(ell((-0.85, 3.72, -0.62), (0.20, 0.055, 0.06))), '#f3f1ea', 0.0, 0.006)
    made = big(f, ext=3.3, cell=0.074, h=6.0)
    made['parts']['cloth'] = part(c, cell=0.044, ext=2.4, ao=0.25, center=(0, 3.42, -0.30))
    return made


def spoolhouse():
    """실패 집. 굴뚝은 바늘이다."""
    wood, thread, light = '#c99a62', '#8fb0e0', '#c3d5f0'
    f = Field(0.012)
    f.add(cyl((0, 0.24, 0), 1.95, 0.24, 0.12), wood, 0)
    f.add(lambda p: cyl((0, 1.62, 0), 1.48, 1.22, 0.10)(p) - 0.055 * np.abs(np.sin(p[:, 1] * 13.0)), thread, 0.0, 0.02)
    for y in (0.75, 1.18, 2.35, 2.62):
        f.paint(lambda p, y=y: np.maximum(np.abs(p[:, 1] - y) - 0.115, 1.3 - np.sqrt(p[:, 0] ** 2 + p[:, 2] ** 2)), light, 0.03)
    f.add(cyl((0, 3.06, 0), 1.95, 0.22, 0.12), wood, 0.0, 0.02)
    f.paint(lambda p: np.maximum(np.abs(np.sqrt(p[:, 0] ** 2 + p[:, 2] ** 2) - 1.45) - 0.05, 3.15 - p[:, 1]), '#e3bf8c', 0.03)
    f.add(cyl((0, 3.36, 0), 0.62, 0.14, 0.08), '#e3bf8c', 0.02, 0.02)
    door(f, 0, -1.46, 0.44, 1.30, '#cf4632', '#fbf3e4', y=0.42)
    f.add(box((0, 0.12, -2.05), (0.66, 0.12, 0.34), 0.06), '#e3bf8c', 0.02, 0.02)
    f.add(chain([(0.85, 3.0, 0.55), (0.98, 4.4, 0.60), (1.06, 5.25, 0.63)], [0.05, 0.085, 0.10]), '#dfe6ea', 0.0, 0.01)                # 바늘 굴뚝
    f.add(torus((1.10, 5.52, 0.64), 0.17, 0.062, axis='z'), '#dfe6ea', 0.03, 0.01)
    f.add(chain([(1.10, 5.45, 0.60), (0.55, 5.05, 0.10), (-0.35, 4.20, -0.55), (-1.30, 3.45, -0.95), (-1.72, 2.55, -0.80)], [0.040] * 5), '#f0b3bd', 0.0, 0.01)       # 실
    f.cut(below(-0.12), 0.0)
    g = glass(sphere((0.98, 1.78, -1.22), 0.23), sphere((-0.98, 1.78, -1.22), 0.23))
    return house(f, ext=2.9, h=5.4, extra=dict(glass=(g, 'glow')))


def mulberry():
    """누에고치가 열린 뽕나무."""
    f = Field(0.010)
    f.add(chain([(0, 0, 0), (0.06, 0.7, 0), (-0.02, 1.25, 0)], [0.17, 0.12, 0.09]), '#9a7a5a', 0)
    leafball(f, (0, 1.95, 0), 0.72, '#8dbb93', '#cfe6c4', 1.0)
    leafball(f, (0.56, 1.58, 0.08), 0.46, '#7fae88', '#c0dcb8', 2.0)
    leafball(f, (-0.54, 1.64, -0.06), 0.46, '#7fae88', '#c0dcb8', 3.0)
    for x, y, z, t in ((0.34, 2.02, -0.62, 20), (-0.36, 1.78, -0.62, -25), (0.02, 1.50, -0.60, 10), (0.72, 1.42, -0.34, 35), (-0.80, 1.98, -0.22, -30), (-0.05, 2.42, -0.46, 0)):
        f.add(rot(ell((x, y, z), (0.095, 0.155, 0.095)), (0, 0, t), (x, y, z)), '#fffaf0', 0.015, 0.008)
    f.cut(below(-0.12), 0.0)
    return small(f, ext=1.6, cell=0.042, h=2.7)


def pincushion():
    """바늘꽂이. 색 구슬 시침핀이 꽂혀 있다."""
    f = Field(0.008)
    body = lambda p: ell((0, 0.42, 0), (0.72, 0.46, 0.72))(p) + 0.045 * np.abs(np.cos(np.arctan2(p[:, 2], p[:, 0]) * 4)) ** 8
    f.add(body, '#e58f98', 0)
    f.add(ell((0, 0.88, 0), (0.17, 0.05, 0.17)), '#fbf3e4', 0.03, 0.01)
    rng = np.random.RandomState(3)
    for i in range(9):
        a = i * 2.399 + 0.4
        q = 0.16 + 0.36 * np.sqrt(i / 9)
        x, z = np.cos(a) * q, np.sin(a) * q
        base = (x, 0.42 + 0.44 * np.sqrt(max(0.1, 1 - (q / 0.72) ** 2)), z)
        tip = (x * 1.7, base[1] + rng.uniform(0.42, 0.72), z * 1.7)
        f.add(cap(base, tip, 0.020), '#dfe6ea', 0.0, 0.004)
        f.add(sphere(tip, 0.082), ('#cf4632', '#e9ad35', '#4f7fc0', '#7fae88')[i % 4], 0.0, 0.006)
    f.cut(below(-0.05), 0.0)
    return small(f, ext=1.05, cell=0.030, h=1.6)


def spinwheel():
    """물레."""
    wood, dark = '#b98a55', '#7a5138'
    f = Field(0.005)
    f.add(box((0, 0.12, 0), (0.98, 0.07, 0.15), 0.04), dark, 0)
    for x in (-0.80, 0.80):
        f.add(box((x, 0.06, 0), (0.10, 0.06, 0.40), 0.03), dark, 0.02, 0.01)
    f.add(torus((-0.34, 0.98, 0), 0.68, 0.055, axis='z'), wood, 0.0, 0.01)
    for k in range(8):
        a = k / 8 * np.pi * 2
        f.add(cap((-0.34, 0.98, 0), (-0.34 + np.cos(a) * 0.68, 0.98 + np.sin(a) * 0.68, 0), 0.026), wood, 0.01, 0.01)
    f.add(cyl((-0.34, 0.98, 0), 0.115, 0.15, 0.04, axis='z'), dark, 0.02, 0.01)
    for z in (-0.17, 0.17):
        f.add(cap((-0.34, 0.98, z), (-0.34, 0.14, z), 0.045), dark, 0.02, 0.01)
    f.add(cap((0.74, 0.15, 0), (0.74, 0.72, 0), 0.055), dark, 0.02, 0.01)
    f.add(cone((0.74, 0.80, -0.36), (0.74, 0.80, 0.36), 0.045, 0.020), wood, 0.02, 0.01)
    f.add(ell((0.74, 0.80, -0.04), (0.155, 0.155, 0.22)), '#a9c3ea', 0.02, 0.01)
    f.add(cap((-0.30, 1.66, 0), (0.74, 0.94, 0), 0.022), '#fbf7ec', 0.0, 0.004)
    f.cut(below(-0.05), 0.0)
    return small(f, ext=1.2, cell=0.028, h=1.75)


# ── 견우성: 별소 언덕 ──

def magpie(f, at, turn, size=1.0, spread=0.0):
    """까치 한 마리. turn = 바라보는 방위(도, 0 이면 -Z). spread = 날개를 편 정도."""
    x, y, z = at
    s = size
    w = lambda shape: rot(shape, (0, turn, 0), at)
    p = lambda a, b, c: (x + a * s, y + b * s, z + c * s)
    black, white, blue = '#20242f', '#fbfaf5', '#35609c'
    f.add(w(ell(p(0, 0.26, 0.02), (0.19 * s, 0.175 * s, 0.30 * s))), black, 0.0, 0.01)
    f.paint(w(ell(p(0, 0.18, -0.10), (0.17 * s, 0.13 * s, 0.24 * s))), white, 0.012)
    f.add(w(sphere(p(0, 0.44, -0.24), 0.150 * s)), black, 0.03 * s, 0.01)
    f.add(w(cone(p(0, 0.43, -0.36), p(0, 0.41, -0.50), 0.045 * s, 0.014 * s)), '#3a3f4a', 0.0, 0.008)
    f.add(w(cone(p(0, 0.29, 0.24), p(0, 0.36, 0.78), 0.085 * s, 0.040 * s)), blue, 0.03 * s, 0.01)
    for d in (-1, 1):
        if spread > 0.0:                                                                                 # 양옆으로 편 날개
            f.add(w(ell(p(0.40 * d, 0.36, 0.04), (0.34 * s, 0.050 * s, 0.17 * s))), blue, 0.03 * s, 0.01)
            f.paint(w(ell(p(0.30 * d, 0.36, -0.06), (0.17 * s, 0.09 * s, 0.10 * s))), white, 0.012)
            f.paint(w(ell(p(0.70 * d, 0.36, 0.06), (0.14 * s, 0.09 * s, 0.17 * s))), black, 0.02)
        else:
            f.add(w(rot(ell(p(0.185 * d, 0.29, 0.06), (0.05 * s, 0.115 * s, 0.235 * s)), (0, -8 * d, 0), p(0.185 * d, 0.29, 0.06))), blue, 0.01, 0.01)
            f.paint(w(ell(p(0.215 * d, 0.35, -0.06), (0.05 * s, 0.05 * s, 0.09 * s))), white, 0.010)
        f.paint(w(sphere(p(0.090 * d, 0.480, -0.350), 0.045 * s)), white, 0.006)
        f.paint(w(sphere(p(0.084 * d, 0.480, -0.376), 0.024 * s)), black, 0.004)


def magpiebridge():
    """놓다 만 오작교. 까치들이 날개로 은하수 길을 떠받치고, 끝은 직녀성 쪽 하늘로 뻗다 만다."""
    f = Field(0.014)
    f.add(bump(ell((-3.3, 0.05, 0), (1.65, 0.85, 1.55)), 0.05, 2.0), '#86a961', 0)
    f.add(bump(ell((-4.05, 0.70, 0.55), (0.60, 0.50, 0.60)), 0.05, 3.0), '#9aa3a0', 0.06, 0.03)
    way = lambda t: (np.cos(np.pi * (0.96 - 0.62 * t)) * 4.05 + 0.75, np.sin(np.pi * (0.96 - 0.62 * t)) * 3.70 + 0.75 + 0.55 * t)
    n = 8
    b = Field(0.006)
    for i in range(n):                                                                                    # 앞뒤 두 줄로 서서 얼굴을 내민다
        x, y = way(i / (n - 1) * 0.94 + 0.03)
        for d in (-1, 1):
            magpie(b, (x + 0.12 * d, y - 0.74 + 0.07 * (i % 2), 0.52 * d), (0 if d < 0 else 180) + 14 * np.sin(i * 2.1 + d), 1.42, 1.0)
    f.add(bend([(-4.05, 1.0, 0.55), (-4.0, 2.6, 0.62)], [0.085, 0.065]), WOODD, 0.02, 0.01)                   # 솟대
    magpie(b, (-4.0, 2.55, 0.62), -70, 1.0)
    f.cut(below(-0.30), 0.0)
    g = Field(0.0)                                                                                         # 은하수 길
    pts = [way(t) + (0.0,) for t in np.linspace(0.0, 1.0, 34)]
    path = chain(pts, [0.10] * 34)
    flat = lambda p: path(np.stack([p[:, 0], p[:, 1], np.sign(p[:, 2]) * np.maximum(np.abs(p[:, 2]) - 0.62, 0)], 1))
    g.add(flat, '#cfe0fb', 0)
    rng = np.random.RandomState(5)
    for k in range(26):
        x, y = way(rng.uniform(0.02, 0.98))
        g.paint(sphere((x, y + 0.06, rng.uniform(-0.6, 0.6)), rng.uniform(0.07, 0.15)), '#ffffff', 0.03)
    for k, (dx, dy, r) in enumerate(((0.55, 0.10, 0.30), (1.10, 0.02, 0.22), (1.58, -0.12, 0.15))):         # 아직 놓이지 않은 자리의 별
        x, y = way(1.0)
        g.add(slab(star2(r, r * 0.42), (x + dx, y + dy, 0), 0.07, 0.04), '#ffffff', 0)
    made = big(f, ext=5.2, cell=0.078, h=6.0, extra=dict(milky=(g, 'glow')))
    made['parts']['birds'] = part(b, cell=0.052, ext=5.0, ao=0.25, center=(0, 3.2, 0))
    return made


def thatchhouse():
    """박이 열린 초가집."""
    straw, shade, wall = '#dcb86c', '#b98f45', '#f3e6cf'
    f = Field(0.016)
    f.add(box((0, 0.15, 0), (1.95, 0.15, 1.50), 0.08), '#a8a296', 0)
    f.add(box((0, 1.10, 0.05), (1.62, 0.92, 1.18), 0.16), wall, 0.03, 0.03)
    for x in (-1.55, 1.55, -0.68, 0.68):
        f.add(cap((x, 0.28, -1.14), (x, 1.95, -1.14), 0.090), WOODD, 0.02, 0.02)
    roof = inter(ell((0, 1.62, 0.05), (2.55, 1.48, 2.05)), above(1.82), k=0.24)
    f.add(roof, straw, 0.05, 0.03)
    for i in range(3):
        f.paint(lambda p, i=i: np.maximum(np.abs(p[:, 1] - 2.12 - i * 0.34) - 0.022, roof(p) - 0.06), shade, 0.02, 0.8)
    for i in range(-3, 4):
        f.paint(lambda p, i=i: np.maximum(np.abs(p[:, 0] - i * 0.66) - 0.022, np.maximum(roof(p) - 0.06, 1.85 - p[:, 1])), shade, 0.02, 0.7)
    f.add(cap((-1.35, 2.98, 0.05), (1.35, 2.98, 0.05), 0.175), shade, 0.08, 0.04)
    f.add(bend([(1.55, 1.85, -1.38), (1.20, 2.52, -1.20), (0.35, 2.86, -0.92), (-0.45, 2.78, -1.06)], [0.050, 0.050, 0.046, 0.040]), '#5f9b46', 0.02, 0.01)      # 박 덩굴
    for x, y, z, r in ((0.95, 2.76, -1.02, 0.32), (-0.42, 2.90, -0.90, 0.27), (1.62, 2.24, -1.12, 0.23)):
        f.add(ell((x, y, z), (r, r * 0.92, r)), '#eef0cf', 0.02, 0.02)
        f.add(sphere((x, y + r * 0.92, z), 0.055), '#5f9b46', 0.02, 0.01)
    for x, y, z in ((0.40, 2.92, -0.95), (1.32, 2.40, -1.30)):
        f.add(rot(ell((x, y, z), (0.22, 0.19, 0.07)), (-30, 20 * x, 10), (x, y, z)), '#6fae5a', 0.01, 0.01)
    door(f, 0, -1.16, 0.40, 1.22, '#efe0bd', WOODD, y=0.28)
    for d in (-0.20, 0.0, 0.20):
        f.paint(box((d, 1.0, -1.32), (0.030, 0.62, 0.12)), WOODD, 0.012)
    for y in (0.62, 0.92, 1.22):
        f.paint(box((0, y, -1.32), (0.38, 0.030, 0.12)), WOODD, 0.012)
    f.add(rev([(0.20, 0.0), (0.36, 0.28), (0.34, 0.55), (0.20, 0.72), (0.24, 0.80)], (1.75, 0.0, -1.62), 0.03), '#7a4a35', 0.02, 0.02)            # 장독
    f.add(rev([(0.15, 0.0), (0.26, 0.22), (0.24, 0.42), (0.15, 0.55), (0.18, 0.62)], (2.28, 0.0, -1.35), 0.03), '#8f5a40', 0.02, 0.02)
    f.cut(below(-0.14), 0.0)
    g = glass(box((-1.08, 1.20, -1.15), (0.26, 0.28, 0.09), 0.03), box((1.08, 1.20, -1.15), (0.26, 0.28, 0.09), 0.03))
    lattice(g, (-1.08, 1.08), 1.20, 0.26, 0.28)
    return house(f, ext=2.75, h=3.6, extra=dict(glass=(g, 'glow')))


def haystack():
    """볏가리."""
    f = Field(0.012)
    f.add(lambda p: rev([(0.62, 0.0), (0.70, 0.35), (0.56, 0.85), (0.20, 1.42), (0.05, 1.62)], (0, 0, 0), 0.05)(p) + 0.020 * np.sin(np.arctan2(p[:, 2], p[:, 0]) * 24) * np.clip(1.5 - p[:, 1], 0, 1), '#dcb86c', 0)
    f.fade('#c69a4c', 0.7, 0.0, 0.7)
    f.add(torus((0, 0.95, 0), 0.50, 0.045), '#a27f42', 0.01, 0.01)
    f.add(torus((0, 0.42, 0), 0.71, 0.045), '#a27f42', 0.01, 0.01)
    for a in range(6):
        c, d = np.cos(a * 1.05), np.sin(a * 1.05)
        f.add(cone((c * 0.05, 1.58, d * 0.05), (c * 0.20, 1.90, d * 0.20), 0.045, 0.014), '#e8cd8a', 0.03, 0.01)
    f.cut(below(-0.05), 0.0)
    return small(f, ext=1.1, cell=0.034, h=1.9)


def persimmon():
    """까치밥을 남긴 감나무."""
    f = Field(0.010)
    bark = '#6d5140'
    f.add(chain([(0, 0, 0), (0.08, 0.7, 0), (-0.05, 1.35, 0.02), (0.05, 1.95, 0.0)], [0.17, 0.125, 0.095, 0.055]), bark, 0)
    twigs = (((0.04, 0.95, 0), (0.55, 1.45, 0.10), (0.92, 1.62, 0.05)), ((-0.03, 1.2, 0), (-0.52, 1.62, -0.10), (-0.86, 1.98, -0.12)), ((0, 1.5, 0), (0.42, 2.05, -0.22), (0.62, 2.42, -0.30)), ((0.02, 1.7, 0), (-0.22, 2.25, 0.25), (-0.30, 2.62, 0.32)))
    for a, b, c in twigs:
        f.add(chain([a, b, c], [0.066, 0.045, 0.022]), bark, 0.03, 0.01)
    for x, y, z in ((0.92, 1.48, 0.05), (0.52, 1.30, 0.10), (-0.86, 1.84, -0.12), (-0.50, 1.46, -0.10), (0.62, 2.28, -0.30), (0.30, 1.86, -0.20), (-0.30, 2.48, 0.32), (-0.12, 2.05, 0.18)):
        f.add(ell((x, y, z), (0.135, 0.115, 0.135)), '#ea7a2f', 0.0, 0.008)
        f.add(ell((x, y + 0.10, z), (0.075, 0.025, 0.075)), '#6fae5a', 0.0, 0.006)
    for x, y, z in ((0.74, 1.66, 0.10), (-0.70, 1.92, -0.05), (0.50, 2.36, -0.22)):
        f.add(rot(ell((x, y, z), (0.17, 0.035, 0.09)), (10, 40 * x, 20 * x), (x, y, z)), '#e0913f', 0.01, 0.008)
    magpie(f, (0.02, 2.02, 0.0), -40, 0.62)
    f.cut(below(-0.12), 0.0)
    return small(f, ext=1.55, cell=0.034, h=2.9)


def scarecrow():
    """들을 지키는 허수아비."""
    f = Field(0.008)
    f.add(cap((0, 0, 0), (0, 1.55, 0), 0.055), WOOD, 0)
    f.add(cap((-0.72, 1.22, 0), (0.72, 1.22, 0), 0.048), WOOD, 0.02, 0.01)
    f.add(rev([(0.40, 0.0), (0.34, 0.35), (0.24, 0.72)], (0, 0.62, 0), 0.04), '#e9dfca', 0.02, 0.01)               # 저고리
    f.add(cone((0.18, 1.24, 0), (0.62, 1.20, 0), 0.135, 0.150), '#e9dfca', 0.04, 0.01, mir=True)
    f.paint(slab(poly2([(-0.05, 1.40), (0.05, 1.40), (0.13, 0.95), (0.05, 0.95)]), (0, 0, -0.30), 0.2), '#c8482b', 0.01)
    f.add(sphere((0, 1.68, 0), 0.265), '#f3dfb4', 0.02, 0.01)
    for d in (-1, 1):
        f.paint(sphere((0.095 * d, 1.72, -0.25), 0.034), INK, 0.006)
        f.paint(sphere((0.165 * d, 1.63, -0.22), 0.045), '#e88f79', 0.02, 0.8)
        for k in range(3):
            f.add(cone((0.70 * d, 1.21, 0), (0.92 * d, 1.16 + 0.08 * (k - 1), 0.06 * (k - 1)), 0.030, 0.012), '#dcb86c', 0.02, 0.006)
    f.paint(chain([(-0.07, 1.59, -0.26), (0, 1.565, -0.265), (0.07, 1.59, -0.26)], [0.013] * 3), '#7a3a2c', 0.005)
    f.add(rev([(0.54, 0.0), (0.50, 0.05), (0.03, 0.36)], (0, 1.875, 0), 0.02), '#dcb86c', 0.01, 0.01)                   # 삿갓
    f.paint(lambda p: np.maximum(np.abs(((np.arctan2(p[:, 2], p[:, 0]) / (2 * np.pi) * 14) % 1.0) - 0.5) * 0.3 - 0.03, 1.90 - p[:, 1]), "#b98f45", 0.01, 0.5)
    f.cut(below(-0.05), 0.0)
    return small(f, ext=1.15, cell=0.029, h=2.2)


# ── 좀생이별: 일곱 자매 콩깍지 ──

SISTERS = ((0.0, 0.50), (0.92, 0.42), (-0.92, 0.44), (1.72, 0.35), (-1.74, 0.37), (2.36, 0.27), (-2.40, 0.25))


def bigpod():
    """별 일곱이 든 커다란 콩깍지. 덩굴에서 비스듬히 늘어져 있다. 콩알마다 자는 얼굴이 있다."""
    green, light, deep = '#4d8f86', '#a9d8c4', '#2f6f74'
    f = Field(0.016)
    a = np.radians(-52)                                                                                                       # 깍지가 늘어진 각도
    top, along, side_ = np.array((2.55, 6.35)), np.array((-np.cos(a), np.sin(a))), np.array((np.sin(a), np.cos(a)))
    L = 6.6
    def uv(p):
        d = p[:, :2] - top
        u = d @ along
        v = d @ side_
        return u, v + 0.42 * np.sin(np.clip(u / L, 0, 1) * np.pi)                                                             # 살짝 휜 등
    def pod(r):
        def g(p):
            u, v = uv(p)
            t = np.clip((u - L / 2) / (L / 2), -1, 1)
            rad = r * np.sqrt(np.maximum(1 - np.abs(t) ** 2.8, 0.0006))
            over = np.maximum(np.abs(u - L / 2) - L / 2, 0)
            return (np.sqrt(v * v + p[:, 2] ** 2 + over ** 2) - rad) * 0.74
        return g
    f.add(pod(0.98), green, 0)
    mouth = lambda p: (np.sqrt(((uv(p)[0] - L / 2) / (L / 2) * 0.80) ** 2 + (uv(p)[1] / 0.80) ** 2) - 0.80) * 0.6
    f.cut(lambda p: np.maximum(mouth(p), p[:, 2] + 0.22), 0.05, light)                                                         # 앞으로 벌어진 틈
    f.cut(lambda p: np.maximum(pod(0.80)(p), np.maximum(mouth(p) - 0.06, p[:, 2] - 0.3)), 0.04, light)
    f.paint(lambda p: np.maximum(np.abs(mouth(p)) - 0.07, p[:, 2] + 0.10), light, 0.03)
    for k in range(5):                                                                                                         # 꼭지의 꽃받침
        b = k / 5 * 2 * np.pi
        c = (top[0] + 0.25 * np.cos(b) * 0.6 - 0.22, top[1] - 0.10 + 0.10 * np.sin(b), np.sin(b) * 0.42)
        f.add(rot(ell(c, (0.24, 0.62, 0.12)), (28 * np.sin(b), 0, -38 + 34 * np.cos(b)), c), '#6fb59a', 0.05, 0.02)
    f.add(bend([(2.55, 6.35, 0), (2.85, 6.75, 0.10), (2.35, 7.25, 0.25), (1.0, 7.30, 0.45), (-0.9, 7.05, 0.60), (-2.6, 6.35, 0.70), (-3.55, 4.6, 0.75), (-3.45, 2.4, 0.70), (-3.75, 0.0, 0.60)],
               [0.14, 0.13, 0.13, 0.14, 0.15, 0.17, 0.19, 0.22, 0.29]), deep, 0.04, 0.03)
    tip = top + along * (L + 0.02)
    f.add(bend([(tip[0], tip[1], 0), (tip[0] - 0.28, tip[1] - 0.12, 0), (tip[0] - 0.42, tip[1] + 0.12, 0)], [0.10, 0.06, 0.03]), deep, 0.06, 0.02)
    for x, y, z, t, s in ((1.5, 7.35, 0.40, 20, 0.72), (-0.4, 7.15, 0.55, -24, 0.62), (-2.0, 6.75, 0.65, 35, 0.74), (-3.55, 4.9, 0.72, 78, 0.70), (-3.42, 3.0, 0.68, -64, 0.66), (-3.62, 1.2, 0.62, 62, 0.62)):
        f.add(rot(ell((x + 0.46 * s, y, z - 0.12), (0.66 * s, 0.11, 0.38 * s)), (-18, 0, t), (x, y, z)), '#6fb59a', 0.03, 0.02)
    coil = [(-3.05 + np.cos(q) * 0.36 * (1 - q / 30), 6.0 - 0.085 * q, 0.55 + np.sin(q) * 0.36 * (1 - q / 30)) for q in np.linspace(0, 17, 70)]
    f.add(chain(coil, [0.050] * 70), '#6fb59a', 0.01, 0.01)
    f.add(bump(ell((-3.7, 0.0, 0.60), (1.2, 0.38, 1.0)), 0.04, 3.0), '#5a86b8', 0.08, 0.04)
    f.cut(below(-0.25), 0.0)
    g = Field(0.0)
    for k, (q, r) in enumerate(((0.50, 0.56), (0.665, 0.49), (0.335, 0.50), (0.805, 0.38), (0.195, 0.40), (0.905, 0.25), (0.095, 0.27))):      # 가운데가 맏이
        c2 = top + along * (L * q) - side_ * (0.42 * np.sin(q * np.pi))
        c = (float(c2[0]), float(c2[1]), -0.44)
        col = ('#d8e8ff', '#c3dbff', '#cfe4ff', '#bcd6ff', '#d8e8ff', '#c3dbff', '#cfe4ff')[k]
        g.add(sphere(c, r), col, 0)
        g.paint(sphere((c[0] + r * 0.30, c[1] + r * 0.48, c[2] - r * 0.62), r * 0.30), '#ffffff', r * 0.2)
        for d in (-1, 1):                                                                                                      # 감은 눈과 볼
            e = (c[0] + 0.34 * r * d, c[1] - 0.04 * r, c[2] - r * 0.93)
            g.paint(chain([(e[0] - 0.13 * r, e[1] + 0.03 * r, e[2]), (e[0], e[1] - 0.05 * r, e[2]), (e[0] + 0.13 * r, e[1] + 0.03 * r, e[2])], [0.042 * r + 0.006] * 3), '#2c4f7c', 0.010)
            g.paint(sphere((c[0] + 0.56 * r * d, c[1] - 0.26 * r, c[2] - r * 0.78), 0.15 * r), '#f2b0b8', 0.06 * r, 0.9)
    made = big(f, ext=4.4, cell=0.078, h=7.6)
    made['parts']['sisters'] = part(g, cell=0.040, ext=3.6, ao=0.2, center=(0.4, 3.9, -0.4), mat='glow')
    return made


def peahouse():
    """콩깍지를 엎어 만든 집. 창은 콩알이다."""
    green, light, deep = '#5d9d8e', '#bfe3d0', '#3d6fae'
    f = Field(0.014)
    def pod(p):
        t = np.clip(np.abs(p[:, 0]) / 3.0, 0, 1)
        rad = 1.62 * np.sqrt(np.maximum(1 - t ** 2.1, 0.0005))
        y = p[:, 1] - 0.55 + 0.055 * p[:, 0] ** 2
        return (np.sqrt(y * y + (p[:, 2] * 1.06) ** 2) - rad) * 0.72
    f.add(pod, green, 0)
    for k, x in enumerate((-1.9, -1.02, 0.0, 1.02, 1.9)):                                                                      # 콩알마다 볼록한 지붕
        r = (0.62, 0.92, 1.12, 0.92, 0.62)[k]
        f.add(ell((x, 1.20 - 0.10 * abs(x) ** 1.6, 0.0), (r * 0.78, r * 0.98, r * 1.05)), green, 0.22, 0.05)
    f.paint(lambda p: np.maximum(np.abs(p[:, 2]) - 0.10, 0.9 - p[:, 1]), light, 0.03)                                           # 등줄기
    f.add(inter(lambda p: pod(p) - 0.10, lambda p: np.abs(p[:, 2]) - 0.07, above(0.6), k=0.03), light, 0.05, 0.02)
    f.add(bend([(2.75, 0.55, 0), (3.10, 1.25, 0.02), (2.85, 2.05, 0.04), (2.30, 2.20, 0.03), (2.15, 1.85, 0.0), (2.42, 1.70, 0.0)], [0.17, 0.115, 0.085, 0.065, 0.050, 0.035]), '#3f7f78', 0.10, 0.03)
    for t, l in ((-46, 0.62), (46, 0.62), (-16, 0.74), (16, 0.74)):                                                             # 꽃받침 차양
        f.add(rot(ell((0, 1.86 - l * 0.30, -1.62), (0.24, l * 0.62, 0.075)), (-24, 0, t), (0, 2.05, -1.42)), light, 0.03, 0.02)
    door(f, 0, -1.56, 0.44, 1.18, deep, '#eaf4ff')
    f.add(box((0, 0.55, -1.40), (0.52, 0.58, 0.18), 0.04), '#eaf4ff', 0.02, 0.01)
    door(f, 0, -1.56, 0.44, 1.18, deep, '#eaf4ff')
    f.add(ell((0, 0.02, -2.10), (0.78, 0.13, 0.42)), '#a9c4e6', 0.04, 0.02)
    f.cut(below(-0.14), 0.0)
    g = glass(sphere((1.18, 1.02, -1.20), 0.32), sphere((-1.18, 1.02, -1.20), 0.32), sphere((1.98, 0.78, -0.98), 0.24), sphere((-1.98, 0.78, -0.98), 0.24), color='#fff0b8')
    return house(f, ext=3.2, h=3.0, extra=dict(glass=(g, 'glow')))


def lampflower():
    """푸른 등불이 달린 초롱꽃."""
    f = Field(0.005)
    g = Field(0.0)
    f.add(bend([(0, 0, 0), (0.06, 0.8, 0), (0.0, 1.5, 0), (-0.16, 1.92, 0), (-0.42, 1.98, 0)], [0.055, 0.045, 0.038, 0.030, 0.022]), '#4d8f86', 0)
    f.add(bend([(0.05, 0.75, 0), (0.30, 1.15, 0.05), (0.52, 1.18, 0.06)], [0.032, 0.026, 0.020]), '#4d8f86', 0.02, 0.01)
    f.add(bend([(0.0, 1.40, 0), (0.22, 1.72, -0.08), (0.40, 1.72, -0.12)], [0.030, 0.024, 0.018]), '#4d8f86', 0.02, 0.01)
    for x, y, z, s in ((-0.44, 1.92, 0, 1.0), (0.54, 1.12, 0.06, 0.85), (0.42, 1.66, -0.12, 0.72)):
        bell = minus(rev([(0.21 * s, 0.0), (0.155 * s, 0.10 * s), (0.135 * s, 0.24 * s), (0.05 * s, 0.33 * s)], (x, y - 0.36 * s, z), 0.02), ell((x, y - 0.38 * s, z), (0.155 * s, 0.22 * s, 0.155 * s)), 0.01)
        f.add(bell, '#5f8fd6', 0.0, 0.008)
        g.add(ell((x, y - 0.40 * s, z), (0.120 * s, 0.105 * s, 0.120 * s)), '#eaf4ff', 0)
    for a in range(4):
        f.add(rot(ell((0.30, 0.10, 0), (0.30, 0.035, 0.09)), (0, a * 90 + 30, 20), (0, 0.05, 0)), '#6fb59a', 0.02, 0.01)
    f.cut(below(-0.08), 0.0)
    return small(f, ext=1.05, cell=0.029, h=2.1, extra=dict(lights=(g, 'glow')))


def curlvine():
    """돌돌 말린 덩굴손."""
    f = Field(0.008)
    for x, z, R, h, turn, col in ((0, 0, 0.42, 1.75, 0.0, '#4d8f86'), (0.46, 0.22, 0.27, 1.10, 1.8, '#6fb59a'), (-0.40, 0.25, 0.23, 0.82, 3.4, '#5a86b8')):
        pts, rad = [], []
        for i in range(64):
            t = i / 63
            if t < 0.42:
                pts.append((x + 0.10 * np.sin(t * 6 + turn), h * t / 0.42 * 0.80, z))
            else:
                q = (t - 0.42) / 0.58
                a = np.pi - q * 2 * np.pi * 1.55
                r = R * max(1 - q, 0.0) ** 0.8 + 0.02
                pts.append((x + R + np.cos(a) * r, h * 0.80 + R * 0.12 + np.sin(a) * r, z + 0.02 * q))
            rad.append(0.105 * (1 - t) ** 0.6 * (R / 0.42) ** 0.5 + 0.022)
        f.add(chain(pts, rad), col, 0.02, 0.01)
    f.add(rot(ell((-0.24, 0.62, 0), (0.24, 0.045, 0.12)), (0, 0, -28), (0, 0.55, 0)), '#6fb59a', 0.02, 0.01)
    f.add(bump(ell((0.02, 0.0, 0.10), (0.70, 0.12, 0.52)), 0.02, 5.0), '#5a86b8', 0.05, 0.02)
    f.cut(below(-0.08), 0.0)
    return small(f, ext=1.25, cell=0.034, h=2.2)


def dewstone():
    """이슬 맺힌 돌."""
    f = Field(0.010)
    f.add(bump(ell((0, 0.22, 0), (0.78, 0.40, 0.62)), 0.04, 3.2, 2.0), '#5a7fae', 0)
    f.add(bump(ell((-0.52, 0.12, 0.28), (0.34, 0.22, 0.30)), 0.03, 5.0, 4.0), '#6c93c4', 0.04, 0.02)
    f.paint(above(0.40), '#9fc0e6', 0.10, 0.8)
    f.cut(below(-0.12), 0.0)
    g = Field(0.0)
    for x, y, z, r in ((0.10, 0.70, -0.08, 0.27), (0.48, 0.52, -0.16, 0.16), (-0.24, 0.62, -0.22, 0.13), (-0.55, 0.36, 0.05, 0.11), (0.30, 0.50, -0.46, 0.10)):
        g.add(ell((x, y, z), (r, r * 0.92, r)), '#bfe0ff', 0)
    return small(f, ext=1.05, cell=0.033, h=1.1, extra=dict(dew=(g, 'gloss')))


# ── 고래자리 타우: 귀 기울이는 등성이 ──

def bigdish():
    """나무와 구리로 엮은 커다란 접시. 하늘을 천천히 훑는다."""
    copper, wood, cream, teal = '#c97a4a', '#b98a55', '#f6ead0', '#4f827c'
    f = Field(0.016)
    f.add(cyl((0, 0.18, 0), 1.75, 0.18, 0.10), teal, 0)
    for k in range(4):
        a = k / 4 * 2 * np.pi + np.pi / 4
        f.add(cap((np.cos(a) * 1.35, 0.3, np.sin(a) * 1.35), (np.cos(a) * 0.42, 2.75, np.sin(a) * 0.42), 0.135), wood, 0.03, 0.02)
        b = a + np.pi / 2
        f.add(cap((np.cos(a) * 0.98, 1.35, np.sin(a) * 0.98), (np.cos(b) * 0.98, 1.35, np.sin(b) * 0.98), 0.085), wood, 0.02, 0.02)
    f.add(cyl((0, 2.82, 0), 0.62, 0.15, 0.08), teal, 0.03, 0.02)
    d = Field(0.012)                                                                                                          # 접시(따로 돈다)
    way = lambda s: rot(s, (-40, 0, 0), (0, 3.6, 0))
    rr = lambda p: np.sqrt(p[:, 0] ** 2 + p[:, 2] ** 2)
    bowl = minus(inter(ell((0, 4.75, 0), (2.75, 1.75, 2.75)), below(4.62), k=0.03), ell((0, 4.94, 0), (2.56, 1.68, 2.56)), 0.02)
    d.add(way(bowl), cream, 0)
    d.paint(way(ell((0, 4.94, 0), (2.60, 1.72, 2.60))), '#f3d9b2', 0.02)
    for R in (0.85, 1.55, 2.2):
        d.paint(way(lambda p, R=R: np.abs(rr(p) - R) - 0.045), copper, 0.02, 0.9)
    d.paint(way(lambda p: np.abs(((np.arctan2(p[:, 2], p[:, 0]) / (2 * np.pi) * 12) % 1.0) - 0.5) * 0.45 * rr(p) - 0.030), copper, 0.02, 0.7)
    d.add(way(torus((0, 4.62, 0), 2.69, 0.11)), copper, 0.02, 0.02)
    for k in range(3):
        a = k / 3 * 2 * np.pi + 0.5
        d.add(way(cap((np.cos(a) * 1.95, 3.85, np.sin(a) * 1.95), (0, 5.95, 0), 0.060)), wood, 0.01, 0.01)
    d.add(way(cyl((0, 5.98, 0), 0.26, 0.18, 0.08)), '#d9705c', 0.02, 0.02)
    d.add(way(sphere((0, 6.24, 0), 0.14)), '#e9ad35', 0.02, 0.02)
    d.add(cyl((0, 3.00, 0), 0.40, 0.15, 0.08), teal, 0.05, 0.02)
    f.cut(below(-0.20), 0.0)
    made = big(f, ext=3.5, cell=0.078, h=6.4)
    made['parts']['dish'] = part(d, cell=0.062, ext=3.6, ao=0.5, center=(0, 4.6, 0))
    made['rig'] = dict(turn=['dish'], turn_speed=0.16)
    return made


def hornhouse():
    """나팔 지붕을 인 집."""
    wall, teal, brassy, inner = '#f3e6cf', '#5f948b', '#dfa848', '#f2b79c'
    f = Field(0.014)
    f.add(cyl((0, 1.05, 0), 1.62, 1.05, 0.22), wall, 0)
    f.paint(below(0.55), '#c9b48c', 0.03)
    f.add(inter(ell((0, 1.95, 0), (1.95, 1.05, 1.95)), above(1.95), k=0.08), teal, 0.04, 0.03)
    for k in range(10):
        f.paint(lambda p, k=k: np.maximum(np.abs(((np.arctan2(p[:, 2], p[:, 0]) / (2 * np.pi) * 10) % 1.0) - 0.5) * 0.5 - 0.02, 2.05 - p[:, 1]), '#467a72', 0.02, 0.10)
    f.add(bend([(0, 2.80, 0.25), (0.02, 3.35, 0.42), (0, 3.80, 0.26), (0, 3.98, -0.06)], [0.16, 0.19, 0.24, 0.29]), brassy, 0.05, 0.03)                    # 축음기 나팔
    door(f, 0, -1.56, 0.44, 1.32, '#d9705c', '#fbf3e4')
    f.add(box((0, 0.07, -2.0), (0.72, 0.07, 0.34), 0.05), '#c9b48c', 0.02, 0.02)
    f.add(bend([(1.55, 1.55, -0.50), (2.00, 1.64, -0.68), (2.10, 1.40, -0.72)], [0.055, 0.050, 0.046]), WOODD, 0.02, 0.01)
    f.add(cyl((2.10, 1.17, -0.72), 0.19, 0.22, 0.05), '#c4cbd0', 0.0, 0.01)                                                     # 깡통 전화
    f.paint(cyl((2.10, 1.17, -0.72), 0.30, 0.07, 0.0), '#d9705c', 0.02)
    f.cut(below(-0.14), 0.0)
    h = Field(0.006)
    way = lambda s: rot(s, (-68, 0, 0), (0, 4.02, -0.25))
    wide = lambda p: 0.30 + 1.00 * np.clip((p[:, 1] - 4.02) / 1.25, 0, 1.0) ** 1.7
    rr = lambda p: np.sqrt(p[:, 0] ** 2 + p[:, 2] ** 2)
    horn = lambda p: np.abs(rr(p) - wide(p)) * 0.60 - 0.050
    petals = lambda p: p[:, 1] - 5.22 - 0.10 * np.cos(np.arctan2(p[:, 2], p[:, 0]) * 8)
    h.add(way(inter(horn, petals, lambda p: 3.95 - p[:, 1], k=0.03)), brassy, 0.0, 0.02)
    h.add(way(cyl((0, 4.02, 0), 0.34, 0.14, 0.05)), '#5b3a22', 0.02, 0.01)                                                       # 목구멍
    h.paint(way(lambda p: np.maximum(rr(p) - wide(p) + 0.012, 4.16 - p[:, 1])), inner, 0.015)
    h.paint(way(lambda p: np.maximum(rr(p) - 0.62, 4.16 - p[:, 1])), '#d98f74', 0.20, 0.8)
    g = glass(sphere((1.08, 1.30, -1.26), 0.225), sphere((-1.08, 1.30, -1.26), 0.225))
    made = house(f, ext=2.9, h=5.2, extra=dict(glass=(g, 'glow')))
    made['parts']['horn'] = part(h, cell=0.044, ext=1.8, ao=0.35, center=(0, 4.4, -0.8))
    return made


def trumpetflower():
    """소리를 모으는 나팔꽃."""
    f = Field(0.006)
    stem = '#5d8f6e'
    for x, z, h, a, col, s in ((0, 0, 1.55, 0.2, '#e58a5f', 1.0), (0.32, 0.18, 1.05, 2.0, '#efc05a', 0.78), (-0.30, 0.16, 0.82, 3.9, '#d9705c', 0.70)):
        dx, dz = np.cos(a), np.sin(a)
        f.add(chain([(x * 0.4, 0, z * 0.4), (x, h * 0.62, z), (x + dx * 0.04, h, z + dz * 0.04)], [0.050, 0.040, 0.034]), stem, 0.02, 0.01)
        c = (x + dx * 0.04, h, z + dz * 0.04)
        way = lambda q, a=a, c=c: rot(q, (0, 0, 0), c)
        turn = rotm((0, -np.degrees(a), -58))
        def bloom(p, c=c, s=s, turn=turn):
            q = (p - V(*c)) @ turn
            t = np.clip(q[:, 1] / (0.52 * s), 0, 1)
            wide = (0.055 + 0.30 * t ** 2.0) * s * (1.0 + 0.06 * np.cos(np.arctan2(q[:, 2], q[:, 0]) * 5) * t)
            side_ = np.abs(np.sqrt(q[:, 0] ** 2 + q[:, 2] ** 2) - wide) * 0.66 - 0.030
            return np.maximum(np.maximum(side_, q[:, 1] - 0.52 * s), -q[:, 1] - 0.04)
        f.add(bloom, col, 0.0, 0.01)
        f.paint(lambda p, c=c, s=s, turn=turn: np.maximum(np.sqrt((((p - V(*c)) @ turn)[:, [0, 2]] ** 2).sum(1)) - (0.040 + 0.30 * np.clip(((p - V(*c)) @ turn)[:, 1] / (0.52 * s), 0, 1) ** 2.0) * s, 0.06 - ((p - V(*c)) @ turn)[:, 1]), '#fbeed2', 0.012, 0.9)
    for a in range(5):
        f.add(rot(ell((0.26, 0.08, 0), (0.26, 0.035, 0.085)), (0, a * 72 + 15, 18), (0, 0.05, 0)), '#7fb08a', 0.02, 0.01)
    f.cut(below(-0.08), 0.0)
    return small(f, ext=1.1, cell=0.029, h=1.9)


def canphone():
    """실로 이은 깡통 전화."""
    f = Field(0.005)
    for s_ in (-1, 1):
        x = 0.80 * s_
        f.add(cap((x, 0, 0), (x, 1.10, 0), 0.055), WOODD, 0.0, 0.01)
        can = minus(cyl((x * 1.12, 1.24, 0), 0.20, 0.24, 0.04, axis='x'), cyl((x * 1.12 + 0.14 * s_, 1.24, 0), 0.155, 0.24, 0.03, axis='x'), 0.01)
        f.add(can, '#c4cbd0' if s_ < 0 else '#d9705c', 0.0, 0.01)
        f.paint(cyl((x * 1.12, 1.24, 0), 0.30, 0.085, 0.0, axis='x'), '#fbf3e4', 0.010, 0.9)
        f.add(ell((x, 0.0, 0), (0.22, 0.09, 0.20)), '#b7a77c', 0.04, 0.01)
    f.add(chain([(-0.66, 1.24, 0), (-0.3, 1.13, 0), (0.0, 1.10, 0), (0.3, 1.13, 0), (0.66, 1.24, 0)], [0.018] * 5), '#fbf7ec', 0.0, 0.004)
    f.cut(below(-0.06), 0.0)
    return small(f, ext=1.3, cell=0.027, h=1.55)


def tuningfork():
    """땅에 꽂힌 소리굽쇠."""
    f = Field(0.006)
    steel = '#b9c6cc'
    f.add(cap((0, 0.0, 0), (0, 0.72, 0), 0.075), steel, 0)
    f.add(bend([(-0.30, 1.02, 0), (-0.24, 0.80, 0), (0, 0.69, 0), (0.24, 0.80, 0), (0.30, 1.02, 0)], [0.090] * 5), steel, 0.02, 0.01)
    for s_ in (-1, 1):
        f.add(box((0.30 * s_, 1.52, 0), (0.078, 0.56, 0.085), 0.03), steel, 0.02, 0.01)
    f.paint(above(1.85), '#e58a5f', 0.02)
    f.add(bump(ell((0, 0.0, 0), (0.44, 0.17, 0.38)), 0.02, 5.0), '#9f9468', 0.05, 0.02)
    f.cut(below(-0.08), 0.0)
    return small(f, ext=1.1, cell=0.030, h=2.2)


MODELS = dict(balance=balance, wolfden=wolfden, silvertree=silvertree, ropepost=ropepost, teamflag=teamflag,
              signpost=signpost, lodge=lodge, snowfir=snowfir, stonecairn=stonecairn, silklantern=silklantern,
              bigcake=bigcake, baskethouse=baskethouse, balloontree=balloontree, matchstick=matchstick, bubblestone=bubblestone,
              bigloom=bigloom, spoolhouse=spoolhouse, mulberry=mulberry, pincushion=pincushion, spinwheel=spinwheel,
              magpiebridge=magpiebridge, thatchhouse=thatchhouse, haystack=haystack, persimmon=persimmon, scarecrow=scarecrow,
              bigpod=bigpod, peahouse=peahouse, lampflower=lampflower, curlvine=curlvine, dewstone=dewstone,
              bigdish=bigdish, hornhouse=hornhouse, trumpetflower=trumpetflower, canphone=canphone, tuningfork=tuningfork)
