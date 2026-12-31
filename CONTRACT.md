# 공통 기술 계약 v0.4

v0.1(`docs/spec/CONTRACT.md`)을 단일 개발 구조와 "우주 우체국" 방향에 맞게 고친 현재 계약입니다. 코드가 이 문서와 다르면 코드가 맞고, 문서를 고칩니다.

## 저장소

```
project.godot, export_presets.cfg, run_game.bat
src/contracts/      상태 스키마 v3 (schema.gd)
src/core/           시계, 상태, 라우터, 저장소, 세션(조립 지점), 밸런스, JSON·한국어 도우미, 옮긴 글(say.gd), 체험판(demo.gd)
src/catalog/        천체 카탈로그, 궤도 모델, 은하 지도 자료
src/navigation/     이동·연료·착륙, 연료가 떨어졌을 때(drift.gd)
src/bond/           친밀도, 배달, 놀이 보상, 중계소, 시간 우체통, 탐험(outing.gd: 카드·보물·돌림판·놀이 보따리·도장), 춤
src/letters/        우주 이론 편지
src/content/        행성마다의 이야기와 주인공, 외계행성의 마을(exo_worlds.gd), 별자리 길(star_trips.gd),
                    행성 카드(planet_card.gd), 보물(treasures.gd), 이웃의 말(alien.gd), 산과 강 이야기(land.gd)
src/colony/         지형 생성기, 산·강·다리·외딴집의 자리(scenery.gd), 기지 경제
src/autonomy/       추천, 자율 건설, 할 일
src/ui/             종이 화면 부품, 아이콘, 소리, 음악, 설정
src/dev/            자동 검사, 화면 찍기, 플레이 영상과 예고편 (게임 규칙에는 쓰이지 않음)
scenes/title, main  시작 화면, 화면 전환
scenes/surface      걸어 다니는 꼬마 행성, 이웃, 기지
scenes/characters   캐릭터 움직임
src/link/           친구와 잇기: 글 검사(wire), 방(link), 같은 와이파이 찾기(nearby), 함께하는 여행(shared_trip), 둘이 하는 놀이(pal), 인터넷 방 번호(epic_rooms), 스팀(steam_friends)
scenes/together     같이 놀기 종이, 방, 멀리 가기 시합, 행성 깃발 대결
scenes/games        놀이 38가지 (registry.gd 가 이름을 잇는다)
scenes/cosmos       여덟 넓이 우주 지도, 비행
scenes/space        천체·하늘 셰이더, 로켓
scenes/common       점토 재질, 별 하늘, 화면 찍기
scenes/ui           종이 화면(이야기, 편지, 우표첩, 장소, 기지, 메뉴)
data/catalog        bodies.json (실제 수치 + 출처)
data/cosmos         은하 지도 자료, 이름난 천체, 한 줄 설명
data/worlds, post, letters, heroes.json   이야기와 글
data/lang           옮긴 글. 우리말 → 다른 말 (tools/build_lang.py 가 빠진 것을 찾는다)
data/balance        balance.json (규칙 수치, 모두 게임 설정)
assets/models       점토 모형(.res),  tools/models 의 스크립트가 만든다
assets/fonts        글꼴 세 가지와 OFL.txt
tests/              헤드리스 테스트
tools/              자료·모형 만들기, 검사 스크립트
docs/               설계, 출처, 검증 기록, 원본 명세(spec/)
```

## 상태 스키마 (schema_version 3)

모든 값은 Dictionary/Array/int/bool/String이며 `local_pose`만 float입니다. 검증은 `Schema.validate_state`, 옛 저장은 `Schema.migrate_v2`가 옮깁니다.

