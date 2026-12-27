"""별 마을 놀이에 쓰는 물건: 굵은 줄과 북, 별에 숨을 불어 넣는 풀무, 디딤돌이 된 까치들, 콩깍지 자리, 윷가락."""
import numpy as np

from sdf import *
from heroes import part, RED, REDD, CREAM, INK, BLUE, MUSTARD, BRASS
from props import quilted, WOOD, WOODD, WHITE, GLOW
from starprops import magpie


def tugset():
    """짚으로 꼰 굵은 줄(길이 8), 가운데 붉은 띠, 받침에 앉은 큰북과 북채."""
    straw, shade = '#dcb871', '#a97c3b'
    r = Field(0.006)
    core = lambda p: np.sqrt(p[:, 1] ** 2 + p[:, 2] ** 2) - 0.125 - 0.026 * np.cos(np.arctan2(p[:, 2], p[:, 1]) * 3 - p[:, 0] * 7.0)
    r.add(inter(core, lambda p: np.abs(p[:, 0]) - 4.0, k=0.10), straw, 0)
    r.paint(lambda p: 0.55 + np.cos(np.arctan2(p[:, 2], p[:, 1]) * 3 - p[:, 0] * 7.0), shade, 0.35, 0.85)
    for s in (-1, 1):
        r.add(ell((4.0 * s, 0, 0), (0.17, 0.20, 0.20)), shade, 0.04, 0.02)
    b = Field(0.006)
    b.add(torus((0, 0, 0), 0.165, 0.065, axis='x'), RED, 0)
    b.add(slab(poly2([(-0.10, 0.0), (0.10, 0.0), (0.24, -0.72), (0.05, -0.62), (0.0, -0.74), (-0.14, -0.66)]), (0, -0.10, -0.16), 0.035, 0.03), RED, 0.03, 0.012)
    b.add(slab(star2(0.105, 0.045), (0.03, -0.42, -0.21), 0.012, 0.01), CREAM, 0.0, 0.004)
    d = Field(0.010)
    side = lambda q, h: cyl((0, 1.45, 0), q, h, 0.10, axis='z')
    d.add(inter(ell((0, 1.45, 0), (1.08, 1.08, 0.98)), side(1.2, 0.62), k=0.05), RED, 0)
    for z in (-0.62, 0.62):
        d.add(cyl((0, 1.45, z), 0.90, 0.055, 0.05, axis='z'), CREAM, 0.01, 0.012)
        for k in range(18):
            a = k / 18 * 2 * np.pi
            d.add(sphere((np.cos(a) * 0.90, 1.45 + np.sin(a) * 0.90, z * 0.90), 0.055), BRASS, 0.0, 0.006)
    # 앞면에는 짝별: 큰 별과 콩알 같은 아우별이 마주 돈다
    d.paint(inter(lambda p: np.abs(np.sqrt(p[:, 0] ** 2 + (p[:, 1] - 1.45) ** 2) - 0.56) - 0.022, side(1.0, 0.8)), BLUE, 0.012)
    d.paint(slab(star2(0.36, 0.16), (-0.10, 1.45, -0.66), 0.10, 0.02), BLUE, 0.012)
    d.paint(sphere((0.56, 1.45, -0.66), 0.11), RED, 0.012)
    for x in (-0.62, 0.62):
        d.add(cap((x, 0.0, -0.55), (x * 0.86, 0.95, -0.30), 0.10), WOOD, 0.02, 0.012)
        d.add(cap((x, 0.0, 0.55), (x * 0.86, 0.95, 0.30), 0.10), WOOD, 0.02, 0.012)
        d.add(cap((x * 1.02, 0.30, -0.52), (x * 1.02, 0.30, 0.52), 0.075), WOODD, 0.02, 0.012)
    d.add(cap((-0.62, 0.42, 0), (0.62, 0.42, 0), 0.085), WOODD, 0.02, 0.012)
    s = Field(0.004)
    s.add(cap((0, 0, 0), (0, 0.92, 0), 0.052), WOOD, 0)
    s.add(sphere((0, 1.0, 0), 0.155), CREAM, 0.03, 0.008)
    s.paint(torus((0, 0.88, 0), 0.10, 0.05), RED, 0.015)
    return dict(parts=dict(rope=part(r, cell=0.040, ext=4.4, ao=0.14, center=(0, 0, 0)), ribbon=part(b, cell=0.022, ext=1.0, ao=0.10, center=(0, -0.3, 0)),
                           drum=part(d, cell=0.026, ext=1.6, ao=0.3, center=(0, 1.2, 0), ground=0.0), stick=part(s, cell=0.024, ext=0.9, ao=0.12, center=(0, 0.5, 0))))


