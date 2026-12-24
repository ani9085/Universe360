# 공통 기술 계약 v0.2

v0.1(`docs/spec/CONTRACT.md`)을 단일 개발 구조에 맞게 고친 현재 계약입니다. 코드가 이 문서와 다르면 코드가 맞고, 문서를 고칩니다.

## 저장소

```
project.godot, export_presets.cfg, run_game.bat
scenes/main/        최상위 노드와 화면 전환
scenes/ui/          상단 표시줄, 알림, 메뉴·옵션, 문명 현황, 시작 화면
scenes/space/       3D 태양계 지도·비행, 인근 항성 지도, 셰이더
scenes/surface/     꼬마 행성 표면·기지, 시설 모형, 평면↔구면 변환
scenes/characters/  우주비행사·개척자·원주민 모형
src/contracts/      상태 스키마
src/core/           시계, 상태, 라우터, 저장소, 세션, 밸런스, JSON 도우미
src/catalog/        카탈로그, 궤도 모델
src/navigation/     항법
src/colony/         기지 경제, 지형 생성기
src/autonomy/       추천, 자율 건설, 임무
src/ui/             테마·옵션
src/dev/            자동 검증 드라이버
data/catalog/       bodies.json (실제 데이터 + 출처)
data/balance/       balance.json (게임 규칙 수치)
tests/              헤드리스 테스트
tools/              카탈로그 생성, 스크립트 검사
docs/               검증 기록, 데이터 출처, 원본 명세(spec/)
```

## 상태 스키마 (schema_version 2)

모든 값은 Dictionary/Array/int/bool/String이며 `local_pose`만 float입니다. 검증은 `Schema.validate_state`.

- **State**: `{schema_version: 2, world_seed, tick, speed(1|10|60), paused, ship, colonies{id: Colony}, research, next_entity_id, discovered[], log[], log_seq}`
- **Ship**: `{body_id, mode(ORBIT|FLIGHT|SURFACE), destination_id|null, origin_id|null, travel_ticks_remaining, travel_ticks_total, target_id|null, fuel, cargo{}, local_pose{position[3], rotation[3]}}`
- **Colony**: `{id, body_id, seed, generator_version, inventory{}, capacity, buildings[], deposits[], research, upgrades[], autopilot, friends[], helped, found[], stars(0~3), last_exchange}` — 천체당 1기지, `id == body_id`
- **Building**: `{id("b<n>"), type, grid_x, grid_y, deposit_id|null}` · **Deposit**: `{id("d<n>"), resource(ore|ice|silicon), remaining, grid_x, grid_y}`
- **Log**: `{seq, tick, kind, text, body_id}` — 최근 40개
- 재고 키: `ore, metal, ice, silicon, parts, fuel`(기지만). 없는 키는 0. 재고 합계 ≤ capacity.
- **Body**(카탈로그): `{id, parent_id|null, name, kind(star|planet|moon), radius_km|null, orbit_radius_km|null, distance_ly|null, landable, provenance{필드: 출처 키}}` + 궤도 요소·질량 등

## 계약 함수

```
Catalog.get_body(id) -> Dictionary            없는 ID 는 {}
Catalog.list_bodies(parent_id) -> Array       최상위는 ""
Catalog.provenance(id, field) -> Dictionary   {source_url, retrieved_at, data_status, epoch, license_note, title}
Navigation.apply(state, command) -> Result    TRAVEL, LAND, TAKEOFF, RESUPPLY, SET_TARGET, SET_POSE
Navigation.step(state) -> state
Navigation.quote(state, target_id) -> {ok, code, message, fuel, ticks, emergency}
Colony.create(body_id, world_seed) -> Colony
Colony.apply(state, command) -> Result        BUILD, TRANSFER, BEFRIEND, GIFT, COLLECT, EXCHANGE, SET_AUTOPILOT
Colony.exchange_wait(state, colony_id) -> int          다음 문화교류까지 남은 tick
Balance.fuel_capacity_for(state) -> int                연료 탱크 = 40 + 20 × (행성별 최고 별의 합)
Balance.planet(body_id) -> Dictionary                  행성의 개성(햇빛 배율, 자원 분포, 소원, 놀이)
Colony.step(state) -> state
Colony.evaluate(state, colony_id) -> Dictionary        다음 tick 예측(전력·정지 사유·증감), 상태 불변
Colony.placement_problem(state, colony_id, type, x, y) -> {code, message, deposit_id}
Advisor.recommend(state, colony_id) -> Array           우선순위 순 건설 추천
Governor.step(state) -> state                          자율 운영 기지의 최우선 추천 실행
Missions.list(state) / current(state) / progress(state)  저장하지 않고 상태에서 계산
Router.dispatch(command) -> Result
Session.dispatch(command) -> Result           Router 호출 + 착륙·이륙 자동 저장 + 알림
```

