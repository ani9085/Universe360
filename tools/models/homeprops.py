"""내 행성의 캐기와 가마에 쓰는 것: 두더지, 가마, 그리고 가마에서만 나오는 물건 넷(항아리, 망원경, 혜성, 별똥돌).
단위는 인형과 같다(사람 키 2). 앞은 -Z."""
import numpy as np

from sdf import *
from heroes import part, RED, REDD, CREAM, INK, BLUE, MUSTARD, BRASS

WHITE, STEEL, BRICK, BRICKD, SOOT = '#fbf7ec', '#7f8c99', '#c9744a', '#a4552f', '#4b3a35'


def _drill():
    drill = Field(0.012)
    drill.add(cone((0, 0, 0), (0, 1.25, 0), 0.60, 0.05), STEEL, 0)
    drill.add(lambda p: np.maximum(np.abs(((np.arctan2(p[:, 0], p[:, 2]) / (2 * np.pi) + p[:, 1] * 1.75) % 1.0) - 0.5) * 0.40 - 0.07,
              np.abs(np.sqrt(p[:, 0] ** 2 + p[:, 2] ** 2) - np.maximum(0.64 - p[:, 1] * 0.45, 0.03)) - 0.045) + np.maximum(p[:, 1] - 1.16, 0) + np.maximum(-p[:, 1], 0), RED, 0.02, 0.01)
    return part(drill, cell=0.040, ext=0.85, ao=0.2, center=(0, 0.62, 0))


def mole():
    """드릴 모자를 쓴 두더지. 기지의 채굴기와 한 식구인데 받침 없이 제 발로 선다"""
    f = Field(0.016)
    f.add(ell((0, 1.08, 0.08), (1.00, 1.20, 0.92)), '#6d5a52', 0.06, 0.03)
    f.add(ell((0, 0.86, -0.38), (0.74, 0.84, 0.60)), '#e9d5ba', 0.05, 0.03)
    f.add(sphere((0, 1.42, -1.00), 0.18), '#f08f86', 0.03, 0.01)
    for k in (-1, 1):
        f.add(ell((k * 0.38, 1.66, -0.70), (0.080, 0.110, 0.06)), INK, 0.006, 0.004)
        f.add(sphere((k * 0.38 - 0.024, 1.71, -0.752), 0.027), WHITE, 0, 0.003)
        f.add(torus((k * 0.38, 1.66, -0.72), 0.22, 0.048, axis='z'), BRASS, 0.01, 0.006)
        f.add(ell((k * 1.02, 0.86, -0.42), (0.36, 0.23, 0.42)), '#f0b7a0', 0.06, 0.02)
        for c in (-0.17, 0.0, 0.17):
            f.add(cap((k * 1.06 + c, 0.80, -0.76), (k * 1.10 + c, 0.74, -0.99), 0.056), WHITE, 0.02, 0.01)
        f.add(ell((k * 0.46, 0.10, -0.36), (0.32, 0.15, 0.44)), '#f0b7a0', 0.05, 0.02)
    f.add(torus((0, 1.12, 0.05), 0.94, 0.10, sq=(1, 0.93)), RED, 0.03, 0.01)      # 우체국 목도리
    f.add(ell((0.44, 0.84, -0.86), (0.15, 0.30, 0.09)), RED, 0.03, 0.01)
    f.add(cyl((0, 2.14, 0.08), 0.74, 0.13, 0.06), RED, 0.03, 0.01)
    f.add(torus((0, 2.05, 0.08), 0.82, 0.072), BRASS, 0.02, 0.01)
    f.cut(below(-0.02), 0.0)
    return dict(parts=dict(main=part(f, cell=0.050, ext=1.75, ao=0.4, center=(0, 1.1, 0), ground=0.0), spin=_drill()), rig=dict(pivots=dict(spin=[0, 2.24, 0.08])))


def kiln():
    """벽돌을 쌓아 진흙을 바른 둥근 가마. 입에서 불빛이 나오고 뒤에 굴뚝이 있다"""
    f = Field(0.010)
    f.add(cyl((0, 0.10, 0.05), 1.72, 0.20, 0.08), '#cfc7b8', 0)
    f.add(bump(ell((0, 0.20, 0.10), (1.42, 1.62, 1.36)), 0.035, 3.0, 2.0), '#d98f63', 0.06, 0.02)
    for y in (0.52, 0.86, 1.20, 1.50):
        f.paint(lambda p, y=y: np.abs(p[:, 1] - y - 0.02 * np.sin(p[:, 0] * 5)) - 0.028, BRICKD, 0.012, 0.75)
    f.add(slab(lambda x, y: np.abs(np.hypot(x, np.maximum(y, 0)) - 0.66) - 0.15 + np.maximum(-y - 0.42, 0) * 3, (0, 0.62, -1.16), 0.26, 0.05), CREAM, 0.02, 0.01)
    f.add(cone((0.62, 1.30, 0.72), (0.66, 2.62, 0.78), 0.34, 0.26), BRICK, 0.05, 0.02)
    f.add(torus((0.66, 2.62, 0.78), 0.27, 0.085), CREAM, 0.02, 0.01)
    f.cut(cyl((0.66, 2.70, 0.78), 0.18, 0.30), 0.02, SOOT)
    hollow = lambda p: slab(lambda x, y: np.hypot(x, np.maximum(y, 0)) - 0.52, (0, 0.62, -1.20), 0.95, 0.02)(p)
    f.cut(inter(hollow, above(0.24)), 0.02, SOOT)
    for k in (-1, 1):
        f.add(cap((k * 1.34, 0.46, -0.95), (k * 1.34, 0.46, -0.35), 0.17), '#a9764a', 0.0, 0.01)
    f.add(cap((-1.34, 0.76, -0.90), (-1.34, 0.76, -0.40), 0.15), '#c08a58', 0.0, 0.01)
    f.cut(below(-0.10), 0.0)
    g = Field(0.0).add(bump(ell((0, 0.34, -0.72), (0.44, 0.20, 0.34)), 0.05, 6.0), '#ff8a3c', 0)
    for x, z, h, r in ((0.0, -0.74, 0.46, 0.15), (-0.22, -0.66, 0.30, 0.11), (0.23, -0.68, 0.34, 0.12)):
        g.add(cone((x, 0.40, z), (x * 0.6, 0.44 + h, z), r, 0.02), '#ffc15c', 0.05)
    return dict(parts=dict(main=part(f, cell=0.046, ext=1.95, ao=0.5, center=(0, 1.3, 0), ground=0.0), fire=dict(part(g, cell=0.040, ext=0.75, ao=0.0, center=(0, 0.55, -0.7)), mat='glow')))


