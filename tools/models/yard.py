"""마당 놀이의 물건: 제기, 비석, 투호 항아리와 화살, 널과 짚단, 그네 틀과 발판, 방울, 놀이 보따리와 멍석. 단위는 인형과 같다(키 2쯤)."""
import numpy as np

from sdf import *
from heroes import part, RED, REDD, CREAM, INK, BLUE, MUSTARD, BRASS

TAU = 2 * np.pi

WOOD, WOODD, WHITE, STRAW, STRAWD = '#b9834f', '#7a5138', '#fbf7ec', '#e6c47c', '#bd9450'
FIVE = ['#d9503c', '#efb93f', '#fbf7ec', '#3f7fb8', '#5d9c62']                 # 색동


def jegi():
    """엽전을 한지로 싸고 끝을 갈래갈래 찢어 구멍으로 빼낸 것"""
    f = Field(0.004)
    f.add(cyl((0, 0.035, 0), 0.155, 0.035, 0.022), '#f4e6c8', 0)
    f.paint(inter(lambda p: np.abs(np.sqrt(p[:, 0] ** 2 + p[:, 2] ** 2) - 0.115) - 0.014, below(0.02)), BRASS, 0.006)
    f.add(cyl((0, 0.085, 0), 0.055, 0.04, 0.015), RED, 0.012, 0.005)
    for k in range(9):
        t = k * TAU / 9 + 0.2
        far = 0.24 + 0.06 * (k % 3)
        x, z = np.cos(t), np.sin(t)
        f.add(chain([(x * 0.03, 0.10, z * 0.03), (x * far * 0.55, 0.30, z * far * 0.55), (x * far, 0.50 + 0.05 * (k % 2), z * far), (x * (far + 0.10), 0.52, z * (far + 0.10))],
                    [0.034, 0.040, 0.036, 0.020]), [WHITE, RED, BLUE][k % 3] if k % 3 else WHITE, 0.008, 0.004)
    return dict(parts=dict(jegi=part(f, cell=0.020, ext=0.62, ao=0.14, center=(0, 0.28, 0))))


def bisa():
    """세워 두는 비석과, 던지고 얹고 가는 내 돌"""
    stand = bump(box((0, 0.46, 0), (0.33, 0.46, 0.105), 0.085), 0.022, 3.4, 1.0)
    s = Field(0.006).add(stand, '#8d94a3', 0)
    s.paint(slab(star2(0.17, 0.082), (0, 0.56, -0.11), 0.10), WHITE, 0.010)
    s.paint(inter(box((0, 0.24, -0.1), (0.21, 0.018, 0.2), 0.0)), WHITE, 0.008)
    mine = bump(box((0, 0.075, 0), (0.27, 0.075, 0.21), 0.065), 0.016, 4.0, 4.0)
    m = Field(0.005).add(mine, '#e39a63', 0)
    for x in (-0.09, 0.09):
        m.paint(box((x, 0.1, 0), (0.026, 0.3, 0.4), 0.0), '#fbeedb', 0.010)
    return dict(parts=dict(stand=part(s, cell=0.028, ext=0.72, ao=0.14, center=(0, 0.45, 0), ground=0.0), mine=part(m, cell=0.022, ext=0.44, ao=0.12, center=(0, 0.075, 0))))


