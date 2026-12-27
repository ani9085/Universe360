"""진짜 외계행성에 사는 여덟 종족. 행성마다 빛깔을 입히므로 몸은 밝게, 무늬는 옅은 명암으로만 빚는다."""
import numpy as np

from sdf import *
from heroes import part, rig, RED, CREAM, INK, MUSTARD, BRASS
from folk import legs

PALE, SOFT, DEEP = '#f4eee4', '#ddd3c6', '#a99c8e'        # 물들이기 좋은 밝은 흙빛 셋


def spots_on(top, neck, face):
    """꾸밈 자리. top 정수리 높이, neck 목 앞, face 얼굴 앞면의 z"""
    return dict(top=[0, top, 0.0, 0.95, 'body'], neck=[0, neck, face * 0.95, 1.0, 'body'], band=[0, top - 0.17, 0.0, 1.72, 'body'], goggles=[0, top - 0.17, face * 0.72, 1.0, 'body'],
                flower=[0.30, top - 0.08, face * 0.45, 1.0, 'body'], ribbon=[-0.28, top - 0.07, face * 0.42, 1.0, 'body'], star=[0.29, top - 0.08, face * 0.5, 0.9, 'body'],
                beanie=[0, top - 0.10, 0.0, 1.30, 'body'], tophat=[0, top - 0.02, 0.0, 0.95, 'body'], straw=[0, top - 0.05, 0.0, 1.15, 'body'], leafcrown=[0, top - 0.10, 0.0, 1.25, 'body'])


# ── 숯돌이: 갓 구운 돌. 갈라진 틈이 발갛게 빛난다 ──

def ember():
    rock, ash = '#d8cdc6', '#f3ece6'
    f = Field(0.006)
    body = bump(ell((0, 0.88, 0), (0.60, 0.66, 0.55)), 0.045, 3.2, 1.0)
    f.add(body, rock, 0)
    for x, y, z, r in ((-0.36, 1.44, 0.06, 0.20), (0.16, 1.58, 0.10, 0.17), (0.44, 1.32, 0.10, 0.15), (-0.08, 1.50, -0.12, 0.13)):      # 머리 위 숯덩이
        f.add(bump(sphere((x, y, z), r), 0.02, 9.0, x * 7), ash, 0.05, 0.03)
    f.paint(ell((0, 0.90, -0.50), (0.37, 0.30, 0.16)), ash, 0.05)
    f.paint(ell((0.30, 0.80, -0.48), (0.085, 0.055, 0.12)), '#f2a58e', 0.04, 0.85, mir=True)
    def on(*spots):                                                                                      # (옆으로 도는 각, 높낮이 각) → 겉면 위의 점
        out = []
        for turn, high in spots:
            t, h = np.radians(turn), np.radians(high)
            out.append((0.60 * np.sin(t) * np.cos(h), 0.88 + 0.66 * np.sin(h), -0.55 * np.cos(t) * np.cos(h)))
        return out
    lines = [on((-78, -4), (-52, -20), (-30, -34), (-8, -42), (12, -36)), on((-52, -20), (-58, -42)), on((74, 4), (56, -16), (40, -34)), on((20, 52), (34, 40), (58, 34), (84, 18)),
             on((-100, 20), (-128, 4), (-160, -12), (176, 6), (146, 16), (118, -6)), on((-160, -12), (-168, -40)), on((176, 6), (172, 36)), on((146, 16), (128, 44))]
    g = Field(0.0)
    for spots in lines:
        f.cut(chain(spots, [0.052] * len(spots)), 0.025)
        g.add(inter(chain(spots, [0.060] * len(spots)), lambda p: body(p) + 0.018, k=0.01), '#ff8a3c', 0)
    a = Field(0.006).add(bump(cone((0.56, 0.92, -0.04), (0.74, 0.70, -0.12), 0.085, 0.115), 0.012, 9.0), rock, 0)
    l = legs(Field(0.006), 0.21, 0.14, rock, 0.24)
    l.cut(below(0.0), 0.012)
    return dict(parts=dict(body=part(f, pivot=(0, 0.30, 0), cell=0.029), glow=part(g, pivot=(0, 0.30, 0), cell=0.020, ext=0.75, center=(0, 0.85, 0), ao=0.02, mat='glow'),
                           arm=part(a, pivot=(0.55, 0.92, -0.04), cell=0.026), leg=part(l, pivot=(0.21, 0.26, 0), cell=0.026)),
                rig=rig(eyes=[[0.165, 1.03, -0.548, 0.064, 'eye']], mouth=[0, 0.850, -0.572, 0.095, 'smile', 4], walk='bob', spots=spots_on(1.50, 0.48, -0.52), height=1.9))


