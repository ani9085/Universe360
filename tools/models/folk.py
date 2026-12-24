"""행성마다 다른 이웃 열네 종족. 실루엣만 봐도 어느 별 사람인지 알 수 있게 빚는다."""
import numpy as np

from sdf import *
from heroes import part, rig, RED, REDD, CREAM, INK, BLUE, MUSTARD, BRASS, BLUSH


def legs(field, x, r, color, h=0.26, z=0.0):
    field.add(cone((x, h, z), (x * 1.04, r * 0.85, z - 0.02), r * 1.1, r), color, 0)
    field.cut(below(0.0), 0.012)
    return field


# ── 지구: 국장님(전서구) ──

def chief():
    grey, light, neck = '#8fa3b8', '#dfe8ee', '#4f8f8c'
    b = Field(0.007)
    b.add(ell((0, 0.68, 0.04), (0.46, 0.44, 0.44)), grey, 0)
    b.add(ell((0, 0.80, -0.13), (0.40, 0.36, 0.33)), light, 0.10, 0.06)
    b.add(ell((0, 1.10, -0.02), (0.29, 0.20, 0.27)), neck, 0.10, 0.05)
    b.paint(ell((0, 1.02, -0.10), (0.36, 0.05, 0.34)), '#8d6fa8', 0.05, 0.5)
    b.add(rot(box((0, 0.50, 0.60), (0.20, 0.05, 0.26), 0.05), (28, 0, 0), (0, 0.50, 0.42)), '#6f8399', 0.07, 0.03)
    for i, y in enumerate((0.92, 0.76)):                                                         # 제복 단추
        b.add(sphere((0, y, -0.455 + i * -0.005), 0.032), BRASS, 0.008, 0.003)
    b.add(torus((0, 1.085, -0.02), 0.265, 0.045), INK, 0.02, 0.006)
    h = Field(0.006)
    h.add(ell((0, 1.46, -0.02), (0.39, 0.37, 0.37)), grey, 0)
    h.paint(ell((0, 1.36, -0.36), (0.24, 0.15, 0.2)), light, 0.05, 0.7)
    h.add(cone((0, 1.40, -0.36), (0, 1.335, -0.545), 0.085, 0.022), '#e9a13c', 0.02, 0.006)
    h.add(ell((0, 1.44, -0.375), (0.10, 0.045, 0.05)), '#f7f4ec', 0.02, 0.006)
    h.add(chain([(0.03, 1.285, -0.385), (0.13, 1.262, -0.365), (0.225, 1.285, -0.31)], [0.05, 0.048, 0.026]), '#fbf7ee', 0.03, 0.01, mir=True)   # 흰 콧수염 깃털
    wing = Field(0.006)
    wing.add(ell((0.43, 0.76, 0.03), (0.095, 0.33, 0.25)), '#7e93a9', 0)
    wing.paint(box((0.5, 0.60, 0.05), (0.2, 0.035, 0.4), 0.0), '#4d5f75', 0.012)
    wing.paint(box((0.5, 0.70, 0.05), (0.2, 0.025, 0.4), 0.0), '#4d5f75', 0.012)
    l = Field(0.003)
    l.add(cap((0.15, 0.28, 0.02), (0.15, 0.07, 0.0), 0.04), '#e2736a', 0)
    for a in (-0.075, 0, 0.075):
        l.add(cone((0.15, 0.045, 0.0), (0.15 + a, 0.03, -0.155), 0.036, 0.024), '#e2736a', 0.02)
    return dict(parts=dict(body=part(b, pivot=(0, 0.40, 0)), head=part(h, pivot=(0, 1.15, 0), cell=0.026),
                           arm=part(wing, pivot=(0.38, 1.0, 0.02), cell=0.027), leg=part(l, pivot=(0.15, 0.30, 0.02), cell=0.02)),
                rig=rig(eyes=[[0.165, 1.495, -0.325, 0.058, 'eye']], mouth=None, cap=[0, 1.74, 0.02, 0.76, -4, 0],
                        spots=dict(top=[0, 1.80, 0, 1.0]), height=2.0))


# ── 달: 달토끼 ──

def rabbit():
    fur, light, pink = '#eef0f4', '#ffffff', '#f3b7bb'
    b = Field(0.010)
    b.add(ell((0, 0.52, 0.03), (0.47, 0.43, 0.44)), fur, 0)
    b.paint(ell((0, 0.50, -0.36), (0.28, 0.30, 0.2)), light, 0.08)
    b.add(sphere((0, 0.42, 0.47), 0.135), light, 0.04, 0.02)
    b.add(torus((0, 0.80, 0.0), 0.31, 0.055, sq=(1, 0.95)), '#6f8fc4', 0.02, 0.006)                # 남빛 조끼 깃
    h = Field(0.010)
    h.add(ell((0, 1.12, 0.0), (0.46, 0.385, 0.40)), fur, 0)
    h.add(ell((0.21, 1.02, -0.20), (0.20, 0.15, 0.19)), light, 0.08, mir=True)
    h.add(rot(ell((0.17, 1.74, 0.05), (0.115, 0.42, 0.085)), (6, 0, -9), (0.17, 1.40, 0.05)), fur, 0.05, mir=True)
    h.paint(rot(ell((0.185, 1.74, -0.02), (0.062, 0.32, 0.07)), (6, 0, -9), (0.17, 1.40, 0.05)), pink, 0.03, 0.9, mir=True)
    h.add(sphere((0, 1.085, -0.385), 0.036), '#e58d95', 0.02, 0.008)
    h.paint(ell((0.29, 1.02, -0.33), (0.09, 0.055, 0.13)), BLUSH, 0.05, 0.55, mir=True)
    a = Field(0.007).add(cone((0.37, 0.72, -0.02), (0.50, 0.52, -0.12), 0.105, 0.115), fur, 0)
    l = Field(0.007).add(ell((0.20, 0.10, -0.06), (0.15, 0.105, 0.22)), fur, 0).cut(below(0.0), 0.012)
    return dict(parts=dict(body=part(b, pivot=(0, 0.35, 0)), head=part(h, pivot=(0, 0.82, 0)), arm=part(a, pivot=(0.36, 0.72, -0.02), cell=0.027),
                           leg=part(l, pivot=(0.20, 0.16, 0.0), cell=0.027)),
                rig=rig(eyes=[[0.175, 1.165, -0.365, 0.058, 'eye']], mouth=[0, 1.0, -0.40, 0.065, 'cat', 8],
                        spots=dict(top=[-0.20, 1.47, -0.10, 1.0], neck=[0, 0.80, -0.36, 1.0]), height=2.1))


# ── 화성: 뚝딱이(외뿔 도깨비) ──

