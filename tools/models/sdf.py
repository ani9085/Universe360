"""점토 모형을 도형식(SDF)으로 빚어 메시로 뽑는 작은 엔진. numpy 만 쓴다.

Field 에 도형을 차례로 붙이고(add) 파고(cut) 칠한다(paint). 붙는 자리는 k 만큼 부드럽게 이어지고,
surface nets 로 뽑은 뒤 꼭짓점을 실제 표면으로 옮기고, 오목한 곳의 그늘(AO)을 함께 굽는다.
단위는 모형 단위이고 앞은 -Z, 위는 +Y 다(Godot 과 같다).
"""
import numpy as np

F = np.float32


def rgb(value):
    """'#rrggbb' → 0~1 sRGB. 배열이면 그대로."""
    if isinstance(value, str):
        value = value.lstrip('#')
        return np.array([int(value[i:i + 2], 16) / 255.0 for i in (0, 2, 4)], F)
    return np.asarray(value, F)


def mixc(a, b, t):
    return rgb(a) * (1 - t) + rgb(b) * t


def V(*a):
    return np.array(a, F)


def length(q):
    return np.sqrt(np.einsum('ij,ij->i', q, q))


# ── 도형 ──

def sphere(c, r):
    c = V(*c)
    return lambda p: length(p - c) - r


def ell(c, r):
    c, r = V(*c), V(*r)

    def f(p):
        q = p - c
        k0 = length(q / r)
        k1 = length(q / (r * r)) + 1e-9
        return k0 * (k0 - 1.0) / k1
    return f


def cone(a, b, ra, rb):
    """두 공을 잇는 둥근 뿔(팔·다리·귀에 두루 쓴다)."""
    a, b = V(*a), V(*b)
    ba = b - a
    l2 = float(ba @ ba) + 1e-9
    rr = ra - rb
    a2 = l2 - rr * rr
    il2 = 1.0 / l2

    def f(p):
        pa = p - a
        y = pa @ ba
        z = y - l2
        q = pa * l2 - y[:, None] * ba
        x2 = np.einsum('ij,ij->i', q, q)
        y2, z2 = y * y * l2, z * z * l2
        k = np.sign(rr) * rr * rr * x2
        out = (np.sqrt(np.maximum(x2 * a2 * il2, 0)) + y * rr) * il2 - ra
        m1 = np.sign(z) * a2 * z2 > k
        m2 = (~m1) & (np.sign(y) * a2 * y2 < k)
        out[m1] = np.sqrt(np.maximum(x2[m1] + z2[m1], 0)) * il2 - rb
        out[m2] = np.sqrt(np.maximum(x2[m2] + y2[m2], 0)) * il2 - ra
        return out
    return f


def cap(a, b, r):
    return cone(a, b, r, r * 0.9999)


def chain(points, radii):
    """점을 차례로 잇는 관(꼬리·손잡이·줄기)."""
    parts = [cone(points[i], points[i + 1], radii[i], radii[i + 1] * 0.9999 if radii[i] == radii[i + 1] else radii[i + 1])
             for i in range(len(points) - 1)]
    return union(*parts, k=min(radii) * 0.4)


def box(c, h, r=0.05):
    c, h = V(*c), V(*h)

    def f(p):
        q = np.abs(p - c) - h + r
        return length(np.maximum(q, 0)) + np.minimum(q.max(axis=1), 0) - r
    return f


AX = {'x': (0, 1, 2), 'y': (1, 0, 2), 'z': (2, 0, 1)}


def cyl(c, r, h, rd=0.04, axis='y', r2=None):
    """원기둥(반지름 r, 반높이 h). r2 를 주면 위로 갈수록 좁거나 넓어진다."""
    c = V(*c)
    i, j, k = AX[axis]
    top = r if r2 is None else r2

    def f(p):
        q = p - c
        t = np.clip(q[:, i] / (2 * h) + 0.5, 0, 1)
        rad = r + (top - r) * t
        dx = np.sqrt(q[:, j] ** 2 + q[:, k] ** 2) - rad + rd
        dy = np.abs(q[:, i]) - h + rd
        out = np.minimum(np.maximum(dx, dy), 0) + np.sqrt(np.maximum(dx, 0) ** 2 + np.maximum(dy, 0) ** 2) - rd
        return out * (1.0 if r2 is None else 0.9)
    return f


def torus(c, R, r, axis='y', sq=(1, 1)):
    c = V(*c)
    i, j, k = AX[axis]

    def f(p):
        q = p - c
        a = np.sqrt((q[:, j] / sq[0]) ** 2 + (q[:, k] / sq[1]) ** 2) - R
        return (np.sqrt(a * a + q[:, i] ** 2) - r) * min(sq[0], sq[1], 1.0)
    return f