# ── 또롱이: 모래 도마뱀붙이. 큰 눈과 말린 꼬리 ──

def gecko():
    b = Field(0.008)
    b.add(ell((0, 0.56, 0.04), (0.33, 0.42, 0.33)), SOFT, 0)
    b.paint(ell((0, 0.52, -0.28), (0.215, 0.34, 0.2)), PALE, 0.05)
    h = Field(0.007)
    h.add(ell((0, 1.18, -0.06), (0.47, 0.32, 0.43)), SOFT, 0)
    h.add(sphere((0.30, 1.42, -0.12), 0.175), SOFT, 0.07, 0.02, mir=True)                             # 툭 튀어나온 눈두덩
    h.paint(ell((0, 1.05, -0.40), (0.40, 0.125, 0.24)), PALE, 0.04)
    h.paint(ell((0.345, 1.09, -0.36), (0.07, 0.045, 0.12)), '#f2a58e', 0.035, 0.85, mir=True)
    for i, (x, y, z) in enumerate(((0.0, 1.49, 0.10), (-0.13, 1.44, 0.26), (0.14, 1.42, 0.27), (0.0, 1.32, 0.36))):
        h.paint(sphere((x, y, z), 0.075), DEEP, 0.02, 0.85)
    for y, z in ((0.88, 0.33), (0.66, 0.37), (0.44, 0.35)):
        b.paint(ell((0, y, z), (0.14, 0.055, 0.10)), DEEP, 0.02, 0.8)
    a = Field(0.005).add(cone((0.28, 0.76, -0.04), (0.46, 0.56, -0.14), 0.075, 0.066), SOFT, 0)
    for t in (-0.05, 0.0, 0.05):                                                                       # 동글동글한 발가락 끝
        a.add(sphere((0.485 + abs(t) * 0.2, 0.52 + t * 1.3, -0.175 - abs(t) * 0.4), 0.042), PALE, 0.02, 0.006)
    l = legs(Field(0.005), 0.18, 0.115, SOFT, 0.24)
    for t in (-0.09, 0.0, 0.09):
        l.add(sphere((0.185 + t, 0.055, -0.17 + abs(t) * 0.5), 0.056), PALE, 0.025, 0.008)
    l.cut(below(0.0), 0.012)
    t = Field(0.006)
    pts, rad = [], []
    for k in range(15):                                                                                # 뒤로 말린 꼬리
        u = k / 14
        ang = -0.6 + u * 5.4
        r = 0.36 * (1 - u * 0.72)
        pts.append((0.0 + 0.10 * u, 0.62 + r * np.sin(ang), 0.82 - r * np.cos(ang) * 0.95))
        rad.append(0.115 * (1 - u * 0.62))
    t.add(chain([(0, 0.40, 0.28)] + pts, [0.135] + rad), SOFT, 0)
    for k in range(3, 15, 3):
        t.paint(sphere(pts[k], rad[k] + 0.018), DEEP, 0.015, 0.75)
    return dict(parts=dict(body=part(b, pivot=(0, 0.34, 0), cell=0.028), head=part(h, pivot=(0, 0.90, 0), cell=0.027), arm=part(a, pivot=(0.28, 0.76, -0.04), cell=0.024),
                           leg=part(l, pivot=(0.18, 0.26, 0), cell=0.025), tail=part(t, pivot=(0, 0.42, 0.28), cell=0.025, ext=1.0, center=(0, 0.6, 0.7))),
                rig=rig(eyes=[[0.300, 1.435, -0.285, 0.082, 'eye']], mouth=[0, 1.085, -0.478, 0.135, 'cat', 8], tail='wag',
                        spots=dict(top=[0, 1.50, 0.02, 0.85], neck=[0, 0.84, -0.34, 0.95, 'body'], band=[0, 1.30, 0.05, 1.80], goggles=[0, 1.46, -0.26, 1.15], flower=[0.0, 1.50, -0.10, 1.0], ribbon=[0, 1.49, -0.06, 1.0],
                                   star=[0, 1.45, -0.27, 0.85], beanie=[0, 1.42, 0.10, 1.20], tophat=[0, 1.49, 0.04, 0.85], straw=[0, 1.47, 0.04, 1.15], leafcrown=[0, 1.42, 0.02, 1.20], height=1.95), height=1.95))