- **State**: `{schema_version: 3, world_seed, tick, speed(1|10|60), paused, ship, hero, bonds{곳: Bond}, relays{곳: {best, last_game}}, trips{별자리: {best(1~3)}}, cards[카드를 읽은 곳], stamps{곳: [도장]}, voyage, mail, first_letter, slips[], lost, capsule|null, letters{received[], read[], right[]}, colonies{id: Colony}, research, next_entity_id, discovered[], log[], log_seq}`
- **Ship**: `{body_id, mode(ORBIT|FLIGHT|SURFACE), destination_id|null, origin_id|null, travel_ticks_remaining, travel_ticks_total, target_id|null, drift_at, way, helper|null, slow|null, fuel, cargo{}, local_pose{position[3], rotation[3]}}`
  - `drift_at` 연료가 떨어져 배가 멈추는 때(0이면 멈추지 않음), `way` 고른 방법(`"" | swingby | sail | friend`), `helper` 도와준 이웃이 사는 곳, `slow {from, base, ticks}` 천천히 가는 구간
- **voyage**: `{drifts, swingby, sail, friend, helpers[]}` — 연료가 떨어졌던 횟수와 고른 방법
- **Bond**: `{points, greeted[이웃 번호], gift, found[물건 번호], best(0~3), last_game, plays, gazed, danced, dug, spins, last_spin, yard{놀이: 1~3}}`
- **Capsule**: `{text(60자까지), written, due, place_id}` · **mail**: 전한 편지 수 = 다음 편지의 번호
- **light**: `{곳: {stamps[마음, 오늘, 만나면], who, sent, back, read, trips}}` — 빛 편지. `sent`와 `back`은 **진짜 날짜**(유닉스 초)이고 게임 시각이 아닙니다. 친구에게 상태를 보낼 때는 뺍니다
- **home**: `{}` 또는 `{star, reach(0~4), tilt(0~3), moons(0~3), words, name, since, fuel_at, next, things[{id, kind, at[x, y (0.1m)], turn(0~23)}]}` — 내 별. 비어 있으면 아직 없음. `words`는 이름표와 같은 낱말 번호, `name`은 직접 적은 이름(친구에게 상태를 보낼 때는 비웁니다). 손님: `guest{from, who, need, again, done}`(비어 있으면 없음), `guest_at`(다음 손님이 올 수 있는 tick), `guest_last`(마지막에 온 마을), `book{마을: 다녀간 번}`. 부탁이 이루어졌는지는 저장하지 않고 `Home.granted(state)`가 놓인 모습에서 셈한다. 놀이 푯말: `plays[{id(푯말의 번호), kind("game" | "route" | "stars"), of, tier, ease(0~2), mark, spots[], fuel, tries, wins, top}]`(뜻은 `src/home/stand.gd`). 별문: `gate`(지을 재료를 냈는가), `gates[짝문이 선 마을]`(뜻은 `src/home/gates.gd`). 그림 엽서: `sent[부친 엽서의 번호]`, `friends[{id(답장의 번호), who, plate, tick}]`(다녀간 친구). 둘 다 예순넷까지
- **first_letter**: 첫 편지의 봉투를 가방에 넣었는지. 국장님과 인사한 것과 따로 적습니다. 이 칸이 없는 v3 저장은 `Schema.normalize`가 채웁니다: 편지를 한 통이라도 전했거나 로켓이 지구를 떠나 있으면 `true`, 지구에 있고 0통이면 `false`(국장님이 다시 건넴). · **slips**: 받아 본 국장님의 쪽지 이름(`neighbour`, `lost`) · **lost**: 주소가 지워진 편지 `{held: 들고 있는 편지|"", asked{편지: [보여 줬지만 아니었던 곳]}, spent: 마지막 여행에 쓴 연료, done[주인을 찾은 편지], shelf: 분류대에 꽂은 수}`. 이 칸이 없는 저장은 `Schema.normalize`가 빈 것으로 채웁니다
- **Colony**: `{id, body_id, seed, generator_version, inventory{}, capacity, buildings[], deposits[], research, upgrades[], autopilot}` — 천체당 1기지, `id == body_id`
- **Building**: `{id("b<n>"), type, grid_x, grid_y, deposit_id|null}` · **Deposit**: `{id("d<n>"), resource(ore|ice|silicon), remaining, grid_x, grid_y}`
- **Log**: `{seq, tick, kind, text, body_id}` — 최근 40개
- 재고 키: `ore, metal, ice, silicon, parts, fuel`(기지만). 없는 키는 0. 재고 합계 ≤ capacity.
- **외계행성의 ID**는 `exo:<공식 이름>`이지만, 이미 카탈로그에 있는 행성은 카탈로그의 ID를 씁니다. 늘 `ExoCatalog.has(id)`로 가립니다. 그곳 이웃 모두와 인사하고 놀이에서 별을 하나라도 따면 우체통이 섭니다.
- **Body**(카탈로그): `{id, parent_id|null, name, kind(star|planet|dwarf|moon|pulsar|blackhole|galaxy|imagined), radius_km|null, orbit_radius_km|null, distance_ly|null, landable, provenance{필드: 출처 키}}` + 궤도 요소·질량 등

