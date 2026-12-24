# 데이터 출처

게임이 쓰는 실제 천문 수치는 2026-12-24에 아래 공개 자료에서 직접 받아 `tools/`의 스크립트로 옮겼습니다.
게임은 만들어진 파일만 읽고, 실행 중에는 네트워크를 쓰지 않습니다.

| 만드는 스크립트 | 결과 | 담긴 것 |
|---|---|---|
| `tools/build_catalog.py` + `tools/catalog_far.py` | `data/catalog/bodies.json` | 게임에서 볼 수 있는 천체 61개: 태양, 행성 8, 왜행성 5, 위성, 외계행성, 펄서, 블랙홀 4, 안드로메다 |
| `tools/build_cosmos.py` | `data/cosmos/` | 은하 지도: 맨눈 별 8,785개, 행성을 거느린 별 4,849개, 성단 2,185개, 은하 44,144개 |
| `tools/build_letters.py` | `data/letters/letters.json` | 우주 이론 편지 54통(편지마다 출처 링크) |

값마다 `관측값(observed)` · `모델값(modelled)` · `게임 설정(generated)`을 적습니다. 확인하지 못한 값은 `null`이고, 화면에는 "확인한 값 없음"으로 나옵니다.

## 태양계

| 출처 키 | 자료 | 쓰는 값 | 상태 |
|---|---|---|---|
| `jpl_planet_phys` | [JPL SSD — Planetary Physical Parameters](https://ssd.jpl.nasa.gov/planets/phys_par.html) | 8행성 반지름, 질량, 자전·공전 주기 | 관측값 |
| `jpl_dwarf_phys` | 위 자료와 Small-Body Database | 왜행성 반지름, 질량, 자전 주기 | 관측값 |
| `jpl_approx_pos` | [JPL SSD — Approximate Positions of the Planets](https://ssd.jpl.nasa.gov/planets/approx_pos.html) Table 1 | 케플러 요소와 세기당 변화율(1800–2050) | 모델값 |
| `jpl_sbdb` | [JPL Small-Body Database](https://ssd.jpl.nasa.gov/tools/sbdb_lookup.html) | 왜행성 궤도 요소 | 모델값 |
| `horizons_moons` | [JPL Horizons](https://ssd.jpl.nasa.gov/horizons/) | 위성의 2027-01-01 접촉 궤도 요소 | 모델값 |
| `jpl_sat_elem` | [JPL SSD — Planetary Satellite Mean Elements](https://ssd.jpl.nasa.gov/sats/elem/) | 달 평균 궤도 요소, 세차 주기 | 모델값 |
| `jpl_sat_phys`, `jpl_sat_gm` | [JPL SSD — Planetary Satellite Physical Parameters](https://ssd.jpl.nasa.gov/sats/phys_par/) | 위성 반지름, GM과 거기서 유도한 질량·중력 | 관측값·파생값 |
| `nssdca_sun` | [NASA NSSDCA — Sun Fact Sheet](https://nssdc.gsfc.nasa.gov/planetary/factsheet/sunfact.html) | 태양 반지름, 질량 | 관측값 |

상수(천문단위, 황도 경사, 광속, G)는 [JPL Astrodynamic Parameters](https://ssd.jpl.nasa.gov/astro_par.html)에서 가져왔습니다.

## 태양계 밖

| 출처 키 | 자료 | 쓰는 값 |
|---|---|---|
| `exoplanet_archive` | [NASA Exoplanet Archive](https://exoplanetarchive.ipac.caltech.edu/) (pscomppars) | 외계행성 6,488개, 별 4,877개. 프록시마, TRAPPIST-1, 케플러-16, PSR B1257+12의 값 |
| `kepler16_binary` | [Kepler-16](https://en.wikipedia.org/wiki/Kepler-16) | 쌍성 궤도와 별 B |
| `gaia_bh1` | [El-Badry et al. 2023](https://arxiv.org/abs/2209.06833) | 가이아 BH1 질량, 거리, 공전 주기 |
| `cygnus_x1` | [Miller-Jones et al. 2021](https://arxiv.org/abs/2102.09091) | 백조자리 X-1 질량 21.2 ± 2.2 태양질량. 2025년 연구들은 더 작은 값(13.8~17.5)을 냅니다 |
| `sgr_a` | [GRAVITY Collaboration 2022](https://arxiv.org/abs/2112.07478) | 궁수자리 A* 질량과 거리 |
| `m87_eht` | [ESO eso1907](https://www.eso.org/public/news/eso1907/) | M87* 질량과 거리 |
| `cosmicflows3` | [Cosmicflows-3](https://arxiv.org/abs/1605.01765) | 안드로메다 거리 |

## 은하 지도 (`data/cosmos/`)

| 무엇 | 자료 | 메모 |
|---|---|---|
| 밤하늘의 별 | [Hipparcos Catalogue, VizieR I/239](https://vizier.cfa.harvard.edu/viz-bin/VizieR?-source=I/239/hip_main) | 6.5등급보다 밝은 별. 거리는 1/시차. 시차가 0.3 mas 이하인 별은 6,000광년에 놓았습니다 |
| 행성을 거느린 별 | NASA Exoplanet Archive | 거리를 아는 4,849개만 지도에 올립니다 |
| 구상성단 145개 | [Harris, VizieR VII/202](https://vizier.cfa.harvard.edu/viz-bin/VizieR?-source=VII/202) | |
| 산개성단 2,040개 | [Dias+, VizieR B/ocl](https://vizier.cfa.harvard.edu/viz-bin/VizieR?-source=B/ocl/clusters) | |
| 은하 43,000여 개 | [2MASS Redshift Survey, VizieR J/ApJS/199/26](https://vizier.cfa.harvard.edu/viz-bin/VizieR?-source=J/ApJS/199/26/table3) | 거리는 적색편이 ÷ 70 km/s/Mpc 로 어림한 값입니다 |
| 가까운 은하 869개 | [Updated Nearby Galaxy Catalog, VizieR J/AJ/145/101](https://vizier.cfa.harvard.edu/viz-bin/VizieR?-source=J/AJ/145/101/catalog) | |
| 보이저 1호 위치 | JPL Horizons | 2026-12-25 기준 173.51 AU |

은하수의 나선팔 그림은 관측 자료가 아니라 모양을 흉내 낸 그림이고, 그 위의 별·성단·블랙홀 위치만 실제 값입니다.

## 계산한 값

- 행성 궤도 긴반지름(km) = a(au) × 149,597,870.7
- 항성 거리(광년) = 1000 ÷ 시차(mas) × 3.261563777
- 위성 질량 = GM ÷ 6.67430×10⁻¹¹, 표면 중력 = GM ÷ 평균 반지름²
- 사건의 지평선 반지름 = 2GM/c²
- 외계행성의 표면 중력은 지구를 1로 두고 질량 ÷ 반지름². 질량을 모르는 행성은 `null`

## 궤도 모델 검증

`tests/fixtures/`에 [JPL Horizons API](https://ssd.jpl.nasa.gov/api/horizons.api)(DE441)에서 받은 황도 좌표가 있습니다.
`tests/suites/test_catalog.gd`가 `ephemeris.gd`의 결과를 이 값과 비교합니다.

| 대상 | 방향 오차(최대) | 허용 |
|---|---|---|
| 행성 8개 | 0.074° | 0.25° |
| 왜행성 5개 | 0.032° | 0.5° |
| 달 | 2.49° | 6° |
| 미마스 / 엔셀라두스 | 12.64° / 3.14° | 15° / 5° |
| 다른 위성 | 1.73° | 2.5° |

달은 평균 요소만 써서 출차·변동이 빠져 있습니다. 미마스는 테티스와 서로 끌어당겨 몇 해 만에 10° 넘게 밀리는데, 이 모델은 그 효과를 넣지 않았습니다.
게임에서는 화면 배치에만 씁니다.

## 이용 조건 메모

- NASA/JPL 자료는 공개 수치만 사용했고, NASA·JPL의 보증이나 제휴를 뜻하지 않습니다.
- This research has made use of the NASA Exoplanet Archive, which is operated by the California Institute of Technology,
  under contract with the National Aeronautics and Space Administration under the Exoplanet Exploration Program.
- This research has made use of the VizieR catalogue access tool, CDS, Strasbourg, France.
- Hipparcos: ESA 1997, The Hipparcos and Tycho Catalogues, ESA SP-1200.
- 2MASS Redshift Survey: Huchra et al. 2012, ApJS 199, 26.

## 상상으로 만든 것

우주 우체국과 집배원, 이웃과 그들의 말, 부탁과 놀이, 꼬마 행성의 모양·크기·지형, 자원과 시설, 우표값과 이동 시간은 모두 게임 설정입니다.
**두그림자**(케플러-16 둘레를 도는 달)와 **맨뒷장**(안드로메다의 도서관)은 있는지 확인되지 않은 상상의 장소이고, 화면에도 그렇게 적습니다.
실제로 이 천체들에서 생명체가 발견된 적은 없습니다.