# ── 조약이: 얹어 쌓은 조약돌 셋 ──

def pebble():
    f = Field(0.007)
    f.add(bump(ell((0.02, 0.40, 0.0), (0.54, 0.36, 0.48)), 0.018, 3.0, 2.0), SOFT, 0)
    f.add(bump(ell((-0.03, 1.02, 0.0), (0.45, 0.36, 0.42)), 0.018, 3.4, 5.0), PALE, 0.02, 0.012)
    f.add(bump(ell((0.05, 1.50, 0.02), (0.25, 0.18, 0.24)), 0.012, 5.0, 8.0), DEEP, 0.02, 0.012)
    f.speck('#8d8177', 13.0, 0.62, 0.35, 3)
    f.paint(lambda p: np.abs(p[:, 1] - 0.36 - 0.10 * np.sin(p[:, 0] * 3.0)) - 0.035, '#fbf8f2', 0.02, 0.9)       # 흰 줄이 한 바퀴 도는 돌
    f.paint(ell((0.255, 0.94, -0.36), (0.080, 0.050, 0.12)), '#f2a58e', 0.035, 0.85, mir=True)
    for p_ in ((0.12, 1.68, 0.0), (-0.01, 1.76, 0.02)):                                                          # 정수리의 새싹
        f.add(rot(ell((p_[0], p_[1], p_[2]), (0.115, 0.035, 0.065)), (0, 0, 28 if p_[0] > 0.05 else -34), p_), '#8fae6d', 0.02, 0.01)
    f.add(cap((0.05, 1.62, 0.02), (0.05, 1.72, 0.02), 0.020), '#8fae6d', 0.02, 0.008)
    a = Field(0.005).add(bump(ell((0.56, 0.86, -0.10), (0.125, 0.105, 0.115)), 0.01, 9.0), SOFT, 0)
    l = Field(0.006).add(bump(ell((0.23, 0.09, -0.07), (0.17, 0.115, 0.215)), 0.01, 8.0), DEEP, 0)
    l.cut(below(0.0), 0.012)
    s = spots_on(1.48, 0.70, -0.44)
    s['band'] = [-0.03, 1.27, 0.0, 1.62, 'body']
    s['goggles'] = [-0.03, 1.28, -0.30, 1.0, 'body']
    s['flower'] = [0.26, 1.36, -0.16, 0.95, 'body']
    s['ribbon'] = [-0.27, 1.32, -0.16, 0.95, 'body']
    s['star'] = [0.24, 1.35, -0.22, 0.85, 'body']
    s['beanie'] = [0.05, 1.46, 0.02, 0.95, 'body']
    s['tophat'] = [0.05, 1.62, 0.02, 0.70, 'body']
    s['straw'] = [0.05, 1.58, 0.02, 0.95, 'body']
    s['leafcrown'] = [-0.02, 1.30, 0.0, 1.25, 'body']
    return dict(parts=dict(body=part(f, pivot=(0, 0.12, 0), cell=0.027), arm=part(a, pivot=(0.46, 0.92, -0.04), cell=0.024), leg=part(l, pivot=(0.22, 0.20, 0), cell=0.025)),
                rig=rig(eyes=[[0.140, 1.10, -0.385, 0.058, 'eye']], mouth=[-0.01, 0.955, -0.418, 0.080, 'smile', 0], walk='roll', spots=s, height=1.85))


# ── 몽실이: 이끼 뭉치. 머리에 버섯 하나 ──