## 계약 함수

```
Session.dispatch(command) -> Result            화면이 상태를 바꾸는 유일한 길. 자동 저장과 알림도 여기서
Session.state() -> state                       읽기 전용으로 쓴다
Session.jd_at(tick) -> float                   게임 시각의 율리우스일

Navigation.quote(state, target_id) -> {ok, code, message, fuel, ticks, emergency, short, help, tip}     short: 모자란 채로 떠날 수 있다. help: 우체국이 내 주는 연료, tip: 그러려면 할 일
Postage.giver / ready / stuck(state)           지금 든 편지를 맡긴 마을 / 거기서 할 일을 다 해 우표 도움을 받는지 / 같은 놀이만 되풀이해 국장님의 쪽지가 올 때인지
Navigation.apply(state, command) -> Result     TRAVEL, CHOOSE_WAY, LAND, TAKEOFF, GATE(별문으로 건너가기. 땅에서 땅으로, 연료 0), RESUPPLY, SET_TARGET, SET_POSE
Navigation.step(state) -> state
Drift.is_adrift(state) -> bool                 가는 길에 연료가 떨어져 떠 있는지. 고를 때까지 남은 시간이 줄지 않는다

Bond.apply(state, command) -> Result           CHOOSE_HERO, GREET, GIFT, COLLECT, PLAY, GAZE, DANCE, TAKE_LETTER, DELIVER, READ_SLIP, LOST_TAKE, LOST_SHOW, LOST_SHELVE, LIGHT_SEND, LIGHT_READ, SLINGSHOT, TRIP, WRITE_CAPSULE, OPEN_CAPSULE
Bond.level(state, place_id) -> int             0 낯선 사이 … 4 식구
Bond.delivery(state) -> Dictionary             지금 들고 있는 편지
Bond.game_wait / relay_wait(state, place_id)   다시 놀 수 있을 때까지 남은 tick
Balance.fuel_capacity_for(state) -> int        40 + 10 × 모든 곳의 단계 합

Home.apply(state, command) -> Result           HOME_MAKE, HOME_SIGN, HOME_PUT, HOME_MOVE, HOME_TAKE, HOME_FUEL, HOME_DRAW, HOME_ERASE, HOME_DIG, HOME_FIRE, HOME_HOST, HOME_THANK, HOME_BYE(손님 부르기, 선물 받기, 보내기), HOME_HANG, HOME_FILL, HOME_PLAY, HOME_TRY, HOME_PARCEL(놀이 걸기, 상자 채우기, 친구가 한 놀이, 손님이 한 놀이, 받은 꾸러미 싣기), HOME_GATE, HOME_JOIN, HOME_PART(별문 짓기, 짝문 부치기, 거두기), HOME_POST(엽서를 부쳤다), HOME_REPLY(친구의 답장. 어디에 있든 된다)
Indoors(Home.apply 를 거친다)                 HOME_OPEN(집에 처음 들어간다), HOME_DESIGN, HOME_UNMAKE(가구와 오브제의 도안), HOME_SET, HOME_SHIFT, HOME_CLEAR(방에 놓기, 옮기기, 치우기), HOME_PAPER(벽과 바닥). PAPER_GET 은 마을의 집에서 포장지를 얻는다(친구도 된다)
MakerDesk.apply(state, command) -> Result      HOLE(블랙홀에 끌려가 숨은 행성으로), MAKER_MARK(할 일의 별), MAKER_PICK(편지 줍기, 상자 열기), MAKER_WISH(소원). HOLE 과 MAKER_WISH 는 선장만
MakerDesk.open(state) / can_go(state, id)      지금 끌려갈 수 있는가 / 소원으로 갈 수 있는 곳인가. 숨은 행성(`Maker.PLACE`)은 `worlds` 목록에 없다: 도장, 우체통 수, 편지, 별문에 넣지 않는다
Inside.why_not(room, designs, item) -> String  방의 그 자리에 놓을 수 없는 까닭(놓을 수 있으면 빈 글). 자리는 0.25 씩 센 정수
Postcard.pack(state, id, plate, season, gift) -> bytes / pack_reply / unpack(bytes) -> {} | {"kind": "planet" | "reply", …}    그림 엽서에 담는 것. 목록의 차례가 곧 번호라 뒤에만 덧붙인다
Postcard.visit(card, balance) -> state         엽서의 행성에 내려 있는 상태. 저장하지 않는다
Weave.make(bytes) -> {rows, cells} / look(image) -> {words, eye, step}    무늬 띠를 짜고, 그림에서 찾아 읽는다
Session.call_on(card, hero) / calling() / end_call()    엽서의 행성에 놀러 가 있는 동안. HOME_PLAY 말고는 고치지 못하고 저장도 하지 않는다
Cards                                          받은 엽서와 기다리는 답장(`user://postcards.cfg`). 여행의 저장과 따로 둔다
Stand.of(state, id) / goal / beats / ready     놀이 푯말 하나, 이기는 선, 이겼는가, 할 수 있는가. 친구가 받은 연료는 Records.parcels()에 두었다가 자기 여행에서 HOME_PARCEL 로 싣는다
Gates.why_not(state, target) -> String         지금 있는 곳에서 별문으로 target 에 갈 수 없는 까닭(갈 수 있으면 빈 글)
Schema.home_blank() -> Dictionary              내 행성의 새 칸들(놓은 것, 선, 재료, 만든 것 …). 칸을 더하면 여기에만 적는다. 옛 저장은 여기서 채운다
Home.open(state) / why_not(…) -> String        내 별을 가질 수 있는지 / 물건을 놓지 못하는 까닭(놓을 수 있으면 빈 글)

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

