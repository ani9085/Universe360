"""진짜 외계행성의 집 여섯과 자연물. 행성마다 빛깔을 입히므로 큰 면은 밝게 빚는다."""
import numpy as np

from sdf import *
from heroes import RED, CREAM, INK
from props import house, small, big, door, porch, pane, glass, WOOD

PALE, SOFT, DEEP = '#f4eee4', '#ddd3c6', '#a99c8e'


# ── 집 ──

def embernest():
    """식은 용암 덩이를 쌓은 화덕 집. 굴뚝에서 불빛이 샌다."""
    f = Field(0.012)
    f.add(bump(ell((0, 1.05, 0), (2.10, 1.75, 1.95)), 0.10, 1.5, 2.0), SOFT, 0)
    for a, y, r in ((0.5, 0.35, 0.62), (1.5, 0.25, 0.70), (2.5, 0.40, 0.60), (3.5, 0.25, 0.66), (5.4, 0.30, 0.60)):
        f.add(bump(sphere((np.sin(a) * 2.0, y, -np.cos(a) * 1.85), r), 0.05, 3.0, a), DEEP, 0.10, 0.05)
    f.add(cyl((0.55, 2.85, 0.35), 0.46, 0.55, 0.10, r2=0.36), DEEP, 0.12, 0.05)
    f.cut(cyl((0.55, 3.5, 0.35), 0.25, 0.6, 0.03), 0.02)
    f.add(torus((0.55, 3.38, 0.35), 0.35, 0.10), PALE, 0.03, 0.02)
    door(f, 0, -1.92, 0.50, 1.30, '#8d3b2b', PALE)
    f.add(box((0, 0.60, -1.62), (0.60, 0.68, 0.32), 0.08), PALE, 0.05, 0.02)
    door(f, 0, -1.92, 0.50, 1.30, '#8d3b2b', PALE)
    f.add(ell((0, 0.0, -2.45), (0.85, 0.14, 0.48)), PALE, 0.05, 0.02)
    f.cut(below(-0.14), 0.0)
    g = Field(0.0)
    g.add(sphere((1.18, 1.55, -1.38), 0.30), '#ffb45c', 0)
    g.add(sphere((-1.18, 1.55, -1.38), 0.30), '#ffb45c', 0)
    g.add(cyl((0.55, 3.18, 0.35), 0.24, 0.06, 0.02), '#ff8a3c', 0)
    return house(f, ext=2.9, h=3.8, extra=dict(glass=(g, 'glow')))


def tent():
    """모래바람을 타 넘는 천막."""
    f = Field(0.010)
    ang = lambda p: np.arctan2(p[:, 0], -p[:, 2])
    def cloth(p):
        r = np.sqrt(p[:, 0] ** 2 + p[:, 2] ** 2)
        t = np.clip(p[:, 1] / 3.0, 0, 1)
        want = 2.15 * (1 - t) ** 1.35 + 0.16 + 0.06 * np.cos(ang(p) * 8) * (1 - t)
        return np.maximum((r - want) * 0.66, np.maximum(p[:, 1] - 3.02, -p[:, 1] - 0.2))
    f.add(cloth, PALE, 0)
    f.paint(lambda p: np.maximum(np.abs(((ang(p) / (2 * np.pi) * 8) % 1.0) - 0.5) - 0.25, cloth(p) - 0.2), '#c7664c', 0.02)      # 넓은 줄무늬
    f.add(torus((0, 0.10, 0), 2.16, 0.09), '#e0b45a', 0.03, 0.02)
    f.add(cap((0, 2.9, 0), (0, 3.55, 0), 0.06), WOOD, 0.02, 0.01)
    f.add(sphere((0, 3.62, 0), 0.13), '#e0b45a', 0.01, 0.01)
    f.add(rot(slab(poly2([(0, -0.18), (0.72, -0.05), (0, 0.20)]), (0.38, 3.34, 0), 0.03, 0.02), (0, 24, 0)), '#c7664c', 0.0, 0.01)
    f.cut(slab(poly2([(-0.62, -0.3), (0.62, -0.3), (0.0, 1.70)]), (0, 0, -1.9), 0.75, 0.03), 0.03)                                  # 걷어 올린 문
    f.add(slab(poly2([(-0.60, 0.0), (0.60, 0.0), (0.0, 1.62)]), (0, 0, -1.02), 0.12, 0.02), '#5b3a32', 0.0, 0.01)
    f.add(cap((0.62, 0.05, -1.98), (0.06, 1.70, -1.10), 0.075), '#e0b45a', 0.02, 0.01, mir=True)
    for a in (1.1, 2.2, 4.1, 5.2):
        x, z = np.sin(a), -np.cos(a)
        f.add(cap((x * 1.55, 1.0, z * 1.55), (x * 2.75, 0.05, z * 2.75), 0.028), '#f7e9cb', 0.0, 0.01)
        f.add(cap((x * 2.75, -0.1, z * 2.75), (x * 2.82, 0.22, z * 2.82), 0.06), WOOD, 0.0, 0.01)
    f.add(ell((0, 0.0, -2.35), (0.80, 0.07, 0.52)), '#c7664c', 0.0, 0.02)
    f.cut(below(-0.14), 0.0)
    g = Field(0.0).add(ell((0.95, 0.62, -2.12), (0.15, 0.20, 0.15)), '#ffd98a', 0)
    f.add(cap((0.95, -0.1, -2.12), (0.95, 0.42, -2.12), 0.05), WOOD, 0.0, 0.01)
    f.add(cone((0.95, 0.80, -2.12), (0.95, 0.94, -2.12), 0.16, 0.03), '#c7664c', 0.0, 0.01)
    return house(f, ext=3.05, h=4.0, extra=dict(glass=(g, 'glow')))


