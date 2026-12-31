"""모형을 모두(또는 이름이 맞는 것만) 뽑아 build/models_raw/ 에 놓는다. 그다음 bake.gd 가 .res 로 굽는다.

    python tools/models/build.py            # 전부
    python tools/models/build.py kkomul     # 이름에 kkomul 이 든 것만
"""
import io
import json
import multiprocessing as mp
import os
import sys
import time

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
RAW = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'build', 'models_raw')


# 사람은 가까이서 보므로 더 촘촘하게
DETAIL = {'heroes': 0.62, 'folk': 0.66, 'starfolk': 0.66, 'exofolk': 0.66, 'props': 0.72, 'starprops': 0.72, 'exoprops': 0.72, 'games': 0.80, 'stargames': 0.80, 'yard': 0.80, 'base': 0.80, 'things': 0.80, 'homeprops': 0.80, 'desk': 0.70}


def registry():
    from importlib import import_module
    out = {}
    for name in DETAIL:
        try:
            for key, make in import_module(name).MODELS.items():
                out[key] = (make, DETAIL[name])
        except ModuleNotFoundError as error:
            if error.name != name:
                raise
    return out


def work(name):
    from sdf import mesh
    start = time.time()
    make, detail = registry()[name]
    model = make()
    header = {'name': name, 'rig': model.get('rig', {}), 'parts': []}
    blob = io.BytesIO()
    total = 0
    for part, spec in model['parts'].items():
        field = spec['f']
        v, n, c, t = mesh(field, spec.get('cell', model.get('cell', 0.034)) * detail, spec.get('ext', model.get('ext', 2.6)),
                          spec.get('ao', model.get('ao', 0.22)), spec.get('ground'), spec.get('center', (0, 0, 0)))
        pivot = spec.get('pivot')
        if pivot is not None:
            v = v - np.array(pivot, np.float32)
            header['rig'].setdefault('pivots', {})[part] = list(pivot)
        header['parts'].append({'name': part, 'verts': len(v), 'tris': len(t), 'base': field.base, 'mat': spec.get('mat', 'clay')})
        for a in (v, n, c, t):
            blob.write(np.ascontiguousarray(a).tobytes())
        total += len(v)
    os.makedirs(RAW, exist_ok=True)
    with open(os.path.join(RAW, name + '.bin'), 'wb') as f:
        f.write(blob.getvalue())
    with open(os.path.join(RAW, name + '.json'), 'w', encoding='utf-8') as f:
        json.dump(header, f, ensure_ascii=False)
    return '%-18s 꼭짓점 %6d  %.1fs' % (name, total, time.time() - start)


if __name__ == '__main__':
    wanted = sys.argv[1:]
    names = [n for n in registry() if not wanted or any(w in n for w in wanted)]
    heavy = lambda n: os.path.getsize(os.path.join(RAW, n + '.bin')) if os.path.exists(os.path.join(RAW, n + '.bin')) else 1 << 30
    names.sort(key=heavy, reverse=True)         # 큰 것부터 맡겨야 끝에 하나만 남아 오래 기다리지 않는다
    with mp.Pool(min(int(os.environ.get('JOBS', 8)), max(1, len(names)))) as pool:
        for line in pool.imap_unordered(work, names):
            print(line, flush=True)