def tuho():
    """목이 긴 항아리. 목 양쪽에 귀가 달렸다"""
    j = Field(0.008)
    j.add(rev([(0.30, 0.0)] + smooth([(0.27, 0.07), (0.42, 0.26), (0.47, 0.46), (0.38, 0.68), (0.19, 0.84), (0.150, 1.02), (0.155, 1.40), (0.225, 1.50)], 4), (0, 0, 0), 0.045), '#7fb3a6', 0)
    j.cut(bend([(0, 0.60, 0), (0, 1.02, 0), (0, 1.44, 0), (0, 1.62, 0)], [0.13, 0.085, 0.10, 0.175]), 0.03, '#33544f')
    for s in (-1, 1):
        j.add(torus((s * 0.265, 1.27, 0), 0.105, 0.036, axis='y'), '#7fb3a6', 0.02)
        j.add(cap((s * 0.13, 1.22, 0), (s * 0.20, 1.26, 0), 0.040), '#7fb3a6', 0.03)
    for y, c in ((0.14, MUSTARD), (0.70, MUSTARD), (1.06, CREAM), (1.44, MUSTARD)):
        j.paint(inter(lambda p, y=y: np.abs(p[:, 1] - y) - 0.028, cyl((0, y, 0), 0.60, 0.05, 0.0)), c, 0.010)
    for k in range(6):
        t = k * TAU / 6 + 0.26
        j.paint(sphere((np.cos(t) * 0.45, 0.45, np.sin(t) * 0.45), 0.085), WHITE, 0.012)
        j.paint(sphere((np.cos(t) * 0.45, 0.45, np.sin(t) * 0.45), 0.040), MUSTARD, 0.010)
    parts = dict(jar=part(j, cell=0.030, ext=0.98, ao=0.18, center=(0, 0.78, 0), ground=0.0))
    for name, ink in dict(red=RED, blue=BLUE).items():                          # 앞(-z)이 화살촉
        a = Field(0.004)
        a.add(cap((0, 0, -0.62), (0, 0, 0.60), 0.030), '#d8b684', 0)
        a.add(chain([(0, 0, -0.60), (0, 0, -0.70), (0, 0, -0.80)], [0.040, 0.062, 0.036]), ink, 0.012, 0.004)
        for k in range(3):
            t = k * TAU / 3 + np.pi / 2
            a.add(rot(box((0, 0.075, 0.48), (0.011, 0.070, 0.13), 0.010), (0, 0, np.degrees(t) - 90)), ink, 0.006, 0.003)
        a.paint(lambda p: np.abs(p[:, 2] - 0.30) - 0.022, WHITE, 0.008)
        parts[name] = part(a, cell=0.018, ext=0.86, ao=0.08, center=(0, 0, 0))
    return dict(parts=parts)


def neol():
    """긴 널과, 가운데를 받치는 짚단"""
    b = Field(0.008)
    b.add(box((0, 0.05, 0), (2.55, 0.055, 0.31), 0.045), WOOD, 0)
    b.paint(lambda p: np.abs((p[:, 2] * 3.4 + 0.05 * np.sin(p[:, 0] * 2.2)) % 1.0 - 0.5) - 0.035, '#94643a', 0.02)
    for s in (-1, 1):
        for k, c in enumerate(FIVE):
            b.paint(box((s * (2.42 - k * 0.115), 0.05, 0), (0.058, 0.2, 0.5), 0.0), c, 0.010)
    h = Field(0.010)
    reach = lambda p: np.minimum(np.hypot(p[:, 0], p[:, 1] - 0.30) / 0.22, 1.0)       # 주름은 한가운데로 갈수록 촘촘해지므로 거기서는 편다
    bale = lambda p: cyl((0, 0.30, 0), 0.31, 0.44, 0.10, axis='z')(p) + 0.018 * reach(p) * np.sin(np.arctan2(p[:, 1] - 0.30, p[:, 0]) * 17)
    h.add(bale, STRAW, 0)
    h.paint(lambda p: np.sin(np.arctan2(p[:, 1] - 0.30, p[:, 0]) * 17) * 0.05 + 0.02 + 0.06 * (1 - reach(p)), STRAWD, 0.03)
    for z in (-0.24, 0.24):
        h.add(torus((0, 0.30, z), 0.315, 0.034, axis='z'), '#c98f45', 0.01, 0.006)
    return dict(parts=dict(board=part(b, cell=0.040, ext=2.65, ao=0.14, center=(0, 0.05, 0)), bale=part(h, cell=0.034, ext=0.62, ao=0.2, center=(0, 0.3, 0), ground=0.0)))