def mossburrow():
    """이끼 언덕을 파고 들어간 집. 지붕에 풀꽃이 핀다."""
    f = Field(0.012)
    rng = np.random.RandomState(5)
    f.add(ell((0, 0.25, 0.25), (2.55, 2.15, 2.25)), PALE, 0)
    for i in range(48):
        a, u = i * 2.399, (i + 0.5) / 48
        r = np.sqrt(1 - (1 - u) ** 2)
        at = (np.cos(a) * r * 2.42, 0.25 + 2.08 * (1 - u), 0.25 + np.sin(a) * r * 2.12)
        if at[2] < -1.0 and abs(at[0]) < 1.35 and at[1] < 2.0:
            continue
        f.add(sphere(at, 0.30 + 0.16 * rng.rand()), ['#eef2da', '#dbe5bd', '#fbfbea'][i % 3], 0.12, 0.10)
    f.add(cyl((0, 0.95, -1.72), 1.12, 0.30, 0.10, axis='z'), '#d9b98a', 0.06, 0.02)
    door(f, 0, -2.02, 0.62, 1.45, '#4f8c86', '#f7ecd6')
    f.add(ell((0, 0.0, -2.50), (0.95, 0.13, 0.50)), '#d9b98a', 0.04, 0.02)
    f.add(bend([(1.10, 2.05, 0.5), (1.16, 2.65, 0.52), (1.36, 2.95, 0.42)], [0.22, 0.19, 0.17]), '#d9b98a', 0.05, 0.02)
    for x, y, z, col in ((-0.95, 2.20, -0.35, '#f0a3a3'), (0.25, 2.55, 0.0, '#ffe08a'), (-0.35, 2.52, 0.75, '#f7f2ff'), (0.75, 2.16, -0.65, '#f0a3a3'), (-1.60, 1.62, 0.1, '#ffe08a')):
        f.add(cap((x, y - 0.15, z), (x, y + 0.16, z), 0.035), '#7fa66a', 0.0, 0.01)
        f.add(ell((x, y + 0.22, z), (0.15, 0.09, 0.15)), col, 0.0, 0.01)
        f.add(sphere((x, y + 0.29, z), 0.055), '#fff7dc', 0.0, 0.01)
    f.cut(below(-0.14), 0.0)
    g = glass(sphere((1.42, 1.08, -1.42), 0.30), sphere((-1.42, 1.08, -1.42), 0.30), color='#ffe39a')
    return house(f, ext=3.0, h=3.4, extra=dict(glass=(g, 'glow')))