def dokkaebi():
    skin, cloth, hair = '#dd8465', '#5b7f8f', '#4b3a3c'
    b = Field(0.008)
    b.add(ell((0, 0.54, 0.0), (0.40, 0.37, 0.36)), skin, 0)
    b.paint(ell((0, 0.56, -0.34), (0.24, 0.26, 0.2)), '#f0b190', 0.08, 0.7)
    pants = inter(ell((0, 0.52, 0.0), (0.43, 0.39, 0.39)), below(0.50), k=0.03)
    b.add(pants, '#c79a55', 0.02, 0.006)                                                           # 호랑이 줄무늬 바지
    for i in range(7):
        a = i / 7 * 2 * np.pi + 0.3
        b.paint(rot(ell((np.sin(a) * 0.42, 0.33, np.cos(a) * 0.40), (0.035, 0.14, 0.09)), (0, 0, 14), (np.sin(a) * 0.42, 0.33, np.cos(a) * 0.40)), '#6b4632', 0.012)
    b.add(torus((0, 0.505, 0.0), 0.405, 0.038, sq=(1, 0.91)), '#7a5138', 0.012, 0.005)
    b.add(box((0, 0.50, -0.395), (0.055, 0.045, 0.02), 0.012), BRASS, 0.008, 0.003)
    vest = minus(ell((0, 0.68, 0.0), (0.425, 0.30, 0.385)), union(ell((0, 0.66, -0.42), (0.17, 0.40, 0.22)), below(0.52), above(0.93), k=0.02), 0.02)
    b.add(vest, cloth, 0.012, 0.005)
    h = Field(0.008)
    h.add(ell((0, 1.23, 0.0), (0.50, 0.43, 0.43)), skin, 0)
    h.add(cone((0, 1.60, -0.08), (0.03, 1.98, -0.10), 0.13, 0.022), '#f2e3c4', 0.04, 0.012)          # 외뿔
    for y in (1.72, 1.80, 1.87):
        h.paint(torus((0.012, y, -0.09), 0.09 - (y - 1.72) * 0.25, 0.012), '#c9a878', 0.012, 0.8)
    for a in np.linspace(-2.6, 2.6, 9):
        x, z = np.sin(a) * 0.33, np.cos(a) * 0.30 + 0.04
        h.add(ell((x, 1.55 - 0.10 * abs(np.cos(a * 0.5)) * 0, z), (0.16, 0.13, 0.16)), hair, 0.05, 0.01)
    h.add(ell((0, 1.60, 0.10), (0.33, 0.14, 0.28)), hair, 0.05, 0.01)
    h.cut(ell((0, 1.56, -0.52), (0.30, 0.10, 0.18)), 0.03, skin)
    h.add(rot(cone((0.46, 1.24, 0.04), (0.68, 1.34, 0.06), 0.095, 0.02), (0, 0, 0)), skin, 0.04, mir=True)
    h.add(sphere((0, 1.165, -0.425), 0.066), '#c96d54', 0.03, 0.03)
    h.paint(ell((0.30, 1.11, -0.36), (0.09, 0.06, 0.14)), '#c4523f', 0.06, 0.5, mir=True)
    h.add(cone((0.055, 1.005, -0.425), (0.058, 1.055, -0.428), 0.024, 0.012), '#fdf6e6', 0.008, 0.003)    # 덧니
    a = Field(0.006).add(cone((0.34, 0.80, 0.0), (0.53, 0.56, -0.06), 0.105, 0.115), skin, 0)
    a.add(torus((0.50, 0.60, -0.05), 0.10, 0.03), '#7a5138', 0.012, 0.005)
    l = legs(Field(0.006), 0.18, 0.135, skin, 0.26)
    l.add(ell((0.19, 0.055, -0.07), (0.13, 0.07, 0.15)), skin, 0.05)
    l.cut(below(0.0), 0.012)
    return dict(parts=dict(body=part(b, pivot=(0, 0.35, 0), cell=0.03), head=part(h, pivot=(0, 0.86, 0), cell=0.03), arm=part(a, pivot=(0.34, 0.80, 0), cell=0.027),
                           leg=part(l, pivot=(0.18, 0.28, 0), cell=0.027)),
                rig=rig(eyes=[[0.19, 1.25, -0.395, 0.066, 'eye']], mouth=[0.0, 1.045, -0.405, 0.12, 'smile', 12],
                        spots=dict(top=[0, 1.50, -0.385, 1.0], neck=[0, 0.86, -0.3, 1.0]), height=2.0))


# ── 금성: 거꿀이(얼굴이 거꾸로인 구름) ──

def upside():
    c, light, deep = '#f3cf72', '#fff0c2', '#d99a3c'
    b = Field(0.006)
    b.add(ell((0, 0.98, 0.0), (0.50, 0.46, 0.42)), c, 0)
    for x, y, z, r in ((0.40, 0.80, 0.0, 0.26), (-0.40, 0.80, 0.02, 0.26), (0.0, 0.66, 0.12, 0.30), (0.26, 1.32, 0.05, 0.25), (-0.24, 1.34, 0.0, 0.27), (0.02, 1.46, 0.08, 0.24), (0.0, 1.0, 0.34, 0.30)):
        b.add(sphere((x, y, z), r), c, 0.07)
    b.fade(light, 1.05, 1.65, 0.8)
    b.fade(deep, 0.66, 0.40, 0.55)
    b.paint(ell((0.27, 1.17, -0.36), (0.085, 0.055, 0.2)), '#ee8f5e', 0.05, 0.75, mir=True)
    a = Field(0.005).add(cone((0.52, 1.02, -0.03), (0.72, 1.26, -0.06), 0.085, 0.095), light, 0)      # 팔도 위로
    l = Field(0.005).add(cone((0.17, 0.48, 0.0), (0.18, 0.10, -0.02), 0.085, 0.10), deep, 0)
    l.add(ell((0.18, 0.06, 0.06), (0.10, 0.065, 0.15)), deep, 0.04)                                  # 발도 뒤로
    l.cut(below(0.0), 0.012)
    return dict(parts=dict(body=part(b, pivot=(0, 0.50, 0)), arm=part(a, pivot=(0.50, 1.02, -0.03), cell=0.027), leg=part(l, pivot=(0.17, 0.48, 0), cell=0.027)),
                rig=rig(eyes=[[0.165, 0.92, -0.405, 0.064, 'eye']], mouth=[0, 1.10, -0.415, 0.12, 'smile', 0], eyes_flip=True, walk='bob',
                        spots=dict(top=[0, 0.42, -0.05, 1.0, 'body'], neck=[0, 1.70, 0, 1.0, 'body']), height=1.75))


# ── 수성: 노을이(천막 껍데기를 진 나그네) ──