def jar():
    """장독 셋"""
    f = Field(0.008)
    for x, z, s in ((-0.52, 0.18, 1.0), (0.62, 0.02, 0.78), (0.02, -0.72, 0.55)):
        body = rev([(0.52, 0.0), (0.80, 0.55), (0.84, 0.95), (0.62, 1.36), (0.54, 1.50)])
        f.add(move(scale(body, s), (x, 0, z)), '#7c4a30', 0.0, 0.01)
        f.add(torus((x, 1.48 * s, z), 0.57 * s, 0.075 * s), '#6a3d27', 0.02, 0.01)
        f.add(ell((x, 1.54 * s, z), (0.62 * s, 0.17 * s, 0.62 * s)), '#8d583a', 0.01, 0.01)
        f.add(sphere((x, 1.73 * s, z), 0.10 * s), '#6a3d27', 0.02, 0.01)
        f.paint(lambda p, x=x, z=z, s=s: np.maximum(np.abs(p[:, 1] - (0.98 + 0.05 * np.sin(np.arctan2(p[:, 0] - x, p[:, 2] - z) * 6)) * s) - 0.030 * s, np.hypot(p[:, 0] - x, p[:, 2] - z) - 1.0 * s), '#b98458', 0.015, 0.9)
    f.cut(below(-0.08), 0.0)
    return dict(parts=dict(main=part(f, cell=0.042, ext=1.45, ao=0.45, center=(0, 0.8, 0), ground=0.0)))


def telescope():
    """세 다리에 얹은 놋쇠 망원경"""
    f = Field(0.006)
    hub = V(0, 1.42, 0)
    for k in range(3):
        a = np.pi / 6 + 2 * np.pi * k / 3
        f.add(cap((0, 1.34, 0), (np.cos(a) * 0.86, 0.02, np.sin(a) * 0.86), 0.075), '#a9764a', 0.02, 0.01)
        f.add(sphere((np.cos(a) * 0.86, 0.05, np.sin(a) * 0.86), 0.105), BRASS, 0.01, 0.006)
    f.add(cyl((0, 1.42, 0), 0.20, 0.14, 0.04), BRASS, 0.02, 0.01)
    way = V(0, 0.52, -0.854)
    at = lambda t: tuple(hub + V(0, 0.26, 0) + way * t)
    f.add(cone(at(-0.72), at(0.10), 0.17, 0.19), '#285b9a', 0.0, 0.006)
    f.add(cone(at(0.06), at(0.88), 0.235, 0.27), RED, 0.0, 0.006)
    f.add(inter(cone(at(1.00), at(1.40), 0.33, 0.33), lambda p: (p - np.array(at(1.22))) @ way), BRASS, 0.01, 0.006)
    f.add(cone(at(0.02), at(0.12), 0.265, 0.265), BRASS, 0.01, 0.006)
    f.add(cone(at(-0.86), at(-0.70), 0.21, 0.19), BRASS, 0.01, 0.006)
    f.add(cap(at(0.30) + V(0.30, 0.10, 0), at(0.74) + V(0.30, 0.10, 0), 0.065), BRASS, 0.01, 0.006)
    f.add(sphere(at(1.06), 0.245), '#bfe3f2', 0.0, 0.003)
    return dict(parts=dict(main=part(f, cell=0.034, ext=1.35, ao=0.3, center=(0, 1.15, 0), ground=0.0)))


def comet():
    """받침대에 올린 혜성: 먼지 묻은 눈덩이와 두 갈래 꼬리"""
    f = Field(0.010)
    f.add(cyl((0, 0.10, 0), 0.72, 0.12, 0.05), '#285b9a', 0)
    f.add(torus((0, 0.22, 0), 0.60, 0.05), BRASS, 0.01, 0.006)
    f.add(cap((0, 0.2, 0), (0, 1.10, 0), 0.075), BRASS, 0.02, 0.01)
    f.add(bump(sphere((0, 1.60, -0.20), 0.60), 0.07, 4.2, 1.7), '#e3eef6', 0.02, 0.02)
    f.speck('#7b7f8c', 2.8, 0.45, 0.75, 4.0)
    tail = Field(0.0)
    for pts, radii, ink in (([(0.20, 1.76, 0.0), (0.82, 2.06, 0.34), (1.48, 2.42, 0.62)], [0.44, 0.27, 0.05], '#bfe3f2'), ([(0.24, 1.52, 0.10), (0.92, 1.56, 0.52), (1.66, 1.72, 0.98)], [0.40, 0.25, 0.05], '#fff1c9')):
        tail.add(bend(pts, radii), ink, 0.10, 0.06)
    return dict(parts=dict(main=part(f, cell=0.042, ext=1.35, ao=0.3, center=(0, 1.15, 0), ground=0.0), tail=dict(part(tail, cell=0.046, ext=1.30, ao=0.0, center=(0.85, 1.95, 0.5)), mat='glow')))


