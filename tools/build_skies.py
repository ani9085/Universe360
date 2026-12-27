#!/usr/bin/env python3
"""이웃들의 별자리를 만든다: data/worlds/skies.json

    python tools/build_skies.py

별은 모두 진짜다(data/cosmos/sky.bin, 히파르코스 목록). 세계마다 그 자리에서 보이는 방향과 밝기로 다시 셈한 다음,
아래 SHAPES 에 손으로 그린 본(절구, 망치, 하트…)과 가장 잘 맞는 밝은 별 무리를 찾는다. 그림과 이름은 이 게임의 상상이다.
좌표는 은하 좌표계 직교좌표(광년, 태양이 원점)이고 별마다 [x, y, z, 지구에서 본 등급]을 적는다.
up 은 그림의 위쪽을 가리키는 방향이다.
"""
import json
import math
import os
import sys

import numpy as np

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")

# 그림 본: 점(x 오른쪽, y 위)과 선. 첫 두 점이 크기와 방향을 정하는 기준이라 서로 멀리 둔다.
SHAPES = {
    "sol.earth.moon": {
        "name": "절구자리",
        "points": [(-1.0, 0.45), (1.0, 0.45), (0.5, -0.9), (-0.5, -0.9), (0.1, 0.5), (0.85, 1.6)],
        "lines": [(0, 3), (3, 2), (2, 1), (1, 4), (4, 0), (4, 5)],
    },
    "sol.mars": {
        "name": "망치자리",
        "points": [(0.0, -1.3), (0.0, 0.8), (-0.8, 0.95), (0.8, 0.95), (0.0, -0.3)],
        "lines": [(0, 4), (4, 1), (2, 1), (1, 3)],
    },
    "sol.mercury": {
        "name": "천막자리",
        "points": [(-1.15, -0.7), (1.15, -0.7), (0.0, 0.85), (0.0, -0.7), (0.0, 1.45)],
        "lines": [(0, 2), (2, 1), (1, 3), (3, 0), (2, 4), (2, 3)],
    },
    "sol.jupiter": {
        "name": "팽이자리",
        "points": [(-1.0, 0.4), (1.0, 0.4), (0.0, -1.1), (0.0, 0.4), (0.0, 1.05)],
        "lines": [(0, 3), (3, 1), (1, 2), (2, 0), (3, 4)],
    },
    "sol.saturn": {
        "name": "굴렁쇠자리",
        "points": [(-0.8, 0.45), (0.8, -0.45), (0.0, 0.92), (0.8, 0.45), (0.0, -0.92), (-0.8, -0.45), (-1.6, -1.05)],
        "lines": [(0, 2), (2, 3), (3, 1), (1, 4), (4, 5), (5, 0), (5, 6)],
    },
    "sol.uranus": {
        "name": "쿨쿨자리",
        "points": [(-0.7, 0.8), (0.7, -0.8), (0.7, 0.8), (-0.7, -0.8)],
        "lines": [(0, 2), (2, 3), (3, 1)],
    },
    "sol.neptune": {
        "name": "연자리",
        "points": [(0.0, 1.1), (-0.1, -1.7), (-0.75, 0.35), (0.75, 0.35), (0.0, -0.45), (0.3, -1.1)],
        "lines": [(0, 2), (2, 4), (4, 3), (3, 0), (4, 5), (5, 1)],
    },
    "sol.jupiter.europa": {
        "name": "음표자리",
        "points": [(-0.45, -1.0), (0.15, 1.1), (0.1, -0.85), (0.8, 0.75), (0.85, 0.05)],
        "lines": [(0, 2), (2, 1), (1, 3), (3, 4)],
    },
    "sol.pluto": {
        "name": "하트자리",
        "points": [(0.0, -1.1), (0.0, 0.45), (-0.6, 0.9), (-1.05, 0.25), (0.6, 0.9), (1.05, 0.25)],
        "lines": [(0, 3), (3, 2), (2, 1), (1, 4), (4, 5), (5, 0)],
    },
    "proxima.b": {
        "name": "양산자리",
        "points": [(-1.1, 0.2), (1.1, 0.2), (0.0, 1.05), (0.0, 0.2), (0.0, -0.95), (0.4, -1.15)],
        "lines": [(0, 2), (2, 1), (1, 3), (3, 0), (3, 4), (4, 5)],
    },
    "trappist1.e": {
        "name": "방울자리",
        "points": [(-0.95, -0.6), (0.95, -0.6), (0.45, 0.7), (-0.45, 0.7), (0.0, 1.2), (0.0, -1.0)],
        "lines": [(0, 3), (3, 4), (4, 2), (2, 1), (1, 5), (5, 0), (0, 1)],
    },
    "kepler16.moon": {
        "name": "새 그림자자리",
        # 고개를 갸웃한 새. 오리온의 별 넷을 함께 쓰는 자리에 맞춘 본이다.
        "points": [(-1.35, 0.48), (1.29, 0.55), (-0.68, 0.19), (0.48, 0.21), (-0.06, -0.27), (0.32, 0.73)],
        "lines": [(0, 2), (2, 4), (4, 3), (3, 1), (2, 5), (5, 3)],
    },
    "sirius.isle": {
        "name": "뼈다귀자리",
        "points": [(-1.2, 0.36), (1.2, -0.36), (-1.2, -0.36), (1.2, 0.36), (-0.7, 0.0), (0.7, 0.0)],
        "lines": [(0, 4), (2, 4), (4, 5), (5, 1), (5, 3)],
    },
    "tauceti.isle": {
        "name": "나팔자리",
        "points": [(-1.25, 0.0), (1.1, 0.8), (1.1, -0.8), (0.25, 0.22), (0.25, -0.22)],
        "lines": [(0, 3), (3, 1), (1, 2), (2, 4), (4, 0)],
    },
    "altair.isle": {
        "name": "지게자리",
        "points": [(0.0, 1.25), (-0.75, -1.15), (0.75, -1.15), (-0.36, 0.1), (0.36, 0.1)],
        "lines": [(0, 3), (3, 1), (0, 4), (4, 2), (3, 4)],
    },
    "vega.isle": {
        "name": "가위자리",
        "points": [(-0.6, 1.2), (0.62, -1.0), (0.6, 1.2), (-0.62, -1.0), (0.0, 0.05)],
        "lines": [(0, 4), (4, 1), (2, 4), (4, 3)],
    },
    "pleiades.isle": {
        "name": "콩나물자리",
        "points": [(-0.65, 0.85), (0.35, -1.3), (-0.2, 1.25), (0.25, 0.75), (0.12, -0.3)],
        "lines": [(0, 2), (2, 3), (3, 4), (4, 1)],
    },
    "polaris.isle": {
        "name": "바늘자리",
        "points": [(0.0, 1.35), (0.0, -1.35), (-0.4, 0.0), (0.4, 0.0)],
        "lines": [(0, 2), (2, 1), (1, 3), (3, 0), (2, 3)],
    },
    "betelgeuse.isle": {
        "name": "풍선자리",
        "points": [(-0.78, 0.45), (0.78, 0.45), (0.0, 1.15), (0.0, -0.5), (0.18, -1.35)],
        "lines": [(0, 2), (2, 1), (1, 3), (3, 0), (3, 4)],
    },
    "psr1257.c": {
        "name": "등대자리",
        "points": [(0.0, 1.25), (0.0, -1.2), (-0.5, -1.2), (0.5, -1.2), (-0.32, 0.7), (0.32, 0.7)],
        "lines": [(2, 4), (4, 0), (0, 5), (5, 3), (3, 1), (1, 2), (4, 5)],
    },
}
WIDE = (15.0, 34.0)      # 별자리의 크기(도)