def wanderer():
    skin, tent, stripe = '#f0b98d', '#e0633f', '#f6d9a0'
    b = Field(0.007)
    b.add(ell((0, 0.44, -0.06), (0.34, 0.33, 0.34)), skin, 0)
    b.paint(ell((0, 0.44, -0.38), (0.22, 0.24, 0.2)), '#fbdcb8', 0.07, 0.7)
    shell_ = Field(0.008)
    shell_.add(rev([(0.62, 0.0), (0.60, 0.10), (0.44, 0.44), (0.22, 0.78), (0.07, 0.98)], (0, 0.34, 0.26), 0.04), tent, 0)
    ang = lambda p: np.arctan2(p[:, 0], p[:, 2] - 0.26)
    shell_.paint(lambda p: (np.abs(((ang(p) / (2 * np.pi) * 10 + 0.5) % 1.0) - 0.5) - 0.23) * 0.4, stripe, 0.02)
    shell_.add(ring_scallop(0.62, 0.36, 0.26, 12), '#a43d2c', 0.02, 0.01)
    shell_.add(cap((0, 1.28, 0.26), (0, 1.50, 0.26), 0.026), '#7a5138', 0.02, 0.006)
    shell_.add(slab(poly2([(0.0, 0.10), (0.24, 0.02), (0.0, -0.06)]), (0.02, 1.43, 0.26), 0.016, 0.01), MUSTARD, 0.006, 0.003)
    shell_.cut(ell((0, 0.52, -0.30), (0.40, 0.44, 0.36)), 0.04, '#7c3226')
    h = Field(0.007)
    h.add(ell((0, 1.00, -0.24), (0.42, 0.365, 0.37)), skin, 0)
    hood = minus(ell((0, 1.04, -0.20), (0.475, 0.43, 0.425)), union(ell((0, 0.95, -0.66), (0.37, 0.335, 0.40)), below(0.78), k=0.05), 0.03)
    h.add(hood, '#c9482f', 0.02, 0.006)
    h.add(cone((0, 1.40, -0.12), (0.06, 1.62, 0.02), 0.13, 0.03), '#c9482f', 0.06, 0.01)
    h.add(sphere((0.075, 1.65, 0.03), 0.05), stripe, 0.01, 0.004)
    h.paint(ell((0.25, 0.90, -0.55), (0.085, 0.055, 0.12)), '#dc5c3e', 0.05, 0.6, mir=True)
    a = Field(0.005).add(cone((0.29, 0.62, -0.16), (0.44, 0.44, -0.28), 0.09, 0.10), skin, 0)
    l = legs(Field(0.005), 0.16, 0.125, '#8b4a36', 0.24, -0.08)
    return dict(parts=dict(body=part(b, pivot=(0, 0.30, 0)), tent=part(shell_, pivot=(0, 0.42, 0.1), cell=0.03), head=part(h, pivot=(0, 0.72, -0.16), cell=0.028),
                           arm=part(a, pivot=(0.28, 0.62, -0.15), cell=0.027), leg=part(l, pivot=(0.16, 0.26, -0.08), cell=0.027)),
                rig=rig(eyes=[[0.15, 1.015, -0.585, 0.055, 'eye']], mouth=[0, 0.885, -0.60, 0.09, 'smile', 8],
                        spots=dict(top=[0.30, 1.30, -0.30, 1.0], neck=[0, 0.70, -0.42, 1.0]), height=1.85))


def ring_scallop(R, y, z, n):
    def f(p):
        q = p - V(0, y, z)
        a = np.arctan2(q[:, 2], q[:, 0])
        r = np.sqrt(q[:, 0] ** 2 + q[:, 2] ** 2)
        dy = q[:, 1] + 0.03 * np.cos(a * n)
        return (np.sqrt((r - R) ** 2 + dy ** 2) - 0.045) * 0.9
    return f


# ── 이오: 달고니(캐러멜 고니) ──

def swan():
    c, light, deep = '#e8a23d', '#ffd884', '#a85c1c'
    b = Field(0.005)
    b.add(ell((0, 0.50, 0.10), (0.44, 0.36, 0.54)), c, 0)
    b.add(cone((0, 0.62, 0.50), (0, 0.90, 0.74), 0.17, 0.03), c, 0.10)
    b.add(chain([(0, 0.56, -0.22), (0, 0.76, -0.46), (0, 1.00, -0.52), (0, 1.24, -0.42), (0, 1.44, -0.26)], [0.22, 0.155, 0.128, 0.12, 0.13]), c, 0.10)
    b.fade(deep, 0.34, 0.12, 0.6)
    b.fade(light, 0.85, 1.45, 0.35)
    b.speck(light, 13.0, 0.62, 0.55, 2.0)                                                       # 설탕 거품
    h = Field(0.005)
    h.add(ell((0, 1.66, -0.26), (0.335, 0.305, 0.32)), c, 0)
    h.fade(light, 1.57, 2.0, 0.5)
    h.add(chain([(0, 1.61, -0.52), (0, 1.565, -0.66), (0, 1.55, -0.76)], [0.095, 0.07, 0.055]), '#7b3f16', 0.02, 0.008)
    h.paint(ell((0.21, 1.58, -0.49), (0.075, 0.05, 0.12)), '#e0663a', 0.05, 0.65, mir=True)
    h.add(chain([(0, 1.93, -0.24), (0.03, 2.05, -0.18), (0.13, 2.08, -0.13)], [0.05, 0.036, 0.02]), light, 0.05)
    w = Field(0.005)
    w.add(ell((0.42, 0.62, 0.16), (0.10, 0.24, 0.40)), light, 0)
    for i in range(3):
        w.add(cone((0.44, 0.56 - i * 0.11, 0.36), (0.47, 0.62 - i * 0.12, 0.66 - i * 0.08), 0.085, 0.03), light, 0.05)
    w.fade(deep, 0.48, 0.28, 0.35)
    l = Field(0.003)
    l.add(cap((0.16, 0.24, 0.08), (0.16, 0.06, 0.06), 0.042), '#7b3f16', 0)
    l.add(ell((0.16, 0.035, -0.04), (0.12, 0.035, 0.14)), '#7b3f16', 0.03)
    l.cut(below(0.0), 0.01)
    return dict(parts=dict(body=part(b, pivot=(0, 0.34, 0.08)), head=part(h, pivot=(0, 1.42, -0.27), cell=0.026), arm=part(w, pivot=(0.36, 0.78, 0.05), cell=0.03),
                           leg=part(l, pivot=(0.16, 0.26, 0.08), cell=0.022)),
                rig=rig(eyes=[[0.145, 1.695, -0.530, 0.056, 'eye']], mouth=None, wings=True,
                        spots=dict(top=[0, 1.93, -0.26, 1.0], neck=[0, 1.12, -0.62, 1.0, 'body']), height=2.05))


