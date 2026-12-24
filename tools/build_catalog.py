#!/usr/bin/env python3
"""UNIVERSE 360 천체 카탈로그 생성기.

공개 자료에서 직접 조회한 수치를 그대로 옮겨 적고(아래 표), 파생값(km 환산, 광년 환산,
질량 환산)을 계산해 data/catalog/bodies.json 을 만든다. 게임은 이 JSON 만 읽으며
실행 중에는 네트워크를 사용하지 않는다.

    python tools/build_catalog.py

수치를 고칠 때는 반드시 출처 페이지를 다시 조회하고 RETRIEVED 값을 갱신한다.
확인하지 못한 값은 None(null)으로 두고 추정값을 넣지 않는다.
"""
import json
import math
import os

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data", "catalog", "bodies.json")

# ── 상수 (JPL "Astrodynamic Parameters", https://ssd.jpl.nasa.gov/astro_par.html) ──
AU_KM = 149597870.7              # au = 149597870700 m (IAU 2012 Resolution B1)
G_SI = 6.67430e-11               # 2018 CODATA
C_M_S = 299792458.0
JULIAN_YEAR_D = 365.25
OBLIQUITY_ARCSEC = 84381.448     # obliquity of ecliptic (J2000) [IAU 1976]
GM_SUN_M3_S2 = 1.32712440041279419e20
LY_KM = C_M_S * JULIAN_YEAR_D * 86400.0 / 1000.0
PC_KM = AU_KM * 648000.0 / math.pi
LY_PER_PC = PC_KM / LY_KM

RETRIEVED_JPL = "2026-12-24T00:53Z"
RETRIEVED_GAIA = "2026-12-24T00:56Z"
RETRIEVED_HIP = "2026-12-24T02:04Z"

NASA_NOTE = "NASA/JPL 공개 수치 자료. 수치만 사용하며 NASA·JPL의 보증이나 제휴를 뜻하지 않습니다."

SOURCES = {
    "jpl_approx_pos": {
        "title": "JPL SSD — Approximate Positions of the Planets (Table 1)",
        "source_url": "https://ssd.jpl.nasa.gov/planets/approx_pos.html",
        "retrieved_at": RETRIEVED_JPL,
        "data_status": "modelled",
        "epoch": "J2000.0 (JD 2451545.0 TDB), 유효 구간 1800–2050 AD",
        "license_note": NASA_NOTE + " J2000 평균 황도·춘분점 기준 케플러 요소와 세기당 변화율. 근사 모델이며 정밀 천체력이 아닙니다.",
    },
    "jpl_planet_phys": {
        "title": "JPL SSD — Planetary Physical Parameters",
        "source_url": "https://ssd.jpl.nasa.gov/planets/phys_par.html",
        "retrieved_at": RETRIEVED_JPL,
        "data_status": "observed",
        "epoch": None,
        "license_note": NASA_NOTE,
    },
    "jpl_sat_phys": {
        "title": "JPL SSD — Planetary Satellite Physical Parameters",
        "source_url": "https://ssd.jpl.nasa.gov/sats/phys_par/",
        "retrieved_at": RETRIEVED_JPL,
        "data_status": "observed",
        "epoch": None,
        "license_note": NASA_NOTE,
    },
    "jpl_sat_mass_derived": {
        "title": "JPL SSD 위성 GM ÷ CODATA 2018 G (파생값)",
        "source_url": "https://ssd.jpl.nasa.gov/sats/phys_par/",
        "retrieved_at": RETRIEVED_JPL,
        "data_status": "modelled",
        "epoch": None,
        "license_note": NASA_NOTE + " 질량은 GM(4902.800 km^3/s^2)을 G(6.67430e-11)로 나눈 파생값입니다.",
    },
    "jpl_planet_gravity": {
        "title": "JPL SSD — Planetary Physical Parameters (적도 중력, 표의 [*] 유도값)",
        "source_url": "https://ssd.jpl.nasa.gov/planets/phys_par.html",
        "retrieved_at": RETRIEVED_JPL,
        "data_status": "modelled",
        "epoch": None,
        "license_note": NASA_NOTE + " 표에서 다른 값으로부터 유도했다고 표시된([*]) 적도 중력입니다.",
    },
    "jpl_sat_gravity_derived": {
        "title": "JPL SSD 위성 GM ÷ 평균 반지름² (파생값)",
        "source_url": "https://ssd.jpl.nasa.gov/sats/phys_par/",
        "retrieved_at": RETRIEVED_JPL,
        "data_status": "modelled",
        "epoch": None,
        "license_note": NASA_NOTE + " 표면 중력은 GM(4902.800 km^3/s^2)을 평균 반지름(1737.4 km)의 제곱으로 나눈 파생값입니다.",
    },
    "jpl_sat_elem": {
        "title": "JPL SSD — Planetary Satellite Mean Elements",
        "source_url": "https://ssd.jpl.nasa.gov/sats/elem/",
        "retrieved_at": RETRIEVED_JPL,
        "data_status": "modelled",
        "epoch": "2000-01-01.5 TDB, 황도 기준 평균 요소 (DE405/LE405)",
        "license_note": NASA_NOTE + " 평균 요소와 세차 주기만 사용한 단순 모델이며 섭동항은 포함하지 않습니다.",
    },
    "nssdca_sun": {
        "title": "NASA NSSDCA — Sun Fact Sheet",
        "source_url": "https://nssdc.gsfc.nasa.gov/planetary/factsheet/sunfact.html",
        "retrieved_at": RETRIEVED_JPL,
        "data_status": "observed",
        "epoch": None,
        "license_note": "NASA NSSDCA 공개 수치 자료. 수치만 사용합니다.",
    },
    "gaia_dr3": {
        "title": "ESA Gaia DR3 — gaiadr3.gaia_source (Gaia Archive TAP)",
        "source_url": "https://gea.esac.esa.int/archive/",
        "retrieved_at": RETRIEVED_GAIA,
        "data_status": "observed",
        "epoch": "Gaia DR3 기준 시각 J2016.0 (ICRS)",
        "license_note": "This work has made use of data from the European Space Agency (ESA) mission Gaia (https://www.cosmos.esa.int/gaia), processed by the Gaia Data Processing and Analysis Consortium (DPAC). 거리는 1/시차로 환산했고 고유운동은 반영하지 않았습니다.",
    },
    "hipparcos_new": {
        "title": "Hipparcos, the New Reduction (van Leeuwen 2007) — Gaia Archive public.hipparcos_newreduction",
        "source_url": "https://gea.esac.esa.int/archive/",
        "retrieved_at": RETRIEVED_HIP,
        "data_status": "observed",
        "epoch": "Hipparcos 기준 시각 J1991.25 (ICRS)",
        "license_note": "ESA Hipparcos 임무 자료(van Leeuwen 2007 재처리). 시리우스는 너무 밝아 Gaia DR3에 없어 Hipparcos 시차를 사용했습니다. 거리는 1/시차로 환산했습니다.",
    },
    "game_rule": {
        "title": "UNIVERSE 360 게임 규칙",
        "source_url": None,
        "retrieved_at": None,
        "data_status": "generated",
        "epoch": None,
        "license_note": "착륙 가능 여부, 자원, 지형, 이동 비용은 게임 설정이며 관측 자료가 아닙니다.",
    },
}

