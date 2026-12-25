"""카탈로그 확장분: 위성, 왜행성, 외계 행성계, 블랙홀, 안드로메다, 상상의 장소.

build_catalog.py 가 불러 쓴다. 숫자는 모두 아래 출처에서 직접 조회해 옮겨 적었다.
외계 행성은 궤도면 방향과 출발 위치가 알려지지 않아 0으로 두고, 그 사실을 notes 에 적는다.
"""
import json
import math
import os

HERE = os.path.dirname(os.path.abspath(__file__))
RETRIEVED_MOONS = "2026-12-24T10:09Z"
RETRIEVED_SMALL = "2026-12-24T09:46Z"
RETRIEVED_EXO = "2026-12-24T09:46Z"
RETRIEVED_HOLES = "2026-12-24T10:12Z"

SUN_RADIUS_KM = 695700.0
SUN_MASS_KG = 1988400.0e24
EARTH_MASS_KG = 5.97217e24
EARTH_EQ_RADIUS_KM = 6378.1366
G_SI = 6.67430e-11
C_M_S = 299792458.0

NASA_NOTE = "NASA/JPL 공개 수치 자료. 수치만 사용하며 NASA·JPL의 보증이나 제휴를 뜻하지 않습니다."
EXO_NOTE = ("This research has made use of the NASA Exoplanet Archive, which is operated by the California Institute of "
            "Technology, under contract with NASA under the Exoplanet Exploration Program.")

RETRIEVED_STARS = "2026-12-25"


def star_source(ko, page, more=""):
    """Wikipedia 별 문서의 표에서 옮긴 값의 출처."""
    return {"title": f"{ko} — Wikipedia 에 정리된 논문 값", "source_url": "https://en.wikipedia.org/wiki/" + page,
            "retrieved_at": RETRIEVED_STARS, "data_status": "observed", "epoch": None,
            "license_note": ("Wikipedia(CC BY-SA)에 정리된 논문 수치만 옮겼습니다. " + more).strip()}