# ── 유로파: 울림이(작은 흰고래) ──

def beluga():
    c, light, deep = '#a9cde2', '#f3fafd', '#5f9cbd'
    b = Field(0.006)
    b.add(ell((0, 0.64, 0.02), (0.44, 0.50, 0.42)), c, 0)
    b.paint(ell((0, 0.60, -0.36), (0.30, 0.42, 0.2)), light, 0.10)
    b.fade(deep, 0.42, 0.10, 0.45)
    h = Field(0.006)
    h.add(ell((0, 1.24, 0.0), (0.46, 0.42, 0.44)), c, 0)
    h.add(ell((0, 1.47, -0.14), (0.34, 0.25, 0.32)), light, 0.12, 0.10)                              # 볼록한 이마(소리 렌즈)
    h.add(ell((0, 1.09, -0.36), (0.22, 0.115, 0.17)), light, 0.07)
    h.paint(ell((0.29, 1.12, -0.34), (0.085, 0.055, 0.13)), '#f2a7ab', 0.05, 0.7, mir=True)
    h.cut(sphere((0, 1.72, 0.12), 0.045), 0.02, deep)
    a = Field(0.005).add(rot(ell((0.55, 0.72, -0.02), (0.20, 0.075, 0.13)), (0, 0, -32), (0.40, 0.82, 0)), c, 0)
    a.fade(deep, 0.66, 0.48, 0.5)
    l = Field(0.005).add(rot(ell((0.19, 0.075, -0.05), (0.15, 0.07, 0.20)), (0, -20, 0), (0.19, 0.07, 0)), deep, 0).cut(below(0.0), 0.012)
    t = Field(0.005)
    t.add(cone((0, 0.34, 0.32), (0, 0.24, 0.66), 0.20, 0.09), c, 0)
    t.add(rot(ell((0.19, 0.25, 0.80), (0.21, 0.055, 0.12)), (0, 28, 0), (0, 0.25, 0.72)), deep, 0.05, 0.04, mir=True)
    return dict(parts=dict(body=part(b, pivot=(0, 0.35, 0)), head=part(h, pivot=(0, 0.92, 0)), arm=part(a, pivot=(0.38, 0.82, 0), cell=0.026),
                           leg=part(l, pivot=(0.19, 0.12, 0.05), cell=0.026), tail=part(t, pivot=(0, 0.34, 0.32))),
                rig=rig(eyes=[[0.205, 1.270, -0.392, 0.06, 'eye']], mouth=[0, 1.05, -0.525, 0.12, 'smile', 14], tail='sway',
                        spots=dict(top=[0, 1.70, -0.12, 1.0], neck=[0, 0.96, -0.38, 1.0, 'body']), height=1.85))


# ── 타이탄: 날개콩 ──

def bean():
    c, light, leaf = '#8dbf5a', '#d8eaa0', '#5f9b46'
    b = Field(0.007)
    b.add(rot(chain([(0.0, 0.42, 0.02), (0.05, 0.72, -0.02), (0.05, 1.02, -0.02), (-0.02, 1.30, 0.0)], [0.36, 0.375, 0.37, 0.34]), (0, 0, 0)), c, 0)
    b.paint(ell((0, 0.62, -0.36), (0.23, 0.32, 0.2)), light, 0.08, 0.75)
    b.fade('#6da648', 0.45, 0.10, 0.5)
    b.paint(ell((0.24, 1.06, -0.32), (0.08, 0.052, 0.14)), '#ee9b6b', 0.05, 0.75, mir=True)
    b.add(chain([(-0.02, 1.58, 0.0), (-0.01, 1.74, 0.0), (0.03, 1.84, -0.01)], [0.035, 0.028, 0.026]), leaf, 0.05, 0.02)
    b.add(rot(ell((0.17, 1.92, -0.01), (0.17, 0.035, 0.09)), (0, 0, 28), (0.03, 1.85, 0)), leaf, 0.03, 0.02)
    b.add(rot(ell((-0.12, 1.92, -0.01), (0.15, 0.035, 0.08)), (0, 0, -32), (0.03, 1.85, 0)), leaf, 0.03, 0.02)
    w = Field(0.004)
    leaf_shape = poly2([(0.0, 0.05), (0.16, 0.24), (0.42, 0.34), (0.66, 0.26), (0.78, 0.08), (0.62, -0.08), (0.38, -0.14), (0.14, -0.08)])
    w.add(rot(slab(leaf_shape, (0.33, 0.96, 0.06), 0.032, 0.03), (0, 14, 6), (0.33, 0.96, 0.06)), '#a8d46a', 0)
    w.paint(rot(slab(poly2([(0, 0.02), (0.72, 0.12), (0.72, 0.09), (0, -0.02)]), (0.33, 0.96, 0.06), 0.2, 0.0), (0, 14, 6), (0.33, 0.96, 0.06)), leaf, 0.008)
    for x, y0, y1 in ((0.22, 0.045, 0.24), (0.42, 0.075, 0.28), (0.30, 0.05, -0.09), (0.50, 0.09, -0.05)):
        w.paint(rot(cap((0.33 + x, 0.96 + y0, 0.06), (0.33 + x + 0.09, 0.96 + y1, 0.06), 0.013), (0, 14, 6), (0.33, 0.96, 0.06)), leaf, 0.008, 0.8)
    l = Field(0.005).add(cone((0.15, 0.24, 0.0), (0.155, 0.09, -0.02), 0.075, 0.085), leaf, 0)
    l.add(ell((0.16, 0.055, -0.06), (0.095, 0.055, 0.13)), leaf, 0.04)
    l.cut(below(0.0), 0.012)
    return dict(parts=dict(body=part(b, pivot=(0, 0.30, 0)), arm=part(w, pivot=(0.33, 0.96, 0.06), cell=0.024), leg=part(l, pivot=(0.15, 0.24, 0), cell=0.026)),
                rig=rig(eyes=[[0.145, 1.215, -0.335, 0.062, 'eye']], mouth=[0, 1.07, -0.375, 0.095, 'open', 4], wings=True,
                        spots=dict(top=[0.0, 1.52, -0.16, 1.0, 'body'], neck=[0, 0.82, -0.38, 1.0, 'body']), height=1.95))


# ── 명왕성: 명랑이(하트 얼굴 털뭉치) ──

