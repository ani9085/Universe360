# 데이터 출처

게임이 쓰는 실제 천문 수치는 2026-12-24에 아래 공개 자료에서 직접 받아 `tools/`의 스크립트로 옮겼습니다.
게임은 만들어진 파일만 읽고, 자료를 받으려고 네트워크를 쓰는 일은 없습니다(친구와 같이 놀 때만 같은 와이파이나 인터넷으로 이어집니다).

| 만드는 스크립트 | 결과 | 담긴 것 |
|---|---|---|
| `tools/build_catalog.py` + `tools/catalog_far.py` | `data/catalog/bodies.json` | 손으로 고른 천체: 태양, 행성 8, 왜행성 5, 위성 21, 이름난 별, 외계행성, 펄서, 블랙홀 4, 안드로메다 |
| `tools/build_cosmos.py` | `data/cosmos/` | 은하 지도: 맨눈 별 8,785개, 행성을 거느린 별 4,849개, 성단 2,185개, 은하 44,144개, 거리를 아는 외계행성 6,460개 |
| `tools/build_letters.py` | `data/letters/letters.json` | 우주 이론 편지 99통(편지마다 출처 링크) |
| `tools/build_skies.py` | `data/worlds/skies.json` | 세계마다 이웃들이 이어 그리는 별자리(별은 Hipparcos의 진짜 별) |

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

## 글로 옮긴 사실을 확인한 곳

화면에 적는 이야기와 한 줄 설명은 아래 자료로 확인했습니다. 편지 99통은 편지마다 출처를 따로 적습니다.