SOURCES = {
    "horizons_moons": {
        "title": "NASA/JPL Horizons — 위성 접촉 궤도 요소",
        "source_url": "https://ssd.jpl.nasa.gov/horizons/",
        "retrieved_at": RETRIEVED_MOONS, "data_status": "modelled",
        "epoch": "2027-01-01 00:00 TDB (JD 2461406.5), J2000 평균 황도",
        "license_note": NASA_NOTE + " 한 시점의 타원 궤도를 그대로 이어 쓰는 단순 모델입니다. 2년 뒤 오차는 미마스 13°, 엔켈라두스 3°, 나머지는 2° 이내입니다.",
    },
    "jpl_sat_gm": {
        "title": "JPL SSD — Planetary Satellite Physical Parameters (GM·반지름에서 유도)",
        "source_url": "https://ssd.jpl.nasa.gov/sats/phys_par/",
        "retrieved_at": RETRIEVED_SMALL, "data_status": "modelled", "epoch": None,
        "license_note": NASA_NOTE + " 질량은 GM ÷ G, 표면 중력은 GM ÷ 평균 반지름²으로 계산했습니다.",
    },
    "jpl_sbdb": {
        "title": "JPL Small-Body Database",
        "source_url": "https://ssd.jpl.nasa.gov/tools/sbdb_lookup.html",
        "retrieved_at": RETRIEVED_SMALL, "data_status": "modelled",
        "epoch": "천체마다 다름(elements.epoch_jd)",
        "license_note": NASA_NOTE + " 한 시점의 타원 궤도 요소입니다.",
    },
    "jpl_dwarf_phys": {
        "title": "JPL SSD — Planetary Physical Parameters / Small-Body Database",
        "source_url": "https://ssd.jpl.nasa.gov/planets/phys_par.html",
        "retrieved_at": RETRIEVED_SMALL, "data_status": "observed", "epoch": None, "license_note": NASA_NOTE,
    },
    "exoplanet_archive": {
        "title": "NASA Exoplanet Archive — Planetary Systems Composite Parameters",
        "source_url": "https://exoplanetarchive.ipac.caltech.edu/",
        "retrieved_at": RETRIEVED_EXO, "data_status": "observed", "epoch": None, "license_note": EXO_NOTE,
    },
    "exoplanet_derived": {
        "title": "NASA Exoplanet Archive 값에서 어림한 값",
        "source_url": "https://exoplanetarchive.ipac.caltech.edu/",
        "retrieved_at": RETRIEVED_EXO, "data_status": "modelled", "epoch": None,
        "license_note": EXO_NOTE + " 반지름이나 질량 한쪽만 측정된 행성은 다른 쪽을 어림해 계산했습니다.",
    },
    "kepler16_binary": {
        "title": "Kepler-16 쌍성 궤도와 별 B",
        "source_url": "https://en.wikipedia.org/wiki/Kepler-16",
        "retrieved_at": RETRIEVED_HOLES, "data_status": "observed", "epoch": None,
        "license_note": "Wikipedia(CC BY-SA)에 정리된 논문 수치만 옮겼습니다.",
    },
    "gaia_bh1": {
        "title": "El-Badry et al. 2023, A Sun-like star orbiting a black hole",
        "source_url": "https://arxiv.org/abs/2209.06833",
        "retrieved_at": RETRIEVED_HOLES, "data_status": "observed", "epoch": None,
        "license_note": "질량·거리·궤도 수치만 인용했습니다. 좌표는 Gaia DR3 4373465352415301632.",
    },
    "cygnus_x1": {
        "title": "Miller-Jones et al. 2021, Cygnus X-1",
        "source_url": "https://arxiv.org/abs/2102.09091",
        "retrieved_at": RETRIEVED_HOLES, "data_status": "observed", "epoch": None,
        "license_note": "질량·거리 수치만 인용했습니다. 더 최근 연구는 질량을 태양의 14~18배로 보기도 합니다. 좌표는 Hipparcos 98298.",
    },
    "sgr_a": {
        "title": "GRAVITY Collaboration 2022, 궁수자리 A* 질량",
        "source_url": "https://arxiv.org/abs/2112.07478",
        "retrieved_at": RETRIEVED_HOLES, "data_status": "observed", "epoch": None,
        "license_note": "질량 수치만 인용했습니다. 거리는 ESO eso2208 의 약 27,000광년입니다.",
    },
    "m87_eht": {
        "title": "ESO eso1907 — M87 중심 블랙홀 첫 사진",
        "source_url": "https://www.eso.org/public/news/eso1907/",
        "retrieved_at": RETRIEVED_HOLES, "data_status": "observed", "epoch": None,
        "license_note": "질량과 거리 수치만 인용했습니다. 좌표는 2MRS 목록.",
    },
    "schwarzschild": {
        "title": "슈바르츠실트 반지름 2GM/c² (계산값)",
        "source_url": "https://arxiv.org/abs/2209.06833",
        "retrieved_at": RETRIEVED_HOLES, "data_status": "modelled", "epoch": None,
        "license_note": "돌지 않는 블랙홀이라고 보고 질량에서 계산한 사건의 지평선 반지름입니다.",
    },
    "hipparcos": {
        "title": "The Hipparcos Catalogue (ESA 1997), VizieR I/239",
        "source_url": "https://vizier.cfa.harvard.edu/viz-bin/asu-tsv?-source=I/239/hip_main",
        "retrieved_at": "2026-12-24T09:46Z", "data_status": "observed", "epoch": "J1991.25",
        "license_note": "ESA SP-1200. 별의 방향과 시차로 구한 거리만 사용했습니다.",
    },
    "wiki_sirius": star_source("시리우스", "Sirius"),
    "wiki_polaris": star_source("북극성", "Polaris", "거리는 Evans et al. 2024 의 136.90 pc 입니다. 1997년 히파르코스 시차로는 약 432광년입니다."),
    "wiki_betelgeuse": star_source("베텔게우스", "Betelgeuse", "온도와 밝기를 옮겼습니다."),
    "joyce2020": {
        "title": "Joyce et al. 2020, 베텔게우스의 크기·거리·질량",
        "source_url": "https://arxiv.org/abs/2006.09837",
        "retrieved_at": RETRIEVED_STARS, "data_status": "modelled", "epoch": None,
        "license_note": "반지름 764배, 거리 168 pc, 지금 질량 16.5~19배(가운데 값을 적음)만 인용했습니다. 재는 방법마다 거리가 400~600광년으로 다릅니다.",
    },
    "wiki_vega": star_source("직녀성", "Vega", "온도는 극과 적도의 가운데 값, 반지름은 적도 값입니다."),
    "wiki_altair": star_source("견우성", "Altair", "온도는 극과 적도의 가운데 값, 반지름은 적도 값입니다."),
    "wiki_alcyone": star_source("알키오네", "Alcyone_(star)", "반지름은 적도 값입니다. 거리는 플레이아데스 성단의 136.2 pc 입니다."),
    "wiki_tauceti": star_source("고래자리 타우", "Tau_Ceti"),
    "kepler_third": {
        "title": "케플러 제3법칙으로 셈한 거리",
        "source_url": "https://en.wikipedia.org/wiki/Kepler%27s_laws_of_planetary_motion",
        "retrieved_at": RETRIEVED_STARS, "data_status": "modelled", "epoch": None,
        "license_note": "두 별의 질량 합과 도는 주기에서 궤도 긴반지름을 셈했습니다. 궤도면 방향은 그림용입니다.",
    },
    "cosmicflows3": {
        "title": "Cosmicflows-3 (Tully et al. 2016)",
        "source_url": "https://arxiv.org/abs/1605.01765",
        "retrieved_at": RETRIEVED_SMALL, "data_status": "observed", "epoch": None,
        "license_note": "은하 거리 수치만 인용했습니다. 좌표는 2MRS 목록(Huchra et al. 2012).",
    },
}

