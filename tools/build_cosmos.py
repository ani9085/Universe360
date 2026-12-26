#!/usr/bin/env python3
"""우주 지도와 밤하늘에 쓰는 별·성단·은하 자료를 만든다.

    python tools/build_cosmos.py <원본 표 폴더>

원본 표는 크기가 커서 저장소에 넣지 않는다. 내려받은 주소는 아래 SOURCES 에 있다.
좌표는 모두 은하 좌표계 직교좌표(태양이 원점, x=우리 은하 중심 쪽, z=은하 북극)다.
별과 성단은 광년, 은하는 백만 광년 단위. 거리를 모르는 천체는 넣지 않는다.
"""
import csv
import json
import math
import os
import re
import sys

import numpy as np

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT = os.path.join(ROOT, "data", "cosmos")
LY_PER_PC = 3.261563777
HUBBLE = 70.0  # km/s/Mpc. 적색편이를 거리로 바꿀 때 쓰는 어림값

# ICRS → 은하 좌표 회전 행렬 (J2000)
GAL = np.array([[-0.0548755604162154, -0.8734370902348850, -0.4838350155487132],
                [+0.4941094278755837, -0.4448296299600112, +0.7469822444972189],
                [-0.8676661490190047, -0.1980763734312015, +0.4559837761750669]])
EPS = math.radians(84381.448 / 3600.0)
ECL_TO_ICRS = np.array([[1, 0, 0], [0, math.cos(EPS), -math.sin(EPS)], [0, math.sin(EPS), math.cos(EPS)]])

SOURCES = {
    "exoplanets": {"title": "NASA Exoplanet Archive, Planetary Systems Composite Parameters",
                   "source_url": "https://exoplanetarchive.ipac.caltech.edu/TAP/sync (pscomppars)", "retrieved_at": "2026-12-24T09:46Z",
                   "data_status": "observed",
                   "license_note": "This research has made use of the NASA Exoplanet Archive, which is operated by the California Institute of Technology, under contract with NASA under the Exoplanet Exploration Program."},
    "hipparcos": {"title": "The Hipparcos Catalogue (ESA 1997), VizieR I/239", "source_url": "https://vizier.cfa.harvard.edu/viz-bin/asu-tsv?-source=I/239/hip_main",
                  "retrieved_at": "2026-12-24T09:46Z", "data_status": "observed", "license_note": "ESA SP-1200. 겉보기 등급 6.5보다 밝은 별. 거리는 1/시차."},
    "betelgeuse_distance": {"title": "Joyce et al. 2020, 베텔게우스의 거리 168 pc", "source_url": "https://arxiv.org/abs/2006.09837",
                            "retrieved_at": "2026-12-25", "data_status": "modelled", "license_note": "재는 방법마다 400~600광년으로 다릅니다. 거리 수치만 인용했습니다."},
    "polaris_distance": {"title": "Evans et al. 2024, 북극성의 거리 136.90 pc", "source_url": "https://en.wikipedia.org/wiki/Polaris",
                         "retrieved_at": "2026-12-25", "data_status": "observed", "license_note": "Wikipedia(CC BY-SA)에 정리된 논문 수치만 옮겼습니다. 1997년 히파르코스 시차로는 432광년입니다."},
    "pleiades_distance": {"title": "플레이아데스 성단의 거리 136.2 pc", "source_url": "https://en.wikipedia.org/wiki/Pleiades",
                          "retrieved_at": "2026-12-25", "data_status": "observed", "license_note": "Wikipedia(CC BY-SA)에 정리된 논문 수치만 옮겼습니다. 별마다의 앞뒤 거리는 아직 정확하지 않아 밝은 별 열셋을 모두 같은 거리에 놓았습니다."},
    "globulars": {"title": "Globular Clusters in the Milky Way (Harris), VizieR VII/202", "source_url": "https://vizier.cfa.harvard.edu/viz-bin/asu-tsv?-source=VII/202",
                  "retrieved_at": "2026-12-24T10:05Z", "data_status": "observed", "license_note": "Harris W.E. 목록의 위치와 거리만 사용."},
    "open_clusters": {"title": "Optically visible open clusters (Dias+ 2002-2015), VizieR B/ocl", "source_url": "https://vizier.cfa.harvard.edu/viz-bin/asu-tsv?-source=B/ocl/clusters",
                      "retrieved_at": "2026-12-24T10:05Z", "data_status": "observed", "license_note": "Dias W.S. et al. 목록의 위치와 거리만 사용."},
    "galaxies": {"title": "2MASS Redshift Survey (Huchra+ 2012), VizieR J/ApJS/199/26", "source_url": "https://vizier.cfa.harvard.edu/viz-bin/asu-tsv?-source=J/ApJS/199/26/table3",
                 "retrieved_at": "2026-12-24T09:46Z", "data_status": "modelled", "license_note": "거리는 적색편이 ÷ 70 km/s/Mpc 로 어림했습니다."},
    "near_galaxies": {"title": "Updated Nearby Galaxy Catalog (Karachentsev+ 2013), VizieR J/AJ/145/101", "source_url": "https://vizier.cfa.harvard.edu/viz-bin/asu-tsv?-source=J/AJ/145/101/catalog",
                      "retrieved_at": "2026-12-24T09:46Z", "data_status": "observed", "license_note": "3,500만 광년 안쪽 은하의 실제 거리."},
}


