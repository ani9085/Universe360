"""포장지 무늬 틀을 그린다 → assets/papers/00.png … (src/content/papers.gd 의 차례와 같다)
    python tools/patterns.py            모두 그린다
    python tools/patterns.py sheet 그림.png   한눈에 보는 표도 만든다
빨강 = 둘째 색, 초록 = 셋째 색, 검정 = 바탕. 상하좌우가 이어진다. 모두 직접 그린 것이고 외부 자산은 없다."""
import math
import os
import random
import sys
from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'papers')
SIZE, FINE = 256, 4
W = SIZE * FINE
A, B = (255, 0, 0), (0, 255, 0)


class Sheet:
    """가장자리를 넘은 그림이 맞은편에서 이어지는 종이. 좌표는 0~1"""

    def __init__(self):
        self.image = Image.new('RGB', (W, W))
        self.pen = ImageDraw.Draw(self.image)

    def each(self, points):
        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1):
                moved = [((x + dx) * W, (y + dy) * W) for x, y in points]
                xs, ys = [p[0] for p in moved], [p[1] for p in moved]
                if max(xs) >= -W * .1 and min(xs) <= W * 1.1 and max(ys) >= -W * .1 and min(ys) <= W * 1.1:
                    yield moved

    def shape(self, points, ink):
        for moved in self.each(points):
            self.pen.polygon(moved, fill=ink)

    def line(self, points, wide, ink):
        for moved in self.each(points):
            self.pen.line(moved, fill=ink, width=int(wide * W), joint='curve')
            for x, y in (moved[0], moved[-1]):
                r = wide * W / 2
                self.pen.ellipse((x - r, y - r, x + r, y + r), fill=ink)

    def dot(self, x, y, r, ink, squash=1.0, turn=0.0):
        self.shape(oval(x, y, r, r * squash, turn), ink)

    def ring(self, x, y, r, wide, ink, squash=1.0, turn=0.0, start=0, stop=360):
        points = oval(x, y, r, r * squash, turn, start, stop)
        self.line(points + points[:1] if stop - start >= 360 else points, wide, ink)

    def done(self):
        return self.image.resize((SIZE, SIZE), Image.LANCZOS)


def oval(x, y, a, b, turn=0.0, start=0, stop=360, steps=60):
    t, out = math.radians(turn), []
    for i in range(steps + (stop - start < 360)):
        w = math.radians(start + (stop - start) * i / steps)
        px, py = a * math.cos(w), b * math.sin(w)
        out.append((x + px * math.cos(t) - py * math.sin(t), y + px * math.sin(t) + py * math.cos(t)))
    return out


def star(x, y, r, points=5, deep=.45, turn=0.0):
    out = []
    for i in range(points * 2):
        w = math.radians(turn - 90) + math.pi * i / points
        far = r if i % 2 == 0 else r * deep
        out.append((x + far * math.cos(w), y + far * math.sin(w)))
    return out


def heart(x, y, r, turn=0.0):
    t, out = math.radians(turn), []
    for i in range(48):
        w = math.tau * i / 48
        px = 16 * math.sin(w) ** 3 / 17 * r
        py = -(13 * math.cos(w) - 5 * math.cos(2 * w) - 2 * math.cos(3 * w) - math.cos(4 * w) + 2) / 17 * r
        out.append((x + px * math.cos(t) - py * math.sin(t), y + px * math.sin(t) + py * math.cos(t)))
    return out


def block(x, y, w, h, turn=0.0):
    t = math.radians(turn)
    return [(x + px * math.cos(t) - py * math.sin(t), y + px * math.sin(t) + py * math.cos(t))
            for px, py in ((-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2), (-w / 2, h / 2))]


def wave(y, tall, many, shift=0.0, steps=96):
    return [(i / steps, y + tall * math.sin(math.tau * (many * i / steps + shift))) for i in range(steps + 1)]


def spots(many, gap, seed):
    """서로 떨어진 자리(가장자리도 이어서 잰다)"""
    rng, out = random.Random(seed), []
    for _ in range(9000):
        x, y = rng.random(), rng.random()
        if all(math.hypot(min(abs(x - a), 1 - abs(x - a)), min(abs(y - b), 1 - abs(y - b))) > gap for a, b in out):
            out.append((x, y))
            if len(out) == many:
                break
    return out


