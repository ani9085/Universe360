"""만든이의 행성: 별을 빚는 책상. 사람 둘(만든이 비버, 초벌이)과 책상 위의 것들. 단위는 인형과 같다(사람 키 2). 문은 앞(-Z)을 본다."""
import numpy as np

from sdf import *
from heroes import part, rig, RED, REDD, CREAM, INK, BLUE, MUSTARD, BRASS
from folk import legs
from props import house, small, big, door, porch, glass, hexpencil, WOOD, WOODD, WHITE, GLOW

STEEL, STEELD = '#c9d2d8', '#93a1ab'
KRAFT, KRAFTD = '#cfa573', '#a97f50'


# ── 만든이: 안경 쓴 비버. 귀 뒤에 연필, 물감 묻은 앞치마 ──

def beaver():
    fur, light, dark = '#a8714a', '#e8cba4', '#6f4630'
    b = Field(0.010)
    b.add(ell((0, 0.58, 0.03), (0.43, 0.44, 0.38)), fur, 0)
    b.add(ell((0, 0.86, 0.0), (0.33, 0.26, 0.29)), fur, 0.10)
    apron = inter(ell((0, 0.58, 0.03), (0.462, 0.470, 0.412)), box((0, 0.56, -0.30), (0.33, 0.36, 0.34), 0.08), k=0.03)
    b.add(apron, '#f2e6cb', 0.012, 0.006)
    b.paint(box((0, 0.44, -0.40), (0.17, 0.115, 0.20), 0.03), '#e2d0a8', 0.008)
    b.paint(minus(box((0, 0.44, -0.40), (0.17, 0.115, 0.20), 0.03), box((0, 0.44, -0.40), (0.150, 0.095, 0.30), 0.02)), '#b99a66', 0.006)
    for x, y, r, col in ((-0.20, 0.72, 0.050, '#d9503c'), (-0.11, 0.77, 0.028, '#e9ad35'), (0.21, 0.66, 0.042, '#4f8ab8'), (0.12, 0.29, 0.046, '#5f9b6f'), (-0.23, 0.33, 0.032, '#e88bab'), (0.23, 0.80, 0.022, '#d9503c')):
        b.paint(bump(cyl((x, y, -0.36), r, 0.22, 0.0, axis='z'), 0.010, 24.0, r * 90), col, 0.007)
    for s in (1,):
        b.paint(rot(box((0.20, 0.95, -0.12), (0.035, 0.20, 0.30), 0.02), (0, 0, 10), (0.2, 0.95, 0)), '#f2e6cb', 0.008, mir=True)          # 어깨끈
    h = Field(0.009)
    h.add(ell((0, 1.32, 0.0), (0.46, 0.40, 0.41)), fur, 0)
    h.add(ell((0.24, 1.185, -0.17), (0.215, 0.18, 0.205)), fur, 0.08, mir=True)                                                              # 통통한 볼
    h.add(ell((0, 1.165, -0.330), (0.185, 0.125, 0.135)), light, 0.05, 0.03)
    h.add(ell((0, 1.245, -0.455), (0.082, 0.055, 0.055)), INK, 0.015, 0.006)
    h.add(box((0.034, 1.020, -0.405), (0.030, 0.062, 0.018), 0.014), '#fffaf0', 0.006, 0.004, mir=True)                                       # 앞니
    h.add(sphere((0.355, 1.635, 0.03), 0.115), fur, 0.045, 0.02, mir=True)
    h.paint(sphere((0.365, 1.640, -0.055), 0.072), '#e0a48c', 0.02, 0.9, mir=True)
    h.paint(ell((0, 1.70, 0.02), (0.20, 0.10, 0.26)), dark, 0.07, 0.75)
    h.add(cone((0.0, 1.69, -0.06), (0.05, 1.83, -0.10), 0.055, 0.014), dark, 0.04, 0.02)
    hexpencil(h, (0.500, 1.500, 0.40), (0.400, 1.600, -0.42), 0.042, '#e9ad35', '#f6d489')
    glasses = Field(0.0)
    glasses.add(torus((0.165, 1.365, -0.415), 0.128, 0.020, axis='z'), '#3c5a80', 0, mir=True)
    glasses.add(cap((-0.045, 1.378, -0.430), (0.045, 1.378, -0.430), 0.016), '#3c5a80', 0.01)
    glasses.add(cap((0.290, 1.380, -0.400), (0.455, 1.400, -0.06), 0.014), '#3c5a80', 0.01, mir=True)
    a = Field(0.007).add(cone((0.33, 0.88, -0.02), (0.50, 0.62, -0.13), 0.100, 0.108), fur, 0)
    a.paint(sphere((0.515, 0.585, -0.15), 0.105), dark, 0.03)
    l = legs(Field(0.007), 0.20, 0.135, fur, 0.26)
    l.add(ell((0.21, 0.055, -0.08), (0.145, 0.065, 0.205)), dark, 0.04)
    l.cut(below(0.0), 0.012)
    t = Field(0.004)                                                                                                                         # 납작한 꼬리: 재단판처럼 격자가 있다
    flat = rot(ell((0, 0.44, 0.78), (0.235, 0.050, 0.36)), (24, 0, 0), (0, 0.36, 0.42))
    t.add(cone((0, 0.34, 0.32), (0, 0.38, 0.52), 0.11, 0.08), dark, 0)
    t.add(flat, dark, 0.05)
    for i in range(-3, 4):
        t.paint(lambda p, i=i: np.maximum(np.abs(p[:, 0] + p[:, 2] * 0.7 - 0.52 - i * 0.12) - 0.008, 0.50 - p[:, 2]), '#94654a', 0.006, 0.9)
        t.paint(lambda p, i=i: np.maximum(np.abs(p[:, 0] - p[:, 2] * 0.7 + 0.52 - i * 0.12) - 0.008, 0.50 - p[:, 2]), '#94654a', 0.006, 0.9)
    return dict(parts=dict(body=part(b, pivot=(0, 0.35, 0), cell=0.027), head=part(h, pivot=(0, 0.98, 0), cell=0.026),
                           glasses=part(glasses, pivot=(0, 0.98, 0), cell=0.017, ext=0.75, center=(0, 1.38, -0.25), ao=0.03),
                           arm=part(a, pivot=(0.32, 0.88, -0.02), cell=0.026), leg=part(l, pivot=(0.20, 0.28, 0), cell=0.026), tail=part(t, pivot=(0, 0.36, 0.32), cell=0.022)),
                rig=rig(eyes=[[0.165, 1.365, -0.368, 0.056, 'eye']], mouth=[0, 1.105, -0.452, 0.070, 'cat', 12], on_head=['glasses'], tail='wag',
                        spots=dict(top=[0, 1.71, 0.0, 0.92], neck=[0, 0.96, -0.34, 1.0, 'body'], band=[0, 1.50, 0.0, 1.8], goggles=[0, 1.52, -0.37, 1.0],
                                   flower=[0.28, 1.62, -0.17, 1.0], ribbon=[-0.30, 1.60, -0.14, 1.0], star=[0, 0.92, -0.36, 0.8, 'body']), height=1.85))


