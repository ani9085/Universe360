# 공통 기술 계약 v0.3

v0.1(`docs/spec/CONTRACT.md`)을 단일 개발 구조와 "우주 우체국" 방향에 맞게 고친 현재 계약입니다. 코드가 이 문서와 다르면 코드가 맞고, 문서를 고칩니다.

## 저장소

```
project.godot, export_presets.cfg, run_game.bat
src/contracts/      상태 스키마 v3 (schema.gd)
src/core/           시계, 상태, 라우터, 저장소, 세션(조립 지점), 밸런스, JSON·한국어 도우미
src/catalog/        천체 카탈로그, 궤도 모델, 은하 지도 자료
src/navigation/     이동·연료·착륙
src/bond/           친밀도, 배달, 놀이 보상, 중계소, 시간 우체통
src/letters/        우주 이론 편지
src/content/        행성마다의 이야기와 주인공
src/colony/         지형 생성기, 기지 경제
src/autonomy/       추천, 자율 건설, 할 일
src/ui/             종이 화면 부품, 아이콘, 소리, 음악, 설정
src/dev/            자동 검사와 화면 찍기 (게임 규칙에는 쓰이지 않음)
scenes/title, main  시작 화면, 화면 전환
scenes/surface      걸어 다니는 꼬마 행성, 이웃, 기지
scenes/characters   캐릭터 움직임
scenes/games        놀이 15가지 (registry.gd 가 이름을 잇는다)
scenes/cosmos       여덟 넓이 우주 지도, 비행
scenes/space        천체·하늘 셰이더, 로켓
scenes/common       점토 재질, 별 하늘, 화면 찍기
scenes/ui           종이 화면(이야기, 편지, 우표첩, 장소, 기지, 메뉴)
data/catalog        bodies.json (실제 수치 + 출처)
data/cosmos         은하 지도 자료, 이름난 천체, 한 줄 설명
data/worlds, post, letters, heroes.json   이야기와 글
data/balance        balance.json (규칙 수치, 모두 게임 설정)
assets/models       점토 모형(.res),  tools/models 의 스크립트가 만든다
assets/fonts        글꼴 세 가지와 OFL.txt
tests/              헤드리스 테스트
tools/              자료·모형 만들기, 검사 스크립트
docs/               설계, 출처, 검증 기록, 원본 명세(spec/)
```

## 상태 스키마 (schema_version 3)

모든 값은 Dictionary/Array/int/bool/String이며 `local_pose`만 float입니다. 검증은 `Schema.validate_state`, 옛 저장은 `Schema.migrate_v2`가 옮깁니다.

- **State**: `{schema_version: 3, world_seed, tick, speed(1|10|60), paused, ship, hero, bonds{곳: Bond}, relays{곳: {best, last_game}}, mail, capsule|null, letters{received[], read[], right[]}, colonies{id: Colony}, research, next_entity_id, discovered[], log[], log_seq}`
- **Ship**: `{body_id, mode(ORBIT|FLIGHT|SURFACE), destination_id|null, origin_id|null, travel_ticks_remaining, travel_ticks_total, target_id|null, fuel, cargo{}, local_pose{position[3], rotation[3]}}`
- **Bond**: `{points, greeted[이웃 번호], gift, found[물건 번호], best(0~3), last_game, plays, gazed}`
- **Capsule**: `{text(60자까지), written, due, place_id}` · **mail**: 전한 편지 수 = 다음 편지의 번호
- **Colony**: `{id, body_id, seed, generator_version, inventory{}, capacity, buildings[], deposits[], research, upgrades[], autopilot}` — 천체당 1기지, `id == body_id`
- **Building**: `{id("b<n>"), type, grid_x, grid_y, deposit_id|null}` · **Deposit**: `{id("d<n>"), resource(ore|ice|silicon), remaining, grid_x, grid_y}`
- **Log**: `{seq, tick, kind, text, body_id}` — 최근 40개
- 재고 키: `ore, metal, ice, silicon, parts, fuel`(기지만). 없는 키는 0. 재고 합계 ≤ capacity.
- **Body**(카탈로그): `{id, parent_id|null, name, kind(star|planet|dwarf|moon|pulsar|blackhole|galaxy|imagined), radius_km|null, orbit_radius_km|null, distance_ly|null, landable, provenance{필드: 출처 키}}` + 궤도 요소·질량 등