HALF = [(.25, .25), (.75, .75)]                # 어긋난 두 자리


def plain(s): pass


def stripes(s):
    for i in range(4):
        s.shape(block(i / 4 + .125, .5, .125, 1.02), A)


def dots(s):
    for i in range(4):
        for j in range(4):
            s.dot((i + .5 * (j % 2)) / 4 + .125, j / 4 + .125, .052, A)


def checks(s):
    for i in range(4):
        for j in range(4):
            if (i + j) % 2 == 0:
                s.shape(block(i / 4 + .125, j / 4 + .125, .25, .25), A)


def stars(s):
    for x, y, r, t in ((.22, .24, .12, 8), (.72, .74, .12, -10), (.72, .22, .062, 20), (.24, .74, .062, -16)):
        s.shape(star(x, y, r, 5, .48, t), A)
    for x, y in ((.47, .03), (.47, .5), (.97, .48), (.98, .97)):
        s.dot(x, y, .016, A)


def hearts(s):
    for x, y, r, t in ((.25, .25, .115, -8), (.75, .75, .115, 8), (.75, .25, .062, 10), (.25, .75, .062, -10)):
        s.shape(heart(x, y, r, t), A)


def flowers(s):
    for x, y, r in ((.25, .25, .066), (.75, .75, .066), (.75, .24, .038), (.25, .76, .038)):
        for i in range(5):
            w = math.tau * i / 5 - math.pi / 2
            s.dot(x + math.cos(w) * r, y + math.sin(w) * r, r * .72, A)
        s.dot(x, y, r * .56, B)


def waves(s):
    for i in range(5):
        s.line(wave((i + .5) / 5, .028, 3, .5 * (i % 2)), .026, A)


def stamps(s):
    for (x, y), ink in zip(((.25, .25), (.75, .25), (.25, .75), (.75, .75)), (A, B, B, A)):
        s.shape(block(x, y, .30, .36), ink)
        for i in range(6):                             # 톱니
            for px, py in ((x - .15 + .06 * i, y - .18), (x - .15 + .06 * i, y + .18)):
                s.dot(px, py, .017, (0, 0, 0))
        for i in range(7):
            for px, py in ((x - .15, y - .18 + .06 * i), (x + .15, y - .18 + .06 * i)):
                s.dot(px, py, .017, (0, 0, 0))
        s.shape(block(x, y, .20, .26), (0, 0, 0))
        s.shape(star(x, y, .075, 5, .5) if ink == A else heart(x, y, .072), ink)


def planks(s):
    rng = random.Random(4)
    for i in range(4):
        y = i / 4
        s.line([(0, y), (1, y)], .012, A)
        s.line([((i * .37 + .16) % 1, y), ((i * .37 + .16) % 1, y + .25)], .011, A)
        for j in range(3):                             # 나뭇결
            a, b = rng.random(), y + .06 + .065 * j
            s.line([(a + t / 8 * .34, b + .008 * math.sin(t)) for t in range(9)], .0045, (130, 0, 0))


def tiles(s):
    for i in range(4):
        s.line([(i / 4, 0), (i / 4, 1)], .013, A)
        s.line([(0, i / 4), (1, i / 4)], .013, A)
        for j in range(4):
            if (i + j) % 2:
                s.shape(block(i / 4 + .125, j / 4 + .125, .07, .07, 45), (120, 0, 0))


def letters(s):
    for x, y, t in ((.25, .27, -9), (.76, .75, 11)):
        s.shape(block(x, y, .34, .23, t), A)
        c, n = math.cos(math.radians(t)), math.sin(math.radians(t))
        at = lambda u, v: (x + u * c - v * n, y + u * n + v * c)
        s.line([at(-.155, -.098), at(0, .02), at(.155, -.098)], .016, (0, 0, 0))
        s.dot(*at(0, .022), .034, B)
    for x, y, ink in ((.74, .18, B), (.27, .80, B), (.76, .40, A), (.05, .56, A)):
        s.shape(star(x, y, .040, 5, .5, 12), ink)


def craters(s):
    for x, y, r in ((.23, .27, .15), (.70, .66, .19), (.66, .16, .085), (.20, .74, .095), (.40, .52, .05), (.92, .36, .06), (.44, .93, .055), (.93, .92, .05)):
        s.dot(x, y, r, A)
        s.dot(x + r * .16, y + r * .16, r * .78, B)
        s.ring(x, y, r, .012, A)