def pallasite():
    """팔라사이트: 쇠 속에 초록 감람석이 박힌 별똥돌을 얇게 잘라 세워 둔 것"""
    f = Field(0.008)
    f.add(cyl((0, 0.12, 0), 0.92, 0.14, 0.05), '#a9764a', 0)
    f.add(box((0, 0.32, 0), (0.62, 0.10, 0.24), 0.04), '#7a5138', 0.0, 0.006)
    outline = lambda x, y: np.hypot(x * 0.92, (y - 0.02) * 1.0) - (0.98 + 0.07 * np.sin(np.arctan2(y, x) * 3 + 0.6) + 0.05 * np.sin(np.arctan2(y, x) * 5 + 2.0))
    f.add(slab(outline, (0, 1.30, 0), 0.17, 0.05), '#aab4bf', 0.0, 0.006)
    g = Field(0.0)
    turn = np.random.default_rng(7)
    spots = []
    while len(spots) < 46:
        x, y = turn.uniform(-0.86, 0.86), turn.uniform(-0.86, 0.86)
        r = turn.uniform(0.09, 0.20) if len(spots) < 22 else turn.uniform(0.05, 0.10)
        if np.hypot(x, y) + r < 0.92 and all(np.hypot(x - a, y - b) > r + c + 0.022 for a, b, c in spots):
            spots.append((x, y, r))
        elif len(spots) > 30 and turn.random() < 0.002:
            break
    for x, y, r in spots:
        g.add(bump(ell((x, 1.32 + y, 0), (r, r * 0.92, 0.235)), 0.02, 9.0, x * 7), '#a9c93c' if (x * 10) % 2 < 1 else '#8fb52f', 0, 0.02)
    f.cut(below(-0.06), 0.0)
    return dict(parts=dict(main=part(f, cell=0.040, ext=1.25, ao=0.35, center=(0, 1.1, 0), ground=0.0), gems=dict(part(g, cell=0.034, ext=1.0, ao=0.05, center=(0, 1.32, 0)), mat='ice')))


# ── 판 자리 ──

SOIL, SOILD, GREEN, GREEND = '#a8744c', '#7d5236', '#8fa04a', '#6c7a35'


def _heap(f, wide, high, thick, color, seed):
    """둘레를 따라 쌓인 흙. 손으로 떠 놓은 듯 고르지 않다"""
    f.add(lambda p: (np.hypot((np.hypot(p[:, 0], p[:, 2]) - wide) * high / thick, p[:, 1] + 0.05) - high * (1.0 + 0.13 * np.sin(np.arctan2(p[:, 2], p[:, 0]) * 3 + seed) + 0.07 * np.sin(np.arctan2(p[:, 2], p[:, 0]) * 7 + seed * 2.3))) * 0.62, color, 0.05, 0.03)


def _stones(f, wide, y, r, n, colors, seed):
    turn = np.random.default_rng(seed)
    for k in range(n):
        a = 2 * np.pi * (k + turn.uniform(-0.18, 0.18)) / n
        b = r * turn.uniform(0.82, 1.18)
        f.add(bump(ell((np.cos(a) * wide, y, np.sin(a) * wide), (b * 1.15, b * 0.82, b)), 0.03, 4.0, k * 1.7), colors[k % len(colors)], 0.012, 0.01)


def pit():
    """막 파기 시작한 구덩이. 겉흙이 둘레에 쌓였다"""
    f = Field(0.014)
    f.add(cyl((0, 0.0, 0), 0.98, 0.075, 0.03), SOILD, 0)
    _heap(f, 0.92, 0.36, 0.40, SOIL, 0.7)
    f.speck('#d8b184', 5.0, 0.62, 0.7, 2.0)
    f.add(bump(ell((0.98, 0.10, 0.62), (0.34, 0.28, 0.30)), 0.04, 4.0), SOIL, 0.06, 0.03)
    f.cut(below(-0.16), 0.0)
    return dict(parts=dict(main=part(f, cell=0.044, ext=1.5, ao=0.55, center=(0, 0.25, 0), ground=None)))


def shaft():
    """바위 층까지 내려간 구덩이. 초록 감람석이 섞인 돌이 올라와 있다"""
    f = Field(0.012)
    f.add(cyl((0, 0.0, 0), 0.92, 0.070, 0.03), '#3d3a2c', 0)
    _heap(f, 0.98, 0.46, 0.36, SOIL, 2.1)
    f.paint(lambda p: np.maximum(np.hypot(p[:, 0], p[:, 2]) - 0.93, 0.10 - p[:, 1]), GREEND, 0.05, 0.9)
    f.speck('#d8b184', 5.0, 0.66, 0.6, 2.0)
    _stones(f, 1.06, 0.36, 0.19, 9, (GREEN, '#8b8478', GREEND, '#9c9488'), 5)
    f.cut(below(-0.16), 0.0)
    return dict(parts=dict(main=part(f, cell=0.044, ext=1.5, ao=0.55, center=(0, 0.3, 0), ground=None)))