# ── 위성: (키, 부모, 한글, 영문, GM[km^3/s^2], 평균 반지름[km]) — JPL sats/phys_par ──
MOONS = [
    ("phobos", "mars", "포보스", "Phobos", 0.0007087, 11.08), ("deimos", "mars", "데이모스", "Deimos", 0.0000962, 6.2),
    ("io", "jupiter", "이오", "Io", 5959.91547, 1821.49), ("europa", "jupiter", "유로파", "Europa", 3202.71210, 1560.80),
    ("ganymede", "jupiter", "가니메데", "Ganymede", 9887.83275, 2631.20),
    ("callisto", "jupiter", "칼리스토", "Callisto", 7179.28340, 2410.30),
    ("mimas", "saturn", "미마스", "Mimas", 2.50349, 198.20), ("enceladus", "saturn", "엔켈라두스", "Enceladus", 7.21037, 252.10),
    ("tethys", "saturn", "테티스", "Tethys", 41.21353, 531.10), ("dione", "saturn", "디오네", "Dione", 73.11607, 561.40),
    ("rhea", "saturn", "레아", "Rhea", 153.94175, 763.50), ("titan", "saturn", "타이탄", "Titan", 8978.13710, 2574.76),
    ("iapetus", "saturn", "이아페투스", "Iapetus", 120.51511, 734.30),
    ("miranda", "uranus", "미란다", "Miranda", 4.3, 235.8), ("ariel", "uranus", "아리엘", "Ariel", 83.5, 578.9),
    ("umbriel", "uranus", "움브리엘", "Umbriel", 85.1, 584.7), ("titania", "uranus", "티타니아", "Titania", 226.9, 788.9),
    ("oberon", "uranus", "오베론", "Oberon", 205.3, 761.4),
    ("triton", "neptune", "트리톤", "Triton", 1428.49546, 1352.60), ("charon", "pluto", "카론", "Charon", 106.1, 606.0),
]

# ── 왜행성: JPL SBDB 궤도 요소, 반지름·질량은 JPL phys_par(명왕성·에리스)와 SBDB(세레스). 나머지는 확인하지 못해 None ──
# (키, 한글, 영문, epoch, a[au], e, i, node, peri, M, P[d], 반지름[km], 질량[kg], 자전[d], 중력)
DWARFS = [
    ("ceres", "세레스", "Ceres", 2461200.5, 2.765552595, 0.0796922951, 10.58802780, 80.24862682, 73.29421453, 274.4193463761,
     1679.853119759, 469.7, 62.6284e9 / G_SI, 9.074170 / 24.0, None),
    ("pluto", "명왕성", "Pluto", 2457588.5, 39.58862938517, 0.25183787786, 17.14771140999, 110.29238405431, 113.70900151586,
     38.68366347318, 90981.71647718, 1188.3, 13024.6e18, -6.3872, 0.62),
    ("haumea", "하우메아", "Haumea", 2461200.5, 43.06029023651, 0.19444301489, 28.2084739304, 121.7860561329, 240.6905472509,
     223.2104118812, 103208.1173403618, None, None, 3.9154 / 24.0, None),
    ("makemake", "마케마케", "Makemake", 2461200.5, 45.570933173, 0.1588889954, 29.0278560374, 79.2948338209, 297.0922733397,
     169.9379962048, 112364.8068762869, None, None, 22.8266 / 24.0, None),
    ("eris", "에리스", "Eris", 2461200.5, 67.93394687854, 0.43823853480, 43.9258279472, 36.0047704442, 150.7949235840,
     211.7744342750, 204516.6629430732, 1200.0, 16600.0e18, 1.079, 0.84),
]