# ── 초벌이: 아직 칠하는 중인 흰 인형. 얼굴에 밑그림 선이 남아 있다 ──

def draft():
    clay, pencil, paint = '#f6f1e6', '#a9b4c4', '#7fb7c9'
    b = Field(0.008)
    b.add(ell((0, 0.50, 0.0), (0.33, 0.37, 0.29)), clay, 0)
    b.paint(lambda p: p[:, 1] - 0.44 - 0.055 * np.sin(np.arctan2(p[:, 0], -p[:, 2]) * 5 + 0.6) - 0.05 * np.sin(np.arctan2(p[:, 0], -p[:, 2]) * 2), paint, 0.010)            # 아래쪽만 칠했다
    for x, y1, r in ((0.13, 0.28, 0.035), (-0.17, 0.33, 0.028)):                                                                                                             # 위로 번진 붓 자국
        b.paint(cap((x, 0.42, -0.30), (x + 0.02, 0.62 - r, -0.30), r * 1.4), paint, 0.010)
    b.paint(torus((0, 0.70, 0.0), 0.245, 0.010), pencil, 0.006, 0.9)
    h = Field(0.007)
    h.add(ell((0, 1.24, 0.0), (0.475, 0.430, 0.425)), clay, 0)
    h.paint(lambda p: np.maximum(np.abs(p[:, 0]) - 0.0065, p[:, 2] + 0.05), pencil, 0.006, 0.85)                                                                              # 밑그림 십자선
    h.paint(lambda p: np.maximum(np.abs(p[:, 1] - 1.235 - 0.05 * p[:, 0] ** 2) - 0.0065, p[:, 2] + 0.05), pencil, 0.006, 0.85)
    h.paint(lambda p: np.maximum(np.abs(np.sqrt((np.abs(p[:, 0]) - 0.185) ** 2 + (p[:, 1] - 1.235) ** 2) - 0.115) - 0.006, p[:, 2] + 0.05), pencil, 0.006, 0.8)
    h.paint(ell((0.285, 1.125, -0.33), (0.075, 0.048, 0.13)), '#f0a99a', 0.04, 0.85, mir=True)
    h.add(cone((0, 1.63, 0.0), (0.0, 1.80, 0.0), 0.062, 0.050), clay, 0.05)                                                                                                   # 빚다 남은 꼭지
    h.paint(bump(ell((-0.30, 1.50, 0.10), (0.24, 0.22, 0.32)), 0.03, 9.0, 2.0), '#f0c257', 0.014)                                                                             # 머리에 처음 칠해 본 노랑
    a = Field(0.006).add(cone((0.27, 0.74, -0.01), (0.43, 0.52, -0.08), 0.082, 0.098), clay, 0)
    a.paint(sphere((0.445, 0.495, -0.10), 0.090), paint, 0.012)
    l = legs(Field(0.006), 0.15, 0.115, paint, 0.22)
    l.add(ell((0.155, 0.05, -0.04), (0.115, 0.06, 0.15)), paint, 0.04)
    l.cut(below(0.0), 0.012)
    return dict(parts=dict(body=part(b, pivot=(0, 0.30, 0), cell=0.025), head=part(h, pivot=(0, 0.86, 0), cell=0.025), arm=part(a, pivot=(0.26, 0.74, -0.01), cell=0.024),
                           leg=part(l, pivot=(0.15, 0.24, 0), cell=0.025)),
                rig=rig(eyes=[[0.185, 1.235, -0.372, 0.058, 'eye']], mouth=[0, 1.085, -0.405, 0.080, 'smile', 8],
                        spots=dict(top=[0, 1.62, 0.0, 0.92], neck=[0, 0.80, -0.29, 0.95, 'body'], band=[0, 1.42, 0.0, 1.84], goggles=[0, 1.45, -0.37, 1.0],
                                   flower=[0.30, 1.50, -0.18, 1.0], ribbon=[0.30, 1.50, -0.16, 1.0], star=[0, 0.62, -0.31, 0.9, 'body']), height=1.8))