def direction(ra, dec):
    ra, dec = np.radians(ra), np.radians(dec)
    return GAL @ np.array([np.cos(dec) * np.cos(ra), np.cos(dec) * np.sin(ra), np.sin(dec)])


def rows(path):
    """VizieR TSV: 주석, 머리글, 단위, 점선 다음부터 자료."""
    with open(path, encoding="utf-8", errors="ignore") as handle:
        lines = [line.rstrip("\n") for line in handle if not line.startswith("#") and line.strip()]
    head = lines[0].split("\t")
    for line in lines[3:]:
        cells = line.split("\t")
        if len(cells) == len(head):
            yield dict(zip(head, [cell.strip() for cell in cells]))


def sexagesimal(ra, dec):
    h, m, s = [float(x) for x in ra.split()]
    sign = -1.0 if dec.strip().startswith("-") else 1.0
    d, dm, ds = [abs(float(x)) for x in dec.split()]
    return (h + m / 60 + s / 3600) * 15.0, sign * (d + dm / 60 + ds / 3600)


def num(text):
    try:
        return float(text)
    except (TypeError, ValueError):
        return None


def rounded(values, digits=2):
    return [round(float(v), digits) for v in values]


# 별 앞을 지나가는 것이 관측된 행성 가운데 다른 방법으로 먼저 찾은 것들(tran_flag = 1).
# https://exoplanetarchive.ipac.caltech.edu/TAP/sync?query=select+pl_name+from+pscomppars+where+tran_flag=1+and+discoverymethod+not+like+'Transit'  (2026-12-25)
ALSO_TRANSIT = """HD 219134 c|TOI-1408 c|HD 17156 b|HD 224018 b|HD 136352 c|Kepler-76 b|TOI-238 c|HD 110113 c|HD 158259 b|TOI-1203 b|TOI-4504 d|HD 136352 b|TOI-1472 c|HD 97658 b|HD 95338 b|HD 136352 d|HIP 29442 c|HIP 29442 d|HD 219134 b|TOI-1422 c|55 Cnc e|GJ 436 b|HD 149026 b|HD 189733 b|HD 209458 b|HD 80606 b|GJ 3470 b|GJ 486 b|HD 63935 c|HD 88986 b|HD 118203 b|TOI-201 c""".split("|")
METHODS = ["Transit", "Radial Velocity", "Microlensing", "Imaging", "Transit Timing Variations", "Astrometry", "Eclipse Timing Variations",
           "Orbital Brightness Modulation", "Pulsar Timing", "Pulsation Timing Variations", "Disk Kinematics"]
SIZED, WEIGHED, AT_LEAST, DOUBTED, AROUND_TWO, WARMTH_RECKONED, ROAD_RECKONED = 1, 2, 4, 8, 16, 32, 64
AU_IN_SUNS = 215.032          # 1 AU 는 태양 반지름의 몇 배인지


def short(value, digits=4):
    return None if value is None else float(f"{value:.{digits}g}")