## 계약 함수

```
Session.dispatch(command) -> Result            화면이 상태를 바꾸는 유일한 길. 자동 저장과 알림도 여기서
Session.state() -> state                       읽기 전용으로 쓴다
Session.jd_at(tick) -> float                   게임 시각의 율리우스일

Navigation.quote(state, target_id) -> {ok, code, message, fuel, ticks, emergency}
Navigation.apply(state, command) -> Result     TRAVEL, LAND, TAKEOFF, RESUPPLY, SET_TARGET, SET_POSE
Navigation.step(state) -> state

Bond.apply(state, command) -> Result           CHOOSE_HERO, GREET, GIFT, COLLECT, PLAY, GAZE, DELIVER, SLINGSHOT, WRITE_CAPSULE, OPEN_CAPSULE
Bond.level(state, place_id) -> int             0 낯선 사이 … 4 식구
Bond.delivery(state) -> Dictionary             지금 들고 있는 편지
Bond.game_wait / relay_wait(state, place_id)   다시 놀 수 있을 때까지 남은 tick
Balance.fuel_capacity_for(state) -> int        40 + 10 × 모든 곳의 단계 합

Letters.apply(state, command) -> Result        READ_LETTER
Letters.grant(state, trigger) -> String        도착·단계·별 3개가 편지를 부른다
Worlds.world(id) / waypoint(id) / hero(id) / sky(id)     이야기 자료, 별 보기에서 이웃이 할 말
SkyShapes.of_place(place_id, sky, here) -> Array   그 자리에서 본 별자리 [{name, words, ways, lights, lines, bend, faint, …}]

Colony.create(body_id, world_seed) -> Colony
Colony.apply(state, command) -> Result         BUILD, TRANSFER, SET_AUTOPILOT
Colony.step(state) -> state
Colony.evaluate(state, colony_id)              다음 tick 예측(전기·멈춘 까닭·증감), 상태 불변
Colony.placement_problem(state, colony_id, type, x, y) -> {code, message, deposit_id}
Advisor.recommend(state, colony_id) -> Array   우선순위 순 건설 추천
Governor.step(state) -> state                  자율 운영 기지의 첫 추천을 실행
Missions.current(state, track) / progress      track 은 post(편지) 또는 base(기지). 저장하지 않고 상태에서 계산

Catalog.get_body(id) / list_bodies(parent_id) / provenance(id, field)
Cosmos.hosts() / clusters() / galaxies() / landmarks(level)     은하 지도 자료
```

`Result = {ok, code, message, state}`. 성공 `OK`. 오류: `INVALID_TARGET, NOT_ARRIVED, NOT_LANDABLE, INSUFFICIENT_FUEL,
INSUFFICIENT_RESOURCE, CAPACITY_EXCEEDED, INVALID_PLACEMENT, INVALID_MODE, LOCKED, INVALID_SPEED, INVALID_PAUSE, UNKNOWN_COMMAND, INVALID_STATE` 등.
모듈은 입력 상태를 수정하지 않고, 실패하면 원래 상태를 돌려줍니다. `message`는 화면에 그대로 보이는 해요체 글이며, 고치는 법을 말합니다.

### 명령