def pond():
    """쇠의 층까지 다 판 자리. 돌을 두르고 물을 채웠다. 무엇이 고이는지는 그 행성이 정한다(water, ice, lava, dry 가운데 하나만 보인다)"""
    f = Field(0.012)
    f.add(cyl((0, 0.02, 0), 1.02, 0.10, 0.04), SOILD, 0)
    _heap(f, 1.02, 0.30, 0.30, SOIL, 1.3)
    _stones(f, 1.04, 0.30, 0.22, 15, ('#b9b2a6', '#9aa3ad', '#cfc7b8', '#8d99a6', '#a9a08f'), 3)
    for x, z, r in ((1.18, -0.42, 0.15), (-1.16, 0.44, 0.13), (-0.70, -1.06, 0.12)):
        f.add(bump(sphere((x, 0.10, z), r), 0.02, 5.0, x), '#8d99a6', 0.01, 0.01)
    f.cut(below(-0.16), 0.0)

    def top(p, k=0.0):
        return 0.012 * np.sin(np.hypot(p[:, 0], p[:, 2]) * 16.0 + k)
    water = Field(0.0).add(lambda p: cyl((0, 0.18, 0), 0.94, 0.09, 0.02)(p) - top(p), '#4fa9cf', 0)
    water.paint(lambda p: np.abs(np.hypot(p[:, 0] + 0.22, p[:, 2] - 0.12) - 0.42) - 0.022, '#d6f1fa', 0.02, 0.85)
    water.paint(lambda p: np.abs(np.hypot(p[:, 0] + 0.22, p[:, 2] - 0.12) - 0.22) - 0.018, '#d6f1fa', 0.02, 0.85)
    for x, z, r, turn in ((0.42, -0.30, 0.22, 0.6), (0.16, -0.56, 0.15, 2.4), (0.50, 0.40, 0.17, 4.2)):
        water.add(minus(cyl((x, 0.29, z), r, 0.022, 0.012), move(rot(box((r * 0.8, 0, 0), (r * 0.8, 0.2, r * 0.16), 0.01), (0, np.degrees(turn), 0)), (x, 0.29, z))), '#5f9c4a', 0.0, 0.004)
    water.add(sphere((0.42, 0.36, -0.30), 0.075), '#f3b7c4', 0.02, 0.01)
    ice = Field(0.004).add(cyl((0, 0.19, 0), 0.94, 0.09, 0.02), '#cfeaf5', 0)
    for ang, off in ((0.4, 0.10), (1.7, -0.22), (2.7, 0.30)):
        ice.paint(lambda p, ang=ang, off=off: np.abs(p[:, 0] * np.cos(ang) + p[:, 2] * np.sin(ang) - off - 0.05 * np.sin(p[:, 0] * 9 + p[:, 2] * 7)) - 0.012, '#ffffff', 0.012, 0.95)
    lava = Field(0.0).add(lambda p: cyl((0, 0.17, 0), 0.94, 0.09, 0.02)(p) - top(p, 1.0), '#ff8a3c', 0)
    lava.speck('#ffc15c', 3.4, 0.48, 0.9, 3.0)
    dry = Field(0.004).add(cyl((0, 0.12, 0), 0.96, 0.07, 0.02), '#d9b98a', 0)
    for ang, off in ((0.2, 0.30), (1.3, 0.05), (2.3, -0.26), (0.9, -0.46), (2.9, 0.42)):
        dry.paint(lambda p, ang=ang, off=off: np.abs(p[:, 0] * np.cos(ang) + p[:, 2] * np.sin(ang) - off - 0.07 * np.sin(p[:, 0] * 7 - p[:, 2] * 6)) - 0.014, '#a87f52', 0.012, 0.95)
    lay = dict(cell=0.046, ext=1.15, ao=0.05, center=(0, 0.2, 0))
    return dict(parts=dict(main=part(f, cell=0.044, ext=1.5, ao=0.5, center=(0, 0.25, 0), ground=None),
                           water=dict(part(water, **lay), mat='gloss'), ice=dict(part(ice, **lay), mat='ice'), lava=dict(part(lava, **lay), mat='glow'), dry=part(dry, **lay)))


# ── 가마에서 나오는 작은 것들 ──

def mirror():
    """흑요석을 갈아 만든 둥근 거울"""
    f = Field(0.006)
    f.add(cyl((0, 0.09, 0), 0.56, 0.11, 0.05), '#a9764a', 0)
    f.add(chain([(-0.50, 0.16, 0), (-0.80, 0.70, 0), (-0.86, 1.36, 0)], [0.085, 0.075, 0.07]), '#a9764a', 0.03, 0.01)
    f.add(chain([(0.50, 0.16, 0), (0.80, 0.70, 0), (0.86, 1.36, 0)], [0.085, 0.075, 0.07]), '#a9764a', 0.03, 0.01)
    f.add(cap((-0.56, 0.17, 0), (0.56, 0.17, 0), 0.10), '#a9764a', 0.04, 0.01)
    tilt = lambda shape: rot(shape, (-12, 0, 0), (0, 1.36, 0))
    f.add(tilt(torus((0, 1.36, 0), 0.74, 0.085, axis='z')), BRASS, 0.0, 0.006)
    for k in (-1, 1):
        f.add(sphere((k * 0.87, 1.36, 0), 0.10), BRASS, 0.01, 0.006)
    g = Field(0.0).add(tilt(cyl((0, 1.36, 0), 0.72, 0.045, 0.02, axis='z')), '#2b2838', 0)
    g.paint(tilt(lambda p: np.maximum(np.abs(p[:, 0] * 0.8 + (p[:, 1] - 1.36) * 0.6 - 0.12) - 0.07, np.hypot(p[:, 0], p[:, 1] - 1.36) - 0.62)), '#8b83b0', 0.02, 0.8)
    g.paint(tilt(lambda p: np.maximum(np.abs(p[:, 0] * 0.8 + (p[:, 1] - 1.36) * 0.6 + 0.10) - 0.025, np.hypot(p[:, 0], p[:, 1] - 1.36) - 0.62)), '#8b83b0', 0.02, 0.8)
    return dict(parts=dict(main=part(f, cell=0.036, ext=1.15, ao=0.35, center=(0, 1.05, 0), ground=0.0), glass=dict(part(g, cell=0.034, ext=0.85, ao=0.0, center=(0, 1.36, 0)), mat='gloss')))