# ── JPL approx_pos Table 1 (1800 AD – 2050 AD): a[au] e I[deg] L[deg] long.peri[deg] long.node[deg], 아래 줄은 세기당 변화율 ──
ELEMENTS = {
    "mercury": ((0.38709927, 0.20563593, 7.00497902, 252.25032350, 77.45779628, 48.33076593),
                (0.00000037, 0.00001906, -0.00594749, 149472.67411175, 0.16047689, -0.12534081)),
    "venus": ((0.72333566, 0.00677672, 3.39467605, 181.97909950, 131.60246718, 76.67984255),
              (0.00000390, -0.00004107, -0.00078890, 58517.81538729, 0.00268329, -0.27769418)),
    "earth": ((1.00000261, 0.01671123, -0.00001531, 100.46457166, 102.93768193, 0.0),
              (0.00000562, -0.00004392, -0.01294668, 35999.37244981, 0.32327364, 0.0)),
    "mars": ((1.52371034, 0.09339410, 1.84969142, -4.55343205, -23.94362959, 49.55953891),
             (0.00001847, 0.00007882, -0.00813131, 19140.30268499, 0.44441088, -0.29257343)),
    "jupiter": ((5.20288700, 0.04838624, 1.30439695, 34.39644051, 14.72847983, 100.47390909),
                (-0.00011607, -0.00013253, -0.00183714, 3034.74612775, 0.21252668, 0.20469106)),
    "saturn": ((9.53667594, 0.05386179, 2.48599187, 49.95424423, 92.59887831, 113.66242448),
               (-0.00125060, -0.00050991, 0.00193609, 1222.49362201, -0.41897216, -0.28867794)),
    "uranus": ((19.18916464, 0.04725744, 0.77263783, 313.23810451, 170.95427630, 74.01692503),
               (-0.00196176, -0.00004397, -0.00242939, 428.48202785, 0.40805281, 0.04240589)),
    "neptune": ((30.06992276, 0.00859048, 1.77004347, -55.12002969, 44.96476227, 131.78422574),
                (0.00026291, 0.00005105, 0.00035372, 218.45945325, -0.32241464, -0.00508664)),
}