def bellows():
    """별에 숨을 불어 넣는 풀무. 위판(lid)은 뒤쪽 경첩을 축으로 오르내린다."""
    leaf = lambda grow=0.0: poly2(smooth([(0.10, -1.10), (0.36, -0.82), (0.62, -0.35), (0.70, 0.35), (0.42, 0.80), (0.0, 0.92), (-0.42, 0.80), (-0.70, 0.35), (-0.62, -0.35), (-0.36, -0.82), (-0.10, -1.10)], 4))
    lay = lambda y, half, grow=0.0: rot(slab(leaf(), (0, 0, y), half, 0.05, grow=grow), (90, 0, 0))
    f = Field(0.008)
    f.add(lay(-0.14, 0.07), WOOD, 0)
    f.add(cone((0, 0.14, -1.02), (0, 0.20, -1.78), 0.16, 0.075), BRASS, 0.03, 0.02)
    f.add(torus((0, 0.20, -1.76), 0.085, 0.035, axis='z'), '#c98f3c', 0.01, 0.01)
    for x in (-0.42, 0.42):
        f.add(cap((x, 0.0, 0.35), (x, 0.10, 0.35), 0.10), WOODD, 0.03, 0.012)
    f.add(cap((0, 0.0, -0.55), (0, 0.10, -0.55), 0.10), WOODD, 0.03, 0.012)
    bag = Field(0.008)                                                                               # 접힌 가죽 주름(위아래로 늘여 쓴다: 높이 1)
    for k in range(5):
        y = 0.1 + 0.2 * k
        bag.add(rot(slab(leaf(), (0, 0, -y), 0.055, 0.05, grow=0.02 if k % 2 == 0 else -0.07), (90, 0, 0)), '#c7533d' if k % 2 == 0 else '#a03c2c', 0.03)
    lid = Field(0.008)
    lid.add(lay(-0.0, 0.065), WOOD, 0)
    lid.paint(inter(rot(slab(star2(0.36, 0.16), (0, 0.05, 0.0), 0.2, 0.01), (90, 0, 0)), above(0.0)), MUSTARD, 0.012)
    lid.add(cap((0, 0.02, 0.80), (0, 0.10, 1.35), 0.10), WOODD, 0.04, 0.012)
    lid.add(sphere((0, 0.11, 1.40), 0.15), RED, 0.03, 0.01)
    return dict(parts=dict(base=part(f, cell=0.034, ext=1.5, ao=0.2, center=(0, 0.1, -0.3), ground=0.0), bag=part(bag, cell=0.034, ext=1.2, ao=0.2, center=(0, 0.5, 0)),
                           lid=part(lid, cell=0.034, ext=1.4, ao=0.15, center=(0, 0, 0.2))))


def step_bird(mood):
    """등을 내어 주는 까치. 넓은 날개와 납작한 등 위에 사람이 선다. mood: up 고개 들고 깨어 있음, tuck 고개를 묻고 있음, doze 졸고 있음"""
    black, white, blue = '#20242f', '#fbfaf5', '#35609c'
    f = Field(0.008)
    f.add(ell((0, 0.0, 0.0), (0.42, 0.26, 0.66)), black, 0)
    f.paint(ell((0, -0.16, -0.18), (0.40, 0.18, 0.50)), white, 0.015)
    f.add(cone((0, 0.02, 0.50), (0, 0.10, 1.45), 0.16, 0.075), blue, 0.06, 0.02)
    f.paint(ell((0, 0.10, 1.42), (0.2, 0.2, 0.22)), black, 0.03)
    for d in (-1, 1):
        f.add(ell((0.72 * d, 0.08, 0.06), (0.62, 0.075, 0.34)), blue, 0.06, 0.02)
        f.add(ell((1.18 * d, 0.13, 0.18), (0.40, 0.055, 0.22)), black, 0.05, 0.02)
        f.paint(ell((0.55 * d, 0.10, -0.16), (0.34, 0.16, 0.17)), white, 0.015)
        for k in range(3):                                                                           # 깃 결
            f.paint(cap((0.80 * d, 0.16, 0.10 + 0.09 * k), (1.36 * d, 0.18, 0.16 + 0.09 * k), 0.012), '#1b2c4d', 0.008, 0.9)
    head = (0, 0.42, -0.62) if mood == 'up' else ((0, 0.16, -0.66) if mood == 'tuck' else (0.0, 0.10, -0.72))
    x, y, z = head
    f.add(sphere(head, 0.29), black, 0.10, 0.02)
    if mood == 'up':
        f.add(cone((x, y - 0.02, z - 0.24), (x, y + 0.02, z - 0.55), 0.085, 0.022), '#3a3f4a', 0.0, 0.01)
        for d in (-1, 1):
            f.paint(sphere((0.17 * d, y + 0.08, z - 0.20), 0.085), white, 0.008)
            f.paint(sphere((0.165 * d, y + 0.085, z - 0.235), 0.048), black, 0.006)
    elif mood == 'tuck':
        f.add(ell((0.20, y + 0.06, z + 0.02), (0.26, 0.10, 0.24)), blue, 0.05, 0.015)                  # 날개깃 속에 얼굴을 묻었다
        f.add(ell((-0.20, y + 0.06, z + 0.02), (0.26, 0.10, 0.24)), blue, 0.05, 0.015)
        f.paint(ell((0, y + 0.10, z - 0.10), (0.14, 0.2, 0.2)), black, 0.02)
    else:
        f.add(cone((x, y - 0.06, z - 0.24), (x, y - 0.16, z - 0.50), 0.085, 0.022), '#3a3f4a', 0.0, 0.01)
        for d in (-1, 1):
            f.paint(cap((0.09 * d, y + 0.03, z - 0.27), (0.21 * d, y + 0.05, z - 0.21), 0.022), white, 0.006)
        f.add(sphere((0.20, y + 0.02, z - 0.42), 0.10), '#bfe3f2', 0.0, 0.006)                          # 콧방울
    return part(f, cell=0.036, ext=1.8, ao=0.16, center=(0, 0.1, 0.2))