def sky():
    values = np.fromfile(os.path.join(ROOT, "data", "cosmos", "sky.bin"), dtype=np.float32).reshape(-1, 5).astype(float)
    return values


def home_of(place):
    """세계가 있는 별의 자리(광년, 은하 좌표). 태양계는 원점."""
    if place.startswith("sol"):
        return np.zeros(3)
    with open(os.path.join(ROOT, "data", "catalog", "bodies.json"), encoding="utf-8") as handle:
        bodies = {body["id"]: body for body in json.load(handle)["bodies"]}
    with open(os.path.join(ROOT, "data", "cosmos", "cosmos.json"), encoding="utf-8") as handle:
        turn = np.array(json.load(handle)["icrs_to_galactic"])
    body = bodies[place.split(".")[0]]
    ra, dec = math.radians(body["ra_deg"]), math.radians(body["dec_deg"])
    way = np.array([math.cos(dec) * math.cos(ra), math.cos(dec) * math.sin(ra), math.sin(dec)])
    return turn @ way * body["distance_ly"]


def seen_from(stars, here):
    """(방향 단위 벡터, 그 자리에서 본 등급)"""
    away = stars[:, :3] - here
    gap = np.linalg.norm(away, axis=1)
    from_sun = np.maximum(np.linalg.norm(stars[:, :3], axis=1), 0.01)
    return away / gap[:, None], stars[:, 3] + 5.0 * np.log10(np.maximum(gap, 0.02) / from_sun)