def poly2(points):
    v = np.array(points, F)

    def f(x, y):
        p = np.stack([x, y], 1)
        d = np.einsum('ij,ij->i', p - v[0], p - v[0])
        s = np.ones(len(p), F)
        n = len(v)
        j = n - 1
        for i in range(n):
            e = v[j] - v[i]
            w = p - v[i]
            b = w - e * np.clip((w @ e) / (e @ e), 0, 1)[:, None]
            d = np.minimum(d, np.einsum('ij,ij->i', b, b))
            c1 = p[:, 1] >= v[i][1]
            c2 = p[:, 1] < v[j][1]
            c3 = e[0] * w[:, 1] > e[1] * w[:, 0]
            flip = (c1 & c2 & c3) | (~c1 & ~c2 & ~c3)
            s[flip] *= -1
            j = i
        return s * np.sqrt(d)
    return f


def slab(shape2, c, depth, rd=0.03, axis='z', grow=0.0):
    """평면 도형(shape2(x, y))을 두께 depth 로 밀어낸다. axis='z' 면 앞을 보는 판."""
    c = V(*c)

    def f(p):
        q = p - c
        if axis == 'z':
            u, v, w = q[:, 0], q[:, 1], q[:, 2]
        elif axis == 'y':
            u, v, w = q[:, 0], -q[:, 2], q[:, 1]
        else:
            u, v, w = q[:, 2], q[:, 1], q[:, 0]
        a = shape2(u, v) - grow + rd
        b = np.abs(w) - depth + rd
        return np.minimum(np.maximum(a, b), 0) + np.sqrt(np.maximum(a, 0) ** 2 + np.maximum(b, 0) ** 2) - rd
    return f


def star2(R, r, n=5, turn=0.0):
    pts = []
    for i in range(n * 2):
        a = np.pi / 2 + np.pi * i / n + turn
        q = R if i % 2 == 0 else r
        pts.append((q * np.cos(a), q * np.sin(a)))
    return poly2(pts)


def heart2(s):
    t = np.linspace(0, 2 * np.pi, 40, endpoint=False)
    x = 16 * np.sin(t) ** 3
    y = 13 * np.cos(t) - 5 * np.cos(2 * t) - 2 * np.cos(3 * t) - np.cos(4 * t)
    return poly2(list(zip(x * s / 17.0, (y + 2.5) * s / 17.0)))


def circle2(r):
    return lambda x, y: np.sqrt(x * x + y * y) - r


def rev(profile, c=(0, 0, 0), rd=0.02):
    """(반지름, 높이) 옆모습을 한 바퀴 돌린 것(종·병·등대)."""
    pts = [(0.0, profile[0][1])] + list(profile) + [(0.0, profile[-1][1])]
    mirrored = pts + [(-x, y) for x, y in reversed(profile)]
    shape = poly2([q for i, q in enumerate(mirrored) if i == 0 or q != mirrored[i - 1]])
    c = V(*c)

    def f(p):
        q = p - c
        return shape(np.sqrt(q[:, 0] ** 2 + q[:, 2] ** 2), q[:, 1]) - rd
    return f


# ── 도형 고치기 ──

def rotm(deg):
    x, y, z = np.radians(deg)
    cx, sx, cy, sy, cz, sz = np.cos(x), np.sin(x), np.cos(y), np.sin(y), np.cos(z), np.sin(z)
    rx = np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]])
    ry = np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]])
    rz = np.array([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]])
    return (ry @ rx @ rz).astype(F)


def rot(shape, deg, at=(0, 0, 0)):
    m, at = rotm(deg), V(*at)
    return lambda p: shape((p - at) @ m + at)


def move(shape, by):
    by = V(*by)
    return lambda p: shape(p - by)


def scale(shape, s):
    return lambda p: shape(p / s) * s


def smin(a, b, k):
    if k <= 0:
        return np.minimum(a, b)
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)


def union(*shapes, k=0.0):
    def f(p):
        d = shapes[0](p)
        for s in shapes[1:]:
            d = smin(d, s(p), k)
        return d
    return f


def inter(*shapes, k=0.0):
    def f(p):
        d = -shapes[0](p)
        for s in shapes[1:]:
            d = smin(d, -s(p), k)
        return -d
    return f


def minus(a, b, k=0.0):
    return lambda p: -smin(-a(p), b(p), k)


def shell(shape, t):
    return lambda p: np.abs(shape(p)) - t


def mirror(shape):
    def f(p):
        q = p.copy()
        q[:, 0] = np.abs(q[:, 0])
        return shape(q)
    return f