def bubblehouse():
    """안개 바다에 떠다니는 물방울 집. 둥근 창에 불이 켜진다."""
    f = Field(0.010)
    f.add(sphere((0, 1.75, 0), 1.55), PALE, 0)
    f.add(sphere((1.45, 1.05, 0.65), 0.86), SOFT, 0.12, 0.05)
    f.add(sphere((-1.30, 2.85, 0.50), 0.62), '#ffffff', 0.10, 0.05)
    f.add(torus((0, 0.36, 0), 1.42, 0.30), '#c7664c', 0.04, 0.02)                                            # 튜브
    f.paint(lambda p: np.maximum(np.abs(((np.arctan2(p[:, 0], p[:, 2]) / (2 * np.pi) * 6) % 1.0) - 0.5) - 0.14, p[:, 1] - 0.68), CREAM, 0.02)
    f.paint(ell((-0.62, 2.72, -0.95), (0.34, 0.17, 0.30)), '#ffffff', 0.06, 0.95)
    f.add(cap((0.35, 3.1, 0.1), (0.35, 4.05, 0.1), 0.05), WOOD, 0.02, 0.01)
    f.add(rot(slab(poly2([(0, -0.20), (0.62, 0.0), (0, 0.22)]), (0.70, 3.80, 0.1), 0.03, 0.02), (0, 0, 0)), '#e0b45a', 0.0, 0.01)
    f.add(cyl((0, 1.50, -1.38), 0.66, 0.26, 0.08, axis='z'), '#e0b45a', 0.03, 0.02)
    f.add(cyl((0, 1.50, -1.62), 0.50, 0.08, 0.05, axis='z'), '#4d7f95', 0.0, 0.01)                             # 둥근 잠수함 문
    f.add(torus((0, 1.50, -1.72), 0.20, 0.045, axis='z'), '#e0b45a', 0.0, 0.01)
    f.add(box((0, 0.62, -1.95), (0.52, 0.07, 0.62), 0.04), WOOD, 0.0, 0.01)
    f.add(box((0, 0.26, -2.65), (0.52, 0.07, 0.36), 0.04), WOOD, 0.0, 0.01)
    f.cut(below(-0.14), 0.0)
    g = glass(sphere((1.72, 1.20, -0.02), 0.34), sphere((-1.02, 1.85, -0.98), 0.32), sphere((1.02, 2.10, -0.88), 0.30), sphere((-1.38, 2.92, 0.0), 0.22), color='#fff0b8')
    return house(f, ext=3.1, h=4.4, extra=dict(glass=(g, 'glow')))


def snowdome():
    """눈을 둥글게 다져 얹은 통나무집."""
    f = Field(0.012)
    for k in range(5):
        y = 0.22 + k * 0.36
        f.add(cyl((0, y, 0), 1.72, 0.20, 0.15), '#d8b58a' if k % 2 else '#c9a176', 0.0, 0.02)
    f.add(inter(ell((0, 1.72, 0), (2.25, 1.45, 2.15)), above(1.66), k=0.18), '#f7fbfd', 0.04, 0.02)
    for a in np.arange(0, 2 * np.pi, 0.42):                                                                     # 처마의 고드름과 눈덩이
        x, z = np.sin(a), np.cos(a)
        f.add(sphere((x * 2.02, 1.74, z * 1.93), 0.26), '#f7fbfd', 0.10, 0.05)
        if abs(x) > 0.30 or z > 0:
            f.add(cone((x * 2.02, 1.60, z * 1.93), (x * 2.02, 1.12 + 0.16 * np.sin(a * 5), z * 1.93), 0.10, 0.018), '#cfe6f3', 0.03, 0.02)
    f.add(cyl((-0.85, 3.05, 0.35), 0.30, 0.42, 0.06), '#b98c86', 0.03, 0.02)
    f.add(ell((-0.85, 3.50, 0.35), (0.42, 0.17, 0.42)), '#f7fbfd', 0.03, 0.02)
    door(f, 0, -1.70, 0.52, 1.36, '#3f6f8f', '#f7ecd6')
    f.add(ell((0, 0.0, -2.20), (0.85, 0.15, 0.48)), '#f7fbfd', 0.05, 0.02)
    f.add(bump(ell((1.75, 0.0, -1.05), (0.62, 0.42, 0.55)), 0.04, 3.0), '#f7fbfd', 0.06, 0.02)
    f.add(bump(ell((-1.85, 0.0, -0.85), (0.55, 0.34, 0.55)), 0.04, 3.0), '#f7fbfd', 0.06, 0.02)
    f.cut(below(-0.14), 0.0)
    g = glass(*[pane(f, (s * 1.08, 1.02, -1.38), 0.27, 0.09, True) for s in (-1, 1)])
    return house(f, ext=2.7, h=3.9, extra=dict(glass=(g, 'glow')))


