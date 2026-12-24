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

## 글로 옮긴 사실을 확인한 곳

화면에 적는 이야기와 한 줄 설명은 아래 자료로 확인했습니다. 편지 54통은 편지마다 출처를 따로 적습니다.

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
| 오리온 대성운과 백조자리 X-1의 자리 | [Orion Nebula](https://en.wikipedia.org/wiki/Orion_Nebula), [Cygnus X-1](https://en.wikipedia.org/wiki/Cygnus_X-1) |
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