# ── 외계 행성계: NASA Exoplanet Archive (pscomppars) ──
# 별: (id, 한글, 영문, kind, ra, dec, 거리[pc], 온도[K], 반지름[태양], 질량[태양])
HOSTS = [
    ("proxima", "프록시마 센타우리", "Proxima Centauri", "star", 217.3934657, -62.6761821, 1.30119, 2900.0, 0.141, 0.1221),
    ("trappist1", "트라피스트-1", "TRAPPIST-1", "star", 346.6263919, -5.0434618, 12.42988881, 2566.0, 0.1192, 0.0898),
    ("kepler16", "케플러-16 A", "Kepler-16 A", "star", 289.0758307, 51.7572290, 75.0852, 4450.0, 0.6489, 0.6897),
    ("psr1257", "PSR B1257+12", "PSR B1257+12", "pulsar", 195.0149029, 12.6823534, 600.0, None, None, 1.4),
]
# 행성: (id, 부모, 한글, 영문, P[d], a[au], e, R[지구], 반지름 측정됨, M[지구], 질량 종류, 평형온도, 발견 연도, 착륙)
EXOPLANETS = [
    ("proxima.d", "proxima", "프록시마 d", "Proxima Cen d", 5.12338, 0.02881, 0.0, 0.692, False, 0.26, "Msini", 282.0, 2025, False),
    ("proxima.b", "proxima", "프록시마 b", "Proxima Cen b", 11.18465, 0.04848, 0.0, 1.02, False, 1.055, "Msini", 218.0, 2016, True),
    ("trappist1.b", "trappist1", "트라피스트-1b", "TRAPPIST-1 b", 1.510826, 0.01154, 0.00622, 1.116, True, 1.374, "Mass", 397.6, 2016, False),
    ("trappist1.c", "trappist1", "트라피스트-1c", "TRAPPIST-1 c", 2.421937, 0.0158, 0.00654, 1.097, True, 1.308, "Mass", 339.7, 2016, False),
    ("trappist1.d", "trappist1", "트라피스트-1d", "TRAPPIST-1 d", 4.049219, 0.02227, 0.00837, 0.788, True, 0.388, "Mass", 286.2, 2016, False),
    ("trappist1.e", "trappist1", "트라피스트-1e", "TRAPPIST-1 e", 6.101013, 0.02925, 0.0051, 0.92, True, 0.692, "Mass", 249.7, 2017, True),
    ("trappist1.f", "trappist1", "트라피스트-1f", "TRAPPIST-1 f", 9.20754, 0.03849, 0.01007, 1.045, True, 1.039, "Mass", 217.7, 2017, False),
    ("trappist1.g", "trappist1", "트라피스트-1g", "TRAPPIST-1 g", 12.352446, 0.04683, 0.00208, 1.129, True, 1.321, "Mass", 197.3, 2017, False),
    ("trappist1.h", "trappist1", "트라피스트-1h", "TRAPPIST-1 h", 18.772866, 0.06189, 0.00567, 0.755, True, 0.326, "Mass", 171.7, 2017, False),
    ("kepler16.b", "kepler16", "케플러-16b", "Kepler-16 b", 228.776, 0.7048, 0.0069, 8.4493, True, 105.833, "Mass", 205.9, 2011, False),
    ("psr1257.b", "psr1257", "드라우그", "PSR B1257+12 b (Draugr)", 25.262, 0.19, 0.0, 0.338, False, 0.02, "Mass", None, 1994, False),
    ("psr1257.c", "psr1257", "폴터가이스트", "PSR B1257+12 c (Poltergeist)", 66.5419, 0.36, 0.0186, 1.91, False, 4.3, "Mass", None, 1992, True),
    ("psr1257.d", "psr1257", "포베토르", "PSR B1257+12 d (Phobetor)", 98.2114, 0.46, 0.0264, 1.8, False, 3.9, "Mass", None, 1992, False),
]