def dunes(s):
    for i in range(6):
        y = (i + .5) / 6
        line = wave(y, .030, 2, .31 * i)
        s.shape(line + [(1, y + .052), (0, y + .052)], A if i % 2 else B)
    for i, (x, y) in enumerate(spots(9, .2, 5)):
        s.dot(x, y, .011, (0, 0, 0))


def backclock(s):
    for x, y in HALF:                                  # 시계 숫자가 거꾸로 도는 시계
        s.dot(x, y, .185, A)
        s.dot(x, y, .150, (0, 0, 0))
        for i in range(12):
            w = math.tau * i / 12
            s.dot(x + .120 * math.cos(w), y + .120 * math.sin(w), .015 if i % 3 == 0 else .008, A)
        s.line([(x, y), (x - .062, y - .056)], .020, B)
        s.line([(x, y), (x + .012, y - .096)], .014, B)
        s.dot(x, y, .018, B)
    for x, y in ((.75, .25), (.25, .75)):              # 해가 도는 쪽을 뒤집은 화살
        s.ring(x, y, .085, .020, B, start=-60, stop=200)
        w = math.radians(-60)
        tip = (x + .085 * math.cos(w), y + .085 * math.sin(w))
        s.shape([(tip[0] - .052, tip[1] - .012), (tip[0] + .016, tip[1] - .046), (tip[0] + .018, tip[1] + .038)], B)


def sunshade(s):
    for x, y in HALF:                                  # 반은 볕, 반은 그늘
        for i in range(12):
            w = math.tau * i / 12
            s.line([(x + .150 * math.cos(w), y + .150 * math.sin(w)), (x + .192 * math.cos(w), y + .192 * math.sin(w))], .018, B)
        s.dot(x, y, .122, B)
    for x, y in ((.75, .25), (.25, .75)):
        s.dot(x, y, .115, A)
        s.shape(oval(x, y, .088, .088, 0, -90, 90), (0, 0, 0))


def bands(s):
    for y, h, ink, k in ((.10, .085, A, 1), (.31, .055, B, 2), (.52, .11, A, 1), (.76, .06, B, 2), (.91, .03, A, 3)):
        top, low = wave(y - h / 2, .016, k, .2), wave(y + h / 2, .020, k, .62)
        s.shape(top + low[::-1], ink)
    s.dot(.66, .53, .088, B, .60)                      # 큰 점
    s.dot(.66, .53, .056, (0, 0, 0), .56)


def volcano(s):
    for x, y in ((.26, .36), (.76, .86)):
        s.shape([(x - .17, y), (x - .055, y - .155), (x + .055, y - .155), (x + .17, y)], A)
        s.shape([(x - .050, y - .155), (x + .050, y - .155), (x + .026, y - .098), (x, y - .066), (x - .024, y - .104)], B)
        for i, w in enumerate((-155, -122, -90, -58, -25)):   # 우산처럼 솟는 기둥
            u = math.radians(w)
            s.line([(x + .012 * math.cos(u), y - .175), (x + .072 * math.cos(u), y - .200 + .066 * math.sin(u))], .017, B)
            s.dot(x + .108 * math.cos(u), y - .190 + .092 * math.sin(u), .014, B)
    for x, y in ((.76, .30), (.26, .80), (.52, .10), (.02, .58), (.50, .60)):
        s.dot(x, y, .030, A)
        s.dot(x, y, .014, B)


def cracks(s):
    rng = random.Random(11)
    for k in range(5):                                 # 길게 휘어 건너는 금
        x = k / 5 + .06
        lean, bow = rng.choice((-1, 1)), rng.uniform(.03, .07)
        line = [(x + lean * t / 20 + bow * math.sin(math.tau * t / 20), t / 20) for t in range(21)]
        s.line(line, .020, B if k % 2 else A)
        s.line([(px + .024, py) for px, py in line], .006, A)
    for x, y in spots(12, .16, 3):
        w = rng.uniform(0, math.pi)
        s.line([(x, y), (x + .075 * math.cos(w), y + .075 * math.sin(w))], .008, A)