def cloudnest():
    """구름을 뭉쳐 앉힌 둥지. 바람개비가 달렸다."""
    f = Field(0.010)
    for x, y, z, r in ((0, 0.62, 0, 1.45), (1.45, 0.45, 0.25, 0.95), (-1.45, 0.48, 0.20, 0.98), (0.75, 0.50, 1.15, 1.0), (-0.75, 0.52, 1.15, 1.0), (0.95, 0.36, -1.05, 0.72), (-0.95, 0.36, -1.05, 0.72)):
        f.add(ell((x, y, z), (r, r * 0.62, r)), '#ffffff', 0.28, 0.08)
    f.add(inter(ell((0, 1.35, 0.05), (1.32, 1.55, 1.25)), above(0.7), k=0.1), PALE, 0.08, 0.03)
    for k in range(6):                                                                                             # 지붕의 깃
        a = k / 6 * 2 * np.pi + 0.26
        f.add(rot(ell((np.sin(a) * 0.72, 2.42, 0.05 + np.cos(a) * 0.68), (0.42, 0.66, 0.42)), (0, 0, 0)), ['#c7664c', '#e0b45a'][k % 2], 0.05, 0.02)
    f.add(sphere((0, 3.05, 0.05), 0.24), CREAM, 0.05, 0.02)
    f.add(cap((0, 3.0, 0.05), (0, 3.72, 0.05), 0.045), WOOD, 0.02, 0.01)
    for k in range(4):
        a = k * np.pi / 2 + 0.4
        f.add(rot(ell((np.cos(a) * 0.34, 3.74 + np.sin(a) * 0.34, -0.05), (0.30, 0.13, 0.05)), (0, 0, np.degrees(a) + 14), (np.cos(a) * 0.34, 3.74 + np.sin(a) * 0.34, -0.05)), ['#c7664c', CREAM][k % 2], 0.0, 0.01)
    f.add(sphere((0, 3.74, -0.09), 0.085), '#e0b45a', 0.0, 0.01)
    porch(f, -1.86, -0.90, 0.44, 1.42, CREAM)                                                                    # 구름에 묻히지 않게 문을 앞으로 뺀다
    door(f, 0, -1.86, 0.44, 1.42, '#4d7f95', CREAM)
    f.add(ell((0, 0.0, -2.36), (0.78, 0.18, 0.46)), '#ffffff', 0.08, 0.03)
    f.cut(below(-0.14), 0.0)
    g = glass(sphere((0.86, 1.62, -0.72), 0.26), sphere((-0.86, 1.62, -0.72), 0.26))
    return house(f, ext=3.0, h=4.2, extra=dict(glass=(g, 'glow')))


# ── 자연물 ──

def lavaspout():
    """불똥을 퐁퐁 뿜는 꼬마 화구."""
    f = Field(0.008)
    f.add(bump(cone((0, 0.0, 0), (0, 0.95, 0), 0.92, 0.40), 0.05, 4.0), '#d2c5bd', 0)
    f.add(bump(torus((0, 0.98, 0), 0.38, 0.13), 0.03, 6.0), '#a99a91', 0.05, 0.02)
    f.cut(cone((0, 0.80, 0), (0, 1.4, 0), 0.24, 0.36), 0.03)
    g = Field(0.0).add(cyl((0, 0.93, 0), 0.30, 0.05, 0.02), '#ff8a3c', 0)
    for pts in ([(0.30, 1.03, -0.18), (0.52, 0.74, -0.30), (0.62, 0.40, -0.52), (0.84, 0.10, -0.60)], [(-0.34, 1.02, 0.12), (-0.56, 0.62, 0.20), (-0.80, 0.18, 0.18)]):
        g.add(bend(pts, [0.085, 0.080, 0.075, 0.10][:len(pts)]), '#ff8a3c', 0.02)
    for x, y, z, r in ((0.05, 1.42, 0.0, 0.13), (-0.16, 1.72, 0.06, 0.09), (0.18, 1.90, -0.04, 0.065)):
        g.add(sphere((x, y, z), r), '#ffc15c', 0)
    f.cut(below(-0.12), 0.0)
    return small(f, ext=1.2, cell=0.036, h=2.0, extra=dict(lava=(g, 'glow')))