# ── 이름난 별 일곱과 그 곁의 정거장. 방향은 히파르코스 목록, 거리·온도·크기·질량·밝기는 출처의 값 ──
# (id, 한글, 영문, ra, dec, 거리[pc], 거리 출처, 온도[K], 반지름[태양], 질량[태양], 밝기[태양], 출처, 크기 출처, 정거장 이름, 정거장 중력)
STARS = [
    ("sirius", "시리우스", "Sirius", 101.28854105, -16.71314306, 1000.0 / 379.21, "hipparcos", 9845.0, 1.7144, 2.063, 24.74,
     "wiki_sirius", "wiki_sirius", "시리우스 정거장", 3.6),
    ("tauceti", "고래자리 타우", "Tau Ceti", 26.02136441, -15.93955597, 1000.0 / 274.17, "hipparcos", 5382.0, 0.801, 0.800, 0.48,
     "wiki_tauceti", "wiki_tauceti", "고래자리 타우 정거장", 3.4),
    ("altair", "견우성", "Altair", 297.69450860, 8.86738491, 1000.0 / 194.44, "hipparcos", 7700.0, 2.008, 1.86, 10.6,
     "wiki_altair", "wiki_altair", "견우성 정거장", 4.2),
    ("vega", "직녀성", "Vega", 279.23410832, 38.78299311, 1000.0 / 128.93, "hipparcos", 9490.0, 2.726, 2.15, 47.2,
     "wiki_vega", "wiki_vega", "직녀성 정거장", 3.2),
    ("pleiades", "알키오네", "Alcyone", 56.87110065, 24.10524193, 136.2, "wiki_alcyone", 12258.0, 10.56, 6.0, 1750.0,
     "wiki_alcyone", "wiki_alcyone", "좀생이별 정거장", 2.2),
    ("polaris", "북극성", "Polaris", 37.94614689, 89.26413805, 136.90, "wiki_polaris", 6015.0, 46.27, 5.13, 1260.0,
     "wiki_polaris", "wiki_polaris", "북극성 정거장", 3.2),
    ("betelgeuse", "베텔게우스", "Betelgeuse", 88.79287161, 7.40703634, 168.0, "joyce2020", 3779.0, 764.0, 17.75, 87100.0,
     "wiki_betelgeuse", "joyce2020", "베텔게우스 정거장", 1.8),
]
# 곁에서 함께 도는 짝별: (id, 부모, 한글, 영문, 온도[K], 반지름[태양], 질량[태양], 밝기[태양], 주기[년], 이심률, 가장 가까운 때[년], 출처)
PARTNERS = [
    ("sirius.b", "sirius", "시리우스 B", "Sirius B", 25369.0, 0.008098, 1.018, 0.02448, 50.1284, 0.59142, 1994.5715, "wiki_sirius"),
    ("polaris.b", "polaris", "북극성의 가까운 짝별", "Polaris Ab", None, 1.04, 1.316, 3.0, 29.416, 0.6354, 2016.831, "wiki_polaris"),
]

# ── 블랙홀: (id, 한글, 영문, 출처, ra, dec, 거리[광년], 태양 질량 배수) ──
BLACK_HOLES = [
    ("gaiabh1", "가이아 BH1", "Gaia BH1", "gaia_bh1", 262.17120728, -0.58109196, 480.0 * 3.261563777, 9.62),
    ("cygx1", "백조자리 X-1", "Cygnus X-1", "cygnus_x1", 299.59032641, 35.20162271, 2220.0 * 3.261563777, 21.2),
    ("sgra", "궁수자리 A*", "Sagittarius A*", "sgr_a", 266.4168370, -29.0078106, 27000.0, 4.30e6),
    ("m87", "M87*", "M87*", "m87_eht", 187.7059300, 12.3911000, 55.0e6, 6.5e9),
]


def sig(value, digits=7):
    return 0.0 if value == 0 else float(f"{value:.{digits}g}")


def named(body_id, parent, ko, en, kind, subtype):
    return {"id": body_id, "parent_id": parent, "name": f"{ko} ({en})" if ko != en else ko, "name_ko": ko, "name_en": en,
            "kind": kind, "subtype": subtype}


def fixed(epoch, a_km, e, i, node, peri, m, period):
    return {"model": "kepler_fixed", "epoch_jd": epoch, "a_km": sig(a_km, 9), "e": e, "i_deg": i, "node_deg": node,
            "arg_peri_deg": peri, "mean_anomaly_deg": m, "period_days": period}


def moons_of(planet_key, landable):
    with open(os.path.join(HERE, "data", "moon_elements.json"), encoding="utf-8") as handle:
        table = json.load(handle)["moons"]
    result = []
    for key, parent, ko, en, gm, radius in MOONS:
        if parent != planet_key:
            continue
        body_id = f"sol.{parent}.{key}"
        el = table[body_id]
        body = named(body_id, f"sol.{parent}", ko, en, "moon", "ice" if parent in ("saturn", "uranus", "neptune", "pluto") else "rocky")
        body.update({
            "radius_km": radius, "orbit_radius_km": el["a_km"], "distance_ly": None, "landable": body_id in landable,
            "mass_kg": sig(gm * 1e9 / G_SI, 5), "orbital_period_days": el["period_days"],
            "surface_gravity_ms2": sig(gm * 1e9 / (radius * 1e3) ** 2, 4),
            "elements": fixed(2461406.5, el["a_km"], el["e"], el["i_deg"], el["node_deg"], el["arg_peri_deg"],
                              el["mean_anomaly_deg"], el["period_days"]),
            "notes": [],
            "provenance": {"radius_km": "jpl_sat_phys", "mass_kg": "jpl_sat_gm", "surface_gravity_ms2": "jpl_sat_gm",
                           "orbit_radius_km": "horizons_moons", "orbital_period_days": "horizons_moons",
                           "elements": "horizons_moons", "position": "horizons_moons", "landable": "game_rule"},
        })
        result.append(body)
    return result