def moss():
    leaf, light, shade = '#e6ecd2', '#fbfbe9', '#b8c59a'
    f = Field(0.004)
    rng = np.random.RandomState(9)
    f.add(ell((0, 0.80, 0), (0.55, 0.60, 0.52)), leaf, 0)
    for i in range(64):                                                                                # 몽실몽실한 겉
        a, y = i * 2.399, 1.0 - 2.0 * (i + 0.5) / 64
        q = np.sqrt(1 - y * y)
        at = (np.cos(a) * q * 0.54, 0.80 + y * 0.58, np.sin(a) * q * 0.50)
        if at[2] < -0.24 and abs(at[0]) < 0.33 and 0.58 < at[1] < 1.12:
            continue
        f.add(sphere(at, 0.115 + 0.035 * rng.rand()), [leaf, leaf, light, shade][i % 4], 0.045, 0.05)
    f.add(ell((0, 0.86, -0.30), (0.34, 0.285, 0.235)), '#fbf3e2', 0.05, 0.02)
    f.paint(ell((0.225, 0.775, -0.49), (0.075, 0.048, 0.1)), '#f2a58e', 0.035, 0.85, mir=True)
    f.add(cap((-0.24, 1.34, 0.02), (-0.27, 1.58, 0.02), 0.055), '#fbf6ea', 0.03, 0.01)                   # 버섯
    f.add(inter(ell((-0.275, 1.58, 0.02), (0.205, 0.165, 0.205)), above(1.565), k=0.04), RED, 0.02, 0.01)
    for x, y, z in ((-0.36, 1.66, -0.12), (-0.21, 1.72, -0.06), (-0.17, 1.63, -0.15), (-0.40, 1.64, 0.10)):
        f.paint(sphere((x, y, z), 0.040), '#fffaf0', 0.008)
    a = Field(0.004).add(sphere((0.60, 0.72, -0.12), 0.115), leaf, 0)
    for d in ((0.07, 0.06, 0.02), (0.05, -0.07, -0.05), (0.0, 0.03, -0.10)):
        a.add(sphere((0.60 + d[0], 0.72 + d[1], -0.12 + d[2]), 0.060), light, 0.03, 0.02)
    l = Field(0.005).add(ell((0.20, 0.10, -0.06), (0.135, 0.105, 0.18)), '#c9b18f', 0)
    l.cut(below(0.0), 0.012)
    return dict(parts=dict(body=part(f, pivot=(0, 0.18, 0), cell=0.027), arm=part(a, pivot=(0.50, 0.80, -0.04), cell=0.025), leg=part(l, pivot=(0.20, 0.20, 0), cell=0.025)),
                rig=rig(eyes=[[0.135, 0.92, -0.512, 0.056, 'eye']], mouth=[0, 0.785, -0.532, 0.080, 'cat', 0], walk='roll',
                        spots=dict(top=[0.05, 1.42, 0.0, 0.85, 'body'], neck=[0, 0.50, -0.50, 1.0, 'body'], band=[0, 1.20, 0.0, 1.85, 'body'], goggles=[0, 1.22, -0.44, 1.0, 'body'], flower=[0.30, 1.28, -0.26, 1.0, 'body'],
                                   ribbon=[0.27, 1.27, -0.27, 1.0, 'body'], star=[0.30, 1.25, -0.30, 0.9, 'body'], beanie=[0.10, 1.34, 0.0, 1.1, 'body'], tophat=[0.16, 1.40, 0.0, 0.8, 'body'], straw=[0.10, 1.40, 0.0, 0.95, 'body'],
                                   leafcrown=[0, 1.22, 0.0, 1.40, 'body']), height=1.75))


# ── 올빔이: 늘 저녁인 곳의 부엉이 ──