def yeti():
    fur, face, scarf = '#f7ece9', '#f2b6ae', '#c5574c'
    b = Field(0.0)
    fluff = lambda s, f, a, sd: bump(s, a, f, sd)
    b.add(fluff(union(ell((0, 0.80, 0.04), (0.56, 0.60, 0.50)), ell((0, 1.18, 0.02), (0.47, 0.44, 0.44)), k=0.20), 11.0, 0.024, 1.3), fur, 0)
    heart = slab(heart2(0.40), (0, 1.13, -0.40), 0.14, 0.09)
    b.add(rot(heart, (-6, 0, 0), (0, 1.13, -0.40)), face, 0.03, 0.010)
    b.fade('#e3c9c8', 0.50, 0.18, 0.5)
    b.paint(ell((0.21, 1.11, -0.54), (0.07, 0.045, 0.1)), '#e27a72', 0.04, 0.7, mir=True)
    b.add(chain([(0, 1.58, 0.0), (0.03, 1.70, 0.0), (0.09, 1.76, -0.02)], [0.075, 0.05, 0.02]), fur, 0.05)
    a = Field(0.0).add(bump(cone((0.46, 0.92, 0.0), (0.66, 0.60, -0.08), 0.14, 0.15), 0.018, 13.0, 0.7), fur, 0)
    a.paint(sphere((0.70, 0.52, -0.12), 0.10), face, 0.04)
    l = Field(0.0).add(bump(ell((0.24, 0.13, -0.03), (0.19, 0.15, 0.22)), 0.014, 13.0, 2.7), fur, 0)
    l.paint(ell((0.24, 0.08, -0.25), (0.12, 0.07, 0.07)), face, 0.03)
    l.cut(below(0.0), 0.012)
    return dict(parts=dict(body=part(b, pivot=(0, 0.35, 0), cell=0.032), arm=part(a, pivot=(0.44, 0.94, 0), cell=0.028), leg=part(l, pivot=(0.24, 0.22, 0), cell=0.028)),
                rig=rig(eyes=[[0.135, 1.215, -0.535, 0.055, 'eye']], mouth=[0, 1.075, -0.555, 0.10, 'smile', 0],
                        spots=dict(top=[0, 1.60, 0.0, 1.0, 'body'], neck=[0, 0.70, -0.46, 1.0, 'body']), height=1.8))


# ── 프록시마 b: 까망잎이(화분에 심긴 검은 잎) ──

def potted():
    pot, soil, leaf, light = '#c9704a', '#5a3a2e', '#3c2c46', '#7c5a86'
    b = Field(0.005)
    b.add(rev([(0.27, 0.0), (0.42, 0.52), (0.48, 0.53), (0.48, 0.66), (0.40, 0.67)], (0, 0.16, 0), 0.03), pot, 0)
    b.paint(cyl((0, 0.755, 0), 0.60, 0.075, 0.0), '#dd8a60', 0.012)
    b.add(ell((0, 0.80, 0), (0.41, 0.07, 0.41)), soil, 0.01, 0.004)
    for i in range(8):
        a = i / 8 * 2 * np.pi
        b.paint(sphere((np.sin(a) * 0.37, 0.45, np.cos(a) * 0.37), 0.05), '#f0c79c', 0.012)
    h = Field(0.006)
    h.add(ell((0, 1.16, 0.0), (0.37, 0.39, 0.35)), light, 0)
    h.paint(ell((0, 1.10, -0.32), (0.27, 0.26, 0.2)), '#c8a6c6', 0.08, 0.9)
    for i in range(7):
        a = i / 7 * 2 * np.pi + 0.2
        tip = (np.sin(a) * 0.62, 1.62 + 0.10 * np.cos(i * 2.1), np.cos(a) * 0.55 + 0.05)
        mid = (np.sin(a) * 0.32, 1.60, np.cos(a) * 0.30 + 0.05)
        h.add(cone((np.sin(a) * 0.08, 1.42, np.cos(a) * 0.08 + 0.05), mid, 0.10, 0.125), leaf, 0.05, 0.02)
        h.add(cone(mid, tip, 0.125, 0.02), leaf, 0.04, 0.02)
    h.add(cone((0, 1.45, 0.05), (0.02, 1.88, 0.05), 0.12, 0.02), leaf, 0.05, 0.02)
    h.paint(ell((0.225, 1.06, -0.32), (0.07, 0.045, 0.12)), '#e2738a', 0.045, 0.7, mir=True)
    a = Field(0.005)
    a.add(chain([(0.34, 0.84, 0.0), (0.52, 0.86, -0.04), (0.64, 0.98, -0.06)], [0.055, 0.05, 0.05]), '#5b7a4e', 0)
    a.add(rot(ell((0.72, 1.08, -0.07), (0.095, 0.17, 0.045)), (0, 0, -34), (0.66, 1.0, -0.06)), leaf, 0.04, 0.02)
    l = Field(0.004).add(cone((0.14, 0.20, 0.0), (0.15, 0.08, -0.02), 0.075, 0.09), '#8d4a30', 0)
    l.cut(below(0.0), 0.012)
    return dict(parts=dict(body=part(b, pivot=(0, 0.20, 0), cell=0.03), head=part(h, pivot=(0, 0.84, 0), cell=0.03), arm=part(a, pivot=(0.34, 0.84, 0), cell=0.024),
                           leg=part(l, pivot=(0.14, 0.20, 0), cell=0.026)),
                rig=rig(eyes=[[0.135, 1.205, -0.325, 0.056, 'eye']], mouth=[0, 1.075, -0.352, 0.09, 'smile', 4],
                        spots=dict(top=[0, 1.86, 0.05, 1.0], neck=[0, 0.66, -0.46, 1.0, 'body']), height=1.95))


# ── TRAPPIST-1e: 방울이(종) ──

