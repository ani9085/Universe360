"""모형의 삼각형을 줄인다. build/models_raw/ 를 읽어 build/models_thin/ 에 놓고, 그다음 bake.gd 가 굽는다.

    python tools/models/thin.py            # 전부
    python tools/models/thin.py kkomul     # 이름에 kkomul 이 든 것만

모서리를 하나씩 접어 가되(Garland·Heckbert 의 이차 오차), 자리뿐 아니라 꼭짓점에 칠한 색과 그늘, 빛을 받는 방향까지
한 자로 잰다(Hoppe 1999). 그래서 줄무늬나 시곗바늘 둘레에는 삼각형이 남고, 민 벽이나 둥근 배에서 먼저 줄어든다.
난수를 쓰지 않아 같은 원본에서는 늘 같은 모형이 나온다.
"""
import json
import multiprocessing as mp
import os
import sys
import time

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
RAW = os.path.join(HERE, '..', '..', 'build', 'models_raw')
OUT = os.path.join(HERE, '..', '..', 'build', 'models_thin')

KEEP = 0.25                 # 보통 여기까지 줄인다
EDGE = 1.35                 # 색 경계의 몫
FINE = 0.50                 # 모양이 어긋나기 시작하면 이쯤에서 멈춘다
SLIP = 0.0045               # 모형 크기(대각선)에 견준 어긋남의 한도. 이보다 어긋날 모서리는 접지 않는다
W_NORMAL, W_COLOR, W_SHADE = 0.020, 0.050, 0.020    # 빛 방향·색·그늘의 어긋남 1 을 몇 배의 거리로 칠까(크기에 견준 값)

# 가까이서 오래 보는 얼굴 조각, 간판과 시계는 절반만 줄인다. "모형" 또는 "모형/조각" → 남길 몫. 유리(glass)는 늘 절반이다
SPECIAL = {'gear': FINE, 'trinkets': FINE, 'postoffice': FINE, 'clocktower': FINE, 'upsign': FINE, 'signpost': FINE, 't_clock': FINE}
SPECIAL.update({'gear/' + x: KEEP for x in ('cap', 'bag', 'letter', 'scarf', 'scarf_tail', 'collar')})


def _faces(p, t):
    a, b, c = p[t[:, 0]], p[t[:, 1]], p[t[:, 2]]
    n = np.cross(b - a, c - a)
    size = np.sqrt((n * n).sum(1))
    return n, size


def _quadrics(p, s, t):
    """꼭짓점마다 (S 3×3, B 3×m, D m, w, b 3, c). 오차 = 면까지의 거리² + 무늬의 어긋남², 넓이로 무게를 준다."""
    count, m = len(p), s.shape[1]
    n, size = _faces(p, t)
    good = size > 1e-14
    t, n, size = t[good], n[good], size[good]
    unit = n / size[:, None]
    area = size * 0.5
    a, b, c = p[t[:, 0]], p[t[:, 1]], p[t[:, 2]]
    d = -(unit * a).sum(1)
    # 면 위에서 무늬가 바뀌는 빠르기 g: g·(b-a)=Δ, g·(c-a)=Δ, g·n=0
    e1, e2 = b - a, c - a
    k1, k2 = np.cross(e2, unit), np.cross(unit, e1)
    det = (e1 * k1).sum(1)
    ds1, ds2 = s[t[:, 1]] - s[t[:, 0]], s[t[:, 2]] - s[t[:, 0]]
    g = (k1[:, :, None] * ds1[:, None, :] + k2[:, :, None] * ds2[:, None, :]) / det[:, None, None]
    ds = s[t[:, 0]] - (g * a[:, :, None]).sum(1)
    S = unit[:, :, None] * unit[:, None, :] + g @ g.transpose(0, 2, 1)
    bb = unit * d[:, None] + (g * ds[:, None, :]).sum(2)
    cc = d * d + (ds * ds).sum(1)
    out = [np.zeros((count, 3, 3)), np.zeros((count, 3, m)), np.zeros((count, m)), np.zeros(count), np.zeros((count, 3)), np.zeros(count)]
    for corner in range(3):
        at = t[:, corner]
        for store, value in zip(out, (S, g, ds, None, bb, cc)):
            if value is None:
                np.add.at(store, at, area)
            else:
                np.add.at(store, at, value * area.reshape((-1,) + (1,) * (value.ndim - 1)))
    return out


def _edges(t, count):
    e = np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]])
    e.sort(1)
    key, times = np.unique(e[:, 0] * count + e[:, 1], return_counts=True)
    return key // count, key % count, times