def ring(shape, n, start=0.0):
    """세로축 둘레에 n 번 되풀이한다(+Z 가 아닌 +X 쪽에 놓은 도형 하나)."""
    step = 2 * np.pi / n

    def f(p):
        a = np.arctan2(p[:, 2], p[:, 0]) - start
        a = (a + step / 2) % step - step / 2
        r = np.sqrt(p[:, 0] ** 2 + p[:, 2] ** 2)
        q = np.stack([r * np.cos(a), p[:, 1], r * np.sin(a)], 1).astype(F)
        return shape(q)
    return f


def below(y):
    return lambda p: p[:, 1] - y


def above(y):
    return lambda p: y - p[:, 1]


def side(axis, value, sign=1):
    i = 'xyz'.index(axis)
    return lambda p: (p[:, i] - value) * sign


def wobble(p, f, seed=0.0):
    x, y, z = p[:, 0] * f, p[:, 1] * f, p[:, 2] * f
    return (np.sin(x * 1.0 + 1.7 * np.sin(y * 0.9 + seed) + seed) * np.cos(z * 1.1 - 1.3 * np.sin(x * 0.7 - seed))
            + 0.5 * np.sin(y * 1.9 + z * 1.3 + 2.1 * seed)) / 1.5


def bump(shape, amp, freq, seed=0.0):
    return lambda p: shape(p) + amp * wobble(p, freq, seed)


# ── 점토 덩어리 ──

class Field:
    def __init__(self, hand=0.006):
        self.ops = []
        self.hand = hand

    def add(self, shape, color, k=0.06, kc=None, mir=False):
        """붙인다. k 는 이음매의 부드러움, kc 는 색이 섞이는 폭."""
        self.ops.append(('add', mirror(shape) if mir else shape, rgb(color) if not callable(color) else color, k,
                         k * 0.35 if kc is None else kc))
        return self

    def cut(self, shape, k=0.03, color=None, mir=False):
        self.ops.append(('cut', mirror(shape) if mir else shape, None if color is None else rgb(color), k, k))
        return self

    def paint(self, shape, color, soft=0.012, amount=1.0, mir=False):
        self.ops.append(('paint', mirror(shape) if mir else shape, rgb(color), soft, amount))
        return self

    def fade(self, color, y0, y1, amount=1.0):
        """y0 → y1 로 갈수록 color 로 물든다."""
        self.ops.append(('fade', None, rgb(color), (y0, y1), amount))
        return self

    def speck(self, color, freq, level, amount=0.6, seed=1.0):
        self.ops.append(('speck', None, rgb(color), (freq, level, seed), amount))
        return self

    def dist(self, p):
        d = None
        for op, shape, _c, k, _x in self.ops:
            if op == 'add':
                e = shape(p)
                d = e if d is None else smin(d, e, k)
            elif op == 'cut':
                d = -smin(-d, shape(p), k)
        return d + self.hand * wobble(p, 2.7, 0.4) if self.hand else d

    def color(self, p):
        d = None
        c = np.zeros((len(p), 3), F)
        for op, shape, col, k, x in self.ops:
            if op == 'add':
                e = shape(p)
                paint = col(p) if callable(col) else col
                if d is None:
                    d, c = e, np.broadcast_to(paint, c.shape).copy()
                else:
                    h = np.clip(0.5 + 0.5 * (d - e) / max(x, 1e-4), 0, 1)[:, None]
                    c = c * (1 - h) + paint * h
                    d = smin(d, e, k)
            elif op == 'cut':
                e = shape(p)
                if col is not None:
                    h = np.clip(0.5 - 0.5 * (e - 0.01) / 0.012, 0, 1)[:, None]
                    c = c * (1 - h) + col * h
                d = -smin(-d, e, k)
            elif op == 'paint':
                h = (np.clip(0.5 - 0.5 * shape(p) / k, 0, 1) * x)[:, None]
                c = c * (1 - h) + col * h
            elif op == 'fade':
                t = np.clip((p[:, 1] - k[0]) / (k[1] - k[0]), 0, 1)
                h = (t * t * (3 - 2 * t) * x)[:, None]
                c = c * (1 - h) + col * h
            elif op == 'speck':
                h = (np.clip((wobble(p, k[0], k[2]) - k[1]) / 0.08, 0, 1) * x)[:, None]
                c = c * (1 - h) + col * h
        return np.clip(c, 0, 1)


# ── 메시 뽑기 ──