Say.t(우리말) -> String                        지금 말로 옮긴 글. 없으면 우리말 그대로
ExoCatalog.ids() / has(id) / traits(id)         외계행성의 실제 값과 거기서 가른 날씨

Catalog.get_body(id) / list_bodies(parent_id) / provenance(id, field)
Cosmos.hosts() / clusters() / galaxies() / landmarks(level)     은하 지도 자료
```

`Result = {ok, code, message, state}`. 성공 `OK`. 오류: `INVALID_TARGET, NOT_ARRIVED, NOT_LANDABLE, INSUFFICIENT_FUEL,
INSUFFICIENT_RESOURCE, CAPACITY_EXCEEDED, INVALID_PLACEMENT, INVALID_MODE, LOCKED, INVALID_SPEED, INVALID_PAUSE, NO_LETTER, UNKNOWN_COMMAND, INVALID_STATE` 등.
모듈은 입력 상태를 수정하지 않고, 실패하면 원래 상태를 돌려줍니다. `message`는 화면에 그대로 보이는 해요체 글이며, 고치는 법을 말합니다.

### 명령

```
{"type":"CHOOSE_HERO","hero_id":"kkomul"}
{"type":"TRAVEL","body_id":"sol.earth.moon"}            연료는 떠날 때 한 번 줄어든다. "short":true 면 모자란 채로 떠난다. 첫 편지를 받지 않고 지구를 떠나려 하면 NO_LETTER
{"type":"CHOOSE_WAY","way":"swingby","stars":3}         연료가 떨어졌을 때 고르는 길: swingby(별 1~3) | sail | friend
{"type":"LAND","body_id":"sol.earth.moon"}              기지를 지을 수 있는 곳이면 라우터가 기지를 만든다(있던 기지는 그대로)
{"type":"TAKEOFF"}   {"type":"RESUPPLY"}                보급은 지구에서만
{"type":"SET_TARGET","body_id":"sol.mars"|null}
{"type":"SET_POSE","position":[x,y,z],"rotation":[x,y,z]}   화면 위 로켓 자리(규칙에 영향 없음)