def rings(s):
    for x, y, r, t in ((.25, .27, .088, -20), (.75, .77, .088, 18)):
        for a, wide, ink in ((.200, .022, B), (.158, .014, A)):
            s.ring(x, y, a, wide, ink, .34, t)
        s.dot(x, y, r, A)
        s.ring(x, y, .200, .022, B, .34, t, 12, 168)
        s.ring(x, y, .158, .014, (0, 0, 0), .34, t, 20, 160)
    for x, y, r in ((.75, .24, .030), (.25, .76, .030), (.50, .50, .018), (.98, .5, .018), (.52, .98, .018)):
        s.dot(x, y, r, B if r > .02 else A)


def rain(s):
    for i, (x, y) in enumerate(spots(15, .19, 8)):     # 크고 느린 메탄 방울
        r, ink = (.040, A) if i % 3 else (.052, B)
        drop = oval(x, y, r, r, 0, 20, 160, 24)
        s.shape([(x, y - r * 2.1), (x + r * .55, y - r * .95)] + oval(x, y, r, r, 0, -25, 205, 30) + [(x - r * .55, y - r * .95)], ink)
        s.dot(x - r * .32, y + r * .1, r * .20, (0, 0, 0))


def lying(s):
    for x, y in HALF:                                  # 누워 구르는 행성. 고리가 서 있다
        s.ring(x, y, .185, .018, B, .26, 82)
        s.dot(x, y, .105, A)
        s.ring(x, y, .185, .018, B, .26, 82, 188, 352)
        s.line([(x - .155, y + .020), (x - .125, y + .016)], .016, A)
        s.line([(x + .125, y - .016), (x + .155, y - .020)], .016, A)
    for x, y in ((.75, .25), (.25, .75)):              # 졸음
        for k, (dx, dy, r) in enumerate(((-.050, .050, .030), (.012, -.004, .040), (.085, -.075, .052))):
            u, v = x + dx, y + dy
            s.line([(u - r * .7, v - r * .7), (u + r * .7, v - r * .7), (u - r * .7, v + r * .7), (u + r * .7, v + r * .7)], .013, B)


def winds(s):
    for x, y, flip in ((.20, .20, 1), (.68, .45, -1), (.24, .70, 1), (.74, .94, -1)):
        r = .070
        curl = [(x + flip * (.13 + r * (1 - t / 26) * math.cos(math.tau * t / 24 - math.pi / 2)), y - r + .0 + r * (1 - t / 26) * -math.sin(math.tau * t / 24 - math.pi / 2)) for t in range(21)]
        s.line([(x - flip * .24, y), (x, y)] + curl[::1], .022, A if flip > 0 else B)
        s.line([(x - flip * .16, y + .050), (x + flip * .10, y + .050)], .014, B if flip > 0 else A)


def pluto(s):
    for x, y, t in ((.26, .27, -14), (.76, .77, 12)):
        s.dot(x, y, .185, B)
        s.shape(heart(x + .020, y + .030, .115, t), (0, 0, 0))
        s.shape(heart(x + .020, y + .030, .088, t), A)
    for x, y in ((.76, .25), (.26, .77)):              # 얼음 결정
        for i in range(3):
            w = math.pi * i / 3 + .2
            c, n = math.cos(w), math.sin(w)
            s.line([(x - .075 * c, y - .075 * n), (x + .075 * c, y + .075 * n)], .014, A)
            for side in (-1, 1):
                s.dot(x + side * .075 * c, y + side * .075 * n, .014, A)


def parasols(s):
    for x, y, t in ((.27, .24, -16), (.75, .72, 14)):
        c, n = math.cos(math.radians(t)), math.sin(math.radians(t))
        at = lambda u, v: (x + u * c - v * n, y + u * n + v * c)
        s.line([at(0, 0), at(0, .175), at(.030, .200), at(.055, .175)], .015, A)
        for i in range(6):
            a, b = 180 + 30 * i, 210 + 30 * i
            piece = [at(.165 * math.cos(math.radians(w)), .165 * math.sin(math.radians(w)) * .92) for w in range(a, b + 1, 5)]
            s.shape([at(0, -.012)] + piece, B if i % 2 else A)
    for x, y in ((.78, .22), (.24, .76)):
        s.shape([(x, y + .062), (x - .055, y - .012), (x - .02, y - .062), (x, y - .028), (x + .02, y - .062), (x + .055, y - .012)], A)