# ── 상징물: 구부정한 책상 등. 받침에 작은 문이 있다 ──

def desklamp():
    f = Field(0.016)
    enamel, inner = '#cf4a38', '#fff3d2'
    f.add(cyl((0, 0.30, 0), 2.35, 0.30, 0.18), enamel, 0)
    f.add(cyl((0, 0.66, 0), 1.55, 0.14, 0.10), '#b23c2c', 0.03, 0.03)
    f.add(torus((0, 0.10, 0), 2.38, 0.09), BRASS, 0.02, 0.03)
    f.add(box((0, 1.20, 0.55), (0.86, 0.75, 0.70), 0.24), '#f3e6cf', 0.05, 0.03)                    # 받침 위의 작은 집
    roof = slab(poly2([(-1.12, 0.0), (0, 0.72), (1.12, 0.0)]), (0, 1.86, 0.55), 0.92, 0.05)
    f.add(roof, '#4f8ab8', 0.03, 0.03)
    door(f, 0, -0.16, 0.30, 0.95, '#a8713a', y=0.78)
    low, mid, neck = (0.0, 2.35, 0.75), (1.35, 5.30, 1.55), (-0.15, 8.05, 0.35)
    for off in (-0.17, 0.17):                                                                         # 나란한 두 팔
        f.add(cap((low[0] + off, low[1], low[2]), (mid[0] + off, mid[1], mid[2]), 0.105), STEEL, 0.02, 0.03)
        f.add(cap((mid[0] + off, mid[1], mid[2]), (neck[0] + off, neck[1], neck[2]), 0.100), STEEL, 0.02, 0.03)
    f.add(cyl(low, 0.36, 0.34, 0.08, axis='z'), BRASS, 0.03, 0.03)
    f.add(cyl(mid, 0.38, 0.34, 0.08, axis='z'), BRASS, 0.03, 0.03)
    f.add(cyl(neck, 0.34, 0.34, 0.08, axis='z'), BRASS, 0.03, 0.03)
    for i in range(9):                                                                                # 용수철
        s = i / 8
        along = 0.20 + 0.50 * s
        c = tuple(low[k] + (mid[k] - low[k]) * along + (0.33, -0.15, 0.0)[k] for k in range(3))
        f.add(rot(torus(c, 0.15, 0.045), (0, 0, -24), c), STEELD, 0.0, 0.02)
    # 갓: 앞쪽 아래를 비춘다
    head, turn = (-0.55, 7.75, -1.15), (42, 0, -12)
    shade = rev([(1.62, 0.0), (1.55, 0.35)] + smooth([(1.30, 1.05), (0.78, 1.72), (0.52, 1.95), (0.45, 2.35)], 4), (head[0], head[1] - 1.0, head[2]), 0.08)
    f.add(rot(shade, turn, head), enamel, 0.03, 0.03)
    bowl = rot(rev([(1.48, -0.3), (1.44, 0.30)] + smooth([(1.18, 0.98), (0.62, 1.55)], 4), (head[0], head[1] - 1.0, head[2]), 0.05), turn, head)
    f.paint(lambda p: bowl(p) - 0.075, inner, 0.02)
    f.cut(bowl, 0.03)
    f.add(rot(torus((head[0], head[1] - 0.98, head[2]), 1.58, 0.075), turn, head), BRASS, 0.01, 0.03)
    f.add(bend([(0.0, 0.62, 1.55), (0.5, 0.25, 2.5), (1.8, 0.10, 2.9), (2.7, 0.06, 2.4)], [0.085, 0.085, 0.085, 0.085]), '#3a3f4a', 0.02, 0.03)          # 전깃줄
    f.cut(below(-0.25), 0.0)
    g = Field(0.0).add(rot(sphere((head[0], head[1] - 0.45, head[2]), 0.62), turn, head), '#fff0b8', 0)
    g.add(box((-0.52, 1.30, -0.17), (0.13, 0.20, 0.03), 0.03), GLOW, 0)
    g.add(box((0.52, 1.30, -0.17), (0.13, 0.20, 0.03), 0.03), GLOW, 0)
    return big(f, ext=4.9, cell=0.085, h=9.4, extra=dict(bulb=(g, 'glow')))