def bell():
    c, light, deep = '#e3b04b', '#ffe6a3', '#a8742a'
    b = Field(0.004)
    prof = [(0.60, 0.0), (0.565, 0.10), (0.44, 0.36), (0.38, 0.66), (0.355, 0.92), (0.27, 1.13), (0.12, 1.24)]
    bell_ = minus(rev(prof, (0, 0.30, 0), 0.03), rev([(0.52, -0.2), (0.48, 0.06), (0.36, 0.34), (0.30, 0.60)], (0, 0.24, 0), 0.02), 0.03)
    b.add(bell_, c, 0)
    b.paint(torus((0, 0.445, 0), 0.545, 0.05), '#3d7d8c', 0.012)
    b.paint(torus((0, 0.62, 0), 0.445, 0.02), deep, 0.012)
    b.fade(light, 1.0, 1.6, 0.6)
    b.add(torus((0, 1.62, 0), 0.09, 0.035, axis='z'), deep, 0.02, 0.008)
    b.paint(ell((0.225, 0.985, -0.32), (0.07, 0.045, 0.12)), '#e4744d', 0.045, 0.75, mir=True)
    for i in range(7):                                                                            # 띠 위의 일곱 행성
        a = np.pi + (i - 3) * 0.30
        b.add(sphere((np.sin(a) * 0.575, 0.445, np.cos(a) * 0.575), 0.028 + 0.006 * (i % 3)), CREAM, 0.008, 0.003)
    clap = Field(0.003)                                                                            # 종 안의 추 = 방울 발
    clap.add(cap((0, 0.62, 0), (0, 0.32, 0), 0.03), deep, 0)
    clap.add(sphere((0, 0.24, 0), 0.115), deep, 0.03)
    a = Field(0.004).add(chain([(0.40, 0.94, 0.0), (0.56, 0.84, -0.05), (0.62, 0.70, -0.10)], [0.05, 0.045, 0.045]), deep, 0)
    a.add(sphere((0.635, 0.64, -0.12), 0.085), light, 0.02, 0.008)
    l = Field(0.004).add(cone((0.19, 0.34, 0.0), (0.195, 0.10, -0.02), 0.055, 0.065), deep, 0)
    l.add(ell((0.20, 0.055, -0.06), (0.10, 0.06, 0.14)), '#3d7d8c', 0.02, 0.008)
    l.cut(below(0.0), 0.012)
    return dict(parts=dict(body=part(b, pivot=(0, 0.30, 0), cell=0.03), clapper=part(clap, pivot=(0, 0.62, 0), cell=0.026), arm=part(a, pivot=(0.38, 0.94, 0), cell=0.024),
                           leg=part(l, pivot=(0.19, 0.34, 0), cell=0.024)),
                rig=rig(eyes=[[0.145, 1.12, -0.358, 0.060, 'eye']], mouth=[0, 0.985, -0.412, 0.095, 'open', 4], walk='bob',
                        spots=dict(top=[0, 1.70, 0.0, 1.0, 'body'], neck=[0, 0.78, -0.44, 1.0, 'body']), height=1.75))


# ── 두그림자: 그리미(종이 그림자 인형) ──

def shadowfolk():
    c, light = '#4a4a63', '#f4e6c4'
    b = Field(0.003)
    body = poly2([(-0.18, 1.02), (0.18, 1.02), (0.34, 0.62), (0.46, 0.22), (0.30, 0.26), (0.18, 0.18), (0.0, 0.26), (-0.18, 0.18), (-0.30, 0.26), (-0.46, 0.22), (-0.34, 0.62)])
    b.add(slab(body, (0, 0, 0), 0.075, 0.06), c, 0)
    b.paint(slab(star2(0.115, 0.05), (0, 0.66, 0), 0.4), light, 0.008)
    for x in (-0.24, 0.0, 0.24):
        b.paint(slab(circle2(0.036), (x, 0.38, 0), 0.4), light, 0.008)
    h = Field(0.003)
    head = lambda x, y: np.minimum(np.sqrt(x * x + (y - 1.36) ** 2) - 0.39, np.minimum(np.sqrt((np.abs(x) - 0.27) ** 2 + (y - 1.70) ** 2) - 0.15, 1e3))
    h.add(slab(head, (0, 0, 0), 0.085, 0.07), c, 0)
    h.paint(slab(lambda x, y: np.maximum(np.sqrt(x * x + (y - 1.33) ** 2) - 0.32, -10), (0, 0, -0.12), 0.09), '#f0dfba', 0.012)
    h.paint(ell((0.185, 1.255, -0.10), (0.06, 0.038, 0.1)), '#e08a6c', 0.03, 0.7, mir=True)
    h.paint(slab(circle2(0.05), (0.27, 1.71, 0), 0.4), light, 0.008, mir=True)
    a = Field(0.003).add(slab(lambda x, y: poly2([(0.20, 0.94), (0.26, 1.00), (0.60, 0.72), (0.56, 0.62), (0.46, 0.64)])(x, y), (0, 0, 0), 0.045, 0.035), c, 0)
    a.add(cyl((0.565, 0.67, 0), 0.028, 0.055, 0.01, axis='z'), BRASS, 0.004, 0.002)
    l = Field(0.003).add(slab(poly2([(0.10, 0.34), (0.22, 0.34), (0.22, 0.06), (0.26, 0.0), (0.08, 0.0)]), (0, 0, 0), 0.05, 0.035), c, 0)
    stick = Field(0.0).add(cap((0, 0.05, 0.12), (0, 1.0, 0.12), 0.02), '#b98d5a', 0)
    return dict(parts=dict(body=part(b, pivot=(0, 0.30, 0), cell=0.027), head=part(h, pivot=(0, 1.0, 0), cell=0.024), arm=part(a, pivot=(0.22, 0.95, 0), cell=0.02),
                           leg=part(l, pivot=(0.16, 0.32, 0), cell=0.02), stick=part(stick, pivot=(0, 0.3, 0), cell=0.018)),
                rig=rig(eyes=[[0.125, 1.375, -0.118, 0.052, 'eye']], mouth=[0, 1.24, -0.125, 0.09, 'smile', 0],
                        spots=dict(top=[0, 1.76, 0, 1.0], neck=[0, 0.98, -0.08, 1.0, 'body']), height=1.85))


# ── PSR c: 깜빡이(등불 머리 등대지기) ──