def dwarfs(au_km, landable):
    result = []
    for key, ko, en, epoch, a, e, i, node, peri, m, period, radius, mass, rotation, gravity in DWARFS:
        body_id = "sol." + key
        body = named(body_id, "sol", ko, en, "dwarf", "ice" if key != "ceres" else "rocky")
        provenance = {"orbit_radius_km": "jpl_sbdb", "orbital_period_days": "jpl_sbdb", "rotation_period_days": "jpl_dwarf_phys",
                      "elements": "jpl_sbdb", "position": "jpl_sbdb", "landable": "game_rule"}
        body.update({
            "radius_km": radius, "orbit_radius_km": sig(a * au_km, 9), "orbit_radius_au": sig(a, 7), "distance_ly": None,
            "landable": body_id in landable, "mass_kg": None if mass is None else sig(mass, 5),
            "rotation_period_days": sig(rotation, 6), "orbital_period_days": sig(period, 9),
            "surface_gravity_ms2": gravity,
            "elements": fixed(epoch, a * au_km, e, i, node, peri, m, period),
            "notes": [] if radius is not None else ["반지름은 이번 조회에서 확인하지 못해 비워 두었습니다."],
        })
        if radius is not None:
            provenance["radius_km"] = "jpl_dwarf_phys"
        if mass is not None:
            provenance["mass_kg"] = "jpl_dwarf_phys"
        if gravity is not None:
            provenance["surface_gravity_ms2"] = "jpl_dwarf_phys"
        body["provenance"] = provenance
        result.append(body)
        if key == "pluto":
            result.extend(moons_of("pluto", landable))
    return result


def imagined(body_id, parent, ko, en, gravity, note, elements=None):
    body = named(body_id, parent, ko, en, "imagined", "imagined")
    body.update({"radius_km": None, "orbit_radius_km": None, "distance_ly": None, "landable": True, "mass_kg": None,
                 "surface_gravity_ms2": gravity, "notes": [note],
                 "provenance": {"landable": "game_rule", "surface_gravity_ms2": "game_rule"}})
    if elements:
        body["elements"] = elements
        body["orbit_radius_km"] = elements["a_km"]
        body["provenance"].update({"elements": "game_rule", "position": "game_rule", "orbit_radius_km": "game_rule"})
    return body


def famous_stars(au_km, ly_per_pc):
    """이름난 별, 짝별, 그리고 별빛이 지구의 햇빛만큼 비치는 거리에 띄운 상상의 정거장."""
    result = []
    for (body_id, ko, en, ra, dec, pc, pc_source, teff, radius, mass, light, source, size_source, isle, gravity) in STARS:
        body = named(body_id, None, ko, en, "star", "famous")
        body.update({"radius_km": sig(radius * SUN_RADIUS_KM, 5), "orbit_radius_km": None, "distance_ly": sig(pc * ly_per_pc, 6),
                     "distance_pc": sig(pc, 6), "landable": False, "mass_kg": sig(mass * SUN_MASS_KG, 5), "solar_masses": mass,
                     "temperature_k": teff, "solar_radii": radius, "solar_luminosities": light, "ra_deg": ra, "dec_deg": dec, "notes": [],
                     "provenance": {"distance_ly": pc_source, "position": "hipparcos", "mass_kg": size_source, "radius_km": size_source,
                                    "temperature_k": source, "solar_luminosities": source, "landable": "game_rule"}})
        result.append(body)
        inner = mass
        for (pair_id, parent, pair_ko, pair_en, pair_teff, pair_radius, pair_mass, pair_light, years, e, nearest, pair_source) in PARTNERS:
            if parent != body_id:
                continue
            a_km = ((mass + pair_mass) * years ** 2) ** (1.0 / 3.0) * au_km
            pair = named(pair_id, body_id, pair_ko, pair_en, "star", "companion")
            pair.update({"radius_km": sig(pair_radius * SUN_RADIUS_KM, 4), "orbit_radius_km": sig(a_km, 5), "distance_ly": None,
                         "landable": False, "mass_kg": sig(pair_mass * SUN_MASS_KG, 4), "solar_masses": pair_mass, "temperature_k": pair_teff,
                         "solar_radii": pair_radius, "solar_luminosities": pair_light, "orbital_period_days": sig(years * 365.25, 7),
                         "elements": fixed(sig(2451545.0 + (nearest - 2000.0) * 365.25, 9), a_km, e, 0.0, 0.0, 0.0, 0.0, sig(years * 365.25, 7)),
                         "notes": ["두 별은 서로의 무게중심을 돕니다. 게임에서는 큰 별을 가운데 두고 그리고, 궤도면 방향은 그림용입니다."],
                         "provenance": {"radius_km": pair_source, "mass_kg": pair_source, "orbital_period_days": pair_source,
                                        "temperature_k": pair_source, "solar_luminosities": pair_source, "orbit_radius_km": "kepler_third",
                                        "elements": "kepler_third", "position": "kepler_third", "landable": "game_rule"}})
            result.append(pair)
            if a_km < math.sqrt(light) * au_km:
                inner += pair_mass
        # 별빛은 거리의 제곱으로 약해지므로, 밝기의 제곱근(AU)만큼 떨어지면 지구의 햇빛과 같아진다.
        away = math.sqrt(light)
        days = math.sqrt(away ** 3 / inner) * 365.25
        phase = sum(ord(ch) for ch in body_id) * 37 % 360
        result.append(imagined(body_id + ".isle", body_id, isle, en + " Station", gravity,
                               f"{ko} 별은 실제이지만 이 작은 정거장은 게임을 위해 상상한 곳입니다. 별빛이 지구의 햇빛만큼 비치는 거리에 두었습니다.",
                               fixed(2451545.0, away * au_km, 0.0, 0.0, 0.0, 0.0, float(phase), sig(days, 6))))
    return result