def read_planet(row, doubted):
    """행성 하나. 자료에 없는 온도와 궤도 크기는 별의 값에서 셈하고, 셈했다는 표시를 남긴다."""
    name, host = row["pl_name"], row["hostname"]
    flags = 0
    if row["discoverymethod"] == "Transit" or name in ALSO_TRANSIT:
        flags |= SIZED
    if row["pl_bmassprov"] in ("Mass", "Msin(i)/sin(i)"):
        flags |= WEIGHED
    elif row["pl_bmassprov"] == "Msini":
        flags |= AT_LEAST
    if name in doubted:
        flags |= DOUBTED
    if row["cb_flag"] == "1":
        flags |= AROUND_TWO
    period, away, warm = num(row["pl_orbper"]), num(row["pl_orbsmax"]), num(row["pl_eqt"])
    weight, wide, teff, light = num(row["st_mass"]), num(row["st_rad"]), num(row["st_teff"]), num(row["st_lum"])
    if away is None and period and weight:
        away = (weight * (period / 365.25) ** 2) ** (1.0 / 3.0)
        flags |= ROAD_RECKONED
    if period is None and away and weight:
        period = 365.25 * math.sqrt(away ** 3 / weight)
        flags |= ROAD_RECKONED
    if warm is None and away:
        if teff and wide:
            warm = teff * math.sqrt(wide / AU_IN_SUNS / 2.0 / away)
        elif light is not None:
            warm = 278.5 * 10 ** (light / 4.0) / math.sqrt(away)
        elif weight and weight < 20.0 and row["discoverymethod"] != "Pulsar Timing":
            # 별의 무게밖에 모를 때: 보통 별의 밝기는 무게의 3.5제곱쯤이다.
            warm = 278.5 * weight ** 0.875 / math.sqrt(away)
        if warm is not None:
            flags |= WARMTH_RECKONED
    label = name[len(host):].strip() if name.startswith(host + " ") else name
    return [label, short(period, 5), short(num(row["pl_rade"]), 3), None if warm is None else int(round(warm)), int(row["disc_year"]),
            short(num(row["pl_bmasse"]), 3), short(away, 4), short(num(row["pl_orbeccen"]), 2), METHODS.index(row["discoverymethod"]),
            row["disc_facility"], flags]


def build_hosts(raw):
    hosts, facilities = {}, []
    planets = 0
    methods, years = {}, {}
    with open(os.path.join(raw, "controv.csv"), encoding="utf-8") as handle:
        doubted = {row["pl_name"] for row in csv.DictReader(handle)}
    with open(os.path.join(raw, "exoplanets.csv"), encoding="utf-8") as handle:
        for row in csv.DictReader(handle):
            planets += 1
            methods[row["discoverymethod"]] = methods.get(row["discoverymethod"], 0) + 1
            years[row["disc_year"]] = years.get(row["disc_year"], 0) + 1
            pc = num(row["sy_dist"])
            name = row["hostname"]
            if name not in hosts:
                xyz = None if pc is None else direction(float(row["ra"]), float(row["dec"])) * pc * LY_PER_PC
                light = num(row["st_lum"])
                hosts[name] = {"xyz": xyz, "teff": num(row["st_teff"]), "stars": int(row["sy_snum"]), "planets": [],
                               "wide": short(num(row["st_rad"]), 3), "weight": short(num(row["st_mass"]), 3),
                               "light": None if light is None else short(10 ** light, 3), "seen": short(num(row["sy_vmag"]), 3)}
            made = read_planet(row, doubted)
            if made[9] not in facilities:
                facilities.append(made[9])
            made[9] = facilities.index(made[9])
            hosts[name]["planets"].append(made)
    listed, mapped = [], 0
    for name in sorted(hosts, key=lambda n: 1e30 if hosts[n]["xyz"] is None else float(np.linalg.norm(hosts[n]["xyz"]))):
        host = hosts[name]
        if host["xyz"] is None:
            continue
        kept = sorted(host["planets"], key=lambda p: (p[1] or 1e30, p[6] or 1e30))
        mapped += len(kept)
        listed.append([name, rounded(host["xyz"], 1), None if host["teff"] is None else int(host["teff"]), host["stars"], kept,
                       host["wide"], host["weight"], host["light"], host["seen"]])
    return listed, facilities, {"planets": planets, "hosts": len(hosts), "mapped_hosts": len(listed), "mapped_planets": mapped, "methods": methods,
                                "years": {k: years[k] for k in sorted(years)}}