| 내용 | 확인한 곳 |
|---|---|
| 포보스가 화성에 가까워지고 언젠가 고리가 될 수 있음 | [NASA Phobos](https://science.nasa.gov/mars/moons/phobos/), [UC 버클리](https://vcresearch.berkeley.edu/node/19928) |
| 미마스의 허셜 구덩이가 지름의 3분의 1 | [NASA Mimas](https://science.nasa.gov/saturn/moons/mimas) |
| 엔셀라두스의 물기둥이 토성 E 고리를 만듦 | [NASA Cassini](https://science.nasa.gov/missions/cassini/put-a-ring-on-it/) |
| 테티스의 1,000 km 넘는 골짜기 | [NASA, The Great Rift](https://science.nasa.gov/photojournal/the-great-rift/) |
| 디오네의 얼음 절벽 | [NASA, Dione's Surprise](https://science.nasa.gov/photojournal/diones-surprise/) |
| 이아페투스의 흰 쪽과 까만 쪽 | [NASA Iapetus](https://science.nasa.gov/saturn/moons/iapetus/) |
| 에어리얼이 가장 밝고 움브리엘이 가장 어두움 | [NASA Uranus Moons](https://science.nasa.gov/uranus/moons/facts), [NASA Umbriel](https://science.nasa.gov/uranus/moons/umbriel) |
| 하우메아의 네 시간 하루, 마케마케의 이름 | [영국 왕립천문대](https://www.rmg.co.uk/stories/space-astronomy/dwarf-planets-pluto-ceres-haumea-makemake-eris) |
| 에리스 발견과 명왕성이 왜행성이 된 일 | [NASA Eris](https://science.nasa.gov/dwarf-planets/eris/) |
| 세레스의 소금 자국 | [NASA Dawn](https://www.nasa.gov/missions/dawn/mystery-solved-bright-areas-on-ceres-come-from-salty-water-below/) |
| 명왕성의 하트와 푸른 안개 | [NASA New Horizons](https://science.nasa.gov/photojournal/a-heart-on-pluto), [NASA, 10 Things](https://science.nasa.gov/missions/new-horizons/10-things-looking-back-at-pluto/) |
| TRAPPIST-1e의 공기를 웹 망원경이 살피는 중 | [NASA Webb 2025](https://science.nasa.gov/missions/webb/nasa-webb-looks-at-earth-sized-habitable-zone-exoplanet-trappist-1-e) |
| 가장 먼 은하 MoM-z14 | [arXiv 2505.11263](https://arxiv.org/abs/2505.11263), [ESA Webb](https://esawebb.org/news/weic2603/) |
| 관측 가능한 우주의 크기 | [Observable universe](https://en.wikipedia.org/wiki/Observable_universe) |
| 백조자리 X-1의 짝별 | [arXiv 2411.12507](https://arxiv.org/pdf/2411.12507) |
| 가위바위보의 버릇(이긴 손을 또 내고, 지면 바꿈) | [Wang, Xu, Zhou 2014](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC5376050/) |
| 아폴로 15호의 망치와 깃털 | [NASA NSSDCA](https://nssdc.gsfc.nasa.gov/planetary/lunar/apollo_15_feather_drop.html) |
| 프록시마의 2019년 플레어 | [ALMA](https://www.almaobservatory.org/en/press-releases/record-breaking-stellar-flare-from-nearby-star-recorded-in-multiple-wavelengths-for-the-first-time/) |
| 유로파 바다의 물이 지구의 두 배쯤 | [NASA Europa Clipper](https://science.nasa.gov/mission/europa-clipper/why-europa-evidence-for-an-ocean/) |
| 물속 소리의 빠르기 | [Speed of sound](https://en.wikipedia.org/wiki/Speed_of_sound) |
| 이소연이 2008년 4월 8일에 한국 사람으로는 처음 우주에 나가 실험 열여덟 가지를 함 | [Yi So-yeon](https://en.wikipedia.org/wiki/Yi_So-yeon), [Soyuz TMA-12](https://en.wikipedia.org/wiki/Soyuz_TMA-12) |
| 우주 정거장에서 나눠 먹은 김치 | [Space.com](https://www.space.com/5247-south-korean-astronaut-shares-laughs-space-food-station-crew.html) |
| 처음 확인된 외계행성 PSR B1257+12 | [Space.com](https://www.space.com/35253-exoplanet-discovery-anniversary-25-years.html) |
| 갈릴레이가 1609년에 본 달의 산 | [NASA](https://solarsystem.nasa.gov/news/2009/02/25/our-solar-system-galileos-observations-of-the-moon-jupiter-venus-and-the-sun) |
| 알파 센타우리 쪽에서 보면 해가 카시오페이아에 0.5등급 안팎으로 보임(이 게임의 셈은 0.40등급) | [telescope.live](https://telescope.live/gallery/alpha-centauri-8), [Centauri Dreams](https://www.centauri-dreams.org/2013/02/25/looking-back-from-deep-space/) |
| 뉴허라이즌스가 찍은 가까운 별의 자리 바뀜 | [arXiv 2506.21666](https://arxiv.org/abs/2506.21666) |
| 북두칠성 가운데 다섯 별이 함께 움직임 | [NASA APOD](https://science.nasa.gov/image-article/apod-2006-march-17-the-big-dipper-cluster/) |
| 안타레스 이름의 뜻(화성의 맞수) | [Etymonline](https://www.etymonline.com/word/antares) |
| 베텔게우스의 크기(목성 궤도 언저리) | [ESO](https://www.eso.org/public/news/eso0927/), [NASA APOD](https://science.nasa.gov/image-article/apod-1996-january-22-betelgeuse-betelgeuse-betelgeuse/) |
| 수성의 북극성은 용자리 오미크론, 수성과 달의 까만 하늘, 금성에서 별이 안 보임 | [Extraterrestrial sky](https://en.wikipedia.org/wiki/Extraterrestrial_sky), [Omicron Draconis](https://en.wikipedia.org/wiki/Omicron_Draconis) |
| 화성의 북쪽 하늘 한가운데 가까이에 밝은 별이 없음 | [NASA APOD](https://science.nasa.gov/image-article/apod-2019-november-30-star-trails-for-a-red-planet/) |
| 금성의 구름과 타이탄의 안개 | [ESA](https://www.esa.int/Science_Exploration/Space_Science/Chasing_clouds_on_Venus), [NASA](https://science.nasa.gov/image-detail/pia02238) |
| 이오의 아주 옅은 공기 | [NASA APOD](https://science.nasa.gov/image-article/apod-2026-january-20-io-in-true-color/) |
| 공기가 없으면 별이 반짝거리지 않음 | [위스콘신 대학교](https://news.wisc.edu/curiosities-why-do-stars-appear-to-twinkle-in-the-night-sky) |
| 안드로메다 은하는 맨눈으로 보는 가장 먼 것 가운데 하나 | [NASA APOD](https://science.nasa.gov/image-article/apod-2023-march-22-m31-the-andromeda-galaxy/) |
| 오리온 대성운까지의 거리 1,267광년, 백조자리 X-1의 자리 | [Orion Nebula](https://en.wikipedia.org/wiki/Orion_Nebula), [Cygnus X-1](https://en.wikipedia.org/wiki/Cygnus_X-1) |
| 은하 원반에서 멀어질수록 별이 드물어짐(얇은 원반의 두께 척도 300 pc) | [Jurić+ 2008](https://arxiv.org/abs/astro-ph/0510520) |
| 프록시마 b의 자전은 아직 모름(늘 같은 쪽이거나 3:2) | [arXiv 1608.06813](https://arxiv.org/abs/1608.06813) |
| 태양이 태양계 무게의 99.8% | [ESO/NASA](https://supernova.eso.org/exhibition/images/0301B_nasa_sun), [Space.com](https://space.com/42649-solar-mass.html) |
| 가니메데가 수성보다 큼 | [NASA Ganymede](https://science.nasa.gov/jupiter/jupiter-moons/ganymede/facts/) |
| 칼리스토의 오래된 구덩이투성이 얼굴 | [Sky at Night](https://www.skyatnightmagazine.com/solar-system/callisto) |
| 데이모스의 크기(15 × 12 × 11 km)와 두꺼운 먼지 | [NASA Deimos](https://science.nasa.gov/mars/moons/deimos/) |
| 레아가 토성에서 두 번째로 큰 달 | [NASA Rhea](https://science.nasa.gov/saturn/moons/rhea/) |
| 티타니아와 오베론의 이름, 미란다의 절벽 | [NASA Uranus Moons](https://science.nasa.gov/uranus/moons/facts), [NASA APOD](https://science.nasa.gov/image-article/apod-2016-november-27-verona-rupes-tallest-known-cliff-in-the-solar-system/) |
| 트리톤이 거꾸로 돌고, 붙들려 온 천체로 짐작됨 | [NASA Triton](https://science.nasa.gov/neptune/moons/triton) |
| TRAPPIST-1이 목성보다 조금 큼 | [TRAPPIST-1](https://en.wikipedia.org/wiki/TRAPPIST-1) |
| 같은 무게의 블랙홀로 바꿔도 지구는 그대로 돎 | [NASA](https://www.nasa.gov/learning-resources/what-is-a-black-hole/), [NASA Imagine](https://imagine.gsfc.nasa.gov/educators/blackholes/imagine/page26.html) |
| 금성이 거꾸로 도는 까닭은 아직 연구 중 | [Scientific American](https://www.scientificamerican.com/article/why-venus-spins-the-wrong/), [FAPESP 2026](https://agencia.fapesp.br/59093) |
| 화성까지 가는 데 일곱 달쯤 | [Space.com](https://www.space.com/24701-how-long-does-it-take-to-get-to-mars.html) |
| 탐사선으로 가장 가까운 별까지 7만 년 넘게 | [Sky at Night](https://www.skyatnightmagazine.com/space-missions/how-long-voyager-1-one-lightyear-away) |
| 몸속의 철과 칼슘이 별에서 만들어짐 | [NASA Goddard](https://imagine.gsfc.nasa.gov/educators/calcium/got_calcium_litho.html) |
| 외계행성 포베토르와 폴터가이스트의 이름 | [국제천문연맹](https://iauarchive.eso.org/public/themes/naming_exoplanets/) |
| 작은 물방울이 더 높은 소리를 냄 | [Minnaert resonance](https://en.wikipedia.org/wiki/Minnaert_resonance) |
| 흙벽돌이 방사선을 조금 막음 | [Planetary and Space Science 2022](https://ui.adsabs.harvard.edu/abs/2022P&SS..21805517L/abstract) |

이오의 하늘이 늘 까맣다는 말은 공기가 거의 없다는 사실에서 미루어 적은 것입니다.
별 보기 화면의 별자리는 Hipparcos의 시차로 별마다 거리를 구해, 그 세계의 자리에서 본 방향과 밝기로 다시 셈한 모양입니다.
지구에서 6.5등급보다 어두운 별은 목록에 없으므로, 그곳에서만 밝게 보일 별은 빠져 있습니다(먼 세계의 첫 화면에 적어 둡니다).

MoM-z14의 지금 거리 339억 광년은 적색편이 14.44를 표준 우주론(H0 67.66, Ωm 0.3111)에 넣어 직접 계산한 값입니다.
천체 겉모습의 색은 사진을 보고 고른 그림 색이며, 측정값이 아닙니다.

## 별 마을, 별자리 편지 길, 외계행성, 연료가 떨어졌을 때

2026-12-24와 12-25에 아래 쪽을 열어 문장을 하나씩 맞춰 보았습니다.

### 진짜 외계행성 6,460곳

`data/cosmos/hosts.json`은 NASA Exoplanet Archive의 TAP 질의로 받은 행성과 별의 값입니다(질의문은 `tools/build_cosmos.py`).
거리를 아는 6,460곳에 모두 내릴 수 있고, 그 가운데 6,457곳의 마을은 자료를 읽고 `src/content/exo_worlds.gd`가 짓습니다.

| 무엇 | 어떻게 |
|---|---|
| 찾은 방법, 해, 망원경, 별 앞을 지나는지, 의심받는지 | 목록의 값 그대로 |
| 크기를 모르고 질량만 아는 행성의 크기 | Chen & Kipping 2017의 질량–반지름 관계를 어림해서 썼습니다. 화면에는 "아직 재지 못했어요"라고 적고 겉모습에만 씁니다 |
| 광도를 모르는 별의 광도 | 온도와 반지름, 없으면 질량에서 어림 |
| 따뜻한 정도와 날씨 열아홉 가지 | 받는 별빛으로 셈한 평형 온도에 게임이 정한 눈금을 댄 것. 공기의 효과는 넣지 않았습니다 |
| 식물의 빛깔, 집, 이웃 | 상상 |

이름난 행성의 이야기: [HD 189733 b](https://en.wikipedia.org/wiki/HD_189733_b), [WASP-12b](https://en.wikipedia.org/wiki/WASP-12b), [55 Cancri e](https://en.wikipedia.org/wiki/55_Cancri_e), [GJ 1214 b](https://en.wikipedia.org/wiki/GJ_1214_b), [K2-18b](https://en.wikipedia.org/wiki/K2-18b), [Kepler-22b](https://en.wikipedia.org/wiki/Kepler-22b), [Kepler-452b](https://en.wikipedia.org/wiki/Kepler-452b), [HD 209458 b](https://en.wikipedia.org/wiki/HD_209458_b), [TOI-700 d](https://en.wikipedia.org/wiki/TOI-700_d), [LHS 1140 b](https://en.wikipedia.org/wiki/LHS_1140_b), [TrES-2b](https://en.wikipedia.org/wiki/TrES-2b), [Kepler-10b](https://en.wikipedia.org/wiki/Kepler-10b), [KELT-9b](https://en.wikipedia.org/wiki/KELT-9b), [HD 80606 b](https://en.wikipedia.org/wiki/HD_80606_b), [HR 8799](https://en.wikipedia.org/wiki/HR_8799), [Beta Pictoris b](https://en.wikipedia.org/wiki/Beta_Pictoris_b), [Kepler-51](https://en.wikipedia.org/wiki/Kepler-51), [WASP-76b](https://en.wikipedia.org/wiki/WASP-76b), [WASP-39b](https://en.wikipedia.org/wiki/WASP-39b), [OGLE-2005-BLG-390Lb](https://en.wikipedia.org/wiki/OGLE-2005-BLG-390Lb), [Gliese 436 b](https://en.wikipedia.org/wiki/Gliese_436_b), [Kepler-90](https://en.wikipedia.org/wiki/Kepler-90), [Kepler-186f](https://en.wikipedia.org/wiki/Kepler-186f), [51 Pegasi b](https://en.wikipedia.org/wiki/51_Pegasi_b), [Barnard's Star](https://en.wikipedia.org/wiki/Barnard's_Star), [8 Ursae Minoris](https://en.wikipedia.org/wiki/8_Ursae_Minoris), [Methods of detecting exoplanets](https://en.wikipedia.org/wiki/Methods_of_detecting_exoplanets), [Exoplanet naming convention](https://en.wikipedia.org/wiki/Exoplanet_naming_convention)

케플러-186f는 생명체가 살 만한 자리에서 처음 찾은 지구만 한 행성으로 알려졌지만, 뒤의 연구들은 잘못 본 것일 확률을 4%(2019)와 20%(2025)로 냈습니다. 게임에도 그렇게 적었습니다.
K2-18b의 생명 신호 이야기는 다투는 중이라고 적었습니다.

### 별자리 편지 길

별의 자리와 거리는 Hipparcos 시차이고, 별 이름은 [국제천문연맹 별 이름 목록](https://www.pas.rochester.edu/~emamajek/WGSN/IAU-CSN.txt)(2022-04-04)을 따랐습니다.
별마다의 한마디: [Mizar](https://en.wikipedia.org/wiki/Mizar), [Megrez](https://en.wikipedia.org/wiki/Megrez), [Alioth](https://en.wikipedia.org/wiki/Alioth), [Gamma Cassiopeiae](https://en.wikipedia.org/wiki/Gamma_Cassiopeiae), [Albireo](https://en.wikipedia.org/wiki/Albireo), [Beta Lyrae](https://en.wikipedia.org/wiki/Beta_Lyrae), [Epsilon Tauri](https://en.wikipedia.org/wiki/Epsilon_Tauri), [Epsilon Canis Majoris](https://en.wikipedia.org/wiki/Epsilon_Canis_Majoris), [Delta Geminorum](https://en.wikipedia.org/wiki/Delta_Geminorum), [Regulus](https://en.wikipedia.org/wiki/Regulus), [Gamma Virginis](https://en.wikipedia.org/wiki/Gamma_Virginis), [Epsilon Virginis](https://en.wikipedia.org/wiki/Epsilon_Virginis), [Alpha Librae](https://en.wikipedia.org/wiki/Alpha_Librae), [Beta Librae](https://en.wikipedia.org/wiki/Beta_Librae), [Beta Aquarii](https://en.wikipedia.org/wiki/Beta_Aquarii), [Alpha Piscium](https://en.wikipedia.org/wiki/Alpha_Piscium), [Eta Aquilae](https://en.wikipedia.org/wiki/Eta_Aquilae), [Kochab](https://en.wikipedia.org/wiki/Kochab), [Arcturus](https://en.wikipedia.org/wiki/Arcturus), [Alnilam](https://en.wikipedia.org/wiki/Alnilam), [Zeta Geminorum](https://en.wikipedia.org/wiki/Zeta_Geminorum), [Gamma Aquilae](https://en.wikipedia.org/wiki/Gamma_Aquilae), [Gamma Cancri](https://en.wikipedia.org/wiki/Gamma_Cancri), [Delta Cancri](https://en.wikipedia.org/wiki/Delta_Cancri), [Lambda Scorpii](https://en.wikipedia.org/wiki/Lambda_Scorpii), [Alpha Ophiuchi](https://en.wikipedia.org/wiki/Alpha_Ophiuchi), [Epsilon Pegasi](https://en.wikipedia.org/wiki/Epsilon_Pegasi), [Alpha Pegasi](https://en.wikipedia.org/wiki/Alpha_Pegasi), [Beta Pegasi](https://en.wikipedia.org/wiki/Beta_Pegasi), [Alpheratz](https://en.wikipedia.org/wiki/Alpheratz), [Alpha Ceti](https://en.wikipedia.org/wiki/Alpha_Ceti), [Beta Ceti](https://en.wikipedia.org/wiki/Beta_Ceti), [Epsilon Boötis](https://en.wikipedia.org/wiki/Epsilon_Boötis), [Beta Canis Majoris](https://en.wikipedia.org/wiki/Beta_Canis_Majoris), [Beta Andromedae](https://en.wikipedia.org/wiki/Beta_Andromedae), [Kappa Virginis](https://en.wikipedia.org/wiki/Kappa_Virginis), [Delta Capricorni](https://en.wikipedia.org/wiki/Delta_Capricorni), [Zeta Ophiuchi](https://en.wikipedia.org/wiki/Zeta_Ophiuchi), [Pollux](https://en.wikipedia.org/wiki/Pollux), [Antares](https://en.wikipedia.org/wiki/Antares), [Hyades](https://en.wikipedia.org/wiki/Hyades), [Aldebaran](https://en.wikipedia.org/wiki/Aldebaran), [Deneb](https://en.wikipedia.org/wiki/Deneb), [Gamma Cygni](https://en.wikipedia.org/wiki/Gamma_Cygni), [Gamma Leonis](https://en.wikipedia.org/wiki/Gamma_Leonis), [Beta Leonis](https://en.wikipedia.org/wiki/Beta_Leonis), [Gamma2 Sagittarii](https://en.wikipedia.org/wiki/Gamma2_Sagittarii), [Lambda Sagittarii](https://en.wikipedia.org/wiki/Lambda_Sagittarii), [Alpha Cassiopeiae](https://en.wikipedia.org/wiki/Alpha_Cassiopeiae), [SN 1054](https://en.wikipedia.org/wiki/SN_1054)

### 별 마을 일곱 곳

별은 진짜이고 정거장은 상상입니다. 정거장은 별빛이 지구에서 받는 햇빛만큼 되는 거리에 있다고 정했습니다.

| 곳 | 확인한 곳 |
|---|---|
| 시리우스 | [Sirius](https://en.wikipedia.org/wiki/Sirius), [White dwarf](https://en.wikipedia.org/wiki/White_dwarf), [Twinkling](https://en.wikipedia.org/wiki/Twinkling) |
| 고래자리 타우 | [Tau Ceti](https://en.wikipedia.org/wiki/Tau_Ceti), [Project Ozma](https://en.wikipedia.org/wiki/Project_Ozma), [Debris disk](https://en.wikipedia.org/wiki/Debris_disk), [Zodiacal light](https://en.wikipedia.org/wiki/Zodiacal_light), [Hydrogen line](https://en.wikipedia.org/wiki/Hydrogen_line). 둘레의 행성은 아직 확인되지 않았습니다 |
| 알타이르 | [Altair](https://en.wikipedia.org/wiki/Altair), [Summer Triangle](https://en.wikipedia.org/wiki/Summer_Triangle), [Peryton (astronomy)](https://en.wikipedia.org/wiki/Peryton_%28astronomy%29), [NASA](https://science.nasa.gov/universe/stars/summer-triangle-corner-altair/), [견우성](https://ko.wikipedia.org/wiki/견우성), [칠석](https://ko.wikipedia.org/wiki/칠석). 견우성을 염소자리 다비흐로 보는 옛 지도도 있습니다 |
| 베가 | [Vega](https://en.wikipedia.org/wiki/Vega), [Fraunhofer lines](https://en.wikipedia.org/wiki/Fraunhofer_lines), [Balmer series](https://en.wikipedia.org/wiki/Balmer_series), [Apparent magnitude](https://en.wikipedia.org/wiki/Apparent_magnitude), [NIST 헬륨 선](https://physics.nist.gov/PhysRefData/Handbook/Tables/heliumtable2.htm) |
| 플레이아데스 | [Pleiades](https://en.wikipedia.org/wiki/Pleiades), [Reflection nebula](https://en.wikipedia.org/wiki/Reflection_nebula), [Brown dwarf](https://en.wikipedia.org/wiki/Brown_dwarf), [Teide 1](https://en.wikipedia.org/wiki/Teide_1), [이십팔수](https://ko.wikipedia.org/wiki/이십팔수), [좀생이보기](https://encykorea.aks.ac.kr/Article/E0052883) |
| 북극성 | [Polaris](https://en.wikipedia.org/wiki/Polaris), [Pole star](https://en.wikipedia.org/wiki/Pole_star), [Cepheid variable](https://en.wikipedia.org/wiki/Cepheid_variable), [Henrietta Swan Leavitt](https://en.wikipedia.org/wiki/Henrietta_Swan_Leavitt), [Stellar parallax](https://en.wikipedia.org/wiki/Stellar_parallax), [Magnetic declination](https://en.wikipedia.org/wiki/Magnetic_declination), [Yunnori](https://en.wikipedia.org/wiki/Yunnori), [Evans et al. 2024](https://arxiv.org/abs/2407.09641), [Universe Today](https://www.universetoday.com/articles/polaris-earths-north-star-has-a-surprisingly-spotted-surface), [윷놀이](https://ko.wikipedia.org/wiki/윷놀이) |
| 베텔게우스 | [Betelgeuse](https://en.wikipedia.org/wiki/Betelgeuse), [Great Dimming](https://en.wikipedia.org/wiki/Great_Dimming), [Chandrasekhar limit](https://en.wikipedia.org/wiki/Chandrasekhar_limit), [Subrahmanyan Chandrasekhar](https://en.wikipedia.org/wiki/Subrahmanyan_Chandrasekhar), [Joyce et al. 2020](https://arxiv.org/abs/2006.09837), [NASA Webb](https://science.nasa.gov/asset/webb/massive-stars-engines-of-creation-infographic) |
| 은하년과 이른 공룡, 북극성이 북쪽에 가장 가까워지는 때, 지구의 적도 지름, 태양의 자전, 0등급의 기준 | [Galactic year](https://en.wikipedia.org/wiki/Galactic_year), [Dinosaur](https://en.wikipedia.org/wiki/Dinosaur), [Polaris](https://en.wikipedia.org/wiki/Polaris), [Earth](https://en.wikipedia.org/wiki/Earth), [Solar rotation](https://en.wikipedia.org/wiki/Solar_rotation), [Vega](https://en.wikipedia.org/wiki/Vega) |
| 놀이와 옛이야기 | [줄다리기](https://ko.wikipedia.org/wiki/줄다리기), [공기놀이(문화체육관광부)](https://www.mcst.go.kr/usr/child/enter/play/gonggi.jsp), [연날리기](https://encykorea.aks.ac.kr/Article/E0036725), [삼태성](https://ko.wikipedia.org/wiki/삼태성), [별을 보고 나는 새(스미스소니언)](https://nationalzoo.si.edu/migratory-birds/news/stellar-migrant) |

북극성까지의 거리는 히파르코스 값(약 433광년)과 2024년의 값(약 447광년)이 다릅니다. 게임은 2024년 값을 씁니다.

### 목성, 토성, 천왕성, 해왕성, 명왕성과 태양계 편지

| 곳 | 확인한 곳 |
|---|---|
| 목성 | [NASA](https://science.nasa.gov/jupiter/jupiter-facts/), [JPL 주노](https://www.jpl.nasa.gov/news/shallow-lightning-and-mushballs-reveal-ammonia-to-nasas-juno-scientists/), [예일대](https://news.yale.edu/2024/07/18/new-explanation-jupiters-great-shrinking-spot), [Space.com](https://www.space.com/jupiter-great-red-spot-eats-smaller-storms), [Great Red Spot](https://en.wikipedia.org/wiki/Great_Red_Spot) (1831년부터 지켜봄. 1665–1713년의 점과 같은 것인지는 모름) |
| 토성 | [NASA](https://science.nasa.gov/saturn/facts/), [갈릴레오 박물관](https://catalogue.museogalileo.it/indepth/SaturnsRings.html), [NASA 판](https://science.nasa.gov/saturn/moons/pan/), [Sky at Night](https://www.skyatnightmagazine.com/space-science/saturn-ring-plane-crossing), [PDS 고리 표](https://pds-rings.seti.org/saturn/saturn_rings_table.html), [NASA 카시니](https://science.nasa.gov/missions/cassini/nasa-research-reveals-saturn-is-losing-its-rings-at-worst-case-scenario-rate/) |
| 천왕성 | [NASA](https://science.nasa.gov/uranus/facts/), [구름의 냄새](https://science.nasa.gov/solar-system/what-uranus-cloud-tops-have-in-common-with-rotten-eggs/), [허셜](https://www.nasa.gov/history/240-years-ago-astronomer-william-herschel-identifies-uranus-as-the-seventh-planet/) |
| 해왕성 | [NASA](https://science.nasa.gov/neptune/neptune-facts/), [발견](https://www.nasa.gov/history/175-years-ago-astronomers-discover-neptune-the-eighth-planet), [Discovery of Neptune](https://en.wikipedia.org/wiki/Discovery_of_Neptune) |
| 명왕성 | [NASA](https://science.nasa.gov/dwarf-planets/pluto/facts) |
| 다른 행성의 북극성 | [oikofuge](https://oikofuge.com/pole-stars-of-other-planets/), [Poles of astronomical bodies](https://en.wikipedia.org/wiki/Poles_of_astronomical_bodies) |
| 펄서 행성 | [PSR B1257+12](https://en.wikipedia.org/wiki/PSR_B1257%2B12) |
| 니스 모형, 라그랑주점, 로슈 한계, 고리의 나이, 다이아몬드 비, 아홉째 행성, 오르트 구름, 별똥별 | [Nice model](https://en.wikipedia.org/wiki/Nice_model), [NASA](https://science.nasa.gov/solar-system/resources/faq/what-are-lagrange-points), [OpenStax](https://openstax.org/books/astronomy-2e/pages/12-5-planetary-rings-and-enceladus), [Science News](https://www.sciencenews.org/article/experts-dont-agree-age-saturn-rings), [SLAC](https://www6.slac.stanford.edu/news/2022-09-02-diamond-rain-giant-icy-planets-could-be-more-common), [Astronomy](https://www.astronomy.com/science/does-planet-nine-exist/), [NASA](https://science.nasa.gov/solar-system/oort-cloud/facts), [NASA Space Place](https://spaceplace.nasa.gov/meteor-shower/en/) |

### 연료가 떨어졌을 때

| 방법 | 확인한 곳 |
|---|---|
| 스윙바이 | [Gravity assist](https://en.wikipedia.org/wiki/Gravity_assist), [Hiten (spacecraft)](https://en.wikipedia.org/wiki/Hiten_%28spacecraft%29), [Aerobraking](https://en.wikipedia.org/wiki/Aerobraking) |
| 태양 돛 | [IKAROS](https://en.wikipedia.org/wiki/IKAROS), [LightSail](https://en.wikipedia.org/wiki/LightSail), [Breakthrough Starshot](https://en.wikipedia.org/wiki/Breakthrough_Starshot) |
| 이웃의 구조 | [Rescue Agreement](https://en.wikipedia.org/wiki/Rescue_Agreement), [Soyuz MS-23](https://en.wikipedia.org/wiki/Soyuz_MS-23), [Mission Extension Vehicle](https://en.wikipedia.org/wiki/Mission_Extension_Vehicle), [Apollo 13](https://en.wikipedia.org/wiki/Apollo_13), [Free-return trajectory](https://en.wikipedia.org/wiki/Free-return_trajectory) |
| 그 밖의 생각들 | [Bussard ramjet](https://en.wikipedia.org/wiki/Bussard_ramjet), [Mars Oxygen ISRU Experiment](https://en.wikipedia.org/wiki/Mars_Oxygen_ISRU_Experiment), [Ion thruster](https://en.wikipedia.org/wiki/Ion_thruster) |

### 별길 달리기와 멀리 가기 시합

| 게임에 적은 것 | 확인한 곳 |
|---|---|
| "이곳의 중력은 지구의 17%예요", "6배 높이 올라요" | 카탈로그의 표면 중력(위 "태양계"의 출처) ÷ 9.80665 m/s². 같은 속도로 뛰면 높이가 중력에 반비례한다는 고전 역학 셈. 값이 없는 곳에서는 재어 보지 못했다고 적습니다 |
| 놀이에서 쓰는 중력 | 게임 설정. 진짜 값을 0.5~1.25배 안으로 줄이고 화면에 그렇게 적습니다 |
| 시합 지도의 차례와 빛이 걸리는 시간 | 카탈로그의 거리와 궤도 모델. 행성의 거리는 게임 속 날짜(2027-01-01부터)에 따라 달라지므로 판마다 차례가 바뀔 수 있습니다 |
| 스윙바이·햇빛 돛·느린 시간·웜홀 봉투 | 위 "연료가 떨어졌을 때"와 이론 편지의 출처. 몇 칸 가는지는 게임 설정입니다 |

### 행성 카드

| 행성 카드에 적은 것 | 확인한 곳 |
|---|---|
| 행성의 하루, 온도, 공기, 크기 | [NASA NSSDCA Planetary Fact Sheet (2026-11-13판)](https://nssdc.gsfc.nasa.gov/planetary/factsheet/), [NASA Mercury](https://science.nasa.gov/mercury/facts/), [NASA Venus](https://science.nasa.gov/venus/facts/), [NASA Mars](https://science.nasa.gov/mars/facts/), [NASA Jupiter](https://science.nasa.gov/jupiter/facts/), [NASA Saturn](https://science.nasa.gov/saturn/facts/), [NASA Uranus](https://science.nasa.gov/uranus/facts/), [NASA Neptune](https://science.nasa.gov/neptune/facts/) |
| 찾은 달의 수(2026년 10월까지. 화성 2, 목성 115, 토성 293, 천왕성 29, 해왕성 16, 명왕성 5) | [JPL SSD, 위성 발견 기록](https://ssd.jpl.nasa.gov/sats/discovery.html) |
| 수성의 메신저호와 베피콜롬보 | [NASA MESSENGER](https://science.nasa.gov/mission/messenger/), [Universe Today](https://www.universetoday.com/articles/bepicolombo-captures-mercury-orbit-after-8-year-trip), [Space.com](https://www.space.com/space-exploration/missions/esa-jaxa-bepicolomobo-mission-mercury-orbit-arrival) |
| 금성의 베네라 7호, 지구가 떠오르는 사진 | [Venera 7](https://en.wikipedia.org/wiki/Venera_7), [Earthrise](https://en.wikipedia.org/wiki/Earthrise) |
| 달을 돌아온 아르테미스 2호(2026년 4월) | [OPB](https://www.opb.org/article/2026/04/10/artemis-ii-astronauts-return-from-moon-with-a-splashdown-to-close-out-a-record-breaking-lunar-voyage) |
| 화성의 퍼서비어런스, 목성의 주노, 유로파 클리퍼 | [Mars 2020](https://science.nasa.gov/mission/mars-2020-perseverance/), [Juno](https://science.nasa.gov/mission/juno/), [Europa Clipper](https://science.nasa.gov/mission/europa-clipper/) |
| 이오, 유로파, 타이탄, 천왕성, 해왕성, 명왕성 | [Io](https://en.wikipedia.org/wiki/Io_(moon)), [Europa](https://en.wikipedia.org/wiki/Europa_(moon)), [Titan](https://en.wikipedia.org/wiki/Titan_(moon)), [Uranus](https://en.wikipedia.org/wiki/Uranus), [Neptune](https://en.wikipedia.org/wiki/Neptune), [Pluto](https://en.wikipedia.org/wiki/Pluto) |
| 시리우스, 타우 세티, 알타이르, 직녀성, 플레이아데스, 북극성, 베텔게우스, 안드로메다은하 | [Sirius](https://en.wikipedia.org/wiki/Sirius), [Tau Ceti](https://en.wikipedia.org/wiki/Tau_Ceti), [Altair](https://en.wikipedia.org/wiki/Altair), [Vega](https://en.wikipedia.org/wiki/Vega), [Pleiades](https://en.wikipedia.org/wiki/Pleiades), [Polaris](https://en.wikipedia.org/wiki/Polaris), [Betelgeuse](https://en.wikipedia.org/wiki/Betelgeuse), [Andromeda Galaxy](https://en.wikipedia.org/wiki/Andromeda_Galaxy) |
| 백조자리 X-1, 궁수자리 A*, M87* | [Cygnus X-1](https://en.wikipedia.org/wiki/Cygnus_X-1), [Sagittarius A*](https://en.wikipedia.org/wiki/Sagittarius_A*), [Messier 87](https://en.wikipedia.org/wiki/Messier_87) |
| 지금 알려진 가장 가까운 블랙홀 가이아 BH21(2026년 12월 2일) | [ESA Gaia DR4](https://www.cosmos.esa.int/web/gaia/dr4-black-holes) |
| 외계행성의 크기, 무게, 한 해 | [NASA Exoplanet Archive, 2026-12-17](https://exoplanetarchive.ipac.caltech.edu/) |
| 돌림판이 도는 빠르기: 알타이르 0.32일, 직녀성 0.69일 | [Altair](https://en.wikipedia.org/wiki/Altair), [arXiv astro-ph/0509236](https://arxiv.org/abs/astro-ph/0509236), [Vega](https://en.wikipedia.org/wiki/Vega) |

### 카드의 사진

카드의 사진 스무 장은 `tools/photos.py`가 주소와 출처, 쓸 수 있는 조건을 알고 있습니다. `python tools/photos.py list`로 볼 수 있고, `get`을 하면 내려받아 `assets/photos/README.md`에 출처를 함께 적습니다.
NASA 사진 13장(공개), ESA/Hubble 4장과 ESO 3장(CC BY 4.0, 출처 표기 그대로)입니다. 2026-12-26에 사용자 허락을 받아 모두 내려받았고, 장마다의 출처는 [assets/photos/README.md](../assets/photos/README.md)에 있습니다.
사진이 없는 곳은 게임에서 그린 모습을 보여 주고 그렇게 적습니다. 찍은 이는 카드의 사진 아래와 게임 메뉴의 출처에도 나옵니다.

사진을 받고 나서 설명 글을 사진에 맞게 고쳤고, 아래에서 확인했습니다.

| 사진 | 확인한 곳 |
|---|---|
| 수성(색을 다르게 살린 같은 사진 네 장) | [NASA](https://science.nasa.gov/photojournal/mercurys-true-color-is-in-the-eye-of-the-beholder) |
| 금성(매리너 10호) | [NASA](https://science.nasa.gov/photojournal/venus-from-mariner-10/) |
| 해왕성(보이저 2호) | [NASA](https://science.nasa.gov/photojournal/neptune-full-disk-view) |
| 플레이아데스 | [NASA](https://science.nasa.gov/asset/hubble/annotated-image-of-the-pleiades-and-hst-field-of-view), [ESA/Hubble](https://esahubble.org/images/opo0420b/) |

### 몸으로 하는 놀이 넷

| 놀이 | 확인한 곳 |
|---|---|
| 미란다의 베로나 절벽, 바닥까지 12분 | [NASA](https://science.nasa.gov/image-article/apod-2020-november-29-verona-rupes-tallest-known-cliff-in-the-solar-system/), [APOD](https://apod.nasa.gov/apod/ap201129.html), [Verona Rupes](https://en.wikipedia.org/wiki/Verona_Rupes) |
| 이오의 용암 호수 로키 파테라 | [UC Berkeley](https://news.berkeley.edu/2017/05/10/waves-of-lava-seen-in-ios-largest-volcanic-crater/), [JPL](https://www.jpl.nasa.gov/news/nasas-juno-gets-a-close-up-look-at-lava-lakes-on-jupiters-moon-io/), [Loki Patera](https://en.wikipedia.org/wiki/Loki_Patera) |
| 달에서 걷고 뛰는 법 | [NASA ALSJ](https://www.nasa.gov/wp-content/uploads/static/history/alsj/a11/a11.gaits.html), [Smithsonian](https://www.smithsonianmag.com/air-space-magazine/mr-moonwalk-180967001), [Scientific American](https://www.scientificamerican.com/article/astronauts-may-moonwalk-faster-than-expected/), [MIT](https://news.mit.edu/2009/spacesuit-0813) |
| 타이탄에서 사람 힘으로 날기 | [Leicester 대학 물리 학생 논문](https://journals.le.ac.uk/index.php/pst/article/view/2127), [ScienceDaily](https://www.sciencedaily.com/releases/2014/03/140303084300.htm) |

### 산과 강

| 산과 강 이야기 | 확인한 곳 |
|---|---|
| 지구의 바닷속 산맥 6만 5천 km | [NOAA](https://oceanservice.noaa.gov/facts/midoceanridge.html) |
| 달의 해들리 골짜기 | [Rima Hadley](https://en.wikipedia.org/wiki/Rima_Hadley), [DLR](https://www.dlr.de/en/images/moon-special/hadley-rille-on-the-moon) |
| 수성의 절벽과 얼음 | [NASA](https://www.nasa.gov/solar-system/the-incredible-shrinking-mercury-is-active-after-all/), [JPL](https://www.jpl.nasa.gov/news/nasa-spacecraft-finds-new-mercury-water-ice-evidence/) |
| 금성의 발티스 계곡 6,800 km(논문에 따라 7,000~7,400 km) | [JPL](https://www.jpl.nasa.gov/news/longest-channel-in-the-solar-system-discovered), [Baltis Vallis](https://en.wikipedia.org/wiki/Baltis_Vallis) |
| 올림푸스몬스 26 km(기준면에서는 21.9 km), 예제로의 옛 강 | [NASA Photojournal](https://science.nasa.gov/photojournal/pj-olympus-mons-26/), [Perseverance](https://science.nasa.gov/mission/mars-2020-perseverance/science-highlights/) |
| 이오의 화산과 로키 파테라 | [Volcanism on Io](https://en.wikipedia.org/wiki/Volcanism_on_Io), [Loki Patera](https://en.wikipedia.org/wiki/Loki_Patera) |
| 유로파의 얼음 등성이 | [JPL PIA01664](https://www.jpl.nasa.gov/images/pia01664-three-dimensional-view-of-double-ridges-on-europa) |
| 토성 B 고리의 솟은 곳 2.5 km(3.5 km로 적은 자료도 있음) | [NASA](https://www.nasa.gov/image-article/tallest-peaks/), [JPL PIA12796](https://www.jpl.nasa.gov/images/pia12796-long-spiky-shadows/) |
| 타이탄의 비드 강과 가장 높은 산 | [JPL](https://www.jpl.nasa.gov/news/cassini-finds-flooded-canyons-on-titan/), [Nature](https://www.nature.com/articles/536253a), [Mithrim Montes](https://en.wikipedia.org/wiki/Mithrim_Montes) |
| 목성, 천왕성, 해왕성에는 땅이 없음 | [Jupiter](https://science.nasa.gov/jupiter/jupiter-facts/), [Uranus](https://science.nasa.gov/uranus/facts/), [Neptune](https://science.nasa.gov/neptune/facts) |
| 명왕성의 텐징산과 질소 빙하 | [Tenzing Montes](https://en.wikipedia.org/wiki/Tenzing_Montes), [Geology of Pluto](https://en.wikipedia.org/wiki/Geology_of_Pluto) |

### 보물찾기

| 보물 이야기 | 확인한 곳 |
|---|---|
| 지구의 타임캡슐 | [Westinghouse Time Capsules](https://en.wikipedia.org/wiki/Westinghouse_Time_Capsules) |
| 달의 골프공 | [USGA](https://www.usga.org/content/usga/home-page/articles/2021/02/shepard-moon-club-50th-anniversary-usga-museum.html), [Astronomy](https://www.astronomy.com/observing/alan-shepard-smacked-golf-balls-on-the-moon-and-now-we-know-where-they-landed/) |
| 수성에 닿은 메신저호 | [NASA Photojournal](https://science.nasa.gov/photojournal/best-determination-of-messengers-impact-location/) |
| 베네라 14호의 카메라 뚜껑 | [Venera 14](https://en.wikipedia.org/wiki/Venera_14), [NASA APOD](https://science.nasa.gov/image-article/apod-2021-march-17-the-surface-of-venus-from-venera-14/) |
| 라이트 형제 비행기의 천 | [JPL PIA24291](https://www.jpl.nasa.gov/images/pia24291-swatch-of-wright-brothers-flyer-1-attached-to-mars-helicopter), [Space.com](https://www.space.com/ingenuity-mars-helicopter-wright-flyer-fabric) |
| 주노의 작은 인형 셋 | [JPL](https://www.jpl.nasa.gov/news/juno-spacecraft-to-carry-three-figurines-to-jupiter-orbit/), [Space.com](https://www.space.com/12546-lego-figures-jupiter-juno-spacecraft.html) |
| 갈릴레이의 관찰 공책 | [NASA](https://www.nasa.gov/history/410-years-ago-galileo-discovers-jupiters-moons), [Museo Galileo](https://brunelleschi.imss.fi.it/galileopalazzostrozzi/object/GalileoGalileiAutographDiaryOfObservationsOfJupiter.html), [미국 의회도서관](https://www.loc.gov/item/2021667673/) |
| 유로파 클리퍼의 금속판 | [NASA, 시](https://science.nasa.gov/mission/europa-clipper/message-in-a-bottle-poem/), [NASA, 금속판](https://science.nasa.gov/mission/europa-clipper/europa-clipper-vault-plate/) |
| 카시니의 서명 61만 6,400개 | [NASA](https://science.nasa.gov/resource/616400-signatures/), [JPL](https://www.jpl.nasa.gov/news/signatures-from-earth-board-spacecraft-to-saturn/) |
| 타이탄에 간 노래 | [ESA](https://www.esa.int/Science_Exploration/Space_Science/Cassini-Huygens/Music2Titan_sounds_of_a_spaceprobe), [Music2Titan](https://en.wikipedia.org/wiki/Music2titan) |
| 천왕성의 옛 이름 '조지의 별' | [Smithsonian](https://www.smithsonianmag.com/science-nature/the-georgian-planet-a-case-of-clever-marketing-37402558/), [Word Histories](https://wordhistories.net/2017/02/08/georgium-sidus/) |
| 보이저의 금빛 레코드 | [NASA](https://science.nasa.gov/mission/voyager/golden-record-contents/greetings/), [Voyager 2](https://science.nasa.gov/mission/voyager/voyager-2) |
| 명왕성까지 간 우표 | [USPS](https://about.usps.com/news/national-releases/2016/pr16_057.htm), [Guinness World Records](https://www.guinnessworldrecords.com/news/2016/7/us-postal-service-sends-stamp-to-pluto-on-nasas-new-horizons-spacecraft-436352) |

| 먼 곳에 닿는 지구의 빛 | 확인한 곳 |
|---|---|
| 한글(1446), 반구대, 성덕대왕신종(771) | [훈민정음 해례](https://en.wikipedia.org/wiki/Hunminjeongeum_Haerye), [UNESCO 반구천](https://whc.unesco.org/en/list/1740), [Bell of King Seongdeok](https://en.wikipedia.org/wiki/Bell_of_King_Seongdeok) |
| 아리아바타(499), 1054년의 초신성, 핼리 혜성 | [Aryabhata](https://en.wikipedia.org/wiki/Aryabhata), [NASA APOD](https://apod.nasa.gov/apod/ap250808.html), [NASA, Halley](https://www.nasa.gov/history/955-years-ago-halleys-comet-and-the-battle-of-hastings) |
| 2만 년 전의 그릇, 네브라 원반 | [Science 2012](https://ui.adsabs.harvard.edu/abs/2012Sci...336.1696W/abstract), [ESA](https://www.esa.int/ESA_Multimedia/Images/2022/03/The_Nebra_Sky_Disc) |
| 보이저 2호(2018), 1919년의 일식 | [JPL](https://www.jpl.nasa.gov/news/nasas-voyager-2-probe-enters-interstellar-space/), [ESA](https://www.esa.int/Science_Exploration/Space_Science/Relativity_and_the_1919_eclipse) |

### 이웃의 말

| 이웃의 말 옆에 적은 지구의 말 | 확인한 곳 |
|---|---|
| 휘파람말(라고메라섬) | [UNESCO](https://ich.unesco.org/en/RL/whistled-language-of-the-island-of-la-gomera-canary-islands-00172) |
| 동서남북으로 말하는 구구이미티르말 | [Haviland](https://pages.ucsd.edu/~jhaviland/Publications/ETHOSw.Diags.pdf) |
| 홀소리 어울림(터키말) | [Vowel harmony](https://en.wikipedia.org/wiki/Vowel_harmony) |
| 첫소리를 되풀이하는 타갈로그말, 되풀이하는 인도네시아말 | [Tagalog grammar](https://en.wikipedia.org/wiki/Tagalog_grammar), [Indonesian Online](https://indonesian-online.com/some-notes-on-anak-ibu-dan-bapak/) |
| 하는 일부터 말하는 아일랜드말 | [Verb-subject-object](https://en.wikipedia.org/wiki/Verb%E2%80%93subject%E2%80%93object_word_order) |
| 긴 낱말 하나에 한 문장을 담는 말 | [Polysynthetic language](https://en.wikipedia.org/wiki/Polysynthetic_language) |
| 어떻게 알게 됐는지 붙이는 케추아말 | [Faller](https://personalpages.manchester.ac.uk/staff/Martina.T.Faller/documents/Thesis-A4.pdf) |
| 혀를 차는 코사말, 떠는 소리가 있는 스페인말 | [Xhosa](https://en.wikipedia.org/wiki/Xhosa_language), [Cambridge](https://www.cambridge.org/core/product/B1B8A27E37559029E3EC3436CCA9614F) |
| 높낮이로 뜻이 바뀌는 베트남말, 말하는 요루바 북 | [MSU](https://openbooks.lib.msu.edu/vietnamese/chapter/section-2-tone-and-tone-marks/), [Frontiers](https://www.frontiersin.org/articles/10.3389/fcomm.2021.652542) |
| 솔레솔, 하와이말, 고대 중국말, 끝말잇기 | [Solresol](https://en.wikipedia.org/wiki/Solresol), [Hawaiian phonology](https://en.wikipedia.org/wiki/Hawaiian_phonology), [Old Chinese](https://en.wikipedia.org/wiki/Old_Chinese), [Shiritori](https://en.wikipedia.org/wiki/Shiritori) |
| 늑대의 울음, 속삭임 | [미국 국립공원청](https://www.nps.gov/articles/why-wolves-howl.htm), [UCL](https://www.phon.ucl.ac.uk/courses/spsci/iss/week4.php) |

### 춤의 까닭

2026-12-26에 확인했습니다. 몸짓은 상상이고, 까닭으로 적은 말만 사실입니다.

| 춤 | 확인한 곳 |
|---|---|
| 지구 23.93시간, 화성 24.66시간, 목성 9.925시간 | [NASA NSSDC](https://nssdc.gsfc.nasa.gov/planetary/factsheet/index.html), [목성](https://nssdc.gsfc.nasa.gov/planetary/factsheet/jupiterfact.html) |
| 수성에서 해가 뜨고 다시 뜰 때까지 176일 | [NASA](https://science.nasa.gov/mercury/facts), [NASA Space Place](https://spaceplace.nasa.gov/all-about-mercury/) |
| 해왕성의 바람이 소리보다 빠름 | [NASA SVS](https://science.nasa.gov/svs/supersonic-wind/) |
| 타이탄에서 팔에 날개를 달고 날기 | [Space.com](https://space.com/24910-usain-bolt-could-fly-on-moon-titan.html), [레스터 대학교 학생 논문집](https://journals.le.ac.uk/index.php/pst/article/download/2127/2031) |
| TRAPPIST-1의 e와 f가 3 대 2로 돎 | [arXiv 2406.08677](https://arxiv.org/html/2406.08677v1) |
| 펄서 PSR B1257+12의 자전 | [PSR B1257+12](https://en.wikipedia.org/wiki/PSR_B1257%2B12) |
| 시리우스의 짝별이 50년에 한 바퀴 | [arXiv 1703.10625](https://arxiv.org/pdf/1703.10625), [Sirius B](https://en.wikipedia.org/wiki/Sirius_B) |
| 좀생이별이 한 구름에서 태어남 | [NASA SVS](https://science.nasa.gov/svs/tess-triples-size-of-pleiades-star-cluster/) |
| 베텔기우스가 400일쯤마다 부풂 | [arXiv 2006.09837](https://arxiv.org/abs/2006.09837v5) |
| 별에 바짝 붙은 행성의 용암 바다 | [NASA](https://science.nasa.gov/exoplanets) |
| 발을 번갈아 드는 나미브 사막의 도마뱀 | [Meroles anchietae](https://en.wikipedia.org/wiki/Meroles_anchietae), [The Open University](https://www.open.edu/openlearn/nature-environment/natural-history/animals-the-extremes-the-desert-environment/content-section-2.3) |
| 달의 비탈에 남은 바위 자국 | [NASA](https://science.nasa.gov/photojournal/bouncing-bounding-boulders/), [Eos](https://eos.org/articles/scientists-track-down-fresh-boulder-falls-on-the-moon) |

금성의 거꾸로 도는 자전, 천왕성의 98도, 이오의 100 m 밀물, 유로파의 바다, 명왕성과 카론, 프록시마 b, 케플러-16, 오즈마 계획, 견우성, 직녀성, 북극성, 안드로메다는 이 문서의 다른 자리에 적은 곳과 같습니다.

### 따로 찾아보지 않고 적은 것

널리 알려진 값이라 셈하거나 외워서 적었고, 위의 자료로 하나하나 맞춰 보지는 않았습니다.

- 북두칠성 국자 끝 두 별을 다섯 배 이으면 북극성이라는 길잡이, 궁수자리와 고래자리에서 어느 별이 가장 밝은지 같은 말 몇 줄
- 블랙홀 반지름이 태양 하나 무게마다 2.95 km라는 것, 빛이 1초에 지구를 일곱 바퀴 반 돈다는 것
- 철과 납이 녹는 온도, 공기가 없을 때 지구의 온도, 멀리서 사진에 찍힌 행성이 제 열로 빛난다는 설명
- 천체와 별빛의 그림 색
- 보물 이야기에서 해를 적은 널리 알려진 일들(스푸트니크, 가가린, 아폴로 11호, 허블과 웹 망원경, 해왕성·천왕성·명왕성·세레스의 발견, 그레고리력, 튀코의 새 별, 라이트 형제, 핼리 혜성의 1986년 탐사선, 쌍둥이 화성 탐사차, 화성의 두 달)
- 모스 부호의 SOS, 크레셴도, 우리 시조의 네 박자, 앞뒤로 읽어도 같은 낱말, 코를 막으면 콧소리가 나지 않는 것, 터지는 소리와 입술 모양, 무전기로 말하는 차례
- 춤의 까닭 가운데 고양이의 발끝 걸음, 떨면 열이 나는 것, 가스 행성에 디딜 땅이 없는 것, 별에서 알맞게 떨어져야 물이 흐른다는 것

### 빛 편지

답장의 글(`src/content/light_mail.gd`)에 새로 들어간 것을 확인한 곳입니다(2026-12-30). 온도, 메탄 비, 하루의 길이, 화산처럼 다른 곳에도 나오는 값은 위에 적은 자료와 같습니다.

| 내용 | 확인한 곳 |
|---|---|
| 별이 깜빡이는 것은 공기 때문이고, 공기가 없으면 깜빡이지 않음 | [University of Wisconsin](https://news.wisc.edu/curiosities-why-do-stars-appear-to-twinkle-in-the-night-sky), [Scientific American](https://www.scientificamerican.com/article/why-do-stars-twinkle/) |

- 빛의 빠르기는 299,792.458 km/s, 거리는 부친 순간의 진짜 날짜로 게임의 궤도 모델(`src/catalog/ephemeris.gd`)이 셈합니다. 위성은 어미 행성까지의 거리에 제 궤도의 자리를 더한 값입니다.
- 이웃이 받자마자 답장을 부친다고 봅니다. 행성이 그사이 움직인 거리는 넣지 않았습니다. 명왕성까지도 분 단위로는 거의 달라지지 않는 크기입니다.
- 프록시마 b의 하늘에서 우리 태양이 밝은 별로 보인다는 말은 4.2광년에서 태양의 밝기를 셈해 적었습니다(겉보기 등급 0.4쯤).

### 오늘 밤 진짜 하늘

`src/catalog/night_sky.gd`의 셈과 `data/cities.json`, 종이에 적은 말을 확인한 곳입니다(2026-12-31).

| 내용 | 확인한 곳 |
|---|---|
| 달과 행성이 뜨는 방향과 높이 | [NASA JPL Horizons](https://ssd.jpl.nasa.gov/api/horizons.api)에서 서울과 시드니의 값 스물넷을 받아 견줌. 가장 크게 어긋난 것이 0.08도. 값은 `tests/suites/test_tonight.gd`에 적어 둠 |
| 별이 뜨는 방향과 높이 | 게임이 원래 쓰던 히파르코스 별 목록의 자리를 도시와 시각에 맞춰 돌림. 따로 견주어 본 값은 없음 |
| 해와 달의 셈 | 천문력(Astronomical Almanac)의 간단한 식 |
| 도시 44곳의 자리 | 위키백과의 좌표를 소수 둘째 자리까지 |
| 여름 시간 | [나라별 여름 시간](https://en.wikipedia.org/wiki/Daylight_saving_time_by_country), 밴쿠버가 한 해 내내 UTC−7로 바뀐 것은 [브리티시컬럼비아주 발표](https://news.gov.bc.ca/releases/2026AG0013-000209) |
| 팔을 뻗은 주먹이 10도쯤 | [timeanddate](https://www.timeanddate.com/astronomy/measuring-the-sky-by-hand.html), [EarthSky](https://earthsky.org/astronomy-essentials/sky-measurements-degrees-arc-minutes-arc-seconds/), [NASA Night Sky Network](https://nightsky.jpl.nasa.gov/news/236) |
| 금성은 달 다음으로 밝고, 목성은 대개 금성 다음으로 밝은 행성 | [Astronomy](https://www.astronomy.com/observing/venus-dazzles-before-dawn/), [NASA](https://science.nasa.gov/solar-system/skywatching/night-sky-network/octobers-night-sky-notes-from-galileo-to-clipper-exploring-jupiters-moons) (화성이 가장 밝은 때에는 목성을 앞지르기도 해서 "대개"라고 적음) |
| 쌍안경으로 목성의 달이 보임 | 같은 NASA 글 |
| 행성은 별보다 덜 깜빡임 | [NASA](https://science.nasa.gov/solar-system/skywatching/planetary-alignments-and-planet-parades) |
| 토성은 노르스름하고, 고리는 망원경이 있어야 보임 | [NASA](https://www.nasa.gov/blogs/watch-the-skies/2023/08/24/saturn-shines-this-week-3-ways-to-view-the-planets-opposition), [timeanddate](https://www.timeanddate.com/astronomy/planets/saturn) |
| 견우성 양옆의 작은 별 둘 | [Sky & Telescope](https://skyandtelescope.org/stargazing-and-observing/meet-altair-eagle/) |
| 베텔게우스는 오리온의 어깨에 있는 붉은 별 | [NASA](https://science.nasa.gov/universe/stories/quick-reads/discovering-the-universe-through-the-constellation-orion/) |
| 안드로메다은하는 맨눈으로 쉽게 볼 수 있는 가장 먼 것이고 뿌옇게 보임 | [NASA APOD](https://apod.nasa.gov/rjn/apod/ap190909.html) |
| 고래자리 타우 3.50등급, 안드로메다은하 3.44등급 | [Tau Ceti](https://en.wikipedia.org/wiki/Tau_Ceti), [Andromeda Galaxy](https://en.wikipedia.org/wiki/Andromeda_Galaxy) |

- 집과 산으로 가려지는 것, 날씨, 도시의 불빛은 셈하지 않습니다. 그래서 "맑은 밤에"라고 적었고, 흐린 별에는 불빛이 적은 곳에서 찾으라고 적었습니다.
- 지평선의 언덕과 집은 상상으로 그린 것입니다.

### 내 별과 내 행성

내 별(`src/content/own_world.gd`)은 **상상으로 만든 별**입니다. 지도에서도 "상상한 별이고 천문학 목록에는 없어요"라고 적습니다. 상상인 것은 별이 거기 있다는 것뿐이고, 고른 것에 따라 바뀌는 값은 아래 자료와 셈을 따릅니다(2026-12-30 확인).

| 별 | 갈래 | 겉의 온도 | 밝기(태양=1) | 반지름(태양=1) | 무게(태양=1) |
|---|---|---|---|---|---|
| 붉은 별 | M3V | 3,430 K | 0.0162 | 0.361 | 0.37 |
| 주황 별 | K4V | 4,600 K | 0.204 | 0.713 | 0.73 |
| 노란 별 | 태양 | 5,772 K | 1 | 1 | 1 |
| 푸른 흰 별 | A5V | 8,100 K | 12.3 | 1.785 | 1.88 |

- 값은 [Mamajek의 표(v2022.04.16)](https://www.pas.rochester.edu/~emamajek/EEM_dwarf_UBVIJHK_colors_Teff.txt)에서 옮겼습니다. 표의 바탕은 [Pecaut & Mamajek 2013](http://adsabs.harvard.edu/abs/2013ApJS..208....9P)입니다. 노란 별은 국제천문연맹이 정한 태양의 값입니다.
- 별까지의 거리 다섯 걸음은 지구가 받는 햇빛의 400배, 6배, 1배, 0.1배, 0.01배를 받는 자리입니다. 밝기에서 거리를, 케플러의 셋째 법칙에서 한 해의 길이를 셈합니다. 다섯 걸음의 땅(용암, 사막, 숲, 눈, 얼음)은 받는 빛의 차례에 맞춘 그림이며, 진짜 행성은 공기와 물에 따라 크게 달라집니다.
- **시내에 흐르는 것**(길 그리기, 2026-12-31 확인): 별에 가까우면 물이 말라 없어지고 멀면 얼어붙는 것은 NASA의 [Habitable Zone](https://science.nasa.gov/exoplanets/what-is-the-habitable-zone-or-goldilocks-zone/)과 [Habitable Zones of Different Stars](https://www.nasa.gov/image-article/habitable-zones-of-different-stars/), 별에 바짝 붙은 행성의 겉이 녹은 바위의 바다일 것이라는 이야기는 [게자리 55 e](https://www.jpl.nasa.gov/news/nasas-webb-hints-at-possible-atmosphere-surrounding-rocky-exoplanet/)에서 확인했습니다. 게자리 55 e는 공기가 있을 수도 있다고 합니다. 게임은 거리만 보고 넷으로 나누었고, 진짜 행성은 공기에 따라 달라집니다.
- 기울기가 0도이면 계절이 없고, 90도이면 천왕성처럼 누워서 돕니다. 계절은 한 해를 넷으로 나누어 보여 줍니다.
- 달이 도는 때는 지구만 한 무게의 행성을 도는 것으로 셈합니다. 별에 가까울수록 행성이 붙잡아 둘 수 있는 자리가 좁아지므로, 힐 반지름의 0.4배를 넘지 않게 당깁니다.
- 별에 바짝 붙은 행성이 늘 한쪽만 별을 보는 것: [Astronomy](https://www.astronomy.com/science/beyond-the-twilight-zone-could-life-survive-on-a-two-faced-world/). 공기의 움직임이 이를 막을 수도 있다는 연구가 있어([Physics World](https://physicsworld.com/a/exoplanets-could-avoid-tidal-locking-if-they-have-atmospheres/)) 모든 행성이 꼭 그런 것은 아닙니다.
- 그런 행성에 달을 두지 않는 까닭: 별의 밀물 썰물 힘이 행성의 돌기를 늦추고, 그러면 달이 조금씩 안쪽으로 끌려 들어옵니다([Barnes & O'Brien 2002](https://arxiv.org/abs/astro-ph/0205035)). 이 논문은 목성 같은 큰 행성을 다루었고, 얼마나 빨리 잃는지는 아직 정해지지 않았습니다. 게임은 "없어요"로 줄여 적었습니다.
- **별 모으기**(`scenes/ui/star_birth.gd`)의 차례는 NASA의 [Stars](https://science.nasa.gov/universe/stars/), [Star Types](https://science.nasa.gov/universe/stars/types/), [How Do Planets Form?](https://science.nasa.gov/exoplanets/how-do-planets-form/)에서 확인했습니다(2026-12-30). 찬 가스와 먼지의 구름이 제 무게로 뭉치고, 가운데가 뜨거워지고, 수소 핵이 합쳐져 헬륨이 되면서 별이 켜집니다. 남은 가스와 먼지의 원반에서 먼지가 눈송이처럼 달라붙어 행성이 됩니다. 땅이 있는 행성은 수천만 년이 걸릴 수 있습니다.
  - 무거운 별일수록 뜨겁고 밝다는 것도 같은 글에 있습니다. 켜기 전에 보이는 무게는 위 표의 값입니다. 구름의 몇 할을 모으면 어느 별이 되는지(0.28, 0.5, 0.7, 0.93)와 몇 초가 걸리는지는 게임 설정입니다.
  - 상상으로 바꾼 것: 진짜 구름은 손으로 젓지 않아도 제 무게로 무너집니다. 구름의 대부분은 눈에 보이지 않는 가스이고, 색은 그림입니다. 별이 켜지기 전에도 뜨거워져 빛나지만 여기서는 켜는 순간에 제 색이 드러나게 했습니다.

### 땅속과 가마

캐기와 가마의 이야기(`src/content/home_ground.gd`, `src/content/home_things.gd`)는 아래에서 확인했습니다(2026-12-31). 재료 일곱 가지와 짝, 층마다 나오는 수, 두더지는 게임이 정한 것입니다.

- **행성 속의 층**: 지각은 땅 밑이 약 30 km, 바다 밑이 약 5 km이고 맨틀이 가장 두꺼우며 속에는 쇠와 니켈의 핵이 있습니다: NASA의 [Facts About Earth](https://science.nasa.gov/earth/facts/). 녹아 있던 시절에 무거운 쇠가 가라앉은 것: NASA의 [Moon: Composition](https://science.nasa.gov/moon/composition/), [Cores, Planets and the Mission to Psyche](https://astrobiology.nasa.gov/news/cores-planets-and-the-mission-to-psyche/).
- **감람석**이 맨틀 윗부분에 가장 많은 광물인 것: [Smithsonian](https://naturalhistory.si.edu/explore/collections/geogallery/10026173).
- **수성의 얼음**은 "있을지도 몰라요"라고 적습니다. 늘 그늘진 구덩이에 있을 수 있다고 하기 때문입니다: NASA의 [Mercury: Facts](https://science.nasa.gov/mercury/facts/).
- **모래와 유리**: 바닷가 모래에 석영이 많은 것은 NOAA의 [How does sand form?](https://oceanservice.noaa.gov/facts/sand.html), 용암이 재빨리 식은 흑요석이 천연 유리인 것은 USGS의 [igneous rocks](https://www.usgs.gov/faqs/what-are-igneous-rocks)와 코닝 유리박물관의 [Glass in Nature](https://whatson.cmog.org/exhibitions-galleries/glass-nature), 사람이 유리를 만든 때는 같은 곳의 [Origins of Glassmaking](https://whatson.cmog.org/exhibitions-galleries/origins-glassmaking).
- **항아리**에 모래를 섞으면 덜 갈라지는 것: 미국 국립공원청의 [Cultural Contributions](https://www.nps.gov/teachers/classrooms/cultural-contributions.htm)와 [부록 P](https://www.nps.gov/subjects/museums/upload/MHI_AppP_CeramicGlassStoneObjects.pdf).
- **돌문**: 사암과 비와 얼음은 [Arches 국립공원](https://www.nps.gov/arch/learn/nature/geologicformations.htm).
- **수정**이 여섯 모로 자라고 빈 곳이 있어야 곧게 자라는 것: [미네소타 대학교 Quartz](https://commonminerals.esci.umn.edu/minerals-o-s/quartz). **소리굽쇠**의 32,768번: [세이코 박물관](https://museum.seiko.co.jp/en/seiko_history/milestone/milestone_02/), [NIST SP 432](https://tf.nist.gov/general/pdf/1383.pdf#page=27).
- **혜성**은 "더러운 눈덩이": NASA의 [Comets: Facts](https://science.nasa.gov/solar-system/comets/facts/). **눈사람** 모양의 아로코스: NASA의 [Arrokoth](https://science.nasa.gov/solar-system/kuiper-belt/arrokoth-2014-mu69/facts/). **눈집**이 덜 추운 까닭: NSIDC의 [Science of Snow](https://nsidc.org/learn/parts-cryosphere/snow/science-snow).
- **검은 거울**: 터키의 흑요석 거울이 기원전 6200년 무렵의 것입니다: [Smithsonian Magazine](https://www.smithsonianmag.com/innovation/history-mirror-selfie-culture-180976038/).
- **작은 화산**: 맨틀의 감람암이 조금 녹아 하와이의 마그마가 되는 것은 [USGS](https://pubs.usgs.gov/publication/70001661). **화성의**: 쇠가 녹슬어 붉은 것은 NASA의 [Mars: Facts](https://science.nasa.gov/mars/facts/).
- **감람석 운석**(팔라사이트)이 핵과 맨틀 사이에서 왔다는 것은 아직 이야기가 갈려 "왔을지 몰라요"라고 적습니다: [런던 자연사박물관](https://www.nhm.ac.uk/discover/types-of-meteorites.html), [NASA NTRS](https://ntrs.nasa.gov/citations/19840045323).
- **나침반**: 핵에서 녹은 쇠가 흐르며 지구의 자기장을 만듭니다: NASA의 [Earth's Magnetosphere](https://science.nasa.gov/science-research/earth-science/earths-magnetosphere-protecting-our-planet-from-harmful-space-energy/). **망원경**과 갈릴레이의 1610년: [NASA](https://www.nasa.gov/general/415-years-ago-astronomer-galileo-discovers-jupiters-moons/).

- **별문**(`scenes/ui/garden_sheet.gd`, `gate_sheet.gd`): 석영 유리가 수정과 같은 이산화 규소로 된 유리인 것은 위키백과의 [Fused quartz](https://en.wikipedia.org/wiki/Fused_quartz), 아폴로부터 우주 정거장까지 우주선 창문에 가장 많이 쓰인 투명한 재료인 것은 NASA NTRS의 [20160010278](https://ntrs.nasa.gov/citations/20160010278)과 [20170005664](https://ntrs.nasa.gov/citations/20170005664). 다른 재료를 쓴 창문도 있어 "많이 써요"라고 적습니다. **웜홀**이 일반 상대성 이론에서 나온 가설인 것은 위키백과의 [Wormhole](https://en.wikipedia.org/wiki/Wormhole), 관측된 증거가 없는 것은 [포츠머스 대학교의 글](https://www.port.ac.uk/news-events-and-blogs/blogs/academic-expertise/wormholes-may-not-exist-weve-found-they-reveal-something-deeper-about-time-and-the-universe)(2026-01-15). 별문과 짝문, 드는 재료의 수는 게임이 지은 것입니다.

### 손님의 이야기

내 행성에 놀러 온 이웃이 하는 말(`src/content/home_guests.gd`)에 새로 들어간 것을 확인한 곳입니다(2026-12-31). 수성의 온도, 목성의 하루, 이오의 화산, 시리우스의 50년, 플레이아데스가 한 구름에서 태어난 것, 두 해와 두 그림자, 박자를 맞춰 도는 일곱 행성, 1초에 160번 도는 별, 안드로메다의 250만 광년은 다른 절에서 이미 확인한 것입니다. 부탁과 물건은 게임이 지은 것입니다.

- **화성 탐사차의 빠르기**: 바퀴가 내는 가장 빠른 속도가 초속 4.2 cm쯤입니다: [JPL Robotics](https://robotics.jpl.nasa.gov/what-we-do/flight-projects/mars-2020-rover/m2020mobility/), [NASA](https://science.nasa.gov/mission/mars-2020-perseverance/rover-components/).
- **천왕성의 21년 겨울밤**: 한쪽 극이 해를 보는 동안 다른 쪽 극은 21년 동안 어둡습니다: [Climate of Uranus](https://en.wikipedia.org/wiki/Climate_of_Uranus), [Cosmos](https://cosmosmagazine.com/space/seasonal-quirks-on-the-solar-systems-giant-planets).
- **해왕성의 바람**: 시속 1,500마일(약 2,400 km)까지: NASA의 [Hubble Reveals Dynamic Atmospheres](https://science.nasa.gov/missions/hubble/hubble-reveals-dynamic-atmospheres-of-uranus-neptune). 게임은 "2,000킬로미터도 넘게"라고 적습니다.
- **양치기 달**: 프로메테우스와 판도라가 F 고리를 붙잡아 둡니다: JPL의 [F Ring Shepherds](https://www.jpl.nasa.gov/images/pia07544-f-ring-shepherds), [Shepherd and Flock](https://www.jpl.nasa.gov/images/pia18271-shepherd-and-flock/).
- **1960년의 귀 기울이기**(오즈마 계획): 프랭크 드레이크가 그린뱅크의 85피트 망원경으로 타우 세티와 에리다누스자리 엡실론을 들었습니다: [SETI Institute](https://archive.seti.org/project-ozma), [Astronomy](https://www.astronomy.com/today-in-the-history-of-astronomy/april-8-1960-frank-drake-begins-project-ozma/).
- **견우성이 하루에 세 바퀴**: 도는 데 7시간 46분이라는 셈이 있습니다: [arXiv 1912.03138](https://arxiv.org/pdf/1912.03138).
- **베텔게우스가 어두워진 2019년**: 별이 내뿜은 물질이 먼지가 되어 빛을 가렸다는 것이 가장 널리 받아들여지는 설명입니다: [NASA 허블](https://science.nasa.gov/missions/hubble-space-telescope/hubble-finds-that-betelgeuses-mysterious-dimming-is-due-to-a-traumatic-outburst), [엑서터 대학교](https://news-archive.exeter.ac.uk/2021/june/articles/mysterybehindthegreatdimm.html). 겉이 식은 탓도 있다는 연구가 있습니다([arXiv 2201.10551](https://arxiv.org/pdf/2201.10551.pdf)).

### 마을의 집 안

마을마다 한 채씩 들어가 볼 수 있는 집의 물건에 적은 말(`src/content/inns.gd`)을 확인한 곳입니다(2026-12-31). 집, 가구, 집주인의 말은 상상이고, 물건에 붙은 설명의 사실만 여기에 적습니다. 이오의 화산, 유로파 바다의 물, 타이탄에서 날기, 천왕성의 21년 겨울, 오즈마 계획, 플레이아데스와 북극성, 안드로메다의 250만 광년은 다른 절에서 이미 확인한 것입니다.

| 내용 | 확인한 곳 |
|---|---|
| 달은 늘 같은 얼굴을 지구에 보이고, 달에서 본 지구는 거의 같은 자리에서 차고 기움(조금은 흔들림) | [NASA StarChild](https://starchild.gsfc.nasa.gov/docs/StarChild/questions/question58.html), [Sky & Telescope](https://skyandtelescope.org/astronomy-blogs/explore-night-bob-king/observing-earth-from-the-moon/) |
| 달의 중력은 지구의 6분의 1 | [ESA](https://www.esa.int/ESA_Multimedia/Images/2021/09/Moon_facts_Gravity) |
| 화성의 노을은 해 둘레가 푸르고 나머지 하늘은 노랗거나 주황 | [JPL](https://www.jpl.nasa.gov/news/nasas-curiosity-rover-views-serene-sundown-on-mars/), [NASA SVS](https://svs.gsfc.nasa.gov/11875) |
| 금성의 한 바퀴는 243일이고 거꾸로 돎, 목성의 하루는 9.9시간 | [NASA Planetary Fact Sheet](https://nssdc.gsfc.nasa.gov/planetary/factsheet/index.html), [캐나다 우주국](https://www.asc-csa.gc.ca/eng/astronomy/solar-system/venus.asp) |
| 수성은 낮에 430도, 밤에 영하 180도까지. 열을 붙잡을 공기가 거의 없음 | [NASA Mercury: Facts](https://science.nasa.gov/mercury/facts/) |
| 토성의 고리는 행성에서 282,000 km까지 뻗고, 큰 고리의 두께는 10 m쯤. 지구 스무 개를 늘어놓으면 약 255,000 km이고 큰 고리의 지름은 그보다 큼(셈) | [Live Science(NASA를 따옴)](https://www.livescience.com/facts-about-saturn), [NASA Space Place](https://spaceplace.nasa.gov/all-about/saturn-rings) |
| 해왕성은 셈으로 자리를 먼저 찾았고, 1846년 9월 23일 망원경을 돌린 첫 밤에 보임 | [미국물리학회](https://www.aps.org/apsnews/2020/08/neptunes-existence-confirmed), [NASA](https://www.nasa.gov/history/175-years-ago-astronomers-discover-neptune-the-eighth-planet) |
| 뉴허라이즌스가 9년 반을 날아 2015년에 명왕성의 하트를 찍음 | [NASA APOD](https://science.nasa.gov/image-article/apod-2015-july-18-fly-over-pluto/), [Space.com](https://www.space.com/29971-pluto-heart-named-for-clyde-tombaugh.html) |
| 붉은 난쟁이별의 행성에 식물이 있다면 검을지도 모름(추측. 화면에도 상상이라고 적음) | [NASA](https://www.nasa.gov/news-release/nasa-nasa-predicts-non-green-plants-on-other-planets/), [Scientific American](https://www.scientificamerican.com/article/the-shocking-colors-of-alien-plants/) |
| TRAPPIST-1의 일곱 행성은 모두 수성의 궤도 안에 들어가고, 하늘에 이웃 행성이 또렷이 보임 | [JPL](https://www.jpl.nasa.gov/images/pia21423-surface-of-trappist-1f/), [JPL, The Art of Exoplanets](https://www.jpl.nasa.gov/news/the-art-of-exoplanets/) |
| 케플러-16의 두 별은 41일마다 서로를 돎 | [Doyle et al. 2011](https://arxiv.org/pdf/1109.3432) |
| 시리우스 B는 지구보다 조금 작고 무게는 해의 98%. 흰 난쟁이별 한 찻숟가락은 코끼리만큼 무거움(시리우스 B는 1 cm³에 2.7톤이라 더 무거움) | [ESA/Hubble](https://esahubble.org/news/heic0516/), [National Geographic](https://www.nationalgeographic.com/science/article/white-dwarfs) |
| 까치와 까마귀가 놓은 다리(오작교)와 칠석 | [한국민족문화대백과](https://encykorea.aks.ac.kr/Article/E0002170) |
| 견우성과 직녀성 사이는 빛으로 15년쯤 | 셈: 지구에서 16.73광년과 25.04광년, 하늘에서 34도 떨어져 있어 두 별 사이는 약 14.6광년 |
| 직녀성 같은 A형 별은 수소의 검은 줄이 가장 진함 | [A형 주계열성](https://en.wikipedia.org/wiki/A-type_main-sequence_star) |
| 베텔게우스는 천만 살쯤이고, 무거운 별일수록 빨리 타 버림 | [NASA](https://www.nasa.gov/blogs/watch-the-skies/2024/09/06/betelgeuse-betelgeuse-betelgeuse-stargazers-wont-see-ghosts-but-supergiant-star-for-spooky-season) |
| PSR B1257+12는 6.22밀리초에 한 바퀴, 1초에 160번쯤 | [PSR B1257+12](https://en.wikipedia.org/wiki/PSR_B1257%2B12), [arXiv astro-ph/9804096](https://arxiv.org/pdf/astro-ph/9804096) |

### 블랙홀 너머, The Prime Architect의 행성

행성과 이웃과 물건은 모두 지어낸 것이고 화면에도 그렇게 적습니다. 문제와 숨은 물건과 화면의 글에 든 사실만 확인한 곳을 적습니다(2026-12-31).

| 내용 | 확인한 곳 |
|---|---|
| 블랙홀 안쪽에서는 빛도 나오지 못함, 우리은하 한가운데의 궁수자리 A*는 태양의 약 430만 배, 백조자리 X-1, 다가가면 몸이 늘어남(스파게티화) | [NASA 블랙홀의 구조](https://science.nasa.gov/universe/black-holes/anatomy/), [NASA 너무 다가가면](https://science.nasa.gov/universe/what-happens-when-something-gets-too-close-to-a-black-hole/) |
| 처음 찍은 블랙홀은 M87의 것, 전파 망원경 여덟 곳, 2019년 4월에 공개 | [ESO](https://eso.org/public/images/eso1907a), [UCL](https://www.ucl.ac.uk/mathematical-physical-sciences/news/2019/apr/black-hole-images-captured-world-first) |
| 무거운 것 곁의 시계가 느림. 위성의 시계는 땅 위의 시계보다 하루에 100만분의 38초쯤 빨리 감 | [NIST](https://www.nist.gov/blogs/taking-measure/putting-einstein-test-worlds-most-accurate-clocks) |
| 하얀 구멍은 아인슈타인의 식에서 나오지만 본 적이 없음 | [White hole](https://en.wikipedia.org/wiki/White_hole), [Space.com](https://www.space.com/white-holes.html) |
| 찬 별은 붉고 뜨거운 별은 푸름(약 3,000 K, 4,000 K, 6,000 K, 10,000 K, 25,000 K) | [OpenStax 천문학 교재에서 온 Colors of Stars](https://open.maricopa.edu/mccasth5p/chapter/colors-of-stars/) |
| 맨눈에는 별이 거의 하얗게 보임, 태양도 우주에서 보면 흼 | [Scientific American](https://www.scientificamerican.com/article/the-colors-of-stars-explained1/), [NASA 고더드](https://eclipse2017.nasa.gov/what-color-sun) |
| 파리의 기송관: 1866년부터 1984년까지, 1934년에 427 km | [Paris pneumatic post](https://en.wikipedia.org/wiki/Paris_pneumatic_post), [History of Information](https://www.historyofinformation.com/detail.php?id=5501) |
| 앨런 빈이 그림에 달 먼지를 섞음 | [Astronomy](https://www.astronomy.com/space-exploration/alan-bean-the-artist-who-walked-on-the-moon/), [Space.com](https://www.space.com/20518-alan-bean-astronaut-biography.html) |
| 케플러가 타원에 앞서 달걀 꼴을 시험함 | [Astronomia nova](https://en.wikipedia.org/wiki/Astronomia_nova), [Linda Hall Library](https://www.lindahall.org/about/news/scientist-of-the-day/johannes-kepler-4/) |
| 1995년 일본의 위성(SFU)이 미우라 접기로 접은 판을 펼침 | [Miura fold](https://en.wikipedia.org/wiki/Miura_fold), [JPL](https://www.jpl.nasa.gov/news/solar-power-origami-style/) |
| 우주에서 쓴 연필과 우주 펜 | [NASA](https://www.nasa.gov/technology/tech-transfer-spinoffs/space-pens-pencils-and-how-nasa-takes-notes-in-space/), [Scientific American](https://www.scientificamerican.com/article/fact-or-fiction-nasa-spen/), [Writing in space](https://en.wikipedia.org/wiki/Writing_in_space) |
| 주노호의 인형 셋(약 4 cm, 하나는 갈릴레이) | [JPL](https://www.jpl.nasa.gov/news/juno-spacecraft-to-carry-three-figurines-to-jupiter-orbit/), [Space.com](https://www.space.com/12546-lego-figures-jupiter-juno-spacecraft.html) |

- 별 다섯에 칠하는 색의 경계(붉은색, 주황, 노랑, 푸른색을 나누는 온도)는 게임이 정한 것입니다. 별의 온도는 `data/catalog/bodies.json`의 값입니다.
- 끌려가는 동안 화면의 배가 늘어나는 정도와 걸리는 시간은 연출입니다.

### 별의 기억 (엽서 회전대)

- '아카식 레코드'는 산스크리트어 아카샤(하늘, 빈 곳)에서 온 말로, 19세기 끝 무렵 신지학에서 세상의 모든 일이 적혀 있는 기록이라는 뜻으로 쓰기 시작했습니다. 실제로 있다는 증거는 없습니다: [위키백과(영어) Akashic records](https://en.wikipedia.org/wiki/Akashic_records), 2026-12-31 확인. 그래서 화면에는 "상상의 책"이라고 적습니다.
- 말마다 그 말에서 굳은 이름을 썼습니다(독일어 Akasha-Chronik, 러시아어 Хроники Акаши 등). 모국어로 쓰는 사람의 확인은 받지 않았습니다.
- 별빛이 오래전 모습을 담고 온다는 것: NASA의 [How Does Webb See Back in Time?](https://science.nasa.gov/mission/webb/science-overview/science-explainers/how-does-webb-see-back-in-time/), 2026-12-31 확인. '별의 기억'이라는 이름이 진짜 과학과도 맞는 까닭입니다.
- 우리은하의 별은 넷에 셋쯤이 붉은 왜성입니다(약 75%): NASA의 [Star Types](https://science.nasa.gov/universe/stars/types/), 2026-12-30 확인.
- 우리은하에는 별이 천억 개 넘게 있습니다: NASA의 [Stars](https://science.nasa.gov/universe/stars/). 상상의 별 번호가 천억에서 끝나는 까닭입니다.
- 지금까지 찾은 외계행성은 대부분 수천 광년 안에 있습니다: NASA의 [Exoplanets: Facts](https://science.nasa.gov/exoplanets/facts/). 그래서 6,460곳을 "사람이 찾은 행성"이라고 적고, 전부라고 말하지 않습니다.
- 게임이 정한 것: 나머지 별의 몫(주황 13, 노랑 9, 푸른 흰 별 3), 상상의 별마다의 거리와 기울기와 달과 이름.
- 자리는 우리은하 중심 너머, 먼지에 가려 별을 하나하나 보기 어려운 쪽입니다. 그래서 진짜 별의 자리를 가리지 않습니다.

### 주소가 지워진 편지

봉투가 왜 지워졌는지 적은 한 줄(`data/post/lost.json`의 `why`)을 확인한 곳입니다(2026-12-28).

| 내용 | 확인한 곳 |
|---|---|
| 달 먼지가 까끌까끌해서 무엇이든 긁음 | [NASA, Dust](https://www.nasa.gov/humans-in-space/dust-an-out-of-this-world-problem/), [NASA, Lunar Regolith](https://science.nasa.gov/biological-physical/what-hazards-are-caused-by-lunar-regolith/) |
| 금성의 구름이 황산임 | [NASA NTRS 19730059639](https://ntrs.nasa.gov/search.jsp?R=19730059639) |
| 명왕성의 하트가 질소 얼음임 | [NASA, Pluto's Icy Heart](https://www.nasa.gov/missions/scientists-probe-mystery-of-plutos-icy-heart/), [NASA SVS](https://science.nasa.gov/svs/plutos-heart-a-cosmic-lava-lamp-2/) |
| TRAPPIST-1의 잦은 플레어 | [arXiv 2310.03792](https://arxiv.org/html/2310.03792v1), [콜로라도 대학교](https://www.colorado.edu/today/2023/10/09/new-observations-flares-distant-star-could-help-search-habitable-planets) |
| PSR B1257+12의 엑스선 | [Pavlov+ 2007](https://arxiv.org/pdf/0704.2079) |
| 자외선이 잉크를 바래게 함 | [미국 의회도서관](https://www.loc.gov/preservation/care/light.html) |
| 종이가 저절로 타기 시작하는 온도(약 218~246 ℃) | [미국 산림청](https://research.fs.usda.gov/download/treesearch/50136.pdf) |

닮은 마을에 잘못 보여 주었을 때 그곳 이웃이 짚어 주는 말(`alike`의 `says`와 `more`)도 확인했습니다(2026-12-29).

| 내용 | 확인한 곳 |
|---|---|
| 명왕성이 발견된 뒤 처음으로 한 바퀴를 마치는 해가 2178년임 | [Live Science](https://livescience.com/33390-pluto-first-complete-orbit.html), [NBC News](https://www.nbcnews.com/id/wbna43730547) |
| 해왕성의 한 철이 마흔 해가 넘고, 축이 28도 기울었고, 2011년에 발견된 뒤 첫 바퀴를 마침 | [NASA, Neptune](https://science.nasa.gov/neptune/facts) |
| 토성의 하루가 10.7시간 | [NASA, Saturn](https://science.nasa.gov/saturn/facts) |

금성에서 해가 다시 뜨기까지 117일(한 해 225일의 반), 수성의 176일(한 해 88일의 두 배), 목성의 열 시간이 안 되는 하루, 시리우스 두 별의 쉰 해, 케플러-16 두 별의 마흔하루, 프록시마 b의 열하루, 북극성의 나흘은 이웃의 말과 행성 카드에 쓴 것과 같고 확인한 곳도 같습니다.

타이탄의 메탄 비, 유로파의 얼음, 천왕성의 긴 겨울, 해왕성의 바람은 "행성 카드" 절에 적은 자료를 그대로 썼습니다. 목성의 바람이 줄무늬마다 반대로 분다는 말은 널리 알려진 대로 적었고 이번에 따로 찾아보지 않았습니다.
편지를 쓴 이와 받는 이, 봉투가 그곳을 지나온 이야기는 상상입니다.

### 화성의 뚝딱 공방

재료를 두드렸을 때 나오는 한 줄(`scenes/games/workshop_items.gd`)을 확인한 곳입니다(2026-12-28). 부탁과 재료의 짝, 걸리는 시간은 놀이로 정한 것입니다.

| 내용 | 확인한 곳 |
|---|---|
| 스코스비가 얼음 렌즈로 불을 붙임 | [Nunatsiaq News](https://nunatsiaq.com/stories/article/taissumani_april_8/) (스코스비의 글을 옮겨 적은 기사. 원문의 쪽은 찾지 못함) |
| 갈릴레이가 1609년에 망원경으로 달의 산을 봄 | [NASA](https://solarsystem.nasa.gov/news/2009/02/25/our-solar-system-galileos-observations-of-the-moon-jupiter-venus-and-the-sun), [시데레우스 눈치우스](https://en.wikipedia.org/wiki/Sidereus_Nuncius) |
| 갈릴레이 때는 젖은 금강사(단단한 돌가루)로 렌즈를 갊 | [Museo Galileo, Lens-making](https://catalogue.museogalileo.it/multimedia/LensmakingBis.html). 화면에서는 모래와 유리의 짝이지만, 옛사람이 모래로 갈았다고는 적지 않음 |
| 화성 공기에서 산소를 떼어 냄(MOXIE, 2021~2023년에 모두 122 g) | [NASA](https://www.nasa.gov/missions/mars-2020-perseverance/nasas-oxygen-generating-experiment-moxie-completes-mars-mission/) |
| 이산화탄소와 수소에서 메탄과 물(사바티에 반응) | [NASA NTRS 20170007818](https://ntrs.nasa.gov/citations/20170007818), [Sabatier reaction](https://en.wikipedia.org/wiki/Sabatier_reaction) |
| 일산화탄소와 산소도 로켓 연료가 되지만 메탄보다 힘이 약함(비추력 292초와 379초) | [NASA NTRS 19910014990](https://ntrs.nasa.gov/citations/19910014990), [20120001775](https://ntrs.nasa.gov/api/citations/20120001775/downloads/20120001775.pdf) |
| 적어도 260만 년 전의 석기 | [Smithsonian Magazine](https://www.smithsonianmag.com/smart-news/humans-have-been-crafting-stone-tools-26-million-years-180972346/), [Nature 1997](https://www.doi.org/10.1038/385333a0) |
| 달군 벽돌을 천에 싸서 잠자리를 데움 | [Low-tech Magazine](https://solar.lowtechmagazine.com/2022/01/the-revenge-of-the-hot-water-bottle/) |
| 화성에 얼음집을 짓자는 연구와 방사선을 막는 얼음 | [Space.com, Mars Ice Home](https://www.space.com/35101-mars-ice-home-design.html) |
| 우주정거장에서 기른 상추를 2015년 8월에 맛봄 | [NPR](https://www.npr.org/sections/thesalt/2015/08/10/431343624/this-salad-is-outta-this-world-astronauts-eat-greens-grown-in-space), [Scientific American](https://www.scientificamerican.com/article/astronauts-take-first-bites-of-lettuce-grown-in-space/). 러시아 우주비행사들이 먼저 다른 채소를 먹은 적이 있어 "처음"이라고 적지 않음 |
| 화성의 햇빛이 지구의 0.431배 | [NASA NSSDC](https://nssdc.gsfc.nasa.gov/planetary/factsheet/marsfact.html) |

### 거꾸로 놀이와 등대 박자

| 내용 | 확인한 곳 |
|---|---|
| 불가리아에서는 고개를 끄덕이면 "아니요" | [Head shake](https://en.wikipedia.org/wiki/Head_shake), [불가리아 국영 라디오](https://bnr.bg/en/post/101645013/7-bulgarian-idiosyncrasies-that-are-puzzling-to-foreigners). 도시의 젊은이는 다르게 하기도 함 |
| 펄서가 갑자기 빨라지는 일(글리치)과 별 지진 | [arXiv astro-ph/0001365](https://arxiv.org/abs/astro-ph/0001365), [arXiv 2106.12604](https://arxiv.org/abs/2106.12604v2). 별 지진은 까닭으로 꼽히는 후보 가운데 하나라, 화면에는 "별이 갑자기 빨라진 자국"이라고만 적음 |

### 놀이마다의 설명과 마당 놀이

놀이를 열면 나오는 "어떤 놀이인지" 한 문단(`src/content/plays.gd`)과 놀면서 읽는 까닭을 확인한 곳입니다(2026-12-26).

| 놀이 | 확인한 곳 |
|---|---|
| 제기차기 (엽전과 종이, 설날 무렵, 땅강아지·어지자지·헐랭이) | [한국민족문화대백과](https://encykorea.aks.ac.kr/Article/E0051251), [문화체육관광부](https://www.mcst.go.kr/usr/child/enter/play/jegichagi.jsp) |
| 비석치기 (던지기부터 발등·무릎·배·어깨·머리까지, 도둑발) | [문화체육관광부](https://www.mcst.go.kr/usr/child/enter/play/bisachigi.jsp) |
| 투호 (삼국 시대, 조선 왕실의 잔치) | [한국민족문화대백과](https://encykorea.aks.ac.kr/Article/E0059493), [문화체육관광부](https://www.mcst.go.kr/usr/child/enter/play/tuhonori.jsp) |
| 널뛰기 (설날) | [한국민족문화대백과](https://encykorea.aks.ac.kr/Article/E0012613). 담 너머를 보려고 뛰었다는 이야기는 넣지 않았습니다 |
| 그네뛰기 (단오, 장대 끝의 방울) | [한국민족문화대백과](https://encykorea.aks.ac.kr/Article/E0007319) |
| 팽이치기 | [한국민족문화대백과](https://encykorea.aks.ac.kr/Article/E0059817), [문화체육관광부](https://www.mcst.go.kr/usr/child/enter/play/paengi.jsp) |
| 공기놀이, 굴렁쇠 굴리기, 연날리기, 줄다리기 | [공기놀이](https://encykorea.aks.ac.kr/Article/E0004249), [굴렁쇠](https://encykorea.aks.ac.kr/Article/E0006742), [연날리기](https://encykorea.aks.ac.kr/Article/E0036725), [줄다리기](https://encykorea.aks.ac.kr/Article/E0053659) |
| 딱지치기 (두꺼운 종이, 책 표지) | [한국민족문화대백과](https://encykorea.aks.ac.kr/Article/E0017175), [문화체육관광부](https://www.mcst.go.kr/usr/child/enter/play/ddakjichigi.jsp) |
| 윷놀이 | [한국민족문화대백과](https://encykorea.aks.ac.kr/Article/E0042794), [문화체육관광부](https://www.mcst.go.kr/usr/child/enter/play/yutnori.jsp) |
| 가위바위보, 달고나, 무궁화 꽃과 '할머니 발걸음' | [가위바위보](https://encykorea.aks.ac.kr/Article/E0000295), [Dalgona](https://en.wikipedia.org/wiki/Dalgona), [코리아헤럴드](https://www.koreaherald.com/article/2702359), [Statues](https://en.wikipedia.org/wiki/Statues_(game)) |
| 세단뛰기 (1896년) | [World Athletics](https://worldathletics.org/disciplines/jump/triple-jump), [Triple jump](https://en.wikipedia.org/wiki/Triple_jump) |
| 깃털공이 늘 코르크 쪽으로 도는 것, 흔들이의 주기와 흔들이 시계, 로켓이 불꽃의 방향을 트는 것 | [Shuttlecock](https://en.wikipedia.org/wiki/Shuttlecock), [Pendulum](https://en.wikipedia.org/wiki/Pendulum), [Gimbaled thrust](https://en.wikipedia.org/wiki/Gimbaled_thrust) |

"바닥은 용암"은 어디서 시작했는지 믿을 만한 자료를 찾지 못해, 아이들 놀이라고만 적었습니다.
공기가 거의 없는 곳에서 제기가 제멋대로 뒤집힌다는 말은 술에 걸리는 공기의 힘이 없어진다는 데서 끌어낸 것입니다.

## 이용 조건 메모

- NASA/JPL 자료는 공개 수치만 사용했고, NASA·JPL의 보증이나 제휴를 뜻하지 않습니다.
- This research has made use of the NASA Exoplanet Archive, which is operated by the California Institute of Technology,
  under contract with the National Aeronautics and Space Administration under the Exoplanet Exploration Program.
- This research has made use of the VizieR catalogue access tool, CDS, Strasbourg, France.
- Hipparcos: ESA 1997, The Hipparcos and Tycho Catalogues, ESA SP-1200.
- 2MASS Redshift Survey: Huchra et al. 2012, ApJS 199, 26.

## 음악

가락과 편곡은 모두 이 게임을 위해 새로 지었습니다(`tools/music/songs.py`). 소리는 아래의 녹음을 한 음씩 높이와 길이를 바꿔 이어 붙인 것입니다. 발소리와 가락이 있는 짧은 효과음도 같은 녹음으로 만들었습니다(`tools/music/steps.py`). 녹음 파일 자체는 게임에도 저장소에도 없습니다.
이용 조건은 악보 프로그램(sheet-music)의 출처 안내와 그 이력에서 2026-12-27에 확인했습니다.

| 녹음 | 만든 이 | 이용 조건 |
|---|---|---|
| 피아노: [Salamander Grand Piano V3](https://github.com/Tonejs/audio/tree/master/salamander) | Alexander Holm | [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) (이름을 밝힌다) |
| 가야금, 거문고, 대금, 해금, 아쟁, 장구, 용고, 징: [국악기 디지털 음원](https://www.gugak.go.kr/digitaleum/) (2018) | 국립국악원 | 공공누리 제1유형 (출처를 밝힌다) |
| 연주회장의 울림: [Sir Jack Lyons Concert Hall](https://www.openair.hosted.york.ac.uk/?page_id=685) | AudioLab, University of York (OpenAIR) | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) (이름을 밝힌다) |
| 현악기, 관악기, 하프, 글로켄슈필, 팀파니: [VSCO 2 Community Edition](https://versilian-studios.com/vsco-community/) | Versilian Studios | CC0 1.0 |
| 색소폰: VCSL, 드럼: [Virtuosity Drums](https://versilian-studios.com/virtuosity-drums/) | Versilian Studios | CC0 1.0 |
| 기타와 베이스: FreePats Spanish Classical Guitar, Electric Bass YR | FreePats | CC0 1.0 |

이름을 밝혀야 하는 셋은 게임의 "만든 사람들"에도 적혀 있습니다.

## 상상으로 만든 것

별빛 우체국과 집배원, 이웃과 그들의 말과 글자, 보물 지도와 돌림판, 부탁과 놀이, 꼬마 행성의 모양·크기·지형, 자원과 시설, 우표값과 이동 시간은 모두 게임 설정입니다.
이름난 별 일곱 곁의 정거장과 외계행성 6,460곳의 마을도 상상입니다. 별의 기억 맨 아래층의 별은 모두 번호로 만든 상상의 별입니다.
**두그림자**(케플러-16 둘레를 도는 달)와 **맨뒷장**(안드로메다의 도서관)은 있는지 확인되지 않은 상상의 장소이고, 화면에도 그렇게 적습니다.
블랙홀 너머의 **The Prime Architect의 행성**은 처음부터 끝까지 지어낸 곳입니다. 블랙홀 안쪽은 아무도 본 적이 없으므로, 끌려가는 도중에 "이다음은 지어낸 이야기예요"라고 알립니다.
실제로 이 천체들에서 생명체가 발견된 적은 없습니다.