CORNERS = np.array([(i, j, k) for i in (0, 1) for j in (0, 1) for k in (0, 1)], np.int64)
EDGES = [(a, b) for a in range(8) for b in range(a + 1, 8) if np.abs(CORNERS[a] - CORNERS[b]).sum() == 1]
BLOCK = 8


def _dist(field, p, chunk=400000):
    if len(p) <= chunk:
        return field.dist(p).astype(F)
    return np.concatenate([field.dist(p[i:i + chunk]).astype(F) for i in range(0, len(p), chunk)])


def thin(cells, verts, nrm, col, tris, levels=3):
    """평평하고 색이 고른 자리의 꼭짓점을 2×2×2, 4×4×4 … 덩어리로 합친다. 모서리와 색 경계는 그대로 남는다."""
    n = len(verts)
    rep = np.arange(n)
    ok = np.ones(n, bool)
    pos, nor, c4 = verts.copy(), nrm.copy(), col.copy()
    for level in range(1, levels + 1):
        b = cells >> level
        key = b[:, 0].astype(np.int64) * 4000000 + b[:, 1] * 2000 + b[:, 2]
        _, g = np.unique(key, return_inverse=True)
        m = g.max() + 1
        cnt = np.bincount(g, minlength=m)
        mean_n = np.stack([np.bincount(g, nrm[:, i], m) for i in range(3)], 1) / cnt[:, None]
        spread = 1.0 - length(mean_n)
        good = (spread < 0.0075) & (np.bincount(g, ~ok, m) == 0) & (cnt > 1)
        for i in range(4):
            hi = np.full(m, -1.0)
            lo = np.full(m, 2.0)
            np.maximum.at(hi, g, col[:, i])
            np.minimum.at(lo, g, col[:, i])
            good &= (hi - lo) < (0.045 if i < 3 else 0.10)
        pick = good[g]
        if not pick.any():
            break
        first = np.full(m, n, np.int64)
        np.minimum.at(first, g, np.arange(n))
        rep = np.where(pick, first[g], rep)
        mean_p = np.stack([np.bincount(g, verts[:, i], m) for i in range(3)], 1) / cnt[:, None]
        mean_c = np.stack([np.bincount(g, col[:, i], m) for i in range(4)], 1) / cnt[:, None]
        idx = first[good]
        pos[idx] = mean_p[good]
        nor[idx] = mean_n[good] / length(mean_n[good])[:, None]
        c4[idx] = mean_c[good]
        ok = pick
    t = rep[tris]
    t = t[(t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 0] != t[:, 2])]
    used, inv = np.unique(t.reshape(-1), return_inverse=True)
    return pos[used], nor[used], c4[used], inv.reshape(-1, 3)