def geune():
    """그네 틀(색동 천을 감은 두 기둥과 가로대), 발판, 방울"""
    f = Field(0.012)
    for s in (-1, 1):
        f.add(bend([(s * 1.42, 0.0, 0.0), (s * 1.30, 2.8, 0.0), (s * 1.18, 5.55, 0.0)], [0.145, 0.120, 0.105]), WOOD, 0)
        for z in (-1, 1):
            f.add(chain([(s * 1.55, 0.0, z * 0.95), (s * 1.34, 1.9, 0.0)], [0.090, 0.075]), WOODD, 0.05, 0.01)
        for k in range(10):
            f.paint(cyl((s * 1.22, 3.62 + k * 0.19, 0), 0.4, 0.095, 0.0), FIVE[k % 5], 0.010)
    f.add(cap((-1.62, 5.55, 0), (1.62, 5.55, 0), 0.115), WOOD, 0.05)
    for s in (-1, 1):
        f.add(ell((s * 1.66, 5.55, 0), (0.12, 0.17, 0.17)), RED, 0.02, 0.006)
        f.add(torus((s * 0.36, 5.55, 0), 0.135, 0.050, axis='x'), CREAM, 0.012, 0.006)
    s = Field(0.006)
    s.add(box((0, 0, 0), (0.44, 0.045, 0.17), 0.040), '#c58d55', 0)
    for x in (-1, 1):
        s.add(torus((x * 0.36, 0.02, 0), 0.085, 0.032, axis='z'), CREAM, 0.012, 0.004)
        s.paint(box((x * 0.20, 0, 0), (0.035, 0.2, 0.3), 0.0), RED, 0.008)
    b = Field(0.005)
    b.add(ell((0, 0, 0), (0.17, 0.165, 0.17)), '#f2c14e', 0)
    b.cut(box((0, -0.14, 0), (0.24, 0.075, 0.018), 0.012), 0.012, '#6b4327')
    b.add(torus((0, 0.19, 0), 0.050, 0.020, axis='z'), BRASS, 0.01, 0.004)
    b.paint(lambda p: np.abs(p[:, 1] - 0.02) - 0.016, RED, 0.008)
    return dict(parts=dict(frame=part(f, cell=0.066, ext=3.1, ao=0.2, center=(0, 2.85, 0), ground=0.0), seat=part(s, cell=0.026, ext=0.60, ao=0.12), bell=part(b, cell=0.022, ext=0.30, ao=0.12)))


def yardmat():
    """마을마다 펴 둔 멍석과 놀이 보따리. 보자기 사이로 제기와 윷이 삐죽 나왔다"""
    m = Field(0.008)
    mat = lambda p: box((0, 0.045, 0), (1.55, 0.045, 1.15), 0.04)(p) + 0.008 * np.sin(p[:, 0] * 34) * np.sin(p[:, 2] * 34)
    m.add(mat, STRAW, 0)
    m.paint(lambda p: np.abs((p[:, 0] * 2.4) % 1.0 - 0.5) - 0.06, STRAWD, 0.03)
    m.paint(lambda p: np.minimum(1.42 - np.abs(p[:, 0]), 1.02 - np.abs(p[:, 2])) - 0.0, '#3f7fb8', 0.012)
    body = bump(ell((0, 0.50, 0), (0.66, 0.50, 0.60)), 0.035, 3.0, 2.0)
    m.add(body, '#d9503c', 0.03)
    # 조각보 무늬
    for k in range(10):
        t = k * TAU / 10
        a = np.array([np.cos(t), 0.0, np.sin(t)])
        m.paint(inter(box((a[0] * 0.55, 0.42 + 0.20 * (k % 2), a[2] * 0.52), (0.15, 0.13, 0.15), 0.02), lambda p: body(p) - 0.05), FIVE[(k * 2 + 1) % 5], 0.010)
    m.add(sphere((0, 1.00, 0), 0.155), '#efb93f', 0.05, 0.006)
    for s in (-1, 1):
        m.add(bend([(s * 0.06, 1.02, 0), (s * 0.34, 1.26, 0.04), (s * 0.60, 1.10, 0.08)], [0.075, 0.155, 0.050]), '#efb93f', 0.03, 0.006)
    # 삐죽 나온 윷가락 둘과, 앞에 꺼내 둔 제기와 돌
    for x, lean in ((-0.36, 0.28), (-0.20, 0.10)):
        m.add(cap((x, 0.70, 0.22), (x - lean, 1.30, 0.32), 0.055), WHITE, 0.012, 0.005)
    m.add(cyl((0.88, 0.13, -0.62), 0.13, 0.03, 0.02), '#f4e6c8', 0.01, 0.004)
    for k in range(6):
        t = k * TAU / 6
        m.add(bend([(0.88, 0.17, -0.62), (0.88 + np.cos(t) * 0.12, 0.36, -0.62 + np.sin(t) * 0.12), (0.88 + np.cos(t) * 0.25, 0.47, -0.62 + np.sin(t) * 0.25)], [0.032, 0.040, 0.026]), [WHITE, RED, BLUE][k % 3], 0.008, 0.004)
    m.add(bump(box((-0.98, 0.15, -0.55), (0.21, 0.065, 0.16), 0.055), 0.014, 4.0, 4.0), '#8d94a3', 0.01, 0.005)
    m.paint(box((-0.98, 0.2, -0.55), (0.03, 0.1, 0.3), 0.0), WHITE, 0.008)
    return dict(parts=dict(mat=part(m, cell=0.040, ext=1.75, ao=0.22, center=(0, 0.7, 0), ground=0.0)))


MODELS = dict(jegi=jegi, bisa=bisa, tuho=tuho, neol=neol, geune=geune, yardmat=yardmat)
