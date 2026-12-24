# 데이터 출처

게임이 쓰는 실제 천문 수치는 2026-12-24에 아래 공개 자료에서 직접 조회해 `tools/build_catalog.py`에 옮겨 적었고,
그 스크립트가 `data/catalog/bodies.json`을 만듭니다. 게임은 이 JSON만 읽으며 실행 중에는 네트워크를 쓰지 않습니다.

| 출처 키 | 자료 | 쓰는 값 | 상태 |
|---|---|---|---|
| `jpl_planet_phys` | [JPL SSD — Planetary Physical Parameters](https://ssd.jpl.nasa.gov/planets/phys_par.html) | 8행성 평균·적도 반지름, 질량, 자전·공전 주기 | 관측값 |
| `jpl_approx_pos` | [JPL SSD — Approximate Positions of the Planets](https://ssd.jpl.nasa.gov/planets/approx_pos.html) Table 1 | 케플러 요소와 세기당 변화율(1800–2050 AD) | 모델값 |
| `jpl_planet_gravity` | 같은 표의 적도 중력([*] 유도값) | 행성 표면 중력 — 점프 높이에 사용 | 파생값 |
| `jpl_sat_gravity_derived` | 위성 GM ÷ 평균 반지름² | 달 표면 중력 1.624 m/s² | 파생값 |
| `jpl_sat_phys` | [JPL SSD — Planetary Satellite Physical Parameters](https://ssd.jpl.nasa.gov/sats/phys_par/) | 달 평균 반지름, GM | 관측값 |
| `jpl_sat_mass_derived` | 위와 같음 | 달 질량 = GM ÷ G | 파생값 |
| `jpl_sat_elem` | [JPL SSD — Planetary Satellite Mean Elements](https://ssd.jpl.nasa.gov/sats/elem/) | 달 평균 궤도 요소, 근점·교점 세차 주기 | 모델값 |
| `nssdca_sun` | [NASA NSSDCA — Sun Fact Sheet](https://nssdc.gsfc.nasa.gov/planetary/factsheet/sunfact.html) | 태양 반지름, 질량 | 관측값 |
| `gaia_dr3` | [ESA Gaia Archive](https://gea.esac.esa.int/archive/) `gaiadr3.gaia_source` | 프록시마 센타우리, 바너드별의 적경·적위·시차 | 관측값 |
| `hipparcos_new` | Gaia Archive `public.hipparcos_newreduction` (van Leeuwen 2007) | 시리우스(HIP 32349)의 적경·적위·시차 | 관측값 |
| `game_rule` | 이 게임 | 착륙 가능 여부 | 게임 설정 |

상수(천문단위, 황도 경사, 광속, G)는 [JPL Astrodynamic Parameters](https://ssd.jpl.nasa.gov/astro_par.html)에서 가져왔습니다.

## 계산한 값

- 행성 궤도 긴반지름(km) = a(au) × 149,597,870.7
- 항성 거리(광년) = 1000 ÷ 시차(mas) × 3.261563777 — 프록시마 4.2465, 바너드별 5.9629, 시리우스 8.6009
- 달 질량 = 4902.800 km³/s² ÷ 6.67430×10⁻¹¹ = 7.3458×10²² kg
- 항성 방향: 적경·적위를 황도 경사 23.43929111°로 돌려 황도 좌표로 바꿉니다. 고유운동은 반영하지 않습니다.

## 궤도 모델 검증

`tests/fixtures/horizons_vectors.json`에 [JPL Horizons API](https://ssd.jpl.nasa.gov/api/horizons.api)(DE441)에서 받은
태양 중심 황도 좌표가 있습니다(2026-01-01, 2027-01-01, 2027-07-01, 2030-01-01 00:00 TDB). 테스트는 `ephemeris.gd`의 결과를 이 값과 비교합니다.

| 대상 | 방향 오차(최대) | 거리 오차(최대) | 허용 |
|---|---|---|---|
| 행성 8개 × 4시각 | 0.074° | 0.080% | 0.25° / 0.5% |
| 달(지구 기준) × 4시각 | 2.49° | 1.13% | 6° / 6% |

달은 평균 요소만 쓰고 출차·변동 같은 섭동항을 넣지 않아 오차가 큽니다. 게임에서는 화면 배치에만 씁니다.
지구 위치는 지구–달 질량중심 값을 쓰며, 지구 중심과의 차이는 약 4,700 km 이하입니다.

## 확인하지 않은 값

인근 항성의 반지름과 질량은 조회하지 않아 `null`입니다. 게임 화면에는 "확인한 값 없음"으로 나옵니다.

## 이용 조건 메모

- NASA/JPL 자료는 공개 수치만 사용했고, NASA·JPL의 보증이나 제휴를 뜻하지 않습니다.
- Gaia: This work has made use of data from the European Space Agency (ESA) mission Gaia (https://www.cosmos.esa.int/gaia),
  processed by the Gaia Data Processing and Analysis Consortium (DPAC).
- Hipparcos: ESA Hipparcos 임무 자료의 재처리판(van Leeuwen 2007)입니다.

## 상상으로 만든 것

꼬마 행성의 모양·크기·지형, 자원 노드와 매장량, 원주민(달토끼, 화성 꼬물이, 수성 돌돌이, 금성 구름이)과 그 소원·문화교류 놀이,
숨은 보물, 행성별 햇빛 배율, 이동 시간과 연료, 시설 수치는 모두 게임 설정입니다. 햇빛 배율과 자원 분포는 실제 특징(태양과의 거리, 금성의 구름 등)에서 착안했을 뿐 실측값이 아닙니다. 실제 이 천체들에서 생명체가 발견된 적은 없고, 실제 지표와 자원을 나타내지 않습니다.