def mesh(field, cell, ext=2.6, ao=0.22, ground=None, center=(0, 0, 0)):
    """(꼭짓점, 노멀, 색+그늘, 삼각형)을 돌려준다. ext 는 찾아볼 범위의 반지름, ground 는 바닥 높이(그늘용)."""
    center = V(*center)
    n = 44
    axis = np.linspace(-ext, ext, n, dtype=F)
    g = np.stack(np.meshgrid(axis, axis, axis, indexing='ij'), -1).reshape(-1, 3) + center
    d = _dist(field, g)
    near = g[d < (axis[1] - axis[0]) * 1.1]
    if len(near) == 0:
        raise ValueError('빈 모형')
    lo = near.min(0) - (axis[1] - axis[0]) - cell * 2
    hi = near.max(0) + (axis[1] - axis[0]) + cell * 2
    blocks = np.maximum(np.ceil((hi - lo) / (cell * BLOCK)).astype(int), 1)
    dims = blocks * BLOCK + 1
    # 표면 근처의 덩어리만 촘촘히 셈한다
    bi = np.stack(np.meshgrid(*[np.arange(b) for b in blocks], indexing='ij'), -1).reshape(-1, 3)
    mid = lo + (bi + 0.5) * (cell * BLOCK)
    dm = _dist(field, mid.astype(F))
    reach = cell * BLOCK * 0.87 * 1.9
    active = np.abs(dm) < reach
    D = np.empty(dims, F)
    D[:] = 1.0
    coarse = np.where(dm < 0, -1.0, 1.0).reshape(blocks)
    D[:-1, :-1, :-1] = np.repeat(np.repeat(np.repeat(coarse, BLOCK, 0), BLOCK, 1), BLOCK, 2)
    local = np.stack(np.meshgrid(*[np.arange(BLOCK + 1)] * 3, indexing='ij'), -1).reshape(-1, 3)
    idx = (bi[active][:, None, :] * BLOCK + local[None]).reshape(-1, 3)
    key = np.unique(idx[:, 0] * (dims[1] * dims[2]) + idx[:, 1] * dims[2] + idx[:, 2])
    gi = np.stack([key // (dims[1] * dims[2]), (key // dims[2]) % dims[1], key % dims[2]], 1)
    D.reshape(-1)[key] = _dist(field, (lo + gi * cell).astype(F))

    S = D < 0
    count = sum(S[i:dims[0] - 1 + i, j:dims[1] - 1 + j, k:dims[2] - 1 + k].astype(np.int8) for i, j, k in CORNERS)
    cells = np.argwhere((count > 0) & (count < 8))
    vals = np.stack([D[cells[:, 0] + i, cells[:, 1] + j, cells[:, 2] + k] for i, j, k in CORNERS], 1)
    acc = np.zeros((len(cells), 3), np.float64)
    num = np.zeros(len(cells))
    for a, b in EDGES:
        va, vb = vals[:, a], vals[:, b]
        m = (va < 0) != (vb < 0)
        t = va[m] / (va[m] - vb[m])
        acc[m] += CORNERS[a] + (CORNERS[b] - CORNERS[a]) * t[:, None]
        num[m] += 1
    verts = (lo + (cells + acc / num[:, None]) * cell).astype(F)
    index = np.full([x - 1 for x in dims], -1, np.int64)
    index[cells[:, 0], cells[:, 1], cells[:, 2]] = np.arange(len(cells))
    quads = []
    for ax in range(3):
        u, v = [(1, 2), (2, 0), (0, 1)][ax]
        sl0 = [slice(None)] * 3
        sl1 = [slice(None)] * 3
        sl0[ax], sl1[ax] = slice(0, -1), slice(1, None)
        s0, s1 = S[tuple(sl0)], S[tuple(sl1)]
        for flip, mask in ((False, s0 & ~s1), (True, ~s0 & s1)):
            e = np.argwhere(mask)
            e = e[(e[:, u] > 0) & (e[:, v] > 0) & (e[:, u] < dims[u] - 1) & (e[:, v] < dims[v] - 1)]
            q = []
            for du, dv in ((1, 1), (0, 1), (0, 0), (1, 0)):
                c = e.copy()
                c[:, u] -= du
                c[:, v] -= dv
                q.append(index[c[:, 0], c[:, 1], c[:, 2]])
            q = np.stack(q, 1)
            q = q[(q >= 0).all(1)]
            quads.append(q[:, ::-1] if flip else q)
    quads = np.concatenate(quads)

    def grad(p, h):
        out = np.empty_like(p)
        for i in range(3):
            o = np.zeros(3, F)
            o[i] = h
            out[:, i] = _dist(field, p + o) - _dist(field, p - o)
        return out / (length(out)[:, None] + 1e-9)

    for _ in range(3):
        nrm = grad(verts, cell * 0.25)
        verts = verts - nrm * np.clip(_dist(field, verts), -cell * 0.5, cell * 0.5)[:, None]
    nrm = grad(verts, cell * 0.35)

    # 삼각형: 짧은 대각선으로 자르고, 바깥을 보도록 방향을 맞춘다(Godot 은 시계 방향이 앞면)
    a, b, c, e = (verts[quads[:, i]] for i in range(4))
    swap = length(a - c) > length(b - e)
    tris = np.where(swap[:, None], quads[:, [0, 1, 3, 1, 2, 3]], quads[:, [0, 1, 2, 0, 2, 3]]).reshape(-1, 3)
    fn = np.cross(verts[tris[:, 1]] - verts[tris[:, 0]], verts[tris[:, 2]] - verts[tris[:, 0]])
    flip = np.einsum('ij,ij->i', fn, nrm[tris].sum(1)) > 0
    tris[flip] = tris[flip][:, ::-1]

    occ = np.zeros(len(verts), F)
    weight = 0.0
    for step, w in ((0.18, 1.0), (0.4, 0.8), (0.75, 0.55), (1.3, 0.35)):
        s = ao * step
        q = verts + nrm * s
        dq = _dist(field, q)
        if ground is not None:
            dq = np.minimum(dq, np.maximum(q[:, 1] - ground, 0) + ao * 0.12)
        occ += w * np.clip((s - dq) / s, 0, 1.2)
        weight += w
    shade = np.clip(1.0 - 0.95 * occ / weight, 0.12, 1)
    col = np.concatenate([field.color(verts), shade[:, None]], 1).astype(F)
    v, n, c, t = thin(cells, verts, nrm, col, tris)
    v = v.astype(F)
    v = v - n * np.clip(_dist(field, v), -cell * 0.5, cell * 0.5)[:, None]
    return v.astype(F), n.astype(F), c.astype(F), t.astype(np.int32)
