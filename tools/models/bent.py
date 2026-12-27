"""면이 도형의 결과 어긋난 곳을 찾는다. 뒤집힌 면, 뚫고 나온 면, 뜯긴 모서리, 너무 얇아서 뭉개진 판이 걸린다.

    python tools/models/bent.py                          # build/models_thin 전부, 심한 순서로
    python tools/models/bent.py ringgate hula            # 이름에 이 말이 든 것만
    python tools/models/bent.py --folder=build/models_raw

값은 면의 방향이 도형식의 기울기와 70도 넘게 다른 넓이의 몫(%)이고, 뒤의 세 수는 가장 심한 자리다.
색이 거친 곳은 rough.py 가 잰다.
"""
import multiprocessing as mp
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build
import sdf
import thin

TILT = 0.3          # 두 방향의 cos 이 이보다 작으면 어긋난 것으로 본다
FOUR = np.array([(1, -1, -1), (-1, -1, 1), (-1, 1, -1), (1, 1, 1)], np.float32)


def work(job):
    folder, name = job
    make, detail = build.registry()[name]
    model = make()
    header, parts = thin.read(folder, name)
    pivots = (header.get('rig') or {}).get('pivots', {})
    total, spots, areas = 0.0, [], []
    for part, (verts, _normals, _colors, tris) in zip(header['parts'], parts):
        spec = model['parts'].get(part['name'])
        if spec is None or len(tris) == 0:
            continue
        cell = spec.get('cell', model.get('cell', 0.034)) * detail
        pivot = np.array(spec.get('pivot') or (0, 0, 0), np.float32)
        face = np.cross(verts[tris[:, 1]] - verts[tris[:, 0]], verts[tris[:, 2]] - verts[tris[:, 0]])
        area = np.linalg.norm(face, axis=1)
        real = area > 1e-12
        tris, area = tris[real], area[real]
        face = -face[real] / area[:, None]                      # Godot 은 시계 방향이 앞면
        middle = (verts[tris].mean(1) + pivot).astype(np.float32)
        slope = sum(k * sdf._dist(spec['f'], middle + k * cell * 0.2)[:, None] for k in FOUR)
        slope /= np.linalg.norm(slope, axis=1)[:, None] + 1e-9
        bad = (face * slope).sum(1) < TILT
        total += area.sum()
        spots.append(middle[bad] - pivot + np.array(pivots.get(part['name'], (0, 0, 0)), np.float32))
        areas.append(area[bad])
    spots, areas = np.concatenate(spots), np.concatenate(areas)
    return name, 100.0 * areas.sum() / max(total, 1e-9), spots[areas.argmax()] if len(areas) else None


if __name__ == '__main__':
    os.environ.setdefault('OPENBLAS_NUM_THREADS', '1')
    folder = next((x.split('=', 1)[1] for x in sys.argv[1:] if x.startswith('--folder=')), 'build/models_thin')
    wanted = [x for x in sys.argv[1:] if not x.startswith('--')]
    names = [n for n in build.registry() if os.path.exists(os.path.join(folder, n + '.json')) and (not wanted or any(w in n for w in wanted))]
    with mp.Pool(min(int(os.environ.get('JOBS', 8)), max(1, len(names)))) as pool:
        rows = sorted(pool.imap_unordered(work, [(folder, n) for n in names]), key=lambda row: -row[1])
    for name, share, at in rows:
        if share >= 0.05 or wanted:
            print('%-18s %5.2f%%  %s' % (name, share, '' if at is None else '(%.2f, %.2f, %.2f)' % tuple(at)))
    print('모형 %d개, 가운데 %.2f%%, 0.05%% 넘는 것 %d개' % (len(rows), np.median([r[1] for r in rows]), sum(r[1] >= 0.05 for r in rows)))