def keeper():
    coat, light, deep = '#2f4a78', '#ffe9a8', '#1f3253'
    b = Field(0.005)
    b.add(rev([(0.42, 0.0), (0.40, 0.10), (0.30, 0.52), (0.22, 0.80)], (0, 0.16, 0), 0.05), coat, 0)
    b.paint(torus((0, 0.24, 0), 0.45, 0.045), CREAM, 0.012)
    b.paint(torus((0, 0.36, 0), 0.42, 0.018), CREAM, 0.012)
    for y in (0.56, 0.72):
        b.add(sphere((0, y, -0.375 + (y - 0.56) * 0.35), 0.032), BRASS, 0.006, 0.003)
    b.add(torus((0, 0.985, 0), 0.21, 0.07), '#e8604a', 0.02, 0.008)
    lamp = Field(0.0).add(cyl((0, 1.30, 0), 0.265, 0.235, 0.09), light, 0)
    lamp.paint(ell((0.165, 1.215, -0.24), (0.05, 0.032, 0.1)), '#ff9a63', 0.03, 0.8, mir=True)
    h = Field(0.004)
    h.add(cyl((0, 1.065, 0), 0.32, 0.045, 0.03), deep, 0)
    h.add(cyl((0, 1.545, 0), 0.32, 0.035, 0.03), deep, 0.0)
    h.add(rev([(0.35, 0.0), (0.24, 0.15), (0.07, 0.25)], (0, 1.57, 0), 0.02), '#d9503c', 0.01, 0.004)
    h.add(sphere((0, 1.88, 0), 0.055), BRASS, 0.01, 0.004)
    h.add(ring(cap((0.295, 1.08, 0), (0.295, 1.54, 0), 0.017), 6, np.pi / 6), deep, 0.006, 0.003)
    a = Field(0.004).add(cone((0.27, 0.86, 0.0), (0.45, 0.62, -0.06), 0.09, 0.085), coat, 0)
    a.add(torus((0.435, 0.64, -0.055), 0.075, 0.025), CREAM, 0.01, 0.004)
    a.add(sphere((0.485, 0.565, -0.08), 0.085), '#f3d3a2', 0.02, 0.008)
    l = Field(0.004).add(cone((0.15, 0.22, 0.0), (0.155, 0.10, -0.01), 0.09, 0.10), deep, 0)
    l.add(ell((0.16, 0.06, -0.06), (0.105, 0.065, 0.14)), deep, 0.03)
    l.cut(below(0.0), 0.012)
    return dict(parts=dict(body=part(b, pivot=(0, 0.25, 0), cell=0.028), head=part(h, pivot=(0, 1.0, 0), cell=0.025), lamp=part(lamp, pivot=(0, 1.0, 0), cell=0.04, mat='glow'),
                           arm=part(a, pivot=(0.26, 0.86, 0), cell=0.025), leg=part(l, pivot=(0.15, 0.22, 0), cell=0.025)),
                rig=rig(eyes=[[0.10, 1.335, -0.255, 0.05, 'eye']], mouth=[0, 1.215, -0.268, 0.085, 'smile', 0], on_head=['lamp'], blink='lamp',
                        spots=dict(top=[0, 1.82, 0, 1.0], neck=[0, 0.90, -0.26, 1.0, 'body']), height=1.95))


# ── 맨뒷장: 책지기(안경 쓴 책벌레) ──

def bookworm():
    c, light, deep = '#9cc2a5', '#eaf3dc', '#5f8f74'
    b = Field(0.006)
    for y, z, r in ((0.27, 0.42, 0.24), (0.31, 0.10, 0.30), (0.60, -0.02, 0.31), (0.90, -0.03, 0.29)):
        b.add(sphere((0, y, z), r), c, 0.05)
    b.add(cone((0, 0.24, 0.60), (0, 0.22, 0.84), 0.17, 0.05), c, 0.06)
    b.paint(ell((0, 0.62, -0.32), (0.18, 0.42, 0.16)), light, 0.05)
    for z, y in ((0.27, 0.30), (0.56, 0.25)):
        b.paint(torus((0, y, z), 0.245, 0.03, axis='z'), deep, 0.03, 0.55)
    for y in (0.46, 0.755):
        b.paint(torus((0, y, -0.02), 0.29, 0.026), deep, 0.03, 0.55)
    b.cut(below(0.0), 0.015)
    b.add(slab(poly2([(-0.15, 0.07), (0, 0.0), (0.15, 0.07), (0.15, -0.07), (0, 0.0), (-0.15, -0.07)]), (0, 1.05, -0.285), 0.035, 0.03), '#a13c50', 0.01, 0.004)   # 나비넥타이
    h = Field(0.006)
    h.add(ell((0, 1.40, -0.02), (0.40, 0.365, 0.365)), c, 0)
    h.paint(ell((0, 1.32, -0.34), (0.28, 0.22, 0.2)), light, 0.08, 0.75)
    h.paint(ell((0.25, 1.27, -0.33), (0.07, 0.045, 0.12)), '#e98f7c', 0.05, 0.7, mir=True)
    for s in (1,):
        h.add(chain([(0.13, 1.72, -0.02), (0.17, 1.86, -0.04), (0.23, 1.92, -0.08)], [0.028, 0.022, 0.02]), deep, 0.03, mir=True)
        h.add(sphere((0.245, 1.945, -0.09), 0.048), '#e6b045', 0.01, 0.004, mir=True)
    glasses = Field(0.0)
    glasses.add(torus((0.155, 1.43, -0.395), 0.118, 0.020, axis='z'), '#7a4a2b', 0, mir=True)
    glasses.add(cap((-0.05, 1.445, -0.40), (0.05, 1.445, -0.40), 0.016), '#7a4a2b', 0.01)
    glasses.add(cap((0.27, 1.45, -0.385), (0.385, 1.46, -0.10), 0.014), '#7a4a2b', 0.01, mir=True)
    a = Field(0.004).add(cone((0.27, 0.88, -0.10), (0.38, 0.74, -0.26), 0.07, 0.075), c, 0)
    return dict(parts=dict(body=part(b, pivot=(0, 0.20, 0)), head=part(h, pivot=(0, 1.08, 0), cell=0.028), glasses=part(glasses, pivot=(0, 1.08, 0), cell=0.017, ext=0.75, center=(0, 1.43, -0.25), ao=0.03),
                           arm=part(a, pivot=(0.26, 0.90, -0.08), cell=0.025)),
                rig=rig(eyes=[[0.155, 1.43, -0.352, 0.055, 'eye']], mouth=[0, 1.255, -0.372, 0.10, 'smile', 8], on_head=['glasses'], walk='bob',
                        spots=dict(top=[0, 1.74, -0.02, 1.0], neck=[0, 0.98, -0.30, 1.0, 'body']), height=1.95))


# ── 이웃마다 다른 작은 물건 ──