def compass():
    """돌기둥 위의 큰 나침반"""
    f = Field(0.008)
    f.add(cyl((0, 0.10, 0), 0.66, 0.12, 0.05), '#b9b2a6', 0)
    f.add(cone((0, 0.16, 0), (0, 0.92, 0), 0.40, 0.30), '#cfc7b8', 0.04, 0.02)
    lean = lambda shape: rot(shape, (-24, 0, 0), (0, 1.14, 0))
    f.add(lean(cyl((0, 1.14, 0), 0.80, 0.14, 0.05)), BRASS, 0.0, 0.006)
    f.add(lean(cyl((0, 1.25, 0), 0.68, 0.06, 0.02)), WHITE, 0.0, 0.004)
    for k in range(8):
        a = np.pi * k / 4
        f.add(lean(cyl((np.sin(a) * 0.57, 1.31, np.cos(a) * 0.57), 0.055 if k % 2 == 0 else 0.032, 0.02, 0.01)), INK if k % 4 else RED, 0.0, 0.003)
    n = Field(0.0)
    n.add(lean(slab(poly2([(-0.115, 0.0), (0.0, 0.50), (0.115, 0.0)]), (0, 1.35, 0), 0.022, 0.012, axis='y')), RED, 0)
    n.add(lean(slab(poly2([(-0.115, 0.0), (0.0, -0.50), (0.115, 0.0)]), (0, 1.35, 0), 0.022, 0.012, axis='y')), '#285b9a', 0.0, 0.002)
    n.add(lean(cyl((0, 1.37, 0), 0.08, 0.04, 0.02)), BRASS, 0.0, 0.003)
    return dict(parts=dict(main=part(f, cell=0.036, ext=1.05, ao=0.35, center=(0, 0.8, 0), ground=0.0), needle=part(n, cell=0.026, ext=0.7, ao=0.0, center=(0, 1.35, 0))))


def hourglass():
    """수정 모래로 녹인 유리에 고운 모래를 담은 모래시계"""
    f = Field(0.006)
    for y in (0.12, 1.98):
        f.add(cyl((0, y, 0), 0.70, 0.11, 0.05), '#a9764a', 0)
        f.add(torus((0, y, 0), 0.70, 0.045), BRASS, 0.0, 0.005)
    for k in range(3):
        a = np.pi / 6 + 2 * np.pi * k / 3
        f.add(cap((np.cos(a) * 0.62, 0.2, np.sin(a) * 0.62), (np.cos(a) * 0.62, 1.9, np.sin(a) * 0.62), 0.062), '#a9764a', 0.02, 0.01)
    sand = Field(0.0)
    sand.add(inter(ell((0, 0.56, 0), (0.40, 0.42, 0.40)), lambda p: p[:, 1] - 0.72 + np.hypot(p[:, 0], p[:, 2]) * 0.55, k=0.02), '#ecc987', 0)
    sand.add(inter(ell((0, 1.52, 0), (0.40, 0.42, 0.40)), lambda p: p[:, 1] - 1.52 - np.hypot(p[:, 0], p[:, 2]) * 0.25, k=0.02), '#ecc987', 0)
    sand.add(cap((0, 0.70, 0), (0, 1.20, 0), 0.022), '#ecc987', 0.0)
    f.add(torus((0, 1.05, 0), 0.115, 0.04), BRASS, 0.0, 0.005)
    glass = Field(0.0)
    glass.add(union(ell((0, 0.56, 0), (0.48, 0.48, 0.48)), ell((0, 1.54, 0), (0.48, 0.48, 0.48)), k=0.14), '#dff3fb', 0)
    return dict(parts=dict(main=part(f, cell=0.036, ext=1.15, ao=0.35, center=(0, 1.05, 0), ground=0.0), sand=part(sand, cell=0.036, ext=0.8, ao=0.0, center=(0, 1.05, 0)), glass=dict(part(glass, cell=0.052, ext=1.1, ao=0.0, center=(0, 1.05, 0)), mat='glass')))