{"type":"GREET","place_id":"sol.earth.moon","neighbour_id":0}
{"type":"TAKE_LETTER"}                                  첫 편지를 가방에 넣는다. 로켓이 지구에 있을 때만(땅이든 둘레든). 이미 받았으면 아무 일 없이 ok
{"type":"DELIVER","place_id":"sol.earth.moon"}          지금 편지의 받는 곳에서만. 첫 편지를 받지 않았으면 NO_LETTER
{"type":"READ_SLIP","slip":"neighbour"}                 국장님의 쪽지를 받아 보았다(한 번만 오도록 적어 둔다)
{"type":"LOST_TAKE","letter":"l01"}                      주소가 지워진 편지 한 통을 꺼내 든다(받는 이를 이미 만난 편지만)
{"type":"LOST_SHOW","place_id":"sol.mars"}               들고 있는 봉투를 그곳 이웃에게 보여 준다. 맞으면 친밀도를 받는다. 아니면, 떠날 때 이미 만난 마을이었던 경우에만 그 여행에 쓴 연료를 돌려받는다
{"type":"LOST_SHELVE"}                                   지구에서 주인을 찾은 봉투를 분류대에 꽂는다
{"type":"LIGHT_SEND","place_id":"sol.mars","stamps":["hum","umbrella","dance"],"now":1798600000}   빛 편지 부치기. now 는 화면이 읽은 진짜 시각(초). 답장 오는 때는 규칙이 그 순간의 거리로 셈한다
{"type":"LIGHT_READ","place_id":"sol.mars","now":1798601000}   답장 읽기. 빛이 닿은 다음에만
{"type":"PLAY","place_id":"sol.earth.moon","stars":3,"began":120}   놀이 결과(별 0~3). began(생략 가능)은 놀이를 시작한 시각. 이웃이 쉬기 전에 시작한 판은 늦게 끝나도 받아 준다
{"type":"GIFT","place_id":"sol.earth.moon"}             부탁 들어주기: 로켓 짐 → 기지 순으로 내고 답례를 받는다
{"type":"COLLECT","place_id":"sol.earth.moon","item_id":3}
{"type":"GAZE","place_id":"sol.earth.moon"}             같이 별 보기. '아는 사이'부터, 친밀도는 곳마다 처음 한 번만
{"type":"DANCE","place_id":"sol.earth.moon"}            이웃과 이곳의 춤을 여덟 박 함께 췄다. 친밀도는 곳마다 처음 한 번만
{"type":"READ_CARD","place_id":"sol.mars"}              행성 카드를 읽었다. 어디서든 된다
{"type":"DIG","place_id":"sol.earth.moon"}              보물 파기. 지도를 받은 다음 한 번
{"type":"SPIN","place_id":"sol.earth.moon"}             행성 돌림판. 나올 칸은 씨앗과 돌린 횟수로 정해진다
{"type":"YARD","place_id":"sol.earth.moon","game":"tuho","stars":2}   놀이 보따리의 놀이 결과(별 1~3). 그곳에서 처음 딴 별만큼만 친밀도 3씩. 이웃이 쉬는 시간과 상관없다
{"type":"STAMP","place_id":"sol.earth.moon","kind":"arrive"}   탐험 수첩에 도장 찍기. 어디서든 된다
{"type":"SLINGSHOT","place_id":"m87","stars":2}         중계소 놀이 결과
{"type":"TRIP","trip_id":"orion","stars":3}             별자리 편지 길을 다녀온 결과. 날아가는 중만 아니면 된다
{"type":"WRITE_CAPSULE","place_id":"m87","text":"…"}    {"type":"OPEN_CAPSULE"}
{"type":"READ_LETTER","letter_id":"…","choice":1}       choice 를 빼면 읽기만