def search(shape, ways, light, faintest):
    """본과 가장 잘 맞는 별 번호들. (점수, 번호들, 크기(도), 그림의 위쪽)"""
    points = np.array([complex(x, y) for x, y in shape["points"]])
    span = max(abs(a - b) for a in points for b in points)
    pool = np.where(light <= faintest)[0]
    bright = pool[np.argsort(light[pool])]
    best = (1e9, None, 0.0, None)
    for first in bright[:260]:
        for second in bright[:260]:
            if first == second:
                continue
            apart = math.degrees(math.acos(np.clip(ways[first] @ ways[second], -1, 1)))
            wide = apart * span / abs(points[1] - points[0])
            if not WIDE[0] <= wide <= WIDE[1]:
                continue
            front = ways[first] + ways[second]
            front /= np.linalg.norm(front)
            side = np.cross(front, [0.0, 0.0, 1.0])
            if np.linalg.norm(side) < 0.05:
                side = np.cross(front, [0.0, 1.0, 0.0])
            side /= np.linalg.norm(side)
            top = np.cross(side, front)
            near = pool[ways[pool] @ front > math.cos(math.radians(wide * 0.9))]
            depth = ways[near] @ front
            flat = (ways[near] @ side + 1j * (ways[near] @ top)) / depth
            a = flat[np.where(near == first)[0][0]]
            b = flat[np.where(near == second)[0][0]]
            scale = (b - a) / (points[1] - points[0])
            goals = a + (points - points[0]) * scale
            size = abs(scale) * span
            chosen = [int(first), int(second)]
            cost = 0.0
            for goal in goals[2:]:
                miss = abs(flat - goal) / size
                # 어두운 별보다 밝은 별을 고른다.
                weigh = miss + np.maximum(light[near] - 2.4, 0.0) * 0.016
                for used in chosen:
                    weigh[near == used] = 9.0
                pick = int(np.argmin(weigh))
                if miss[pick] > 0.095:
                    cost = 1e9
                    break
                chosen.append(int(near[pick]))
                cost += miss[pick] ** 2 * 60.0 + max(light[near[pick]] - 2.4, 0.0) * 0.05
            if cost >= 1e9:
                continue
            cost += max(light[first] - 2.4, 0.0) * 0.05 + max(light[second] - 2.4, 0.0) * 0.05
            if cost < best[0]:
                up = side * (scale * 1j).real + top * (scale * 1j).imag
                best = (cost, chosen, wide, up / np.linalg.norm(up))
    return best


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    stars = sky()
    out = {}
    for place, shape in SHAPES.items():
        here = home_of(place)
        ways, light = seen_from(stars, here)
        found = (1e9, None, 0.0, None)
        for faintest in (3.4, 3.9, 4.4, 5.0, 5.6):
            found = search(shape, ways, light, faintest)
            if found[1] is not None and found[0] < 0.75:
                break
        cost, chosen, wide, up = found
        if chosen is None:
            raise SystemExit("맞는 별이 없습니다: %s" % place)
        out[place] = {
            "name": shape["name"],
            "stars": [[round(float(value), 2) for value in stars[index, :4]] for index in chosen],
            "lines": [list(line) for line in shape["lines"]],
            "up": [round(float(value), 4) for value in up],
        }
        print("%-20s %-8s 점수 %.3f  크기 %.1f도  등급 %s" % (place, shape["name"], cost, wide, np.round(light[chosen], 1)))
    path = os.path.join(ROOT, "data", "worlds", "skies.json")
    with open(path, "w", encoding="utf-8", newline="\n") as handle:
        json.dump({"generated_by": "tools/build_skies.py", "frame": "은하 좌표 직교좌표(광년, 태양이 원점), 넷째 수는 지구에서 본 등급",
                   "note": "별은 진짜이고, 이어 그린 그림과 이름은 이 게임의 상상이다.", "shapes": out}, handle, ensure_ascii=False, indent=1)
        handle.write("\n")
    print("썼습니다: %s" % os.path.normpath(path))


if __name__ == "__main__":
    main()