def owl():
    f = Field(0.006)
    f.add(ell((0, 0.62, 0.02), (0.44, 0.50, 0.40)), SOFT, 0)
    f.paint(ell((0, 0.52, -0.34), (0.29, 0.36, 0.2)), PALE, 0.04)
    for r in range(3):                                                                                  # 배의 깃 무늬
        for k in range(-2 + r % 2, 3):
            x = (k - (0.5 if r % 2 else 0.0)) * 0.13
            f.paint(ell((x, 0.70 - r * 0.15, -0.38), (0.042, 0.030, 0.12)), DEEP, 0.012, 0.8)
    h = Field(0.006)
    h.add(ell((0, 1.22, 0.0), (0.52, 0.40, 0.42)), SOFT, 0)
    h.add(cone((0.34, 1.46, 0.0), (0.47, 1.76, 0.02), 0.115, 0.022), DEEP, 0.07, 0.03, mir=True)          # 귀깃
    h.add(inter(ell((0.195, 1.245, -0.30), (0.235, 0.235, 0.155)), side('x', 0.0)), PALE, 0.02, 0.02, mir=True)
    h.paint(lambda p: np.abs(np.sqrt((np.abs(p[:, 0]) - 0.195) ** 2 + (p[:, 1] - 1.245) ** 2) - 0.200) - 0.014, DEEP, 0.012, 0.55)
    h.add(cone((0, 1.175, -0.42), (0, 1.075, -0.515), 0.062, 0.012), '#e9ad35', 0.012, 0.008)              # 부리
    h.paint(ell((0, 1.55, 0.06), (0.17, 0.12, 0.30)), DEEP, 0.05, 0.6)
    w = Field(0.005)                                                                                     # 날개 팔
    w.add(rot(ell((0.50, 0.62, 0.04), (0.105, 0.36, 0.25)), (6, 0, 13), (0.42, 0.90, 0.02)), DEEP, 0)
    for k in range(3):
        w.paint(rot(ell((0.58, 0.72 - k * 0.15, 0.0), (0.12, 0.028, 0.24)), (6, 0, 13), (0.42, 0.90, 0.02)), SOFT, 0.015, 0.8)
    l = Field(0.004)
    l.add(cone((0.17, 0.22, 0.0), (0.17, 0.08, -0.02), 0.055, 0.050), '#e9ad35', 0)
    for t in (-0.07, 0.0, 0.07):
        l.add(cap((0.17 + t * 0.5, 0.045, -0.04), (0.17 + t, 0.040, -0.17 + abs(t) * 0.4), 0.036), '#e9ad35', 0.02, 0.008)
    l.cut(below(0.0), 0.008)
    t = Field(0.005).add(rot(ell((0, 0.30, 0.44), (0.17, 0.055, 0.24)), (-34, 0, 0), (0, 0.34, 0.36)), DEEP, 0)
    return dict(parts=dict(body=part(f, pivot=(0, 0.22, 0), cell=0.027), head=part(h, pivot=(0, 0.98, 0), cell=0.026), arm=part(w, pivot=(0.42, 0.88, 0.02), cell=0.025),
                           leg=part(l, pivot=(0.17, 0.22, 0), cell=0.022), tail=part(t, pivot=(0, 0.36, 0.34), cell=0.026)),
                rig=rig(eyes=[[0.195, 1.250, -0.448, 0.098, 'eye']], mouth=[0, 1.01, -0.470, 0.001, 'cat', 0], tail='wag',
                        spots=dict(top=[0, 1.60, 0.0, 0.85], neck=[0, 0.92, -0.40, 1.0, 'body'], band=[0, 1.44, 0.0, 1.80], goggles=[0, 1.52, -0.24, 1.0], flower=[0.24, 1.53, -0.20, 1.0], ribbon=[0, 0.93, -0.42, 1.2, 'body'],
                                   star=[0, 1.50, -0.32, 0.9], beanie=[0, 1.50, 0.0, 1.35], tophat=[0, 1.59, 0.0, 0.90], straw=[0, 1.55, 0.0, 1.15], leafcrown=[0, 1.50, 0.0, 1.30], lantern=[0.62, 0.42, -0.10, 1.0, 'body']), height=2.0))


# ── 말랑이: 안개 바다의 해파리 ──