def far_bodies(au_km, ly_per_pc):
    result = famous_stars(au_km, ly_per_pc)
    for body_id, ko, en, kind, ra, dec, pc, teff, radius, mass in HOSTS:
        body = named(body_id, None, ko, en, kind, "host")
        provenance = {"distance_ly": "exoplanet_archive", "position": "exoplanet_archive", "mass_kg": "exoplanet_archive",
                      "landable": "game_rule"}
        body.update({"radius_km": None if radius is None else sig(radius * SUN_RADIUS_KM, 5), "orbit_radius_km": None,
                     "distance_ly": sig(pc * ly_per_pc, 6), "distance_pc": pc, "landable": False,
                     "mass_kg": sig(mass * SUN_MASS_KG, 5), "solar_masses": mass, "temperature_k": teff,
                     "ra_deg": ra, "dec_deg": dec, "notes": [], "provenance": provenance})
        if radius is not None:
            provenance["radius_km"] = "exoplanet_archive"
        if kind == "pulsar":
            body["spin_period_s"] = 0.0062185319484
            body["notes"] = ["지름 약 20 km의 중성자별입니다. 반지름은 직접 잰 값이 아니어서 비워 두었습니다."]
        result.append(body)
        if body_id == "kepler16":
            companion = named("kepler16.star-b", "kepler16", "케플러-16 B", "Kepler-16 B", "star", "companion")
            companion.update({"radius_km": sig(0.229 * SUN_RADIUS_KM, 4), "orbit_radius_km": sig(0.2257 * au_km, 6),
                              "distance_ly": None, "landable": False, "mass_kg": sig(0.2054 * SUN_MASS_KG, 5),
                              "solar_masses": 0.2054, "temperature_k": 3138.0, "orbital_period_days": 41.077777,
                              "elements": fixed(2457573.0995, 0.2257 * au_km, 0.15962, 0.0, 0.0, 0.0, 0.0, 41.077777),
                              "notes": ["두 별은 서로의 무게중심을 돕니다. 게임에서는 별 A를 가운데 두고 그립니다."],
                              "provenance": {k: "kepler16_binary" for k in
                                             ("radius_km", "orbit_radius_km", "mass_kg", "orbital_period_days", "elements", "position")}})
            companion["provenance"]["landable"] = "game_rule"
            result.append(companion)
        for row in EXOPLANETS:
            if row[1] == body_id:
                result.append(exoplanet(row, au_km))
                if row[0] == "kepler16.b":
                    result.append(imagined("kepler16.moon", "kepler16.b", "두그림자", "Two Shadows", 2.4,
                                           "케플러-16b는 실제 행성이지만 이 달은 게임을 위해 상상한 곳입니다. 케플러-16b의 달은 아직 발견되지 않았습니다.",
                                           fixed(2451545.0, 1070400.0, 0.0, 0.0, 0.0, 0.0, 40.0, 16.0)))
    for body_id, ko, en, source, ra, dec, ly, solar in BLACK_HOLES:
        body = named(body_id, None, ko, en, "blackhole", "supermassive" if solar > 1e5 else "stellar")
        mass = solar * SUN_MASS_KG
        body.update({"radius_km": sig(2.0 * G_SI * mass / C_M_S ** 2 / 1000.0, 4), "orbit_radius_km": None,
                     "distance_ly": sig(ly, 4), "landable": False, "mass_kg": sig(mass, 4), "solar_masses": solar,
                     "ra_deg": ra, "dec_deg": dec, "notes": [],
                     "provenance": {"radius_km": "schwarzschild", "distance_ly": source, "mass_kg": source,
                                    "position": source, "landable": "game_rule"}})
        result.append(body)
        if body_id == "gaiabh1":
            companion = named("gaiabh1.star", "gaiabh1", "가이아 BH1의 짝별", "Gaia BH1 companion", "star", "companion")
            companion.update({"radius_km": sig(0.99 * SUN_RADIUS_KM, 4), "orbit_radius_km": sig(1.40 * au_km, 5),
                              "distance_ly": None, "landable": False, "mass_kg": sig(0.93 * SUN_MASS_KG, 4), "solar_masses": 0.93,
                              "temperature_k": 5850.0, "orbital_period_days": 185.6,
                              "elements": fixed(2457388.5, 1.40 * au_km, 0.45, 0.0, 0.0, 0.0, 0.0, 185.6),
                              "notes": ["태양과 꼭 닮은 별이 보이지 않는 짝을 돌고 있어서 블랙홀을 찾았습니다."],
                              "provenance": {k: "gaia_bh1" for k in
                                             ("radius_km", "orbit_radius_km", "mass_kg", "orbital_period_days", "elements", "position")}})
            companion["provenance"]["landable"] = "game_rule"
            result.append(companion)
    andromeda = named("andromeda", None, "안드로메다 은하", "Andromeda Galaxy (M31)", "galaxy", "spiral")
    andromeda.update({"radius_km": None, "orbit_radius_km": None, "distance_ly": sig(0.77e6 * ly_per_pc, 3), "landable": False,
                      "mass_kg": None, "ra_deg": 10.6847100, "dec_deg": 41.2687500, "notes": [],
                      "provenance": {"distance_ly": "cosmicflows3", "position": "cosmicflows3", "landable": "game_rule"}})
    result.append(andromeda)
    result.append(imagined("andromeda.library", "andromeda", "맨뒷장", "The Last Page", 3.2,
                           "안드로메다 은하는 실제이지만 이 별과 도서관은 게임을 위해 상상한 곳입니다."))
    return result