{"type":"BUILD","colony_id":"sol.earth.moon","building_type":"miner","grid_x":2,"grid_y":3,"deposit_id":"d1"}
{"type":"TRANSFER","colony_id":"sol.earth.moon","resource":"metal","amount":5,"direction":"ship_to_colony"|"colony_to_ship"}
{"type":"SET_AUTOPILOT","colony_id":"sol.earth.moon","enabled":true}   어디서든 가능
{"type":"SET_SPEED","speed":10}   {"type":"SET_PAUSED","paused":true}
```

GREET·GIFT·COLLECT·PLAY·GAZE·DANCE·DELIVER·DIG·SPIN·YARD와 BUILD·TRANSFER는 로켓이 그곳 표면(SURFACE)에 있을 때만 됩니다(라우터가 검사).

## tick과 저장

- 시계는 프레임 delta × 배속을 누적해 1초마다 정수 tick을 냅니다. 프레임당 최대 120 tick, 남은 누적분은 보존, 멈춘 동안에는 누적하지 않습니다.
- 매 tick: `Navigation.step → Colony.step(모든 기지, ID 정렬) → Governor.step → tick 증가`. 스텝은 네트워크·시스템 시각·난수를 쓰지 않습니다.
- 기지 처리 순서: 발전 → 채굴 → 정제 → 부품 → 연료 → 연구, 같은 종류는 시설 ID 숫자 오름차순. 전기·재료·공간이 모자라면 그 시설은 통째로 멈춥니다.
- 저장: `user://save_v3.json`. 임시 파일에 쓰고 → 다시 읽어 검증하고 → 기존 정상 파일을 `.bak`으로 돌린 뒤 교체합니다. 실패하면 기존 파일을 지킵니다.
  `Session.PASSING_COMMANDS`에 적힌 명령(고르는 중, 배속, 자세) 말고는 명령을 하나 마칠 때마다 저절로 저장합니다.
- 지난 여행: 새로 시작하면 하던 여행을 `save_v3.trip1.json`~`trip3.json` 가운데 빈자리로 옮깁니다(`put_away`). 옮긴 것을 다시 읽어 본 다음에야 있던 자리를 비우고, 옮기지 못하면 새 여행을 시작하지 않습니다.
  자리가 셋 다 찼으면 편지를 가장 적게 전한 여행이 나가며, 그 이름을 먼저 보여 줍니다. `take_out`은 하던 여행과 자리를 바꿉니다. 체험판도 정식 게임과 같은 보관함을 씁니다.
  더 새로운 스키마 파일은 불러오지도 덮어쓰지도 않습니다. 꺼져 있던 동안의 시간은 반영하지 않습니다.
- 게임 시각: 1 tick = 게임 속 1시간, 시작 시각 2027-01-01 00:00(JD 2461406.5). 이동 시간은 게임 규칙이며 실제 비행 시간이 아닙니다.
- 체험판(`Demo.on`)은 규칙과 저장이 정식 게임과 같고, 갈 수 있는 곳만 `Demo.PLACES`로 좁힙니다. 그래서 체험판의 저장을 정식 게임이 그대로 읽습니다.