def stepbirds():
    return dict(parts=dict(up=step_bird('up'), tuck=step_bird('tuck'), doze=step_bird('doze')))


def podbench():
    """일곱 자매가 나란히 앉는 콩깍지."""
    f = Field(0.012)
    curve = lambda p: np.stack([p[:, 0], p[:, 1] - 0.012 * p[:, 0] ** 2, p[:, 2]], 1)
    long_ = lambda p: np.sqrt((p[:, 0] / 5.3) ** 2 + (p[:, 1] / 0.62) ** 2 + (p[:, 2] / 0.98) ** 2)
    shell_ = lambda p: (long_(curve(p) - np.array([0, 0.62, 0])) - 1.0) * 0.55
    f.add(inter(shell_, below(0.66), k=0.10), '#7fb45b', 0)
    f.cut(lambda p: (np.sqrt((p[:, 0] / 5.0) ** 2 + ((curve(p)[:, 1] - 0.78) / 0.44) ** 2 + (p[:, 2] / 0.80) ** 2) - 1.0) * 0.40, 0.05, '#cfe6a2')
    for s in (-1, 1):
        f.add(bend([(4.55 * s, 0.72, 0), (5.25 * s, 0.98, 0), (5.70 * s, 1.40, 0)], [0.26, 0.15, 0.06]), '#5f9445', 0.08, 0.02)
    f.paint(inter(lambda p: np.abs(p[:, 2]) - 0.05, below(0.3)), '#5f9445', 0.03)
    f.add(bend([(-5.62, 1.32, 0), (-6.05, 1.62, 0.1), (-5.9, 2.05, 0.1), (-5.55, 1.95, 0.1), (-5.62, 1.72, 0.1)], [0.05, 0.045, 0.04, 0.035, 0.03]), '#5f9445', 0.02, 0.01)
    f.cut(below(-0.10), 0.0)
    return dict(parts=dict(main=part(f, cell=0.060, ext=6.4, ao=0.3, center=(0, 0.7, 0), ground=0.0)))


def yutset():
    """윷가락: 배(flat)는 희고 등(back)은 둥글다. 하나에는 뒷도 표시가 있다."""
    out = {}
    for name in ('plain', 'marked'):
        f = Field(0.005)
        f.add(inter(ell((0, 0, 0), (0.19, 0.17, 1.12)), above(-0.055), k=0.03), WOOD, 0)
        f.paint(below(-0.035), '#f6e8cc', 0.012)
        for z in (-0.62, 0.0, 0.62):                                                                   # 배에 새긴 별 셋
            f.paint(inter(rot(slab(star2(0.105, 0.045), (0, z, 0.0), 0.2, 0.01), (90, 0, 0)), below(-0.035)), BLUE if name == 'plain' else RED, 0.008)
        for z in (-0.80, 0.80):
            f.paint(inter(lambda p, z=z: np.abs(p[:, 2] - z) - 0.035, above(-0.03)), WOODD if name == 'plain' else RED, 0.010)
        out[name] = part(f, cell=0.026, ext=1.2, ao=0.10, center=(0, 0, 0))
    return dict(parts=out)


MODELS = dict(tugset=tugset, bellows=bellows, stepbirds=stepbirds, podbench=podbench, yutset=yutset)