# 시차가 어긋나는 것으로 알려진 별은 나중에 더 잘 잰 거리를 쓴다. {HIP 번호: 파섹}
BETTER = {27989: 168.0, 11767: 136.90}
# 플레이아데스 성단: 알키오네(HIP 17702)에서 1도 안에 있고 시차가 비슷한 밝은 별은 모두 성단 거리에 놓는다.
PLEIADES = {"centre": (56.87110065, 24.10524193), "within_deg": 1.0, "parallax": (7.0, 10.5), "pc": 136.2}


def better_distance(hip, ra, dec, plx):
    """시차로 구한 거리(광년). 다시 잰 값이 있으면 그것을 쓴다."""
    if hip in BETTER:
        return BETTER[hip] * LY_PER_PC
    if plx and PLEIADES["parallax"][0] <= plx <= PLEIADES["parallax"][1]:
        near = float(np.dot(direction(ra, dec), direction(*PLEIADES["centre"])))
        if math.degrees(math.acos(min(near, 1.0))) <= PLEIADES["within_deg"]:
            return PLEIADES["pc"] * LY_PER_PC
    return 1000.0 / plx * LY_PER_PC if plx and plx > 0.3 else 6000.0


def build_sky(raw):
    stars, index = [], {}
    for row in rows(os.path.join(raw, "hip.tsv")):
        ra, dec, mag = num(row["RAICRS"]), num(row["DEICRS"]), num(row["Vmag"])
        plx, bv = num(row["Plx"]), num(row["B-V"])
        if ra is None or mag is None:
            continue
        ly = better_distance(int(row["HIP"]), ra, dec, plx)
        index[int(row["HIP"])] = len(stars)
        stars.append(list(direction(ra, dec) * ly) + [mag, 0.6 if bv is None else bv])
    return np.array(stars, dtype="<f4"), index


def build_clusters(raw):
    globulars, opens = [], []
    for row in rows(os.path.join(raw, "harris.tsv")):
        kpc = num(row["Rsun"])
        if kpc:
            globulars.append([row["ID"], rounded(direction(float(row["_RAJ2000"]), float(row["_DEJ2000"])) * kpc * 1000 * LY_PER_PC, 0)])
    for row in rows(os.path.join(raw, "ocl.tsv")):
        pc, age = num(row["Dist"]), num(row["Age"])
        if pc:
            opens.append([row["Cluster"], rounded(direction(float(row["_RAJ2000"]), float(row["_DEJ2000"])) * pc * LY_PER_PC, 0),
                          None if age is None else round(age, 1)])
    return globulars, opens


def build_galaxies(raw):
    points, named = [], {}
    near = 0
    for row in rows(os.path.join(raw, "ungc.tsv")):
        mpc = num(row["Dist"])
        if not mpc:
            continue
        ra, dec = sexagesimal(row["RAJ2000"], row["DEJ2000"])
        xyz = direction(ra, dec) * mpc * LY_PER_PC
        bright = num(row["Kmag"]) or 12.0
        points.append(list(xyz) + [bright])
        named[row["Name"]] = (xyz, mpc)
        near += 1
    for row in rows(os.path.join(raw, "2mrs.tsv")):
        cz, mag = num(row["cz"]), num(row["Ktmag"])
        if cz is None:
            continue
        unit = direction(float(row["_RAJ2000"]), float(row["_DEJ2000"]))
        named[row["CAT"]] = (unit * max(cz, 1.0) / HUBBLE * LY_PER_PC, max(cz, 1.0) / HUBBLE)
        if cz < 800.0:
            continue  # 가까운 은하는 위 목록의 실제 거리를 쓴다
        points.append(list(unit * cz / HUBBLE * LY_PER_PC) + [mag])
    return np.array(points, dtype="<f4"), named, near