## 친구와 잇기

- 방을 연 선장(자리 0)이 규칙의 주인입니다. 친구의 명령은 선장에게 가서 차례를 받고, 모든 컴퓨터가 같은 상태에서 같은 명령을 같은 차례로 적용합니다. 상태의 지문이 어긋나면 선장의 상태를 통째로 다시 받습니다.
- 친구의 컴퓨터는 자기 명령을 먼저 적용해 보고(기다리지 않게), 선장의 차례와 다르면 되돌려 다시 맞춥니다.
- 오가는 것은 사전 하나이고 `Wire`가 크기·종류·범위를 검사합니다. 모르는 모양은 조용히 버리므로, 놀이에서 보내는 `deed`의 값은 두 겹을 넘지 않는 수와 짧은 글이어야 합니다(어기면 보내는 쪽에서 오류가 납니다).
- 춤과 표정은 `move`로 자리, 춤 번호, 표정 번호 셋만 보냅니다. 번호는 `src/content/dances.gd`의 `LIST`와 `FACES`의 차례이므로 새 춤은 끝에 더합니다. 추는 동안 4초마다 다시 알리고, 받는 쪽은 9초 동안 소식이 없으면 그친 것으로 봅니다.
- 친구가 할 수 없는 명령: 떠나기·착륙·이륙·속도·시간 우체통·빛 편지·내 별(HOME_…)·집배원 바꾸기. 친구가 할 수 있는 명령은 `src/link/wire.gd`의 `GUEST_COMMANDS`에 있습니다.
- 잇는 길은 `MultiplayerPeer` 하나로 갈아 끼웁니다. 같은 와이파이는 ENet, 인터넷은 에픽 플러그인의 `EOSGMultiplayerPeer`, 스팀 플러그인이 있으면 `SteamMultiplayerPeer`입니다.
- 인터넷 방(`src/link/epic_rooms.gd`)은 플러그인과 `epic_keys.txt`가 있을 때만 깨어납니다. 방을 열거나 들어가기 전에는 에픽을 부르지 않습니다. 방 번호가 에픽의 방 이름(`DU` + 여덟 자리)이고, 방에는 선장의 번호를 적은 이름표(`CAPTAIN`) 하나만 붙입니다. 플러그인의 클래스를 이름으로만 부르므로 플러그인이 없어도 게임이 열립니다.
- 검사에서는 `src/dev/epic_double.gd`(가짜 에픽)와 `src/dev/late_peer.gd`(늦게 닿는 길)를 끼웁니다.
- 스팀을 켜려면 GodotSteam GDExtension을 `addons/`에 넣고 `src/link/steam_friends.gd`의 `APP`에 게임 번호를 적습니다. 시험할 때는 환경 변수 `DEAR_UNIVERSE_STEAM_APP`에 번호를 줍니다.

## 지형

`Terrain`은 (천체 ID, 기지 seed, 생성기 버전)에서 512 m × 512 m 높이 격자(16 m 칸 32 × 32), 건설 가능 자리, 자원 더미, 이웃 자리를 만듭니다.
정수 해시와 사칙연산·sqrt만 쓰고 높이를 cm 정수로 양자화해 다시 만들어도 같습니다. 기지 seed = `hash(world_seed, body_id)`.
꼬마 행성 화면은 이 평면 격자를 반지름 160 m 구에 입혀 보여 줄 뿐입니다(`scenes/surface/planet_projection.gd`). 숨은 행성만 반지름이 320 m 라서, 땅 위의 거리는 160 을 적지 않고 `PlanetMap.radius`로 셈합니다.

## 다른 말