def seven(s):
    for dx, dy in ((0, 0), (.5, .5)):                  # 일곱 행성이 한 줄로
        for i, r in enumerate((.030, .030, .020, .025, .029, .032, .020)):
            x = dx + .035 + i * .070 + .0
            s.dot(x, dy + .22 + .020 * math.sin(i * .9), r, A if i % 2 else (B if i == 0 else A))
        s.ring(dx + .245, dy + .22, .245, .006, A, .30)
    for x, y in ((.75, .22), (.25, .72)):
        s.dot(x, y, .066, B)
        for i in range(8):
            w = math.tau * i / 8
            s.dot(x + .098 * math.cos(w), y + .098 * math.sin(w), .010, B)


def shadows(s):
    for x, y in ((.25, .30), (.75, .80)):              # 해가 둘이라 그림자도 둘
        s.shape(oval(x - .095, y + .092, .105, .030, 28), A)
        s.shape(oval(x + .095, y + .092, .105, .030, -28), B)
        s.shape(block(x, y + .040, .052, .110), A)
        s.dot(x, y - .045, .074, A)
    for x, y, r, ink in ((.70, .20, .062, B), (.81, .27, .040, A), (.20, .70, .062, B), (.31, .77, .040, A)):
        s.dot(x, y, r, ink)


def sirius(s):
    for x, y in HALF:                                  # 큰 별과 작은 별
        s.shape(star(x, y, .185, 4, .24), B)
        s.shape(star(x, y, .095, 4, .42, 45), A)
        s.dot(x + .150, y + .105, .026, A)
        s.ring(x, y, .185, .005, A, .72, 20)
    for x, y, r in ((.75, .22, .040), (.22, .76, .040), (.62, .36, .022), (.40, .62, .022), (.90, .12, .020), (.10, .90, .020)):
        s.shape(star(x, y, r, 4, .32), A)


def radio(s):
    for x, y, t in ((.24, .32, -35), (.74, .82, -145)):
        for i, r in enumerate((.075, .125, .175)):
            s.ring(x, y, r, .021, B if i % 2 else A, 1, t, -48, 48)
        s.dot(x, y, .030, A)
        u = math.radians(t + 180)
        s.line([(x, y), (x + .075 * math.cos(u), y + .075 * math.sin(u))], .018, A)
    for y in (.06, .56):
        s.line([(i / 60, y + .020 * math.sin(math.tau * i / 60 * 6) * abs(math.sin(math.pi * i / 60 * 2))) for i in range(61)], .009, B)


def magpies(s):
    for x, y, f in ((.18, .24, 1), (.62, .24, 1), (.40, .74, -1), (.84, .74, -1)):
        s.shape(oval(x, y, .088, .042, -14 * f), B)              # 몸
        s.dot(x + .088 * f, y - .036, .036, B)
        s.shape([(x + .116 * f, y - .046), (x + .158 * f, y - .030), (x + .116 * f, y - .022)], A)
        s.shape([(x - .060 * f, y - .004), (x - .175 * f, y + .048), (x - .158 * f, y + .068), (x - .040 * f, y + .030)], B)
        s.shape(oval(x + .012 * f, y + .018, .046, .022, -14 * f), (0, 0, 0))   # 흰 배
        s.shape([(x - .010 * f, y - .010), (x - .092 * f, y - .096), (x + .046 * f, y - .024)], A)
    for x, y in ((.40, .26), (.85, .27), (.18, .76), (.62, .76), (.10, .02), (.52, .50), (.95, .50), (.55, .01)):
        s.shape(star(x, y, .024, 4, .4), A)


def loom(s):
    n = 8
    for i in range(n):                                 # 날줄과 씨줄이 엇갈린다
        for j in range(n):
            x, y = (i + .5) / n, (j + .5) / n
            if (i + j) % 2:
                s.shape(block(x, y, .92 / n, .55 / n), A if j % 4 else B)
            else:
                s.shape(block(x, y, .55 / n, .92 / n), (150, 0, 0) if i % 4 else (0, 170, 0))