# ── 집: 연필을 가득 꽂은 머그잔 ──

def mughouse():
    f = Field(0.014)
    glaze, band = '#f5ecd8', '#4f8ab8'
    f.add(cyl((0, 0.08, 0), 1.92, 0.08, 0.06), KRAFT, 0)                                              # 컵받침
    f.add(rev([(1.50, 0.0), (1.62, 0.16), (1.66, 1.0), (1.66, 2.62), (1.72, 2.78)], (0, 0.14, 0), 0.07), glaze, 0.02, 0.03)
    f.cut(cyl((0, 3.10, 0), 1.47, 0.55, 0.05), 0.03, '#d8c9a8')
    f.paint(lambda p: np.maximum(np.abs(p[:, 1] - 2.36) - 0.14, 1.2 - np.sqrt(p[:, 0] ** 2 + p[:, 2] ** 2)), band, 0.014)
    f.paint(lambda p: np.maximum(np.abs(p[:, 1] - 2.12) - 0.035, 1.2 - np.sqrt(p[:, 0] ** 2 + p[:, 2] ** 2)), band, 0.014)
    f.add(lambda p: (np.sqrt((np.sqrt((p[:, 0] - 1.72) ** 2 + ((p[:, 1] - 1.55) * 0.92) ** 2) - 0.72) ** 2 + (p[:, 2] - 0.35) ** 2) - 0.17) * 0.92, glaze, 0.06, 0.03)          # 손잡이
    porch(f, -1.70, -1.30, 0.44, 1.30, frame=WOODD, y=0.16)
    door(f, 0, -1.72, 0.44, 1.30, '#d9503c', frame=WOODD, y=0.16)
    f.add(box((0, 0.10, -2.12), (0.80, 0.09, 0.32), 0.05), WOOD, 0.02, 0.02)
    hexpencil(f, (-0.55, 1.6, 0.25), (-1.05, 4.75, 0.45), 0.235, '#e9ad35', '#f6d489')
    hexpencil(f, (0.45, 1.6, 0.45), (0.72, 4.35, 0.95), 0.215, '#5f9b6f', '#a5cda9')
    f.add(cone((0.05, 1.6, -0.35), (0.20, 4.10, -0.50), 0.13, 0.10), WOOD, 0.0, 0.02)                  # 붓
    f.add(cyl((0.205, 4.16, -0.505), 0.155, 0.17, 0.04), STEEL, 0.01, 0.02)
    f.add(cone((0.21, 4.30, -0.51), (0.28, 4.92, -0.53), 0.175, 0.03), '#d9503c', 0.03, 0.03)
    ruler = rot(box((0.95, 3.05, -0.10), (0.26, 1.45, 0.05), 0.02), (0, 24, -11), (0.95, 1.6, -0.10))
    f.add(ruler, '#e7c98c', 0.0, 0.02)
    for i in range(8):
        f.paint(rot(box((1.14, 2.30 + i * 0.27, -0.10), (0.09 if i % 2 else 0.14, 0.022, 0.12), 0), (0, 24, -11), (0.95, 1.6, -0.10)), INK, 0.012)
    f.cut(below(-0.14), 0.0)
    g = glass(rot(cyl((0, 1.40, -1.66), 0.30, 0.06, 0.03, axis='z'), (0, 42, 0), (0, 0, 0)), rot(cyl((0, 1.40, -1.66), 0.30, 0.06, 0.03, axis='z'), (0, -42, 0), (0, 0, 0)))
    for s in (42, -42):
        f.add(rot(torus((0, 1.40, -1.67), 0.335, 0.055, axis='z'), (0, s, 0), (0, 0, 0)), WOODD, 0.01, 0.02)
    return house(f, ext=2.9, h=4.9, extra=dict(glass=(g, 'glow')))