def stonearch():
    """바람이 뚫어 놓은 돌문."""
    f = Field(0.010)
    f.add(bump(chain([(-1.25, -0.1, 0), (-1.12, 0.9, 0.05), (-0.62, 1.72, 0.08), (0.12, 1.98, 0.02), (0.82, 1.62, -0.05), (1.22, 0.8, -0.05), (1.34, -0.1, 0)], [0.52, 0.40, 0.36, 0.36, 0.37, 0.42, 0.56]), 0.05, 2.6), PALE, 0)
    band = lambda y, w: (lambda p: np.abs(p[:, 1] + 0.10 * np.sin(p[:, 0] * 2.2) - y) - w)
    for y, w, col in ((0.45, 0.09, '#d9c3ae'), (0.95, 0.06, '#c9ad96'), (1.42, 0.10, '#e3d0bd'), (1.92, 0.07, '#cdb29b')):
        f.paint(band(y, w), col, 0.03, 0.9)
    f.add(bump(sphere((0.55, 0.02, -0.72), 0.32), 0.04, 4.0), '#d9c3ae', 0.0, 0.02)
    f.add(bump(sphere((-0.62, 0.0, -0.62), 0.21), 0.03, 5.0), '#c9ad96', 0.0, 0.02)
    f.cut(below(-0.14), 0.0)
    return small(f, ext=1.95, cell=0.048, h=2.6)


def giantcap():
    """우산만 한 버섯."""
    f = Field(0.006)
    f.add(bend([(0, -0.05, 0), (0.05, 0.75, 0), (-0.02, 1.45, 0)], [0.26, 0.17, 0.20]), '#fbf6ea', 0)
    f.add(inter(ell((0, 1.42, 0), (1.05, 0.78, 1.05)), above(1.40), k=0.08), '#e9ddd0', 0.05, 0.02)
    f.add(cyl((0, 1.40, 0), 0.92, 0.045, 0.03), '#fdf8ee', 0.03, 0.02)
    f.paint(lambda p: np.maximum(np.maximum(np.abs(((np.arctan2(p[:, 0], p[:, 2]) / (2 * np.pi) * 26) % 1.0) - 0.5) - 0.16, p[:, 1] - 1.375), 0.24 - np.sqrt(p[:, 0] ** 2 + p[:, 2] ** 2)), '#dccfc0', 0.02)
    for a, y, r in ((0.2, 1.78, 0.17), (1.5, 1.92, 0.13), (2.6, 1.74, 0.18), (3.9, 1.88, 0.15), (5.1, 1.72, 0.14), (0.8, 2.12, 0.12)):
        q = np.sqrt(max(1 - ((y - 1.42) / 0.78) ** 2, 0))
        f.add(ell((np.sin(a) * q * 1.03, y, np.cos(a) * q * 1.03), (r, r * 0.8, r)), '#fffdf6', 0.02, 0.01)
    f.add(torus((0.02, 0.95, 0), 0.20, 0.055), '#fdf8ee', 0.03, 0.02)
    for x, z, h in ((0.52, -0.30, 0.42), (-0.50, 0.20, 0.32)):
        f.add(cap((x, -0.05, z), (x, h, z), 0.07), '#fbf6ea', 0.0, 0.01)
        f.add(inter(ell((x, h, z), (0.24, 0.20, 0.24)), above(h - 0.01), k=0.03), '#e9ddd0', 0.02, 0.01)
    f.cut(below(-0.12), 0.0)
    return small(f, ext=1.3, cell=0.036, h=2.4)