def _best(q, u, v, p):
    """모서리마다 접었을 때 가장 덜 어긋나는 자리와 무늬, 그리고 그 어긋남."""
    S, B, D, w, b, c = [x[u] + x[v] for x in q]
    w = np.maximum(w, 1e-18)
    M = S - B @ B.transpose(0, 2, 1) / w[:, None, None]
    r = b - (B * D[:, None, :]).sum(2) / w[:, None]
    k = c - (D * D).sum(1) / w
    mid = (p[u] + p[v]) * 0.5
    hold = 1e-3 * np.trace(M, axis1=1, axis2=2) + 1e-12 * w
    spot = np.linalg.solve(M + hold[:, None, None] * np.eye(3), (hold[:, None] * mid - r)[:, :, None])[:, :, 0]
    # 멀리 튀면 가운데에 둔다
    reach = np.sqrt(((p[u] - p[v]) ** 2).sum(1))
    far = np.sqrt(((spot - mid) ** 2).sum(1)) > reach * 1.2
    spot[far] = mid[far]
    cost = np.einsum('ni,nij,nj->n', spot, M, spot) + 2 * (r * spot).sum(1) + k
    paint = ((B * spot[:, :, None]).sum(1) + D) / w[:, None]
    return spot, paint, np.maximum(cost, 0.0), w