def jelly():
    pale, soft, deep = '#f6f1ee', '#dfe0e6', '#b3b9cc'
    f = Field(0.004)
    dome = lambda grow=0.0: inter(ell((0, 1.18, 0), (0.66 + grow, 0.60 + grow, 0.62 + grow)), above(0.98), k=0.10)
    f.add(dome(), pale, 0)
    for i in range(12):                                                                                 # 물결치는 치맛단
        a = i / 12 * 2 * np.pi
        f.add(sphere((np.cos(a) * 0.56, 0.985, np.sin(a) * 0.53), 0.125), soft if i % 2 else deep, 0.05, 0.03)
    f.add(ell((0, 1.00, 0), (0.50, 0.20, 0.47)), soft, 0.06, 0.04)
    for a in (0.2, 1.4, 2.3, 3.4, 5.6):
        f.paint(ell((np.cos(a) * 0.40, 1.60, np.sin(a) * 0.36), (0.10, 0.08, 0.10)), deep, 0.03, 0.7)
    f.paint(ell((-0.27, 1.60, -0.35), (0.13, 0.060, 0.10)), '#ffffff', 0.03, 0.95)
    f.paint(ell((0.345, 1.165, -0.46), (0.085, 0.055, 0.12)), '#f2a58e', 0.04, 0.85, mir=True)
    t = Field(0.003)                                                                                     # 살랑이는 다리
    for i in range(7):
        a = i / 7 * 2 * np.pi + 0.3
        x, z = np.cos(a) * 0.30, np.sin(a) * 0.28
        pts = [(x * (1 + 0.10 * np.sin(k * 1.7 + i)), 0.92 - k * 0.115, z * (1 + 0.12 * np.cos(k * 1.5 + i * 2))) for k in range(6)]
        t.add(chain(pts, [0.066, 0.060, 0.054, 0.048, 0.042, 0.050]), [soft, deep][i % 2], 0.0, 0.01)
    a = Field(0.004).add(chain([(0.52, 0.96, -0.12), (0.68, 0.84, -0.20), (0.76, 0.90, -0.26)], [0.058, 0.054, 0.062]), soft, 0)
    return dict(parts=dict(body=part(f, pivot=(0, 0.92, 0), cell=0.029), tail=part(t, pivot=(0, 0.92, 0), cell=0.023, ext=0.7, center=(0, 0.62, 0)),
                           arm=part(a, pivot=(0.52, 0.97, -0.12), cell=0.023, ext=0.4, center=(0.64, 0.9, -0.18))),
                rig=rig(eyes=[[0.180, 1.305, -0.560, 0.066, 'eye']], mouth=[0, 1.125, -0.605, 0.085, 'open', 2], walk='float', hover=0.22, tail='sway', puff=0.05, spots=spots_on(1.76, 0.92, -0.58), height=2.0))


# ── 꽁꽁이: 얼음 가시 고슴도치 ──

def hedgehog():
    f = Field(0.007)
    f.add(ell((0, 0.68, 0.02), (0.47, 0.52, 0.44)), PALE, 0)
    f.add(cone((0, 0.80, -0.36), (0, 0.76, -0.62), 0.165, 0.050), PALE, 0.09, 0.03)                       # 뾰족한 코
    f.add(sphere((0, 0.775, -0.655), 0.062), INK, 0.010, 0.006)
    f.add(sphere((0.315, 1.10, -0.16), 0.110), SOFT, 0.04, 0.02, mir=True)
    f.paint(sphere((0.315, 1.10, -0.235), 0.070), '#f0b5a6', 0.02, 0.9, mir=True)
    f.paint(ell((0.285, 0.735, -0.38), (0.08, 0.05, 0.12)), '#f2a58e', 0.035, 0.85, mir=True)
    ice = Field(0.0)
    for i in range(76):                                                                                  # 등에 돋은 얼음 가시
        a, y = i * 2.399, 1.0 - 1.72 * (i + 0.5) / 76
        q = np.sqrt(max(1 - y * y, 0.0))
        n = np.array((np.cos(a) * q, y, np.sin(a) * q))
        if n[2] < -0.30 + 0.35 * max(n[1], 0.0) or (n[2] < 0.10 and n[1] < 0.55):
            continue
        at = np.array((0, 0.70, 0.04)) + n * np.array((0.45, 0.50, 0.42))
        tip = at + (n + np.array((0, 0.18, 0.22))) * 0.34
        ice.add(cone(tuple(at), tuple(tip), 0.082, 0.012), ['#e8f4fb', '#cfe6f3', '#f7fcff'][i % 3], 0.02, 0.02)
    a = Field(0.005).add(cone((0.40, 0.66, -0.12), (0.52, 0.50, -0.26), 0.076, 0.082), PALE, 0)
    l = legs(Field(0.005), 0.19, 0.115, SOFT, 0.20)
    l.cut(below(0.0), 0.012)
    return dict(parts=dict(body=part(f, pivot=(0, 0.20, 0), cell=0.027), spines=part(ice, pivot=(0, 0.20, 0), cell=0.026, ext=1.1, center=(0, 0.85, 0.15), ao=0.12, mat='ice'),
                           arm=part(a, pivot=(0.40, 0.66, -0.12), cell=0.024), leg=part(l, pivot=(0.19, 0.22, 0), cell=0.025)),
                rig=rig(eyes=[[0.165, 0.945, -0.400, 0.056, 'eye']], mouth=[0, 0.665, -0.500, 0.075, 'smile', 14], walk='bob',
                        spots=dict(top=[0, 1.24, -0.10, 0.80, 'body'], neck=[0, 0.46, -0.42, 1.0, 'body'], band=[0, 1.12, -0.04, 1.55, 'body'], goggles=[0, 1.10, -0.34, 0.95, 'body'], flower=[0.24, 1.20, -0.24, 0.95, 'body'],
                                   ribbon=[-0.26, 1.18, -0.24, 0.95, 'body'], star=[0, 1.17, -0.32, 0.85, 'body'], beanie=[0, 1.18, -0.08, 1.10, 'body'], tophat=[0, 1.24, -0.10, 0.80, 'body'], straw=[0, 1.24, -0.08, 1.0, 'body'],
                                   leafcrown=[0, 1.14, -0.04, 1.15, 'body']), height=1.75))