`Result = {ok, code, message, state}`. 성공 `OK`. 오류: `INVALID_TARGET, NOT_ARRIVED, NOT_LANDABLE, INSUFFICIENT_FUEL,
INSUFFICIENT_RESOURCE, CAPACITY_EXCEEDED, INVALID_PLACEMENT, INVALID_MODE, LOCKED, INVALID_SPEED, INVALID_PAUSE, UNKNOWN_COMMAND, INVALID_STATE`.
모듈은 입력 상태를 수정하지 않고, 실패하면 원래 상태를 돌려줍니다. 화면은 `Session.dispatch`로만 상태를 바꿉니다.

### 명령

```
{"type":"TRAVEL","body_id":"sol.earth.moon"}          연료 차감은 성공 시 1회
{"type":"LAND","body_id":"sol.earth.moon"}            성공하면 라우터가 기지를 만든다(기존 기지 보존)
{"type":"TAKEOFF"}
{"type":"RESUPPLY"}                                   지구 궤도에서만: 연료 가득, 부품 20·금속 50까지
{"type":"SET_TARGET","body_id":"sol.mars"|null}
{"type":"SET_POSE","position":[x,y,z],"rotation":[x,y,z]}   화면상 우주선 위치 기록(규칙 영향 없음)
{"type":"BUILD","colony_id":"sol.earth.moon","building_type":"miner","grid_x":2,"grid_y":3,"deposit_id":"d1"}
{"type":"TRANSFER","colony_id":"sol.earth.moon","resource":"metal","amount":5,"direction":"ship_to_colony"|"colony_to_ship"}
{"type":"BEFRIEND","colony_id":"sol.earth.moon","native_id":0}
{"type":"GIFT","colony_id":"sol.earth.moon"}                 소원 들어주기: 선물은 우주선 화물 → 기지 재고 순으로 내고, 답례는 우주선 화물로
{"type":"COLLECT","colony_id":"sol.earth.moon","item_id":3}  숨은 보물 줍기(연구 +2)
{"type":"EXCHANGE","colony_id":"sol.earth.moon","stars":3}   문화교류 결과: 연료 +15×별, 최고 별 갱신, 쉬는 시간 60 tick
{"type":"SET_AUTOPILOT","colony_id":"sol.earth.moon","enabled":true}   어디서든 가능(원격)
{"type":"SET_SPEED","speed":10}   {"type":"SET_PAUSED","paused":true}
```

BUILD·TRANSFER·BEFRIEND·GIFT·COLLECT·EXCHANGE는 우주선이 그 기지의 천체 표면(SURFACE)에 있을 때만 됩니다(라우터가 검사).
태양광 발전량은 행성의 햇빛 배율(`planets[body].solar_percent`)을 곱하고, 소원을 들어준 행성은 채굴량 +1입니다.

## tick과 저장

- 시계는 프레임 delta × 배속을 누적해 1초마다 정수 tick을 냅니다. 프레임당 최대 120 tick, 남은 누적분은 보존, 일시정지 중에는 누적하지 않습니다.
- 매 tick: `Navigation.step → Colony.step(모든 기지, ID 정렬) → Governor.step → tick 증가`. 스텝은 네트워크·시스템 시각·난수를 쓰지 않습니다.
- 기지 처리 순서: 발전 → 채굴 → 정제 → 부품 → 연료 → 연구, 같은 종류는 시설 ID 숫자 오름차순. 전력·재료·공간이 모자라면 그 시설은 통째로 멈춥니다.
- 연구 해금은 tick 시작 시점의 전역 연구량으로 정합니다.
- 저장: `user://save_v2.json`. 임시 파일에 쓰고 → 다시 읽어 검증하고 → 기존 정상 파일을 `.bak`으로 돌린 뒤 교체. 실패하면 기존 파일 유지.
  더 새 스키마 파일은 불러오지도 덮어쓰지도 않습니다. 종료 중 시간 경과는 반영하지 않습니다.
- 게임 시각: 1 tick = 게임 속 1시간, 시작 시각 2027-01-01 00:00(JD 2461406.5). 이동 시간은 게임 규칙이며 실제 비행 시간이 아닙니다.

## 지형 생성

`Terrain`은 (천체 ID, 기지 seed, 생성기 버전)에서 512 m × 512 m 높이 격자, 건설 가능 마스크, 자원 노드 8곳(광석 4·얼음 2·실리콘 2, 각 1000),
원주민 자리를 만듭니다. 정수 해시와 사칙연산·sqrt만 쓰고 높이를 cm 정수로 양자화해 재현됩니다. 기지 seed = `hash(world_seed, body_id)`.
방문하지 않은 천체의 지형은 만들지 않습니다. 꼬마 행성 화면은 이 평면 격자를 반지름 160 m 구에 입혀 보여 줄 뿐입니다.