# ── 책상 위의 소품 ──

def brushtree():
    """붓나무. 붓털이 잎처럼 벌어졌다."""
    f = Field(0.005)
    f.add(bend([(0, 0, 0), (0.03, 0.55, 0), (-0.02, 1.15, 0), (0.0, 1.62, 0)], [0.105, 0.125, 0.092, 0.070]), '#b5643c', 0)
    f.paint(lambda p: np.abs(p[:, 1] - 0.30) - 0.035, '#f3e2c0', 0.010)
    f.add(cyl((0, 1.74, 0), 0.135, 0.17, 0.03), STEEL, 0.01, 0.01)
    f.paint(lambda p: np.maximum(np.abs(np.abs(p[:, 1] - 1.74) - 0.075) - 0.013, 1.5 - p[:, 1]), STEELD, 0.008)
    tuft = lambda p: (np.sqrt(p[:, 0] ** 2 + p[:, 2] ** 2) * (1 + 0.05 * np.cos(np.arctan2(p[:, 2], p[:, 0]) * 9)) - np.interp(p[:, 1], [1.86, 2.05, 2.35, 2.62, 2.92], [0.13, 0.30, 0.36, 0.24, 0.015])) * 0.72
    f.add(lambda p: np.maximum(tuft(p), np.maximum(1.86 - p[:, 1], p[:, 1] - 2.94)), '#e9d3ad', 0.02, 0.01)
    f.paint(lambda p: 2.30 + 0.05 * np.sin(np.arctan2(p[:, 2], p[:, 0]) * 5) - p[:, 1], '#4f9f86', 0.02)
    f.cut(below(-0.12), 0.0)
    return small(f, ext=1.6, cell=0.032, h=2.9)