# ── JPL Planetary Physical Parameters: 적도 반지름[km], 평균 반지름[km], 질량[10^24 kg], 항성 자전 주기[d], 항성 공전 주기[y] ──
PHYSICAL = {
    "mercury": (2440.53, 2439.4, 0.330103, 58.6462, 0.2408467),
    "venus": (6051.8, 6051.8, 4.86731, -243.018, 0.61519726),
    "earth": (6378.1366, 6371.0084, 5.97217, 0.99726968, 1.0000174),
    "mars": (3396.19, 3389.50, 0.641691, 1.02595676, 1.8808476),
    "jupiter": (71492.0, 69911.0, 1898.125, 0.41354, 11.862615),
    "saturn": (60268.0, 58232.0, 568.317, 0.44401, 29.447498),
    "uranus": (25559.0, 25362.0, 86.8099, -0.71833, 84.016846),
    "neptune": (24764.0, 24622.0, 102.4092, 0.67125, 164.79132),
}

PLANET_NAMES = [
    ("mercury", "수성", "Mercury"), ("venus", "금성", "Venus"), ("earth", "지구", "Earth"),
    ("mars", "화성", "Mars"), ("jupiter", "목성", "Jupiter"), ("saturn", "토성", "Saturn"),
    ("uranus", "천왕성", "Uranus"), ("neptune", "해왕성", "Neptune"),
]
# JPL Planetary Physical Parameters: 적도 중력 [m/s^2] (표의 [*] 유도값)
GRAVITY = {"mercury": 3.70, "venus": 8.87, "earth": 9.80, "mars": 3.71, "jupiter": 24.79, "saturn": 10.44,
           "uranus": 8.87, "neptune": 11.15}
GAS_GIANTS = {"jupiter", "saturn", "uranus", "neptune"}
LANDABLE = {"sol.mercury", "sol.venus", "sol.earth.moon", "sol.mars"}  # 게임 규칙: 암석 천체(지구 제외)

# ── 달: JPL sats/phys_par (GM, 평균 반지름), sats/elem (평균 요소) ──
MOON_GM_KM3_S2 = 4902.800
MOON_RADIUS_KM = 1737.4
MOON_ELEMENTS = {
    "frame": "ecliptic", "epoch_jd": 2451545.0,
    "a_km": 384400.0, "e": 0.0554, "arg_peri_deg": 318.15, "mean_anomaly_deg": 135.27,
    "i_deg": 5.16, "node_deg": 125.08, "period_days": 27.322,
    "apsis_period_yr": 5.997, "node_period_yr": 18.600,
}

# ── 태양: NSSDCA Sun Fact Sheet ──
SUN_RADIUS_KM = 695700.0
SUN_MASS_KG = 1988400.0e24

# ── 인근 항성: (id, 한글, 영문, 출처, 식별자, ra[deg], dec[deg], 시차[mas], 시차 오차[mas]) ──
STARS = [
    ("nearby.proxima-centauri", "프록시마 센타우리", "Proxima Centauri", "gaia_dr3",
     "Gaia DR3 5853498713190525696", 217.39232147200883, -62.67607511676666, 768.0665391873573, 0.049872905),
    ("nearby.barnards-star", "바너드별", "Barnard's Star", "gaia_dr3",
     "Gaia DR3 4472832130942575872", 269.44850252543836, 4.739420051112412, 546.975939730948, 0.040116355),
    ("nearby.sirius", "시리우스", "Sirius", "hipparcos_new",
     "HIP 32349", 101.2885410520664, -16.713143062644765, 379.21, 1.58),
]


def sig(value, digits=7):
    """파생값을 유효숫자 digits 자리로 정리한다."""
    if value == 0:
        return 0.0
    return float(f"{value:.{digits}g}")