def marsglobe():
    """붉은 쇳가루 흙으로 빚은 화성 지구의"""
    f = Field(0.008)
    f.add(cyl((0, 0.09, 0), 0.58, 0.11, 0.05), '#a9764a', 0)
    f.add(cap((0, 0.12, 0), (0, 0.46, 0), 0.10), BRASS, 0.03, 0.01)
    tilt = lambda shape: rot(shape, (0, 0, 25), (0, 1.22, 0))
    f.add(minus(tilt(torus((0, 1.22, 0), 0.86, 0.055, axis='z')), lambda p: 0.10 - (0.90 * p[:, 0] + 0.43 * (p[:, 1] - 1.22) + 0.10)), BRASS, 0.0, 0.006)
    f.add(tilt(cap((0, 0.30, 0), (0, 2.14, 0), 0.05)), BRASS, 0.0, 0.006)
    g = Field(0.006).add(sphere((0, 1.22, 0), 0.74), '#cc6a3c', 0)
    g.speck('#8f4427', 2.3, 0.50, 0.75, 6.0)
    g.speck('#e59a63', 3.1, 0.60, 0.7, 2.0)
    for sign, wide in ((1, 0.945), (-1, 0.965)):
        way = np.array([-np.sin(np.radians(25)) * sign, np.cos(np.radians(25)) * sign, 0.0])
        g.paint(lambda p, way=way, wide=wide: wide - ((p - np.array([0, 1.22, 0])) @ way) / 0.74 - 0.02 * np.sin(p[:, 0] * 14 + p[:, 2] * 11), '#ffffff', 0.02, 0.95)
    return dict(parts=dict(main=part(f, cell=0.036, ext=1.15, ao=0.35, center=(0, 1.1, 0), ground=0.0), ball=part(g, cell=0.044, ext=0.95, ao=0.05, center=(0, 1.22, 0))))


# ── 손님맞이 ──

WOOD, WOODD, OAK = '#c98f58', '#a9713f', '#e0ad74'


def bench():
    """둘이 앉는 긴 의자. 등받이 한가운데에 봉투가 새겨져 있다"""
    f = Field(0.006)
    for k, z in enumerate((-0.40, -0.13, 0.14)):
        f.add(box((0, 0.50, z), (1.58, 0.055, 0.115), 0.045), OAK if k % 2 else WOOD, 0.004, 0.006)
    for y, tone in ((0.80, WOOD), (1.10, OAK)):
        f.add(rot(box((0, y, 0.40), (1.58, 0.125, 0.05), 0.045), (-9, 0, 0), (0, 0.5, 0.36)), tone, 0.004, 0.006)
    for x in (-1.34, 1.34):
        for z in (-0.40, 0.30):
            f.add(cap((x, 0.0, z * 1.12), (x, 0.46, z), 0.080), WOODD, 0.03, 0.008)
        f.add(cap((x, 0.46, 0.30), (x, 1.18, 0.47), 0.075), WOODD, 0.03, 0.008)
        f.add(cap((x, 0.80, -0.40), (x, 0.80, 0.38), 0.070), WOODD, 0.03, 0.008)
        f.add(cap((x, 0.46, -0.40), (x, 0.80, -0.40), 0.060), WOODD, 0.03, 0.008)
    seal = lambda p: np.maximum(np.maximum(np.abs(p[:, 0]) - 0.30, np.abs(p[:, 1] - 0.95) - 0.20), 0.12 - p[:, 2])
    f.add(rot(box((0, 0.95, 0.335), (0.30, 0.20, 0.035), 0.03), (-9, 0, 0), (0, 0.5, 0.36)), CREAM, 0.0, 0.004)
    f.paint(lambda p: np.maximum(seal(p), np.abs((p[:, 1] - 0.93) - np.abs(p[:, 0]) * 0.62) - 0.024), RED, 0.004, 0.9)
    return dict(parts=dict(main=part(f, cell=0.036, ext=1.75, ao=0.35, center=(0, 0.6, 0), ground=0.0)))


def mat():
    """소풍 돗자리: 바구니와 찻주전자"""
    f = Field(0.006)
    f.add(box((0, 0.045, 0), (1.62, 0.040, 1.18), 0.035), CREAM, 0, 0.006)
    check = lambda p: np.maximum(np.minimum(np.abs(((p[:, 0] + 9) % 0.54) - 0.27) - 0.085, np.abs(((p[:, 2] + 9) % 0.54) - 0.27) - 0.085), p[:, 1] - 0.12)
    f.paint(check, '#e79384', 0.01, 0.9)
    f.paint(lambda p: np.maximum(np.maximum(np.abs(((p[:, 0] + 9) % 0.54) - 0.27) - 0.085, np.abs(((p[:, 2] + 9) % 0.54) - 0.27) - 0.085), p[:, 1] - 0.12), RED, 0.01, 0.9)
    f.add(box((-1.02, 0.30, 0.60), (0.40, 0.24, 0.27), 0.09), WOOD, 0.0, 0.008)
    f.paint(lambda p: np.maximum(np.abs(((p[:, 1]) % 0.14) - 0.07) - 0.022, box((-1.02, 0.30, 0.60), (0.45, 0.28, 0.32), 0.09)(p)), WOODD, 0.012, 0.8)
    f.add(bend([(-1.38, 0.44, 0.60), (-1.30, 0.86, 0.60), (-1.02, 0.98, 0.60), (-0.74, 0.86, 0.60), (-0.66, 0.44, 0.60)], [0.045] * 5), WOODD, 0.02, 0.008)
    f.add(ell((-1.02, 0.54, 0.60), (0.37, 0.09, 0.24)), '#4f86b8', 0.01, 0.008)
    f.add(sphere((0.98, 0.27, 0.62), 0.21), '#4f9ba3', 0.0, 0.006)
    f.add(sphere((0.98, 0.50, 0.62), 0.055), CREAM, 0.01, 0.006)
    f.add(bend([(1.16, 0.24, 0.62), (1.32, 0.30, 0.62), (1.40, 0.44, 0.62)], [0.065, 0.045, 0.035]), '#4f9ba3', 0.02, 0.006)
    f.add(torus((0.72, 0.28, 0.62), 0.12, 0.032, axis='z'), '#4f9ba3', 0.02, 0.006)
    for x, z in ((0.44, 0.66), (0.60, 0.30)):
        f.add(cyl((x, 0.14, z), 0.095, 0.065, 0.02), CREAM, 0.0, 0.006)
    return dict(parts=dict(main=part(f, cell=0.036, ext=1.75, ao=0.35, center=(0, 0.3, 0), ground=0.0)))