# ── 둥실이: 구름을 타는 새끼 가오리 ──

def ray():
    f = Field(0.005)
    f.add(ell((0, 1.02, 0.02), (0.44, 0.42, 0.44)), SOFT, 0)
    f.paint(ell((0, 0.92, -0.30), (0.34, 0.34, 0.26)), PALE, 0.05)
    f.add(chain([(0.17, 1.36, -0.20), (0.25, 1.50, -0.32), (0.22, 1.58, -0.42)], [0.085, 0.066, 0.060]), SOFT, 0.05, 0.02, mir=True)          # 머리지느러미 한 쌍
    for x, y, z, r in ((0, 1.42, 0.14, 0.075), (-0.17, 1.36, 0.22, 0.052), (0.18, 1.35, 0.24, 0.056), (0.02, 1.30, 0.36, 0.062)):
        f.paint(sphere((x, y, z), r), '#ffffff', 0.012, 0.95)
    f.paint(ell((0.265, 0.965, -0.36), (0.080, 0.050, 0.12)), '#f2a58e', 0.035, 0.85, mir=True)
    w = Field(0.004)                                                                                       # 넓은 날개
    leaf = poly2([(0.10, 0.36), (0.50, 0.46), (0.92, 0.30), (1.22, -0.10), (0.94, -0.16), (0.56, -0.26), (0.10, -0.42)])
    flat = rot(slab(leaf, (0, 0, -1.02), 0.035, 0.05, grow=0.05), (90, 0, 0))
    w.add(lambda p: flat(p - np.stack([0 * p[:, 0], 0.16 * np.sin(np.clip(p[:, 0] - 0.2, 0, 1.2) * 2.4), 0 * p[:, 0]], 1)) * 0.9, SOFT, 0)      # 봉긋하게 휜 날개
    w.paint(lambda p: 0.98 - p[:, 0], DEEP, 0.05, 0.75)
    for x, z in ((0.55, 0.05), (0.76, -0.02), (0.62, -0.18)):
        w.paint(sphere((x, 1.06 + 0.16 * np.sin((x - 0.2) * 2.4), z), 0.075), '#ffffff', 0.012, 0.9)
    t = Field(0.003).add(chain([(0, 0.92, 0.40), (0.03, 0.86, 0.75), (-0.04, 0.88, 1.08), (0.03, 0.98, 1.36)], [0.080, 0.050, 0.036, 0.024]), DEEP, 0)
    t.add(ell((0.03, 1.02, 1.42), (0.030, 0.085, 0.070)), PALE, 0.02, 0.01)
    return dict(parts=dict(body=part(f, pivot=(0, 0.62, 0), cell=0.027), arm=part(w, pivot=(0.28, 1.02, 0), cell=0.026, ext=0.8, center=(0.65, 1.02, 0)),
                           tail=part(t, pivot=(0, 0.92, 0.40), cell=0.022, ext=0.75, center=(0, 0.92, 0.9))),
                rig=rig(eyes=[[0.165, 1.115, -0.395, 0.062, 'eye']], mouth=[0, 0.955, -0.425, 0.115, 'cat', 0], walk='float', hover=0.30, tail='wag', wings=True, spots=spots_on(1.44, 0.72, -0.40), height=1.9))


MODELS = dict(ember=ember, gecko=gecko, pebblefolk=pebble, moss=moss, owl=owl, jelly=jelly, hedgehog=hedgehog, ray=ray)