```
{"type":"CHOOSE_HERO","hero_id":"kkomul"}
{"type":"TRAVEL","body_id":"sol.earth.moon"}            연료는 떠날 때 한 번 줄어든다
{"type":"LAND","body_id":"sol.earth.moon"}              기지를 지을 수 있는 곳이면 라우터가 기지를 만든다(있던 기지는 그대로)
{"type":"TAKEOFF"}   {"type":"RESUPPLY"}                보급은 지구에서만
{"type":"SET_TARGET","body_id":"sol.mars"|null}
{"type":"SET_POSE","position":[x,y,z],"rotation":[x,y,z]}   화면 위 로켓 자리(규칙에 영향 없음)

{"type":"GREET","place_id":"sol.earth.moon","neighbour_id":0}
{"type":"DELIVER","place_id":"sol.earth.moon"}          지금 편지의 받는 곳에서만
{"type":"PLAY","place_id":"sol.earth.moon","stars":3}   놀이 결과(별 0~3)
{"type":"GIFT","place_id":"sol.earth.moon"}             부탁 들어주기: 로켓 짐 → 기지 순으로 내고 답례를 받는다
{"type":"COLLECT","place_id":"sol.earth.moon","item_id":3}
{"type":"GAZE","place_id":"sol.earth.moon"}             같이 별 보기. '아는 사이'부터, 친밀도는 곳마다 처음 한 번만
{"type":"SLINGSHOT","place_id":"m87","stars":2}         중계소 놀이 결과
{"type":"WRITE_CAPSULE","place_id":"m87","text":"…"}    {"type":"OPEN_CAPSULE"}
{"type":"READ_LETTER","letter_id":"…","choice":1}       choice 를 빼면 읽기만

{"type":"BUILD","colony_id":"sol.earth.moon","building_type":"miner","grid_x":2,"grid_y":3,"deposit_id":"d1"}
{"type":"TRANSFER","colony_id":"sol.earth.moon","resource":"metal","amount":5,"direction":"ship_to_colony"|"colony_to_ship"}
{"type":"SET_AUTOPILOT","colony_id":"sol.earth.moon","enabled":true}   어디서든 가능
{"type":"SET_SPEED","speed":10}   {"type":"SET_PAUSED","paused":true}
```

GREET·GIFT·COLLECT·PLAY·GAZE·DELIVER와 BUILD·TRANSFER는 로켓이 그곳 표면(SURFACE)에 있을 때만 됩니다(라우터가 검사).

## tick과 저장

- 시계는 프레임 delta × 배속을 누적해 1초마다 정수 tick을 냅니다. 프레임당 최대 120 tick, 남은 누적분은 보존, 멈춘 동안에는 누적하지 않습니다.
- 매 tick: `Navigation.step → Colony.step(모든 기지, ID 정렬) → Governor.step → tick 증가`. 스텝은 네트워크·시스템 시각·난수를 쓰지 않습니다.
- 기지 처리 순서: 발전 → 채굴 → 정제 → 부품 → 연료 → 연구, 같은 종류는 시설 ID 숫자 오름차순. 전기·재료·공간이 모자라면 그 시설은 통째로 멈춥니다.
- 저장: `user://save_v3.json`. 임시 파일에 쓰고 → 다시 읽어 검증하고 → 기존 정상 파일을 `.bak`으로 돌린 뒤 교체합니다. 실패하면 기존 파일을 지킵니다.
  더 새로운 스키마 파일은 불러오지도 덮어쓰지도 않습니다. 꺼져 있던 동안의 시간은 반영하지 않습니다.
- 게임 시각: 1 tick = 게임 속 1시간, 시작 시각 2027-01-01 00:00(JD 2461406.5). 이동 시간은 게임 규칙이며 실제 비행 시간이 아닙니다.

## 지형

`Terrain`은 (천체 ID, 기지 seed, 생성기 버전)에서 512 m × 512 m 높이 격자(16 m 칸 32 × 32), 건설 가능 자리, 자원 더미, 이웃 자리를 만듭니다.
정수 해시와 사칙연산·sqrt만 쓰고 높이를 cm 정수로 양자화해 다시 만들어도 같습니다. 기지 seed = `hash(world_seed, body_id)`.
꼬마 행성 화면은 이 평면 격자를 반지름 160 m 구에 입혀 보여 줄 뿐입니다(`scenes/surface/planet_projection.gd`).

## 새 놀이·새 행성을 더할 때

- **행성**: `data/catalog/bodies.json`(수치와 출처) → `data/worlds/worlds.json`(개념·이웃·말·부탁·숨은 물건) → `data/balance/balance.json`의 `travel.places`와 `planets` → `scenes/surface/world_looks.gd`(땅·하늘·소품).
  모형이 필요하면 `tools/models/`에 도형식을 쓰고 `tools/models/make.sh`로 굽습니다. `tests/suites/test_content.gd`가 빠진 항목을 잡습니다.
- **놀이**: `scenes/games/game_sheet.gd`를 이어받아 `info(), prepare(), begin(), play(delta), paint(canvas), touch(at, kind), auto_play(delta)`를 채우고 `registry.gd`에 이름을 올립니다.
  `tools/games_check.sh <이름>`이 `auto_play`로 어려움 세 단계를 끝까지 해 봅니다.