def guestbook():
    """방명록: 비스듬한 책 받침 위에 펼친 책과 깃펜"""
    f = Field(0.005)
    f.add(cyl((0, 0.06, 0), 0.40, 0.06, 0.03), WOODD, 0, 0.008)
    f.add(cone((0, 0.08, 0), (0, 0.95, 0), 0.13, 0.10), WOOD, 0.03, 0.008)
    lean = lambda s: rot(s, (-26, 0, 0), (0, 1.02, 0))
    f.add(lean(box((0, 1.00, 0), (0.62, 0.045, 0.42), 0.035)), WOODD, 0.02, 0.008)
    f.add(lean(box((0, 1.08, -0.40), (0.60, 0.07, 0.035), 0.03)), WOODD, 0.02, 0.008)
    f.add(lean(box((0, 1.065, 0.02), (0.56, 0.035, 0.36), 0.02)), RED, 0.0, 0.005)
    for s in (-1, 1):
        f.add(lean(rot(box((s * 0.265, 1.125, 0.02), (0.255, 0.045, 0.33), 0.03), (0, 0, s * 7), (0, 1.12, 0))), WHITE, 0.008, 0.005)
    top = lambda p: lean(box((0, 1.17, 0.02), (0.50, 0.09, 0.30), 0.01))(p)
    f.paint(lambda p: np.maximum(np.maximum(top(p), np.abs(((p[:, 2] + 3) % 0.12) - 0.06) - 0.012), 0.06 - np.abs(p[:, 0])), '#8fa7bd', 0.006, 0.7)
    f.add(cyl((0.74, 1.02, 0.10), 0.11, 0.09, 0.03), '#285b9a', 0.0, 0.006)
    f.add(cap((0.55, 1.0, 0.10), (0.74, 0.95, 0.10), 0.05), WOODD, 0.02, 0.008)
    f.add(cap((0.74, 1.06, 0.10), (0.92, 1.62, 0.16), 0.022), CREAM, 0.0, 0.005)
    f.add(inter(ell((0.90, 1.52, 0.155), (0.10, 0.27, 0.035))), MUSTARD, 0.01, 0.005)
    return dict(parts=dict(main=part(f, cell=0.030, ext=1.15, ao=0.3, center=(0, 0.85, 0), ground=0.0)))


def playstand():
    """놀이 푯말: 지붕을 인 게시판에 별과 화살표를 그린 종이를 걸고, 앞에는 보상 상자를 두었다"""
    f = Field(0.006)
    f.add(cyl((0, 0.05, -0.10), 1.10, 0.05, 0.04), '#cfc7b8', 0, 0.01)
    for s in (-1, 1):
        f.add(cap((s * 0.74, 0.0, 0.22), (s * 0.74, 2.02, 0.22), 0.085), WOODD, 0.01, 0.010)
    f.add(box((0, 1.38, 0.20), (0.72, 0.50, 0.050), 0.03), WOOD, 0.01, 0.010)
    for s in (-1, 1):
        f.add(rot(box((s * 0.47, 2.16, 0.14), (0.58, 0.055, 0.30), 0.04), (0, 0, s * -24), (s * 0.47, 2.16, 0.14)), RED, 0.02, 0.010)
    f.add(sphere((0, 2.48, 0.14), 0.10), MUSTARD, 0.01, 0.006)
    f.add(rot(box((-0.30, 1.42, 0.135), (0.30, 0.36, 0.020), 0.012), (0, 0, 4), (-0.30, 1.42, 0.135)), WHITE, 0.0, 0.004)
    f.add(rot(box((0.36, 1.36, 0.135), (0.26, 0.31, 0.020), 0.012), (0, 0, -5), (0.36, 1.36, 0.135)), CREAM, 0.0, 0.004)
    f.add(slab(star5(0.215, 0.105), (-0.30, 1.42, 0.112), 0.030, 0.010), MUSTARD, 0.0, 0.004)
    f.add(cap((0.24, 1.24, 0.115), (0.44, 1.46, 0.115), 0.032), RED, 0.0, 0.004)
    f.add(cap((0.44, 1.46, 0.115), (0.44, 1.30, 0.115), 0.032), RED, 0.0, 0.004)
    f.add(cap((0.44, 1.46, 0.115), (0.29, 1.46, 0.115), 0.032), RED, 0.0, 0.004)
    for x, y in ((-0.33, 1.74), (0.33, 1.63)):
        f.add(sphere((x, y, 0.10), 0.042), BLUE, 0.0, 0.004)
    f.add(box((0, 0.36, -0.52), (0.46, 0.26, 0.29), 0.05), '#a9764a', 0.0, 0.010)
    lid = lambda p: np.maximum(cap((-0.44, 0.60, -0.52), (0.44, 0.60, -0.52), 0.30)(p), 0.60 - p[:, 1])
    f.add(inter(lid, box((0, 0.75, -0.52), (0.47, 0.30, 0.40), 0.04)), '#a9764a', 0.0, 0.010)
    f.add(box((0, 0.60, -0.52), (0.49, 0.035, 0.32), 0.02), BRASS, 0.0, 0.006)
    for s in (-1, 1):
        f.paint(lambda p, s=s: np.maximum(np.abs(p[:, 0] - s * 0.30) - 0.050, box((0, 0.55, -0.52), (0.52, 0.52, 0.36), 0.04)(p)), RED, 0.010, 0.9)
    f.add(cyl((0, 0.56, -0.835), 0.075, 0.03, 0.02, axis='z'), BRASS, 0.0, 0.004)
    return dict(parts=dict(main=part(f, cell=0.032, ext=1.40, ao=0.35, center=(0, 1.2, 0), ground=0.0)))