def eraser():
    """귀퉁이가 닳은 지우개와 지우개 가루."""
    f = Field(0.005)
    tilt = lambda s: rot(s, (0, 14, 7), (0, 0.3, 0))
    f.add(tilt(box((0, 0.36, 0), (0.78, 0.30, 0.40), 0.09)), '#f4f1ea', 0)
    f.add(tilt(box((-0.24, 0.36, 0), (0.50, 0.325, 0.425), 0.04)), '#3f7fc6', 0.0, 0.008)
    f.paint(tilt(box((-0.24, 0.36, 0), (0.10, 0.6, 0.6), 0)), '#fbf6e8', 0.008)
    f.paint(tilt(sphere((0.80, 0.62, -0.30), 0.22)), '#c9c4bb', 0.10, 0.7)
    rng = np.random.RandomState(3)
    for _ in range(9):
        a, r = rng.uniform(-0.9, 0.9), rng.uniform(0.95, 1.30)
        c = (np.cos(a) * r, 0.045, np.sin(a) * r)
        f.add(rot(ell(c, (0.085, 0.042, 0.042)), (0, rng.uniform(0, 180), 0), c), '#b9b4ab', 0.0, 0.006)
    f.cut(below(-0.10), 0.0)
    return small(f, ext=1.45, cell=0.030, h=0.8)


def painttube():
    """짜다 만 물감. 앞에 물감이 동그랗게 나와 있다."""
    f = Field(0.005)
    body = lambda p: (np.sqrt(p[:, 2] ** 2 + ((p[:, 1] - 0.30) * np.interp(p[:, 0], [-1.0, 0.45], [2.6, 1.0])) ** 2) - np.interp(p[:, 0], [-1.0, -0.4, 0.45], [0.40, 0.36, 0.30])) * 0.55
    f.add(lambda p: np.maximum(body(p), np.maximum(-1.0 - p[:, 0], p[:, 0] - 0.45)), '#e8ecee', 0)
    f.add(box((-1.02, 0.30, 0), (0.075, 0.055, 0.40), 0.03), STEELD, 0.01, 0.01)
    f.paint(lambda p: np.abs(p[:, 0] + 0.12) - 0.30, '#e8794b', 0.010)
    f.paint(lambda p: np.abs(np.abs(p[:, 0] + 0.12) - 0.35) - 0.018, '#e8794b', 0.008)
    f.add(cone((0.44, 0.30, 0), (0.56, 0.29, 0), 0.23, 0.11), '#d5dcdf', 0.02, 0.01)
    f.add(cyl((0.63, 0.285, 0), 0.105, 0.08, 0.02, axis='x'), STEELD, 0.01, 0.01)
    f.add(bend([(0.70, 0.26, 0), (0.90, 0.16, 0.02), (1.05, 0.12, 0.06)], [0.085, 0.115, 0.13]), '#e8794b', 0.02, 0.01)
    f.add(ell((1.10, 0.10, 0.06), (0.30, 0.13, 0.26)), '#e8794b', 0.06)
    f.add(cone((1.12, 0.18, 0.06), (1.20, 0.36, 0.08), 0.12, 0.02), '#e8794b', 0.06)
    f.cut(below(-0.10), 0.0)
    return small(f, ext=1.55, cell=0.030, h=0.8)


def pushpin():
    """꽂아 둔 압정 둘."""
    f = Field(0.004)
    for (x, z, tilt_, s, col) in ((0.0, 0.0, 8, 1.0, '#d9503c'), (0.62, 0.22, -14, 0.72, '#e9ad35')):
        at = (x, 0.0, z)
        p_ = lambda shape: rot(shape, (0, 0, tilt_), at)
        f.add(p_(cap((x, 0.0, z), (x, 0.62 * s, z), 0.030 * s)), STEEL, 0.0, 0.008)
        f.add(p_(rev([(0.27 * s, 0.0), (0.29 * s, 0.07 * s)] + smooth([(0.15 * s, 0.17 * s), (0.13 * s, 0.42 * s), (0.22 * s, 0.56 * s)], 4) + [(0.25 * s, 0.64 * s)], (x, 0.50 * s, z), 0.03)), col, 0.01, 0.008)
    f.cut(below(-0.12), 0.0)
    return small(f, ext=0.95, cell=0.026, h=1.2)


# ── 하는 일에 쓰는 것들 ──