def main(raw):
    os.makedirs(OUT, exist_ok=True)
    centre = direction(266.4168370, -29.0078106)
    assert centre[0] > 0.9999, "은하 좌표 회전이 맞지 않습니다."

    hosts, facilities, counts = build_hosts(raw)
    sky, index = build_sky(raw)
    globulars, opens = build_clusters(raw)
    galaxies, named, near = build_galaxies(raw)

    sky.tofile(os.path.join(OUT, "sky.bin"))
    galaxies.tofile(os.path.join(OUT, "galaxies.bin"))
    write("hosts.json", {"fields": ["name", "xyz_ly", "teff_k", "star_count",
                                    "planets[name, period_d, radius_earth, temp_k, year, mass_earth, au, eccentricity, method, facility, flags]",
                                    "radius_sun", "mass_sun", "light_sun", "magnitude"],
                         "flags": {"sized": SIZED, "weighed": WEIGHED, "at_least": AT_LEAST, "doubted": DOUBTED, "around_two": AROUND_TWO,
                                   "warmth_reckoned": WARMTH_RECKONED, "road_reckoned": ROAD_RECKONED},
                         "methods": METHODS, "facilities": facilities, "stars": hosts})
    write("clusters.json", {"globular": globulars, "open": opens})

    def star_at(hip):
        return rounded(sky[index[hip]][:3], 2)

    with open(os.path.join(ROOT, "tools", "data", "landmarks.json"), encoding="utf-8") as handle:
        wanted = json.load(handle)
    marks = []
    for item in wanted:
        mark = {k: item[k] for k in ("id", "level", "name", "note") if k in item}
        if "hip" in item:
            mark["xyz"] = star_at(item["hip"])
        elif "globular" in item:
            mark["xyz"] = next(row[1] for row in globulars if row[0] == item["globular"])
        elif "open" in item:
            mark["xyz"] = next(row[1] for row in opens if row[0] == item["open"])
        elif "galaxy" in item:
            xyz = named[item["galaxy"]][0]
            if "distance" in item:  # 따로 잰 거리가 있으면 적색편이 거리 대신 쓴다
                xyz = xyz / np.linalg.norm(xyz) * item["distance"]
            mark["xyz"] = rounded(xyz, 2)
        else:
            mark["xyz"] = rounded(direction(item["ra"], item["dec"]) * item["distance"], 2)
        mark["distance"] = float(f"{float(np.linalg.norm(mark['xyz'])):.3g}")
        marks.append(mark)
    figures = []
    with open(os.path.join(ROOT, "tools", "data", "star_names.json"), encoding="utf-8") as handle:
        names = json.load(handle)
    with open(os.path.join(ROOT, "tools", "data", "constellations.json"), encoding="utf-8") as handle:
        for figure in json.load(handle):
            # 별: 자리(광년), 겉보기 등급, 빛깔(B−V), HIP 번호, 이름, 한마디[, 따로 잰 거리(광년)]
            figures.append({"id": figure["id"], "name": figure["name"], "note": figure["note"],
                            "stars": [rounded(sky[index[h]][:3], 2) + [round(float(sky[index[h]][3]), 2), round(float(sky[index[h]][4]), 2), h]
                                      + names.get(str(h), ["", ""]) for h in figure["hip"]],
                            "lines": figure["lines"]})
    counts.update({"sky_stars": int(len(sky)), "globular_clusters": len(globulars), "open_clusters": len(opens),
                   "galaxies": int(len(galaxies)), "near_galaxies": near})
    write("cosmos.json", {"generated_by": "tools/build_cosmos.py", "frame": "은하 좌표계, 태양 원점", "counts": counts,
                          "icrs_to_galactic": GAL.tolist(), "ecliptic_to_galactic": (GAL @ ECL_TO_ICRS).tolist(),
                          "sources": SOURCES, "landmarks": marks, "constellations": figures})
    print(json.dumps({k: v for k, v in counts.items() if k not in ("years",)}, ensure_ascii=False))
    for mark in marks:
        print(mark["level"], mark["id"], mark["distance"])


def write(name, data):
    with open(os.path.join(OUT, name), "w", encoding="utf-8", newline="\n") as handle:
        json.dump(data, handle, ensure_ascii=False, separators=(",", ":"))
        handle.write("\n")


if __name__ == "__main__":
    main(sys.argv[1])