- 화면에 나가는 글은 모두 `Say.t("우리말")`을 지납니다. 값을 끼울 때는 문장을 통째로 옮기고 자리표를 씁니다: `Say.t("%s까지 %d") % [곳, 연료]`. `data/`의 글은 읽는 쪽에서 `Say.t`나 `Say.over`로 옮깁니다.
- 글을 더하거나 고치면 `python tools/build_lang.py <말>`(모두 보려면 `all`)이 빠진 글, 자리표가 다른 글, 안 쓰는 글을 알려 줍니다. `todo <폴더>`로 옮길 글을 꺼내고 `add <파일>`로 합칩니다.
- 문장 속의 이름은 `Say.named(이름)`이나 `Korean.josa(…)`를 지나야 영어에서 "the Moon"이 됩니다.
- 말은 켤 때 한 번 정하고(`Settings.tongue()`), 바꾸면 저장하고 다시 엽니다. 폴란드말과 러시아말은 옮긴 글에 다섯일 때의 꼴로 적어 두고 `Say.counted`가 화면에 내보낼 때 수를 보고 고칩니다("3 лет" → "3 года"). 이름마다 꼴을 `FORMS`에 적습니다.
  다른 말을 더하려면 `Say`의 표(`TONGUES`, `COUNTS`, `BOTH`, 필요하면 `NAMED`, `FORMS`), `data/countries.json`과 `data/nicknames.json`의 이름, `data/lang/<말>.json`이면 됩니다.
- 소수점과 큰 수의 꼴은 말마다 다릅니다. 수를 끼운 문장은 `Say.fit(Say.t("…%s…") % 수)`로 감쌉니다("2,5 millones de años luz"). 꾸미는 말과 이름은 `Say.placed`로 붙입니다(유럽 말 몇은 뒤에서 꾸밉니다).
- 한국어와 유럽 말은 함께 실은 글꼴로, 일본어와 중국어(간체, 번체)는 컴퓨터에 있는 글꼴로 그립니다(`ui_kit.gd`의 `LOCAL_FACES`).

## 새 놀이·새 행성을 더할 때

- **행성**: `data/catalog/bodies.json`(수치와 출처) → `data/worlds/worlds.json`(개념·이웃·말·부탁·숨은 물건) → `data/balance/balance.json`의 `travel.places`와 `planets` → `scenes/surface/world_looks.gd`(땅·하늘·소품).
  모형이 필요하면 `tools/models/`에 도형식을 쓰고 `tools/models/make.sh`로 굽습니다. `tests/suites/test_content.gd`가 빠진 항목을 잡습니다.
- **놀이**: `scenes/games/game_sheet.gd`를 이어받아 `info(), prepare(), begin(), play(delta), paint(canvas), touch(at, kind), auto_play(delta)`를 채우고 `registry.gd`에 이름을 올립니다.
  어떤 놀이인지는 `src/content/plays.gd`에 한 문단으로 적습니다(갈래와 설명, 사실은 `docs/data-sources.md`에 확인한 곳). `auto_play`는 "시범 보기"에도 쓰이므로, 누르는 글쇠를 `tap`·`tap_by`·`show_key`·`show_way`로 알려 화면에 불이 들어오게 합니다.
  `tools/games_check.sh <이름>`이 `auto_play`로 어려움 세 단계를 끝까지 해 봅니다. 둘이 하는 판은 `duo_<이름>`, 시범은 `demo_<이름>`입니다.
  꾹 눌러 힘을 모으는 놀이는 `hold_names()`에 그 글쇠를 적습니다. 시작하기 조금 전부터 누르고 있어도 눌린 것으로 칩니다.
- **보따리에 넣을 놀이**: `scenes/games/yard_sheet.gd`를 이어받고 셈은 `src/content/yard.gd`에 둡니다. 중력은 `g`, 화면에서 늘이거나 줄인 빠르기는 `pace_words()`로 밝힙니다. `Yard.BUNDLE`에 이름을 더합니다.