def pipestop():
    """기송관 정거장: 놋쇠 관 끝의 유리 통. 앞이 열려 있어 들어가 선다."""
    f = Field(0.010)
    f.add(cyl((0, 0.14, 0), 1.45, 0.14, 0.07), WOODD, 0)
    f.add(cyl((0, 0.33, 0), 1.18, 0.07, 0.05), BRASS, 0.02, 0.02)
    f.add(cyl((0, 3.62, 0), 1.16, 0.16, 0.08), BRASS, 0.0, 0.02)
    for a in (30, 90, 150):
        c, s = np.cos(np.radians(a)), np.sin(np.radians(a))
        f.add(cap((c * 1.04, 0.4, s * 1.04), (c * 1.04, 3.6, s * 1.04), 0.075), BRASS, 0.02, 0.02)
    for x in (-0.98, 0.98):
        f.add(cap((x, 0.4, -0.36), (x, 3.6, -0.36), 0.085), BRASS, 0.02, 0.02)
    f.add(cone((0, 3.74, 0), (0, 4.28, 0.04), 0.98, 0.56), '#c08a34', 0.04, 0.03)
    f.add(bend([(0, 4.20, 0.02), (0, 5.05, 0.10), (0, 5.72, 0.75), (0, 5.55, 1.70), (0, 4.10, 2.20), (0, 1.9, 2.30), (0, -0.2, 2.30)], [0.50, 0.46, 0.44, 0.44, 0.44, 0.44, 0.44], 7), '#d9a544', 0.03, 0.03)
    for at, deg in (((0, 4.72, 0.06), 0), ((0, 5.72, 1.12), 84), ((0, 3.2, 2.28), 0), ((0, 1.2, 2.30), 0)):
        f.add(rot(torus(at, 0.50, 0.10), (deg, 0, 0), at), '#9a6a22', 0.01, 0.02)
    f.add(cyl((0, 0.12, 2.30), 0.78, 0.14, 0.05), WOODD, 0.02, 0.02)
    f.cut(cyl((0, 1.90, 0), 1.02, 1.55, 0.02), 0.02)                                                    # 반구 뚜껑의 아랫배를 파낸다
    sign = slab(circle2(0.52), (0, 4.02, -1.02), 0.07, 0.04)
    f.add(sign, '#f3e6cf', 0.01, 0.01)
    f.paint(slab(lambda x, z: np.abs(np.sqrt(x * x + z * z) - 0.44) - 0.030, (0, 4.02, -1.09), 0.10), RED, 0.012)
    arrow = poly2([(-0.09, -0.27), (-0.09, 0.02), (-0.25, 0.02), (0.0, 0.31), (0.25, 0.02), (0.09, 0.02), (0.09, -0.27)])
    f.paint(slab(arrow, (0, 4.02, -1.09), 0.10), RED, 0.012)
    f.cut(below(-0.22), 0.0)
    g = Field(0.0).add(minus(inter(cyl((0, 2.02, 0), 1.10, 1.62, 0.02), lambda p: -p[:, 2] - 0.38), cyl((0, 2.02, 0), 1.05, 1.9, 0.02), 0.0), '#cfe6ea', 0)
    return big(f, ext=3.1, cell=0.072, h=6.2, extra=dict(tube=(g, 'glass')))