def thin(v, n, c, t, keep, fine, slip):
    count = len(v)
    p = v.astype(np.float64)
    size = float(np.sqrt(((p.max(0) - p.min(0)) ** 2).sum()))
    scale = np.array([W_NORMAL] * 3 + [W_COLOR] * 3 + [W_SHADE]) * size
    s = np.concatenate([n, c], 1).astype(np.float64) * scale
    t = t.astype(np.int64)
    first = len(t)
    goal, floor = int(first * keep), int(first * fine)
    q = _quadrics(p, s, t)
    limit = (slip * size) ** 2
    banned = np.zeros(0, np.int64)
    known = [np.zeros(0, np.int64), np.zeros((0, 3)), np.zeros((0, s.shape[1])), np.zeros(0), np.zeros(0)]
    fresh = np.ones(count, bool)
    dull = 0
    for turn in range(300):
        if len(t) <= goal or dull >= 6:
            break
        u, w, times = _edges(t, count)
        key = u * count + w
        rim = np.zeros(count, bool)                       # 터진 가장자리와 여러 면이 만나는 곳은 건드리지 않는다
        rim[u[times != 2]] = True
        rim[w[times != 2]] = True
        free = (times == 2) & ~rim[u] & ~rim[w]
        if len(banned):
            free &= ~np.isin(key, banned)
        u, w, key = u[free], w[free], key[free]
        if len(u) == 0:
            break
        # 둘레가 그대로인 모서리는 지난번 셈을 다시 쓴다
        spot, paint = np.empty((len(u), 3)), np.empty((len(u), s.shape[1]))
        cost, weight = np.empty(len(u)), np.empty(len(u))
        at = np.minimum(np.searchsorted(known[0], key), max(0, len(known[0]) - 1))
        old = (known[0][at] == key) & ~fresh[u] & ~fresh[w] if len(known[0]) else np.zeros(len(u), bool)
        for store, had in zip((spot, paint, cost, weight), known[1:]):
            store[old] = had[at[old]]
        new = ~old
        if new.any():
            spot[new], paint[new], cost[new], weight[new] = _best(q, u[new], w[new], p)
        known = [key, spot, paint, cost, weight]
        fresh[:] = False
        # 절반까지는 그냥 줄이고, 그 아래로는 어긋남을 본다
        ok = cost / weight < limit if len(t) <= floor else np.ones(len(u), bool)
        if not ok.any():
            break
        order = np.argsort(cost, kind='stable')
        rank = np.empty(len(u), np.int64)
        rank[order] = np.arange(len(u))
        ok &= rank < max(64, int(len(u) * 0.5))
        # 두 끝 모두에서 가장 싼 모서리만 한꺼번에 접는다
        low = np.full(count, len(u), np.int64)
        back = order[::-1]
        low[u[back]] = rank[back]
        other = np.full(count, len(u), np.int64)
        other[w[back]] = rank[back]
        low = np.minimum(low, other)
        pick = np.flatnonzero(ok & (rank == low[u]) & (rank == low[w]))
        pick = pick[np.argsort(rank[pick])]
        spare = (len(t) - goal) // 2 + 1
        owner = np.full(count, -1, np.int64)
        owner[u[pick]] = np.arange(len(pick))
        owner[w[pick]] = np.arange(len(pick))
        # 한 면에 서로 다른 두 모서리가 걸리면 비싼 쪽이 다음 차례로 물러선다
        hold = owner[t]
        top = hold.max(1)
        wait = np.zeros(len(pick), bool)
        for i in range(3):
            clash = (hold[:, i] >= 0) & (hold[:, i] != top)
            wait[top[clash]] = True
        near = (hold >= 0).sum(1)
        bad = np.zeros(len(pick), bool)
        # 접으면 뒤집히거나 실처럼 가늘어지는 면이 생기는 곳은 거른다
        one = near == 1
        face, who, moved = t[one], top[one], hold[one] >= 0
        before, area0 = _faces(p, face)
        corners = p[face]
        corners[moved] = spot[pick][who]
        after = np.cross(corners[:, 1] - corners[:, 0], corners[:, 2] - corners[:, 0])
        area1 = np.sqrt((after * after).sum(1))
        now = np.maximum.reduce([((corners[:, i] - corners[:, (i + 1) % 3]) ** 2).sum(1) for i in range(3)])
        was = np.maximum.reduce([((p[face[:, i]] - p[face[:, (i + 1) % 3]]) ** 2).sum(1) for i in range(3)])
        turned = (before * after).sum(1) < 0.35 * area0 * area1
        thread = (area1 < 0.06 * now) & (area1 / (now + 1e-30) < area0 / (was + 1e-30))
        bad[who[turned | thread]] = True
        # 고리 조건: 두 끝의 공통 이웃은 딱 둘이어야 한다
        a = np.concatenate([t[:, 0], t[:, 1], t[:, 2], t[:, 1], t[:, 2], t[:, 0]])
        b = np.concatenate([t[:, 1], t[:, 2], t[:, 0], t[:, 0], t[:, 1], t[:, 2]])
        touch = owner[a] >= 0
        pair = np.unique(a[touch] * count + b[touch])
        both, times2 = np.unique(owner[pair // count] * count + pair % count, return_counts=True)
        shared = np.bincount((both // count)[times2 == 2], minlength=len(pick))
        bad |= shared != 2
        if bad.any():
            banned = np.union1d(banned, key[pick[bad]])
        pick = pick[~bad & ~wait][:spare]
        dull = dull + 1 if len(pick) * 2 < len(t) * 0.002 else 0
        if len(pick):
            stay, gone = u[pick], w[pick]
            p[stay], s[stay] = spot[pick], paint[pick]
            for x in q:
                x[stay] += x[gone]
            fresh[stay] = True
            to = np.arange(count, dtype=np.int64)
            to[gone] = stay
            t = to[t]
            t = t[(t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 2] != t[:, 0])]
        if turn % 8 == 7:                                  # 둘레가 바뀌었으니 거른 모서리도 다시 본다
            banned = np.zeros(0, np.int64)
    used, inverse = np.unique(t, return_inverse=True)
    t = inverse.reshape(-1, 3)
    s = s[used] / scale
    n = s[:, :3] / (np.sqrt((s[:, :3] ** 2).sum(1))[:, None] + 1e-12)
    return p[used].astype(np.float32), n.astype(np.float32), np.clip(s[:, 3:], 0, 1).astype(np.float32), t.astype(np.int32)


def read(folder, name):
    with open(os.path.join(folder, name + '.json'), encoding='utf-8') as f:
        header = json.load(f)
    data = open(os.path.join(folder, name + '.bin'), 'rb').read()
    at, parts = 0, []
    for part in header['parts']:
        got = []
        for kind, wide, many in ((np.float32, 3, part['verts']), (np.float32, 3, part['verts']), (np.float32, 4, part['verts']), (np.int32, 3, part['tris'])):
            got.append(np.frombuffer(data, kind, wide * many, at).reshape(many, wide))
            at += wide * many * 4
        parts.append(got)
    return header, parts


def work(name):
    start = time.time()
    header, parts = read(RAW, name)
    was = sum(len(x[3]) for x in parts)
    blob, now = [], 0
    for part, (v, n, c, t) in zip(header['parts'], parts):
        keep = SPECIAL.get('%s/%s' % (name, part['name']), FINE if part['mat'] == 'glass' else SPECIAL.get(name, KEEP))
        # 색이 갈리는 선을 따라 잘게 자른 만큼은 빼고 센다. 그 선이 곱게 남도록 조금(EDGE) 더 남긴다
        ratio = min(1.0, EDGE * part.get('base', len(t)) / len(t))
        v, n, c, t = thin(v, n, c, t, keep * ratio, max(keep, FINE) * ratio, SLIP)
        part['verts'], part['tris'] = len(v), len(t)
        now += len(t)
        blob += [x.tobytes() for x in (v, n, c, t)]
    os.makedirs(OUT, exist_ok=True)
    with open(os.path.join(OUT, name + '.bin'), 'wb') as f:
        f.write(b''.join(blob))
    with open(os.path.join(OUT, name + '.json'), 'w', encoding='utf-8') as f:
        json.dump(header, f, ensure_ascii=False)
    return name, was, now, time.time() - start


if __name__ == '__main__':
    os.environ.setdefault('OPENBLAS_NUM_THREADS', '1')
    wanted = sys.argv[1:]
    names = sorted(x[:-5] for x in os.listdir(RAW) if x.endswith('.json'))
    names = [x for x in names if not wanted or any(w in x for w in wanted)]
    total = [0, 0]
    with mp.Pool(min(int(os.environ.get('JOBS', 8)), max(1, len(names)))) as pool:
        for name, was, now, took in pool.imap_unordered(work, names):
            total[0] += was
            total[1] += now
            print('%-18s 삼각형 %7d → %6d (%2.0f%%)  %.1fs' % (name, was, now, 100.0 * now / was, took), flush=True)
    print('모두 %d → %d (%.0f%%)' % (total[0], total[1], 100.0 * total[1] / max(1, total[0])))