def bigcoral():
    """안개 바다의 산호."""
    f = Field(0.006)
    rng = np.random.RandomState(3)
    def grow(at, way, r, depth):
        to = at + way * (0.46 + 0.12 * rng.rand()) * (0.86 ** (3 - depth))
        f.add(cone(tuple(at), tuple(to), r, r * 0.84), PALE if depth > 1 else '#ffffff', 0.05, 0.03)
        if depth == 0:
            f.add(sphere(tuple(to), r * 1.25), '#ffffff', 0.03, 0.02)
            return
        for s_ in (-1, 1):
            turn = way + np.array((s_ * (0.42 + 0.22 * rng.rand()), 0.20, 0.55 * (rng.rand() - 0.5)))
            grow(to, turn / np.linalg.norm(turn), r * 0.80, depth - 1)
    grow(np.array((0, -0.05, 0.0)), np.array((0.0, 1.0, 0.0)), 0.20, 3)
    f.add(bump(ell((0, 0.0, 0), (0.58, 0.18, 0.46)), 0.03, 5.0), SOFT, 0.10, 0.04)
    f.cut(below(-0.10), 0.0)
    return small(f, ext=1.45, cell=0.036, h=2.3)


def icespire():
    """서로 기대선 얼음 기둥."""
    g = Field(0.006)
    for x, z, h, r, lx, lz in ((0, 0, 2.7, 0.40, 0.10, 0.05), (0.55, 0.12, 1.75, 0.30, 0.34, 0.06), (-0.52, 0.10, 1.95, 0.31, -0.28, 0.10), (0.12, -0.50, 1.25, 0.27, 0.05, -0.28), (-0.22, 0.52, 1.45, 0.27, -0.10, 0.30)):
        a, b = np.array((x, -0.12, z)), np.array((x + lx, h, z + lz))
        axis = (b - a) / np.linalg.norm(b - a)
        u = np.cross(axis, (0, 0, 1.0)); u /= np.linalg.norm(u); w = np.cross(axis, u)
        def pillar(p, a=a, axis=axis, u=u, w=w, r=r, n=np.linalg.norm(b - a)):                                         # 여섯모 기둥
            q = p - a
            t = q @ axis
            side_ = np.max(np.stack([np.abs((q @ u) * np.cos(k * np.pi / 3) + (q @ w) * np.sin(k * np.pi / 3)) for k in range(3)]), 0)
            return np.maximum(side_ - r * (1 - 0.18 * np.clip(t / n, 0, 1)), (t - n + r * 0.9) * 0.62 + side_ * 0.62 - r * 0.42)
        g.add(pillar, '#e8f4fb', 0.02, 0.02)
    g.cut(below(-0.30), 0.0)                                   # 기둥 식에는 아래 끝이 없다
    f = Field(0.008)
    f.add(bump(ell((0, 0.0, 0), (1.05, 0.26, 0.95)), 0.04, 3.5), '#f7fbfd', 0)
    f.cut(below(-0.14), 0.0)
    return small(f, ext=1.35, cell=0.040, h=2.8, extra=dict(ice=(g, 'ice')))


def cloudtower():
    """뭉게뭉게 솟은 구름 기둥."""
    f = Field(0.006)
    rng = np.random.RandomState(8)
    for y, w, r in ((0.25, 0.62, 0.50), (0.85, 0.46, 0.48), (1.45, 0.36, 0.44), (2.02, 0.24, 0.38)):
        for k in range(5):
            a = k / 5 * 2 * np.pi + y
            f.add(sphere((np.cos(a) * w, y + 0.12 * (rng.rand() - 0.5), np.sin(a) * w), r * (0.85 + 0.3 * rng.rand())), ['#ffffff', PALE][int(y * 2) % 2], 0.14, 0.08)
    f.add(sphere((0.04, 2.45, 0), 0.34), '#ffffff', 0.12, 0.06)
    f.cut(below(-0.12), 0.0)
    return small(f, ext=1.3, cell=0.042, h=2.9)


# ── 행성마다 하나씩 서는 표지 ──