def exoplanet(row, au_km):
    body_id, parent, ko, en, period, a, e, radius, radius_measured, mass, mass_kind, teq, year, _village = row
    body = named(body_id, parent, ko, en, "planet", "gas" if radius > 4.0 else "rocky")
    notes = ["궤도가 놓인 방향과 출발 위치는 알려지지 않아 그림용으로 정했습니다. 크기 비율과 도는 주기는 실제 값입니다."]
    if mass_kind == "Msini":
        notes.append("질량은 '적어도 이만큼'이라는 값입니다.")
    if not radius_measured:
        notes.append("반지름은 질량에서 어림한 값입니다.")
    phase = sum(ord(ch) for ch in body_id) * 37 % 360
    body.update({
        "radius_km": sig(radius * EARTH_EQ_RADIUS_KM, 5), "orbit_radius_km": sig(a * au_km, 6), "orbit_radius_au": a,
        "distance_ly": None, "landable": True, "mass_kg": sig(mass * EARTH_MASS_KG, 4),   # 마을은 src/content/exo_worlds.gd 가 만든다
        "orbital_period_days": period, "surface_gravity_ms2": sig(9.80 * mass / radius ** 2, 3),
        "equilibrium_temperature_k": teq, "discovery_year": year,
        "elements": fixed(2451545.0, a * au_km, e, 0.0, 0.0, 0.0, float(phase), period), "notes": notes,
        "provenance": {"radius_km": "exoplanet_archive" if radius_measured else "exoplanet_derived",
                       "orbit_radius_km": "exoplanet_archive", "orbital_period_days": "exoplanet_archive",
                       "mass_kg": "exoplanet_archive", "surface_gravity_ms2": "exoplanet_derived",
                       "elements": "exoplanet_derived", "position": "exoplanet_derived", "landable": "game_rule"},
    })
    return body