def matcrate():
    """재료 상자: 쇳덩이, 얼음, 태엽 부품, 찰흙 덩이가 담겼다."""
    f = Field(0.007)
    f.add(box((0, 0.42, 0), (0.92, 0.42, 0.66), 0.04), KRAFT, 0)
    f.cut(box((0, 0.72, 0), (0.80, 0.46, 0.54), 0.03), 0.02, '#8f6a42')
    for y in (0.27, 0.57):
        f.cut(box((0, y, 0), (1.2, 0.014, 1.2), 0.0), 0.006, KRAFTD)
    for x in (-0.86, 0.86):
        for z in (-0.60, 0.60):
            f.add(box((x, 0.44, z), (0.10, 0.46, 0.10), 0.03), KRAFTD, 0.0, 0.01)
    f.add(slab(star2(0.20, 0.09), (0, 0.42, -0.67), 0.03, 0.01), '#f3c14a', 0.004, 0.008)
    f.add(rot(box((-0.46, 0.86, -0.12), (0.26, 0.13, 0.17), 0.04), (6, 24, 14), (-0.46, 0.86, -0.12)), STEELD, 0.0, 0.01)
    f.add(rot(box((-0.36, 0.72, 0.28), (0.28, 0.13, 0.17), 0.04), (0, -16, -8), (-0.36, 0.72, 0.28)), STEEL, 0.0, 0.01)
    f.add(rot(box((0.10, 0.92, 0.12), (0.21, 0.21, 0.21), 0.05), (18, 34, 12), (0.10, 0.92, 0.12)), '#cbe7f2', 0.0, 0.01)
    f.add(bump(ell((0.54, 0.86, 0.16), (0.26, 0.22, 0.24)), 0.02, 5.0), '#c98362', 0.0, 0.01)
    c = (0.42, 0.92, -0.24)
    gear = lambda x, z: np.sqrt(x * x + z * z) - 0.20 - 0.035 * np.clip(np.cos(np.arctan2(z, x) * 9) * 3, -1, 1)
    f.add(rot(slab(gear, c, 0.055, 0.02), (-34, 18, 0), c), BRASS, 0.0, 0.01)
    f.cut(rot(cyl(c, 0.065, 0.3, 0.0, axis='z'), (-34, 18, 0), c), 0.01, '#6b4c1c')
    f.cut(below(-0.10), 0.0)
    return small(f, ext=1.30, cell=0.030, h=1.2)


def pinboard():
    """할 일 판: 이젤에 얹은 코르크판에 쪽지 열 장이 꽂혀 있다."""
    f = Field(0.010)
    for x in (-1.15, 1.15):
        f.add(cap((x * 1.12, 0.0, -0.10), (x * 0.86, 4.35, 0.22), 0.105), WOOD, 0, 0.02)
    f.add(cap((0, 0.0, 1.30), (0, 4.10, 0.34), 0.095), WOODD, 0.0, 0.02)
    lean = lambda s: rot(s, (4.2, 0, 0), (0, 1.0, 0))
    f.add(lean(box((0, 1.28, -0.20), (1.95, 0.08, 0.20), 0.04)), WOODD, 0.02, 0.02)
    f.add(lean(box((0, 2.72, -0.10), (1.88, 1.32, 0.10), 0.05)), WOODD, 0.01, 0.02)
    b = Field(0.004)
    b.add(lean(box((0, 2.72, -0.19), (1.70, 1.14, 0.05), 0.03)), '#c99b66', 0)
    b.speck('#a87a48', 9.0, 0.42, 0.7, 3.0)
    papers = ('#fffaf0', '#f8e3a0', '#cfe3ee', '#f6cfd6', '#fffaf0', '#d5e6c8', '#fffaf0', '#f8e3a0', '#cfe3ee', '#fffaf0')
    for i in range(10):
        x, y = -1.28 + 0.64 * (i % 5), 3.24 - 1.04 * (i // 5)
        turn = (-5, 3, -2, 6, -4, 4, -6, 2, 5, -3)[i]
        note = lambda s, x=x, y=y, turn=turn: lean(rot(s, (0, 0, turn), (x, y, -0.25)))
        b.add(note(box((x, y, -0.25), (0.255, 0.36, 0.016), 0.01)), papers[i], 0.0, 0.004)
        for k in range(4):
            b.paint(note(box((x - (0.05 if k == 3 else 0.0), y + 0.13 - 0.12 * k, -0.27), (0.17 if k < 3 else 0.11, 0.013, 0.03), 0)), '#8d97a8', 0.005, 0.9)
        b.add(note(sphere((x, y + 0.29, -0.29), 0.058)), ('#d9503c', '#4f8ab8', '#e9ad35')[i % 3], 0.0, 0.004)
    f.add(slab(star2(0.42, 0.18), (0, 4.42, 0.12), 0.09, 0.06), '#f3c14a', 0.03, 0.02)
    f.cut(below(-0.18), 0.0)
    made = big(f, ext=2.6, cell=0.060, h=4.8)
    made['parts']['board'] = part(b, cell=0.036, ext=1.95, ao=0.25, center=(0, 2.6, 0))
    return made


MODELS = dict(beaver=beaver, draft=draft, desklamp=desklamp, mughouse=mughouse, brushtree=brushtree, eraser=eraser, painttube=painttube, pushpin=pushpin,
              pipestop=pipestop, matcrate=matcrate, pinboard=pinboard)