def star5(big, small):
    """꼭짓점 다섯인 별의 납작한 모양(slab 에 넣는 2차원 거리)"""
    def shape(x, y):
        turn = (np.arctan2(x, y) / (2 * np.pi) * 5 + 0.5) % 1.0 - 0.5
        far = np.hypot(x, y)
        edge = big + (small - big) * np.abs(turn) * 2
        return (far - edge) * 0.72
    return shape


def bouncer():
    """방방: 땅에 낮게 깔린 둥근 뜀판. 여기서 뛰면 높이 튀어 오른다"""
    f = Field(0.005)
    f.add(torus((0, 0.050, 0), 1.18, 0.120), RED, 0.0, 0.010)
    f.paint(lambda p: np.maximum(np.abs(((np.arctan2(p[:, 0], p[:, 2]) / (2 * np.pi) * 12) % 1.0) - 0.5) - 0.25, 1.02 - np.hypot(p[:, 0], p[:, 2])), CREAM, 0.010, 1.0)
    f.cut(below(-0.02), 0.0)
    f.add(cyl((0, 0.065, 0), 1.08, 0.030, 0.01), '#3f6f9f', 0.0, 0.008)
    f.paint(lambda p: np.maximum(star5(0.52, 0.25)(p[:, 0], p[:, 2]), 0.03 - p[:, 1]), MUSTARD, 0.008, 1.0)
    f.paint(lambda p: np.maximum(np.abs(np.hypot(p[:, 0], p[:, 2]) - 0.80) - 0.035, 0.03 - p[:, 1]), '#7fb0d6', 0.008, 0.9)
    return dict(parts=dict(main=part(f, cell=0.034, ext=1.40, ao=0.25, center=(0, 0.1, 0), ground=0.0)))


def stargate():
    """별문: 쇠를 두드려 만든 둥근 테에 수정을 박고, 돌 두 단 위에 세웠다. 안쪽의 일렁이는 문은 화면이 그린다"""
    f = Field(0.006)
    iron, dark, quartz, rose = '#54647a', '#3a4659', '#dcd8f6', '#f4d3dc'
    up, far = 1.72, 1.56
    f.add(cyl((0, 0.07, 0), 1.62, 0.09, 0.05), '#b9b2a6', 0, 0.012)
    f.add(cyl((0, 0.20, 0), 1.20, 0.09, 0.05), '#cfc7b8', 0.0, 0.012)
    f.add(torus((0, up, 0), far, 0.150, axis='z', sq=(1, 1)), iron, 0.0, 0.010)
    turn = lambda p: np.arctan2(p[:, 0], p[:, 1] - up) / (2 * np.pi)
    hoop = torus((0, up, 0), far, 0.150, axis='z', sq=(1, 1))
    f.paint(lambda p: np.maximum(np.maximum(np.abs(((turn(p) * 24) % 1.0) - 0.5) - 0.10, far - 0.02 - np.hypot(p[:, 0], p[:, 1] - up)), hoop(p) - 0.02), dark, 0.010, 0.8)
    for n in range(12):
        a = 2 * np.pi * (n + 0.5) / 12
        x, y = np.sin(a), np.cos(a)
        if y < -0.80:
            continue
        at = (x * (far + 0.12), up + y * (far + 0.12), 0)
        f.add(cyl(at, 0.115, 0.185, 0.03, axis='z'), BRASS, 0.0, 0.006)
        for near, end, wide, tip in ((0.10, 0.27, 0.125, 0.125), (0.27, 0.36, 0.125, 0.050)):      # 짧고 도톰한 수정. 뾰족하면 가시로 보인다
            f.add(cone((x * (far + near), up + y * (far + near), 0), (x * (far + end), up + y * (far + end), 0), wide, tip), quartz if n % 2 else rose, 0.0, 0.004)
    f.add(slab(star5(0.34, 0.165), (0, up + far + 0.02, 0), 0.230, 0.030), MUSTARD, 0.0, 0.006)
    for s in (-1, 1):
        f.add(chain([(s * 1.30, 0.06, 0), (s * 1.42, 0.52, 0), (s * 1.62, 1.04, 0)], [0.22, 0.17, 0.10]), dark, 0.03, 0.010)
        f.add(sphere((s * 1.30, 0.20, 0), 0.24), BRASS, 0.0, 0.006)
        f.add(box((0, 0.215, s * 1.17), (0.30, 0.085, 0.055), 0.02), WHITE, 0.0, 0.004)
        f.add(cap((-0.24, 0.275, s * 1.235), (0, 0.205, s * 1.235), 0.018), RED, 0.0, 0.003)
        f.add(cap((0.24, 0.275, s * 1.235), (0, 0.205, s * 1.235), 0.018), RED, 0.0, 0.003)
    return dict(parts=dict(main=part(f, cell=0.036, ext=2.30, ao=0.35, center=(0, 1.75, 0), ground=0.0)))


MODELS = dict(stargate=stargate, playstand=playstand, bouncer=bouncer, mole=mole, kiln=kiln, jar=jar, telescope=telescope, comet=comet, pallasite=pallasite, pit=pit, shaft=shaft, pond=pond, mirror=mirror, compass=compass, hourglass=hourglass, marsglobe=marsglobe,
              longbench=bench, picnicmat=mat, guestbook=guestbook)