def planter(f):
    f.add(cyl((0, 0.16, 0), 1.50, 0.20, 0.08), PALE, 0)
    f.add(cyl((0, 0.50, 0), 1.12, 0.18, 0.08), SOFT, 0.02, 0.02)


def plinth():
    """우체통이 놓일 자리. 아직 비어 있고 팻말만 하나."""
    f = Field(0.010)
    planter(f)
    f.add(cap((0, 0.6, 0), (0, 1.75, 0), 0.075), WOOD, 0.02, 0.01)
    f.add(box((0, 2.05, -0.04), (0.92, 0.42, 0.055), 0.05), '#d8ab74', 0.0, 0.01)
    f.add(box((0, 2.05, -0.10), (0.42, 0.26, 0.020), 0.01), CREAM, 0.0, 0.004)                                 # 편지 그림
    env = lambda p: np.abs(p[:, 1] - 2.05 - 0.20 + np.abs(p[:, 0]) * 0.52) - 0.020
    f.paint(lambda p: np.maximum(np.maximum(env(p), np.abs(p[:, 0]) - 0.40), p[:, 2] + 0.10), '#c7664c', 0.006)
    for x, z in ((0.62, -0.62), (-0.70, -0.52), (0.72, 0.45), (-0.60, 0.62)):
        f.add(bump(ell((x, 0.70, z), (0.20, 0.13, 0.18)), 0.02, 7.0), DEEP, 0.02, 0.02)
    f.cut(below(-0.14), 0.0)
    return big(f, ext=1.8, cell=0.045, h=2.6)


def starbox():
    """집배원이 세운 날개 달린 빨간 우체통."""
    f = Field(0.008)
    planter(f)
    f.add(cyl((0, 1.65, 0), 0.72, 0.98, 0.06), RED, 0.02, 0.01)
    f.add(inter(ell((0, 2.62, 0), (0.86, 0.58, 0.86)), above(2.58), k=0.05), RED, 0.03, 0.02)
    f.add(torus((0, 2.60, 0), 0.80, 0.075), '#a92c21', 0.01, 0.01)
    f.add(torus((0, 0.74, 0), 0.76, 0.09), '#a92c21', 0.01, 0.01)
    f.add(sphere((0, 3.28, 0), 0.14), '#e0b45a', 0.03, 0.01)
    f.add(box((0, 2.18, -0.70), (0.44, 0.10, 0.08), 0.03), INK, 0.0, 0.006)
    f.add(box((0, 2.33, -0.76), (0.52, 0.045, 0.13), 0.03), '#a92c21', 0.01, 0.006)
    f.add(box((0, 1.52, -0.70), (0.38, 0.27, 0.05), 0.03), CREAM, 0.0, 0.006)
    f.paint(lambda p: np.maximum(np.maximum(np.abs(p[:, 1] - 1.52 - 0.22 + np.abs(p[:, 0]) * 0.58) - 0.022, np.abs(p[:, 0]) - 0.36), p[:, 2] + 0.68), '#c7664c', 0.006)
    for k in range(4):                                                                                             # 날개 깃
        f.add(rot(ell((1.06 + 0.06 * k, 1.86 + 0.24 * k - 0.02 * k * k, 0.12), (0.46 - 0.03 * k, 0.135, 0.075)), (0, 0, 12 + 13 * k), (0.70, 1.86 + 0.18 * k, 0.12)), '#fffaf0' if k % 2 else '#eef1f3', 0.02, 0.015, mir=True)
    f.cut(below(-0.14), 0.0)
    g = Field(0.0).add(slab(star2(0.27, 0.12), (0, 3.72, 0), 0.07, 0.03), '#ffd257', 0)
    f.add(cap((0, 3.3, 0), (0, 3.55, 0), 0.035), '#e0b45a', 0.01, 0.01)
    return big(f, ext=2.0, cell=0.045, h=4.1, extra=dict(star=(g, 'glow')))


MODELS = dict(embernest=embernest, tent=tent, mossburrow=mossburrow, bubblehouse=bubblehouse, snowdome=snowdome, cloudnest=cloudnest,
              lavaspout=lavaspout, stonearch=stonearch, giantcap=giantcap, bigcoral=bigcoral, icespire=icespire, cloudtower=cloudtower, plinth=plinth, starbox=starbox)
