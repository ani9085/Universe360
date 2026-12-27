"""모형의 색 경계가 얼마나 거친지 잰다. 칠해져야 할 색(도형식)과 메시에 실제로 보이는 색을 겉면 곳곳에서 견준다.

    python tools/models/rough.py                       # build/models_thin 전부, 거친 순서로
    python tools/models/rough.py --was=<앞 폴더>        # 앞의 것과 나란히
    python tools/models/rough.py forgehut kkomul       # 이름에 이 말이 든 것만

"티"는 겉면에서 색이 0.12 넘게 틀린 자리의 몫(%)이다. 톱니와 뜯긴 자국이 많을수록 크다.
"""
import multiprocessing as mp
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build
import thin

POINTS = 24000
SEEN = 0.12


def off(folder, name, model):
    """조각마다 (겉면 넓이, 틀린 넓이)를 더해 (몫 %, 가장 거친 조각)을 돌려준다."""
    if not os.path.exists(os.path.join(folder, name + '.json')):
        return None
    header, parts = thin.read(folder, name)
    size, wrong, worst = 0.0, 0.0, ('', 0.0)
    rows = []
    for part, (v, _n, c, t) in zip(header['parts'], parts):
        spec = model['parts'].get(part['name'])
        if spec is None or len(t) == 0:
            continue
        field = spec['f']
        field.least = spec.get('cell', model.get('cell', 0.034)) * build.DETAIL['props'] * 0.16
        pivot = np.array(spec.get('pivot') or (0, 0, 0), np.float32)
        _normal, area = thin._faces(v.astype(np.float64), t)
        area = area * 0.5
        rows.append((part['name'], field, v + pivot, c, t, area))
        size += area.sum()
    rng = np.random.default_rng(1)
    for title, field, v, c, t, area in rows:
        many = max(400, int(POINTS * area.sum() / size))
        face = t[rng.choice(len(t), many, p=area / area.sum())]
        a, b = np.sqrt(rng.random(many)), rng.random(many)
        w = np.stack([1 - a, a * (1 - b), a * b], 1).astype(np.float32)
        p = (v[face] * w[:, :, None]).sum(1).astype(np.float32)
        seen = (c[face][:, :, :3] * w[:, :, None]).sum(1)
        bad = np.abs(seen - field.color(p)).max(1) > SEEN
        amount = area.sum() * bad.mean()
        wrong += amount
        if amount > worst[1]:
            worst = (title, amount)
    return 100.0 * wrong / size, worst[0]


def work(job):
    name, folders = job
    make, _detail = build.registry()[name]
    model = make()
    return name, [off(x, name, model) for x in folders]


if __name__ == '__main__':
    words = [x for x in sys.argv[1:] if not x.startswith('--')]
    was = [x[6:] for x in sys.argv[1:] if x.startswith('--was=')]
    folders = was + [thin.OUT]
    names = [n for n in build.registry() if not words or any(w in n for w in words)]
    with mp.Pool(min(int(os.environ.get('JOBS', 8)), max(1, len(names)))) as pool:
        rows = [x for x in pool.imap_unordered(work, [(n, folders) for n in names], chunksize=2) if x[1][-1]]
    rows.sort(key=lambda x: -x[1][-1][0])
    for name, got in rows:
        print('%-18s 티 %s  %s' % (name, ' → '.join('%5.2f%%' % x[0] if x else '  없음' for x in got), got[-1][1]))
    for i, folder in enumerate(folders):
        print('%s: 가운데 %.2f%%, 가장 큰 것 %.2f%%' % (os.path.basename(os.path.normpath(folder)), np.median([x[1][i][0] for x in rows if x[1][i]]), max(x[1][i][0] for x in rows if x[1][i])))