def pleiades(s):
    group = [(.30, .30, .058), (.44, .22, .046), (.42, .38, .040), (.20, .22, .044), (.17, .36, .036), (.33, .46, .034), (.55, .33, .032)]
    for x, y, r in group:
        s.dot(x, y, r * 1.55, A)
    for x, y, r in group:
        s.shape(star(x, y, r, 4, .36), B)
    for x, y, r in group[:5]:
        u, v = 1.10 - x, 1.08 - y
        s.dot(u, v, r * .95, A)
        s.shape(star(u, v, r * .62, 4, .36), B)


def compass(s):
    for x, y in HALF:
        s.ring(x, y, .182, .014, A)
        s.shape(star(x, y, .115, 4, .30, 45), A)
        s.shape(star(x, y, .165, 4, .20), A)
        s.shape([(x - .036, y), (x, y - .168), (x + .036, y)], B)
        s.dot(x, y, .018, (0, 0, 0))
    for x, y in ((.75, .25), (.25, .75)):
        s.shape(star(x, y, .070, 5, .48), B)
        s.dot(x, y + .110, .010, A)
        s.dot(x, y - .110, .010, A)


def puffy(s):
    for x, y, r in ((.28, .30, .205), (.77, .78, .165), (.80, .22, .085), (.22, .80, .075)):   # 부풀었다 줄었다
        s.dot(x, y, r, A)
        s.dot(x, y, r * .74, B)
        s.dot(x + r * .16, y - r * .14, r * .40, (0, 0, 0))
    for x, y in ((.53, .07), (.54, .53), (.02, .55), (.50, .90)):
        s.dot(x, y, .018, A)


def beam(s):
    for x, y in ((.25, .34), (.75, .84)):
        for side in (-1, 1):
            s.shape([(x + side * .020, y - .135), (x + side * .235, y - .205), (x + side * .235, y - .075)], B)
        s.shape([(x - .034, y - .100), (x + .034, y - .100), (x + .058, y + .115), (x - .058, y + .115)], A)
        s.shape(block(x, y - .132, .060, .050), B)
        s.shape([(x - .046, y - .158), (x + .046, y - .158), (x, y - .205)], A)
        s.shape(block(x, y + .010, .092, .034), (0, 0, 0))
    for y in (.02, .52):
        s.line(wave(y, .016, 5), .012, A)


def spiral(s):
    for x, y, flip in ((.26, .26, 1), (.76, .76, -1)):
        for arm in (0, math.pi):
            points = []
            for i in range(40):
                w = i / 39 * math.tau * .82
                r = .030 + .165 * i / 39
                points.append((x + r * math.cos(w * flip + arm), y + r * .78 * math.sin(w * flip + arm)))
            for i in range(39):
                s.line(points[i:i + 2], .040 * (1 - i / 46), A)
            for i in range(9, 39, 7):
                s.dot(points[i][0], points[i][1], .009, B)
        s.dot(x, y, .048, B, .82)
    for x, y, r in ((.76, .24, .040), (.26, .76, .040), (.52, .52, .020), (.02, .02, .020)):
        s.shape(star(x, y, r, 4, .32), B)


ORDER = [plain, stripes, dots, checks, stars, hearts, flowers, waves, stamps, planks, tiles,
         letters, craters, dunes, backclock, sunshade, bands, volcano, cracks, rings, rain, lying, winds, pluto, parasols, seven,
         shadows, sirius, radio, magpies, loom, pleiades, compass, puffy, beam, spiral]

if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    made = []
    for number, draw in enumerate(ORDER):
        sheet = Sheet()
        draw(sheet)
        made.append(sheet.done())
        made[-1].quantize(48, dither=Image.Dither.NONE).save(os.path.join(OUT, '%02d.png' % number), optimize=True)
    if len(sys.argv) > 2 and sys.argv[1] == 'sheet':
        wide = 9
        table = Image.new('RGB', (wide * 200, -(-len(made) // wide) * 200))
        for number, image in enumerate(made):
            two = Image.new('RGB', (512, 512))
            for at in ((0, 0), (256, 0), (0, 256), (256, 256)):
                two.paste(image, at)
            table.paste(two.resize((192, 192), Image.LANCZOS), (number % wide * 200 + 4, number // wide * 200 + 4))
        table.save(sys.argv[2])
    print(len(made), '장', sum(os.path.getsize(os.path.join(OUT, f)) for f in os.listdir(OUT) if f.endswith('.png')) // 1024, 'KB')