def trinkets():
    p = {}

    def one(name, f, **kw):
        kw.setdefault('cell', 0.017)
        kw.setdefault('ext', 0.55)
        kw.setdefault('ao', 0.06)
        p[name] = part(f, **kw)
    straw = Field(0.004)
    straw.add(ell((0, 0.02, 0), (0.40, 0.035, 0.40)), '#ddb870', 0)
    straw.add(inter(ell((0, 0.03, 0), (0.22, 0.19, 0.22)), above(0.0), k=0.02), '#ddb870', 0.03)
    straw.paint(torus((0, 0.055, 0), 0.215, 0.03), '#b5483c', 0.008)
    one('straw', straw)
    flower = Field(0.003)
    for i in range(6):
        a = i / 6 * 2 * np.pi
        flower.add(ell((np.cos(a) * 0.075, np.sin(a) * 0.075, 0), (0.058, 0.058, 0.03)), '#fdf6ea', 0.012)
    flower.add(sphere((0, 0, -0.02), 0.045), '#e7a93a', 0.006, 0.003)
    one('flower', flower, cell=0.013, ext=0.3)
    ribbon = Field(0.003)
    ribbon.add(rot(ell((0.11, 0.0, 0), (0.12, 0.075, 0.04)), (0, 0, 14)), '#d2524a', 0, mir=True)
    ribbon.add(sphere((0, 0, -0.015), 0.045), '#a93a34', 0.012, 0.004)
    ribbon.add(rot(cone((0.03, -0.03, 0), (0.10, -0.17, 0), 0.032, 0.03), (0, 0, 0)), '#d2524a', 0.012, mir=True)
    one('ribbon', ribbon, cell=0.013, ext=0.4)
    beanie = Field(0.004)
    beanie.add(inter(ell((0, 0, 0), (0.27, 0.27, 0.27)), above(0.0), k=0.03), '#4f7fb5', 0)
    beanie.add(torus((0, 0.02, 0), 0.245, 0.055), '#e8e2d2', 0.01, 0.005)
    beanie.add(sphere((0, 0.29, 0), 0.075), '#e8e2d2', 0.015, 0.006)
    one('beanie', beanie)
    band = Field(0.002)
    band.add(torus((0, 0, 0), 0.24, 0.032), '#c54b3f', 0)
    band.add(cone((0.0, 0, -0.24), (0.0, 0.05, -0.25), 0.05, 0.03), '#c54b3f', 0.02)
    one('band', band)
    goggles = Field(0.002)
    goggles.add(cyl((0.12, 0, -0.02), 0.095, 0.05, 0.02, axis='z'), '#8a5a35', 0, mir=True)
    goggles.add(cyl((0.12, 0, -0.06), 0.072, 0.025, 0.015, axis='z'), '#9fd0dc', 0.004, 0.002, mir=True)
    goggles.add(cap((-0.05, 0, 0), (0.05, 0, 0), 0.026), '#5f3d25', 0.01, 0.004)
    goggles.add(chain([(0.20, 0, 0.0), (0.34, 0.0, 0.08), (0.42, 0.0, 0.20)], [0.026, 0.026, 0.026]), '#5f3d25', 0.01, 0.004, mir=True)
    one('goggles', goggles)
    crown = Field(0.002)
    for i in range(9):
        a = i / 9 * 2 * np.pi
        crown.add(rot(ell((np.cos(a) * 0.23, 0.04 + 0.02 * (i % 2), np.sin(a) * 0.23), (0.075, 0.05, 0.04)), (0, -np.degrees(a) + 90, 20), (np.cos(a) * 0.23, 0.04, np.sin(a) * 0.23)),
                  ('#6ba055', '#87b968', '#5a8f4b')[i % 3], 0.012)
    for i in range(4):
        a = i / 4 * 2 * np.pi + 0.3
        crown.add(sphere((np.cos(a) * 0.25, 0.085, np.sin(a) * 0.25), 0.045), ('#f5d36b', '#f2a5a0')[i % 2], 0.008, 0.004)
    one('leafcrown', crown)
    shell_ = Field(0.002)
    shell_.add(ell((0, 0, 0), (0.115, 0.10, 0.045)), '#f3c7b6', 0)
    for i in range(5):
        a = np.radians(30 + i * 30)
        shell_.paint(cap((0, -0.08, -0.04), (np.cos(a) * 0.13, np.sin(a) * 0.12, -0.04), 0.008), '#d98e7a', 0.006)
    one('shell', shell_, cell=0.012, ext=0.3)
    star = Field(0.002).add(slab(star2(0.14, 0.075), (0, 0, 0), 0.035, 0.03), '#f0b93b', 0)
    one('star', star, cell=0.013, ext=0.3)
    tophat = Field(0.003)
    tophat.add(cyl((0, 0.02, 0), 0.30, 0.022, 0.015), '#34344a', 0)
    tophat.add(cyl((0, 0.19, 0), 0.185, 0.17, 0.03), '#34344a', 0.015)
    tophat.paint(cyl((0, 0.075, 0), 0.3, 0.032, 0.0), '#c0483e', 0.006)
    one('tophat', tophat)
    book = Field(0.002)
    book.add(box((0, 0.03, 0), (0.19, 0.03, 0.14), 0.012), '#a13c50', 0)
    book.add(box((0.01, 0.03, 0), (0.185, 0.02, 0.125), 0.006), '#fbf3df', 0.0, 0.002)
    book.add(rot(box((0.02, 0.09, 0.0), (0.17, 0.026, 0.13), 0.012), (0, 18, 0)), '#3d6f8f', 0.0, 0.002)
    one('books', book, cell=0.013, ext=0.35)
    lantern = Field(0.002)
    lantern.add(cyl((0, 0, 0), 0.085, 0.09, 0.03), '#ffd978', 0)
    lantern.add(cyl((0, 0.10, 0), 0.10, 0.022, 0.012), '#7a4a2b', 0.004, 0.002)
    lantern.add(cyl((0, -0.10, 0), 0.10, 0.022, 0.012), '#7a4a2b', 0.004, 0.002)
    lantern.add(torus((0, 0.17, 0), 0.06, 0.014, axis='z'), '#7a4a2b', 0.008, 0.003)
    one('lantern', lantern, cell=0.013, ext=0.32)
    parasol = Field(0.002)
    can = minus(inter(ell((0, 0.0, 0), (0.62, 0.34, 0.62)), above(0.05), k=0.01), ell((0, -0.03, 0), (0.60, 0.32, 0.60)), 0.01)
    parasol.add(can, '#e2574c', 0)
    ang = lambda p: np.arctan2(p[:, 0], p[:, 2])
    parasol.paint(lambda p: (np.abs(((ang(p) / (2 * np.pi) * 8) % 1.0) - 0.5) - 0.25) * 0.4, '#fbf1de', 0.01)
    parasol.add(cap((0, 0.38, 0), (0, -0.62, 0), 0.022), '#8a5a35', 0.008, 0.003)
    parasol.add(sphere((0, 0.36, 0), 0.036), '#8a5a35', 0.008, 0.003)
    one('parasol', parasol, cell=0.021, ext=0.8)
    mallet = Field(0.003)
    mallet.add(cap((0, -0.34, 0), (0, 0.24, 0), 0.03), '#9b6a3d', 0)
    mallet.add(cyl((0, 0.28, 0), 0.115, 0.17, 0.05, axis='x'), '#b98a55', 0.012, 0.005)
    mallet.paint(cyl((0.12, 0.28, 0), 0.3, 0.018, 0.0, axis='x'), '#7a5138', 0.006, mir=True)
    one('mallet', mallet, cell=0.018, ext=0.6)
    return dict(parts=p)


MODELS = dict(chief=chief, rabbit=rabbit, dokkaebi=dokkaebi, upside=upside, wanderer=wanderer, swan=swan, beluga=beluga, bean=bean, yeti=yeti,
              potted=potted, bell=bell, shadowfolk=shadowfolk, keeper=keeper, bookworm=bookworm, trinkets=trinkets)