def planet(key, ko, en):
    eq_r, mean_r, mass_e24, rot_d, period_y = PHYSICAL[key]
    base, rate = ELEMENTS[key]
    body_id = "sol." + key
    notes = []
    if key == "earth":
        notes.append("궤도 요소는 지구–달 질량중심(EM Bary) 값입니다. 지구 중심과의 차이는 약 4,700 km 이하입니다.")
    return {
        "id": body_id, "parent_id": "sol", "name": f"{ko} ({en})", "name_ko": ko, "name_en": en,
        "kind": "planet", "subtype": "gas" if key in GAS_GIANTS else "rocky",
        "radius_km": mean_r, "equatorial_radius_km": eq_r,
        "orbit_radius_km": sig(base[0] * AU_KM, 9), "orbit_radius_au": base[0],
        "distance_ly": None, "landable": body_id in LANDABLE,
        "mass_kg": sig(mass_e24 * 1e24, 7),
        "rotation_period_days": rot_d, "orbital_period_days": sig(period_y * JULIAN_YEAR_D, 8),
        "surface_gravity_ms2": GRAVITY[key],
        "elements": {
            "model": "jpl_approx_pos_table1", "epoch_jd": 2451545.0,
            "a_au": [base[0], rate[0]], "e": [base[1], rate[1]], "i_deg": [base[2], rate[2]],
            "mean_longitude_deg": [base[3], rate[3]], "long_peri_deg": [base[4], rate[4]],
            "long_node_deg": [base[5], rate[5]],
        },
        "notes": notes,
        "provenance": {
            "radius_km": "jpl_planet_phys", "equatorial_radius_km": "jpl_planet_phys",
            "mass_kg": "jpl_planet_phys", "rotation_period_days": "jpl_planet_phys",
            "orbital_period_days": "jpl_planet_phys", "surface_gravity_ms2": "jpl_planet_gravity",
            "orbit_radius_km": "jpl_approx_pos",
            "elements": "jpl_approx_pos", "position": "jpl_approx_pos", "landable": "game_rule",
        },
    }


def star(body_id, ko, en, source, designation, ra, dec, plx, plx_err):
    distance_pc = 1000.0 / plx
    return {
        "id": body_id, "parent_id": None, "name": f"{ko} ({en})", "name_ko": ko, "name_en": en,
        "kind": "star", "subtype": "nearby",
        "radius_km": None, "orbit_radius_km": None,
        "distance_ly": sig(distance_pc * LY_PER_PC, 5), "distance_pc": sig(distance_pc, 6),
        "landable": False, "mass_kg": None,
        "designation": designation, "ra_deg": ra, "dec_deg": dec,
        "parallax_mas": plx, "parallax_error_mas": plx_err,
        "notes": ["반지름·질량은 이번 조회에서 확인하지 않아 비워 두었습니다."],
        "provenance": {
            "distance_ly": source, "parallax_mas": source, "position": source, "landable": "game_rule",
        },
    }


def build():
    bodies = [{
        "id": "sol", "parent_id": None, "name": "태양 (Sun)", "name_ko": "태양", "name_en": "Sun",
        "kind": "star", "subtype": "sun",
        "radius_km": SUN_RADIUS_KM, "orbit_radius_km": None, "distance_ly": None, "landable": False,
        "mass_kg": SUN_MASS_KG, "notes": [],
        "provenance": {"radius_km": "nssdca_sun", "mass_kg": "nssdca_sun", "landable": "game_rule"},
    }]
    for key, ko, en in PLANET_NAMES:
        bodies.append(planet(key, ko, en))
        if key == "earth":
            bodies.append({
                "id": "sol.earth.moon", "parent_id": "sol.earth", "name": "달 (Moon)",
                "name_ko": "달", "name_en": "Moon", "kind": "moon", "subtype": "rocky",
                "radius_km": MOON_RADIUS_KM, "orbit_radius_km": MOON_ELEMENTS["a_km"],
                "distance_ly": None, "landable": True,
                "mass_kg": sig(MOON_GM_KM3_S2 * 1e9 / G_SI, 5),
                "orbital_period_days": MOON_ELEMENTS["period_days"],
                "surface_gravity_ms2": sig(MOON_GM_KM3_S2 * 1e9 / (MOON_RADIUS_KM * 1e3) ** 2, 4),
                "elements": dict(MOON_ELEMENTS, model="jpl_sat_mean_elements"),
                "notes": [],
                "provenance": {
                    "radius_km": "jpl_sat_phys", "mass_kg": "jpl_sat_mass_derived",
                    "surface_gravity_ms2": "jpl_sat_gravity_derived",
                    "orbit_radius_km": "jpl_sat_elem", "orbital_period_days": "jpl_sat_elem",
                    "elements": "jpl_sat_elem", "position": "jpl_sat_elem", "landable": "game_rule",
                },
            })
    for row in STARS:
        bodies.append(star(*row))
    return {
        "catalog_version": 2,
        "generated_by": "tools/build_catalog.py",
        "constants": {
            "au_km": AU_KM, "light_year_km": sig(LY_KM, 12), "ly_per_pc": sig(LY_PER_PC, 10),
            "obliquity_deg": sig(OBLIQUITY_ARCSEC / 3600.0, 10),
            "source": "https://ssd.jpl.nasa.gov/astro_par.html", "retrieved_at": RETRIEVED_JPL,
        },
        "sources": SOURCES,
        "bodies": bodies,
    }


if __name__ == "__main__":
    data = build()
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, "w", encoding="utf-8", newline="\n") as handle:
        json.dump(data, handle, ensure_ascii=False, indent=2)
        handle.write("\n")
    print(f"wrote {os.path.normpath(OUT)}: {len(data['bodies'])} bodies")
