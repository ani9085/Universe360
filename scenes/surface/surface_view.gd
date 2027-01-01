extends Node3D
## 꼬마 행성 위. 무대(world_scene)에 주인공, 이웃, 숨은 물건, 로켓, 기지를 올리고 입력을 받는다.
## 상태는 읽기만 하고, 바꾸는 일은 모두 세션 명령으로 한다.

const Say := preload("res://src/core/say.gd")
const Schema := preload("res://src/contracts/schema.gd")
const Terrain := preload("res://src/colony/terrain_generator.gd")
const PlanetMap := preload("res://scenes/surface/planet_projection.gd")
const WorldScene := preload("res://scenes/surface/world_scene.gd")
const Walker := preload("res://scenes/surface/walker.gd")
const Greetings := preload("res://src/content/greetings.gd")
const Alien := preload("res://src/content/alien.gd")
const Neighbours := preload("res://scenes/surface/neighbours.gd")
const BaseYard := preload("res://scenes/surface/base_yard.gd")
const Pins := preload("res://scenes/ui/pins.gd")
const Crew := preload("res://scenes/surface/crew.gd")
const CallsView := preload("res://scenes/surface/calls_view.gd")
const Dances := preload("res://src/content/dances.gd")
const Calls := preload("res://src/content/calls.gd")
const Wire := preload("res://src/link/wire.gd")
const SeeThrough := preload("res://scenes/surface/see_through.gd")
const TalkSheet := preload("res://scenes/ui/talk_sheet.gd")
const ChiefSlip := preload("res://scenes/ui/chief_slip.gd")
const LostMail := preload("res://src/content/lost_mail.gd")
const LightMail := preload("res://src/content/light_mail.gd")
const LostRack := preload("res://scenes/surface/lost_rack.gd")
const Stargate := preload("res://scenes/surface/stargate.gd")
const Gates := preload("res://src/home/gates.gd")
const PlaceSheet := preload("res://scenes/ui/place_sheet.gd")
const BaseSheet := preload("res://scenes/ui/base_sheet.gd")
const Games := preload("res://scenes/games/registry.gd")
const Stage := preload("res://scenes/games/stage.gd")
const TreasureMap := preload("res://scenes/ui/treasure_map_sheet.gd")
const WheelSheet := preload("res://scenes/ui/wheel_sheet.gd")
const BundleSheet := preload("res://scenes/ui/bundle_sheet.gd")
const Company := preload("res://scenes/surface/company.gd")
const Stargaze := preload("res://scenes/surface/stargaze.gd")
const SkySheet := preload("res://scenes/ui/sky_sheet.gd")
const SkyShapes := preload("res://src/content/sky_shapes.gd")
const Clay := preload("res://scenes/common/clay.gd")
const Land := preload("res://src/content/land.gd")
const Rocket := preload("res://scenes/surface/rocket.gd")
const BodyStyle := preload("res://scenes/space/body_style.gd")
const Figure := preload("res://scenes/characters/figure.gd")
const Korean := preload("res://src/core/korean.gd")
const Settings := preload("res://src/ui/settings.gd")
const DanceFloor := preload("res://scenes/surface/dance_floor.gd")
const HelloAct := preload("res://scenes/surface/hello_act.gd")
const LetterAct := preload("res://scenes/surface/letter_act.gd")
const Arrival := preload("res://scenes/surface/arrival.gd")
const Doodles := preload("res://src/content/doodles.gd")
const DanceSheet := preload("res://scenes/ui/dance_sheet.gd")
const Ambience := preload("res://src/ui/ambience.gd")
const Sfx := preload("res://src/ui/sfx.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const Touch := preload("res://src/ui/touch.gd")

const TALK_REACH := 13.0
const PICK_REACH := 7.0
const HINT_REACH := 46.0
const DIG_REACH := 6.0
const WARMTH: Array = [160.0, 80.0, 35.0, DIG_REACH]      ## 이보다 가까우면 보물 온도계가 한 칸 오른다(m)
const CHEST_SCALE := 2.7
const LID_OPEN := 1.9
const WHEEL_REACH := 8.5
const ROAD_REACH := 9.5
const HELLO_FIRST := "먼저 이웃과 인사해요. 그러면 함께 놀 수 있어요."
const MAT_REACH := 8.5
const RACK_REACH := 8.5
const GATE_REACH := 10.5
const SHIP_REACH := 17.0
const SHIP_HEIGHT := 19.0
const SHIP_RADIUS := 4.2
const OFFER_WAIT := 6.0        ## 국장님이 쪽지를 보내기 전에 기다리는 시간(초)
const RoadGame := preload("res://scenes/games/starroad_game.gd")
const Own := preload("res://src/content/own_world.gd")
const Shared := preload("res://src/link/shared_trip.gd")
const Garden := preload("res://scenes/surface/garden.gd")
const MusicRide := preload("res://scenes/surface/music_ride.gd")
const Watching := preload("res://scenes/surface/watching.gd")
const Doors := preload("res://scenes/inside/doors.gd")
const WatchSheet := preload("res://scenes/ui/watch_sheet.gd")
const Lookout := preload("res://scenes/surface/lookout.gd")
const Cards := preload("res://src/home/cards.gd")
const Records := preload("res://src/ui/records.gd")
const HomeThings := preload("res://src/content/home_things.gd")
const GardenSheet := preload("res://scenes/ui/garden_sheet.gd")
const Guests := preload("res://src/content/home_guests.gd")
const KilnSheet := preload("res://scenes/ui/kiln_sheet.gd")
const RideSheet := preload("res://scenes/ui/ride_sheet.gd")
const Mates := preload("res://scenes/inside/mates.gd")
const Guest := preload("res://scenes/surface/guest.gd")
const GuestSheet := preload("res://scenes/ui/guest_sheet.gd")
const SeatSheet := preload("res://scenes/ui/seat_sheet.gd")
const VisitorsSheet := preload("res://scenes/ui/visitors_sheet.gd")
const GateSheet := preload("res://scenes/ui/gate_sheet.gd")
const MakerYard := preload("res://scenes/surface/maker_yard.gd")
const Maker := preload("res://src/content/maker.gd")
const StandPlay := preload("res://scenes/surface/stand_play.gd")
const Stand := preload("res://src/home/stand.gd")
const PlaySheet := preload("res://scenes/ui/play_sheet.gd")
const PlaySlip := preload("res://scenes/ui/play_slip.gd")
const Race := preload("res://src/content/race.gd")
const REST_REACH := 23.0       ## 앉아 쉬는 동안의 카메라 거리(m)
const COUNTS: Array = ["셋", "둘", "하나", "출발!"]
const POSE_EVERY := 0.08       ## 걷는 동안 내 자리를 친구들에게 알리는 사이(초)
const QUIET: Array = ["teary", "calm", "sleep"]             ## 이런 얼굴로 하는 말에는 폴짝이지 않는다
const EARSHOT := 90.0          ## 이만큼 안에 있는 친구의 말만 소리가 들린다(m)
const COMPANY: Array = [Vector2(7.5, 4.5), Vector2(-7.5, 4.5), Vector2(12.5, 10.0)]   ## 길동무가 걷는 자리(옆, 뒤)

var world: Node3D
## 앞줄 사이로 뒷줄의 모자가 보이게 엇갈려 선다. 발까지 바위 없는 원 안에 둔다(로켓 쪽으로 -x, 뒤로 -y 미터).
const STAND := [Vector2.ZERO, Vector2(-6.2, -0.6), Vector2(-3.1, -7.2), Vector2(-9.3, -10.0)]

var walker: Node3D
var folk: Node3D
var yard: Node3D
var stage: Node3D             ## 놀이하는 동안의 무대
var gazing: Node3D            ## 이웃과 별을 보는 동안의 자리
var floor_: Node              ## 춤판: 주인공의 춤과 표정, 따라 추는 이웃들
static var skips_arrival := false   ## 개발 도구가 도착 장면 없이 바로 세울 때
var arrival: Node             ## 처음 온 별을 둘러보는 장면. 다 보았으면 null
var _drawing: Node3D          ## 첫인사 때 땅에 그린 그림
var _letter: Node3D           ## 손에서 손으로 건너가는 편지
var _hill_wait: Tween         ## 산을 가리키기까지 기다리는 시간
var _hill_shown := false      ## 이번 이야기에서 산을 이미 가리켰는가
var garden: Node3D            ## 내 행성에 놓아 둔 물건들. 내 행성이 아니면 null
var guest: Node3D             ## 내 행성에 놀러 온 손님. 내 행성이 아니면 null
var desk: Node3D              ## 만든이의 행성에 놓인 것들. 다른 곳에서는 null
var playing: Node3D           ## 놀이 푯말의 놀이를 만들거나 하는 자리. 내 행성이 아니면 null
var resting := -1             ## 앉아 쉬고 있는 의자의 번호. 서 있으면 -1
var posing := false            ## 엽서의 사진을 찍는 중. 하늘과 빛을 사진기가 정한다
var riding: Node3D            ## 하늘에서 행성 오르골을 듣는 장면. 듣는 중이 아니면 null
var watching: Node3D          ## 가만히 보기. 보는 중이 아니면 null
var doors: Node               ## 집에 드나드는 문. doors.inside 가 있으면 방 안이다
var crew: Node3D              ## 다른 컴퓨터에서 함께 여행하는 친구들. 혼자면 null

var _session: RefCounted
var _main: Node
var _ui: Control
var _place := ""
var _pins: Control
var _ship: Node3D
var _see: RefCounted = SeeThrough.new()
var _hidden: Array = []       ## [{id, way, node, flat}]
var _friends: Array = []      ## 길동무 [{node, way}]
var _buried := Vector2.INF     ## 보물이 묻힌 자리(평면 좌표)
var _chest: Node3D            ## 파낸 보물 상자
var _digging := false
var _topped := false          ## 이번에 내려서 산꼭대기에 올라 봤는지
var _beep := 0.0
var _heard := 0.0             ## 마지막으로 소리가 났을 때까지 걸은 길이
var _wheel: Node3D            ## 착륙장 모서리의 행성 돌림판
var _wheel_flat := Vector2.INF
var _mat: Node3D              ## 멍석에 펴 둔 놀이 보따리
var _rack: Node3D             ## 주소가 지워진 편지를 모으는 분류대. 지구에만 있다
var _idle := 0.0              ## 아무 일 없이 걷거나 서 있은 시간(초)
var _road_door: Node3D        ## 별길 달리기를 하는 문
var _gate: Node3D             ## 내 행성에서 부친 짝문
var _use: Dictionary = {}     ## 지금 할 수 있는 일 {kind, words, index}
var _began := 0                    ## 지금 놀이를 시작한 시각(tick)
var _waded := Vector3.INF         ## 냇물이나 다리 위에서 말을 걸어 마른 자리로 비켜서기 시작한 곳
var _talking := -1
var _chat_wait := 3.0         ## 이야기하는 둘이 다음에 몸을 움직일 때까지(초)
var _asked := -1              ## 이웃이 알려 준 숨은 물건
var _sought := -1             ## 우표값을 풀러 찾아가는, 아직 인사하지 않은 이웃
var _press := Vector2.INF
var _dragging := false
var _button := MOUSE_BUTTON_NONE       ## 지금 누르고 있는 단추
var _inking := false                  ## 내 행성의 땅에 선을 긋는 중
var _landing := true
var _dirty := false
var _boxed := false           ## 외계행성에 우체통이 서 있는지
var _time := 0.0
var _walls_key := ""
var _title: Control
var _level := 0               ## 지금까지 본 친밀도 단계. 오르면 이웃들이 하트 눈을 한다
var _view_before := Vector2.ZERO   ## 앉기 전의 카메라 [거리, 각도]
var _drift_wait := 0.0
var _seat_sheet: Control
var _aimed := Vector2i(-1, -1)     ## 손가락으로 지을 때 먼저 골라 둔 칸
var _calls: Control           ## 외계어 카드와 말풍선
var _tell_in := 0.0
var _told_doing := -1
var _lift := 0.0              ## 땅에서 떠 있는 높이(m). 용암을 뛰어넘는 동안 친구에게도 그렇게 보인다
var leaving := false          ## 떠나는 장면만 보여 주려고 연 화면
var map_step := {}            ## 이 마을에서 지도만 보고 돌아온 자리
var passing := false          ## 별문으로 건너온 화면. 로켓이 내리는 장면 대신 문에서 걸어 나온다
var announcing: bool:         ## 도착한 곳의 이름이 하늘에 떠 있는 동안
	get:
		return is_instance_valid(_title) and not _title.is_queued_for_deletion()


func setup(session: RefCounted, ui_parent: Control, main: Node) -> void:
	_session = session
	_main = main
	_ui = ui_parent
	if Touch.on:
		add_to_group(Touch.FITS)
		_ui.resized.connect(refit)
	var state: Dictionary = session.state()
	_place = state["ship"]["body_id"]
	var land: Dictionary = state["colonies"].get(_place, {})
	world = WorldScene.new()
	add_child(world)
	world.build(_place, {"catalog": session.catalog, "ephemeris": session.ephemeris, "jd": session.current_jd()},
			{"seed": land.get("seed", 1), "version": land.get("generator_version", Terrain.GENERATOR_VERSION), "deposits": land.get("deposits", []),
			"buildings": land.get("buildings", []).map(BaseYard._center), "gate": Gates.at(state, _place)})
	_boxed = session.balance.has_box(_place, Schema.bond_of(state, _place))
	if _boxed:
		world.change_symbol("starbox")
	_pins = Pins.new()
	_ui.add_child(_pins)

	var hero: String = session.hero_id()
	var gravity: Variant = session.catalog.get_body(_place).get("surface_gravity_ms2")
	walker = Walker.new()
	add_child(walker)
	walker.setup(world, hero, {
		"helmet": world.look.get("helmet", true) and hero not in ["dalgrak", "kkomul"],
		"gravity": clampf(session.worlds.weight(_place, gravity), 0.06, 1.3),
		"jump": session.balance.perk(hero, "jump_percent", 100) / 100.0,
		"keep_prints": _place == Schema.MOON,
		"ground": Ambience.ground(_place),
		"print_color": Color(str(world.look["ground"][3])).darkened(0.35),
	})
	_see.home = world
	folk = Neighbours.new()
	add_child(folk)
	folk.setup(world, _place, session.worlds.neighbours(_place, session.captain_id()))
	if session.worlds.allows_base(_place):
		yard = BaseYard.new()
		yard.see_through = _see
		add_child(yard)
		yard.setup(session, world, _place)
		yard.go_see = _go_see
	folk.find_way = walker.find_way
	doors = Doors.new()
	add_child(doors)
	doors.setup(self, session, main, ui_parent)
	floor_ = DanceFloor.new()
	add_child(floor_)
	floor_.setup(self, main, _place)
	_level = session.bond.level(state, _place)
	_hide_things(land)
	if _place == Own.PLANET:
		garden = Garden.new()
		add_child(garden)
		garden.setup(session, world, _see)
	else:
		_stand_wheel()
		_lay_mat()
		if _place != Maker.PLACE:
			_stand_road_door()
		_stand_rack()
		_stand_gate()
	_bring_friends(state)
	_build_ship()
	for home: Dictionary in world.homes:
		_see.add(home["node"])
	if world.symbol != null:
		_see.add(world.symbol)
	_see.add(_ship.body)
	for made: Node3D in [_wheel, _mat, _rack, _gate]:
		if made != null:
			_see.add(made)
	for piece: Node3D in (_road_door.get_children() if _road_door != null else []):
		_see.add(piece, _road_door.transform)          # 봉투 계단은 문 뒤로 길게 떠 있어서 한 칸씩 따로 본다
		if piece.position.z < -2.0:
			walker.shades.append((_road_door.transform * piece.position).normalized())
	if _place == Maker.PLACE:
		desk = MakerYard.new()
		add_child(desk)
		desk.setup(self, session, main)
		playing = desk.playing
		for spot: Dictionary in desk.stops + desk.signs + [desk.board]:
			_see.add(spot["node"])
	_refresh_walls()
	if garden != null:
		garden.changed.connect(_refresh_walls)
		garden.changed.connect(_keep_dry)
		guest = Guest.new()
		add_child(guest)
		guest.setup(self, session, garden, folk, walker, func() -> bool: return _landing or _talking >= 0 or resting >= 0 or riding != null or watching != null or indoors())
		guest.tried.connect(_tell_tried)
		playing = StandPlay.new().setup(garden, world, walker)
		add_child(playing)
		playing.over.connect(_play_over)
		walker.mats = garden.mats
		walker.bounced.connect(_bounce)
	if Schema.bond_of(state, _place)["dug"]:
		_put_chest(_buried, true)
	_letter = LetterAct.new()
	add_child(_letter)
	if map_step.get("place", "") == _place:
		# 지도를 보던 사이 누가 집을 지었으면 새 길과 새 자리를 따른다.
		if walker.walls == map_step["walls"]:
			folk.fold_map(map_step["folk"])
		walker.company = folk.ways()
		walker.elbows = folk.rooms()
		if walker.fold_map(map_step):
			_landing = false
			walker.frozen = _main.overlay_open()
			for index: int in range(mini(_friends.size(), map_step["friends"].size())):
				_friends[index]["way"] = walker.beside_walls(map_step["friends"][index])
			if not map_step["room"].is_empty():
				doors.fold_map(map_step["room"])
			elif map_step["help"]:
				_show_help()
			map_step = {}
			return
	if passing and not _door().is_empty():
		_come_through()
		_show_help()
		return
	_face_someone(STAND[clampi(main.link.seat, 0, STAND.size() - 1)])
	if leaving:
		walker.hero.visible = false
		return
	_land()
	_show_help()


func under_map() -> Dictionary:
	if _landing:
		return {}
	var step: Dictionary = walker.mark_map()
	step["place"] = _place
	step["room"] = doors.mark_map()
	step["help"] = _main.hud.help_shown()
	step["walls"] = walker.walls
	step["folk"] = folk.mark_map()
	step["friends"] = _friends.map(func(friend: Dictionary) -> Vector3: return friend["way"])
	return step


func on_state(_state: Dictionary) -> void:
	_dirty = true
	var level: int = _session.bond.level(_state, _place)
	if level > _level:
		_all_feel("love", 3.2)
		var gift := HomeThings.gift_of(_place)
		var least := int(_session.balance.home().get("gift_level", 1))
		if not gift.is_empty() and _level < least and level >= least and _session.home.open(_state) and not _session.visiting():
			_main.news(Say.t("이웃들이 내 행성에 놓으라고 %s 주었어요.") % Korean.josa(HomeThings.name_of(gift), "을"), "gift")
	_level = level
	var sheet: Control = _main.sheet()
	if sheet != null and sheet.has_method("on_state"):
		sheet.call("on_state", _state)


func on_sheet_closed() -> void:
	floor_.stop()
	_rub_out()
	_leave_stage()
	_end_ride()
	_get_up()
	if garden != null:
		garden.drop()
		playing.clear()
	if desk != null:
		desk.on_sheet_closed()
	if gazing != null:
		_main.blink(_fold_sky)
	if watching != null:
		_main.blink(_end_watch, true)
	if _talking >= 0:
		_talking = -1
		_letter.clear()
		folk.lens = Vector3.INF
		walker.end_talk()
	if yard != null and not yard.build_type.is_empty():
		yard.choose("")
	walker.frozen = _landing


## 가까이 있는 이웃들과 주인공이 함께 짓는 표정
func _all_feel(face: String, seconds: float) -> void:
	if stage != null or gazing != null:
		return
	walker.hero.feel(face, seconds)
	for person: Dictionary in folk.people:
		if walker.distance_to(folk.way_of(person["index"])) < EARSHOT:
			person["node"].feel(face, seconds)


## 춤판 종이에 붙일 주인공 [모형, 모습]
func hero_look() -> Array:
	return [_session.hero_id(), {}]


func friends() -> Array:
	return _friends


## G: 춤추기. 이미 추고 있으면 다음 춤
func toggle_dance(with: int = -1) -> void:
	if _landing or _digging or stage != null or gazing != null or walker.is_leaping() or indoors():
		return
	_hide_title()
	floor_.open(with)


func _exit_tree() -> void:
	if is_instance_valid(_title):
		_title.queue_free()
	if crew != null:
		_tell_friends(Crew.AWAY if _landing else Crew.MAP)


# ───────────────────────── 함께 여행하는 친구들 ─────────────────────────

func _meet_crew() -> void:
	crew = Crew.new()
	add_child(crew)
	crew.setup(world, _place, _main.link)
	crew.visible = stage == null and gazing == null
	_calls = CallsView.new()
	_ui.add_child(_calls)
	_calls.setup(_place)
	_calls.chosen.connect(func(number: int) -> void: _main.say_card(number))


func _part_crew() -> void:
	remove_child(crew)
	crew.queue_free()
	crew = null
	_calls.queue_free()
	_calls = null


func _doing() -> int:
	if _landing:
		return Crew.AWAY
	if indoors():
		return Crew.ROOM if doors.inside != null and doors.inside.seat == 0 else Crew.ROOM_SIT if doors.inside != null else Crew.AWAY          # 집 안에 들어간 친구는 밖에서 보이지 않는다
	if stage != null:
		return Crew.PLAY
	if gazing != null:
		return Crew.GAZE
	if _talking >= 0:
		return Crew.TALK
	if resting >= 0:
		return Crew.SIT
	return Crew.READ if _main.overlay_open() else Crew.WALK


func _tell_friends(doing: int) -> void:
	if doing in [Crew.ROOM, Crew.ROOM_SIT]:
		var inside: Control = doors.inside
		_main.link.pose(_place, Wire.pack_pose(doors.way(), Mates.fold(inside.flat), inside.hero.walk_speed, inside.height, doing))
		return
	if walker.hero.is_inside_tree():
		var here: Vector2 = walker.flat()
		_lift = maxf(walker.hero.global_position.length() - PlanetMap.radius - float(world.foothold(here)[1]), 0.0)
	_main.link.pose(_place, Wire.pack_pose(walker.normal, walker.heading, walker.hero.walk_speed, _lift, doing | (Crew.HOP if walker.hero.is_hopping() else 0)))


func _keep_crew(delta: float) -> void:
	var on: bool = _main.link.walking()
	if on and crew == null:
		_meet_crew()
	elif not on and crew != null:
		_part_crew()
	if crew == null:
		return
	crew.update(delta)
	_tell_in -= delta
	var doing := _doing()
	if _tell_in <= 0.0 or doing != _told_doing:
		_told_doing = doing
		var mover: Node3D = doors.inside.hero if doors.inside != null else walker.hero
		_tell_in = POSE_EVERY if mover.walk_speed > 0.05 or mover.is_hopping() else 0.5
		_tell_friends(doing)
	_calls.show_tray(doing == Crew.WALK and yard_idle() and floor_.id.is_empty())
	_calls.visible = stage == null and gazing == null and watching == null and not indoors()
	var heads := {_main.link.seat: walker.head() + walker.normal * 2.4}
	for seat: int in crew.people:
		heads[seat] = crew.head(seat)
	_calls.update(delta, heads, walker.camera)


func talking() -> bool:
	return _talking >= 0


func yard_idle() -> bool:
	return yard == null or yard.build_type.is_empty()


## 친구(또는 내)가 건넨 외계어 카드를 보여 준다. 이 별에 없는 친구면 false.
func show_call(seat: int, number: int) -> bool:
	var mine: bool = seat == _main.link.seat
	if crew == null or stage != null or gazing != null or (not mine and not crew.people.has(seat)):
		return false
	var node: Node3D = walker.hero if mine else crew.people[seat]["node"]
	match Calls.gesture(number):
		"wave": node.wave(1.8)
		"cheer": node.cheer(1.4)
		"talk": node.talk(1.2)
		"hop": node.hop(0.7)
	node.feel(Calls.face(number), 2.4)
	_calls.call_out(seat, number, _main.link.crew[seat], Crew.INKS[seat], mine or walker.distance_to(crew.people[seat]["way"]) < EARSHOT)
	return true


## 다른 컴퓨터의 친구가 부른 놀이에 들어간다. 부른 쪽이 왼쪽, 나는 오른쪽이다.
func join_game(seat: int, given: Dictionary) -> bool:
	var id: String = str(given.get("game", ""))
	var index := int(given.get("index", 0))
	if _landing or stage != null or not Games.has(id) or str(given.get("place", "")) != _place or index < 0 or index >= folk.people.size():
		return false
	if gazing != null:
		_leave_gaze()
	_main.drop_sheet()
	var person: Dictionary = _session.worlds.neighbour(_place, index, _session.captain_id())
	var host: String = _main.link.crew[seat]
	_enter_stage(index, person, host)
	var game := Games.create(id)
	game.setup_game(_main, {"place": _place, "hero": host, "friend": _session.hero_id(), "here": [false, true], "pal": _main.link.pal_with(seat, 0), "person": person, "index": index,
			"stage": stage, "tier": clampi(int(given.get("tier", 0)), 0, 2), "easy": given.get("easy", false) == true, "seed": int(given.get("seed", 1))})
	game.finished.connect(func(_stars: int) -> void: _finish_game(-1, index))       # 별과 연료는 부른 쪽이 한 번만 적는다
	_main.open_sheet(game)
	_main.hush(game.quiet_music)
	return true


## 친구가 먼저 찾은 물건과 보물을 내 화면에서도 치운다.
func _match_finds() -> void:
	var bond: Dictionary = Schema.bond_of(_session.state(), _place)
	for index: int in range(_hidden.size() - 1, -1, -1):
		if _hidden[index]["id"] in bond["found"]:
			if _asked == _hidden[index]["id"]:
				_asked = -1
			_hidden[index]["node"].queue_free()
			_hidden.remove_at(index)
	if bond["dug"] and _chest == null and not _digging:
		_put_chest(_buried, true)


# ───────────────────────── 로켓 ─────────────────────────

## 내려선 자리에서 만날 이웃 쪽을 본다. 만날 이웃이 없으면 마을 상징물 쪽이다.
## 로켓이 그쪽을 가리지 않게 착륙장 옆에 서고, 두 옆 가운데 카메라가 집이나 산, 별길 문에 막히지 않는 쪽을 고른다.
func _face_someone(beside: Vector2) -> void:
	var toward: Vector2 = world.landmark.normalized() if world.landmark != Vector2.INF else Vector2(0, -1)
	var index: int = _wanted() if guest == null else folk.people.size() - 1            # 내 행성에서는 와 있는 손님
	if index >= 0:
		toward = (folk.people[index]["flat"] as Vector2).normalized()
	var best: Array = []
	var most := -INF
	for turn: float in [0.0, 0.3, -0.3, 0.6, -0.6]:
		var way := toward.rotated(turn)
		for side: float in [1.0, -1.0]:
			# 네 자리에서 서로 다른 각도를 고르면 한 자리에 두 사람이 내릴 수 있다.
			# 다 같이 선장의 자리를 고른 다음에 그 쪽을 기준으로 각자 비켜 선다.
			var spot: Vector2 = way * 2.0 + way.orthogonal() * side * WorldScene.STEP_OUT
			walker.put(spot, way)
			var worth: float = minf(walker.room_behind(), 5.0) + side * 0.5 - absf(turn) * 4.0
			for thing: Vector2 in [world.road_door, world.wheel, world.mat, world.rack]:
				if thing != Vector2.INF:
					worth -= 5.0 * clampf(1.0 - (thing.distance_to(Geometry2D.get_closest_point_to_segment(thing, spot - way * 4.0, spot - way * 52.0)) - 5.0) / 8.0, 0.0, 1.0)
			if guest != null and index >= 0:            # 와 있는 손님이 로켓에 가리지 않게 선다
				var line := Geometry2D.get_closest_point_to_segment(Vector2.ZERO, spot - way * 46.0, folk.people[index]["flat"])
				worth -= 12.0 * clampf(1.0 - (line.length() - 6.0) / 5.0, 0.0, 1.0)
			if worth > most:
				most = worth
				best = [spot + way * beside.y + way.orthogonal() * side * beside.x, way]
	walker.put(best[0], best[1])
	if walker.room_behind() < 1.5:
		walker.look_again()


func _build_ship() -> void:
	_ship = Rocket.new()
	add_child(_ship)
	_ship.setup(PlanetMap.radius, 0.6, Color(str(world.look["ground"][2])))


func _land() -> void:
	walker.hero.visible = false
	walker.frozen = true
	walker.reach = 78.0
	walker.tilt = 0.2
	var first: bool = _session.state()["bonds"].get(_place, {}).is_empty() if garden == null else _session.state()["home"]["things"].is_empty()
	if Settings.value("calm"):
		_step_out()
	elif first and not skips_arrival and _place != Schema.EARTH and _session.shared == null and _main.duel == null:
		_ship.land(_look_around)
		return
	else:
		_ship.land(_step_out)
	_show_title(first)


## 처음 온 별이다. 그 별의 명물과, 만나야 할 이웃을 먼저 보여 준다
func _look_around() -> void:
	var index := _wanted()
	if index < 0 and not folk.people.is_empty():
		index = 0
	walker.hero.visible = true
	arrival = Arrival.new()
	add_child(arrival)
	arrival.setup(world, walker, folk.people[index] if index >= 0 else {})
	_main.hud.set_quiet(2)
	arrival.showed.connect(func(what: String) -> void:
		_hide_title()
		if what == "place":
			_show_title(true, Arrival.PLACE_SECONDS - 1.3)
		else:
			_show_friend(index)
	)
	arrival.over.connect(func() -> void:
		_hide_title()
		_end_arrival()
		if not _main.overlay_open():
			_main.hud.set_quiet(0)
	)
	arrival.begin()


func _end_arrival() -> void:
	if arrival == null:
		return
	arrival.stop()
	arrival.queue_free()
	arrival = null
	_step_out()


func _step_out() -> void:
	_landing = false
	walker.hero.visible = true
	walker.hero.skip()
	walker.hero.feel("happy", 1.8)
	walker.raise = 0.0
	for person: Dictionary in folk.people:
		person["node"].wave(2.2)
		person["node"].feel("happy", 2.4)
	walker.reach = 50.0
	walker.tilt = 0.27
	walker.frozen = _main.overlay_open()


## 별문이 선 자리와 곁의 넓이. 이곳에 문이 없으면 빈 것
func _door() -> Dictionary:
	if garden == null:
		return {} if _gate == null else {"at": _gate.global_transform}
	for id: int in garden.things:
		if garden.things[id]["kind"] == Stargate.MODEL:
			return {"at": garden.things[id]["stood"]}
	return {}


## 문의 앞(-1)과 뒤(1) 가운데 주인공이 선 쪽, 또는 걸어 나오기 좋은 쪽
func _door_side(at: Transform3D, coming: bool) -> float:
	if not coming:
		return -1.0 if (at.affine_inverse() * walker.hero.global_position).z < 0.0 else 1.0
	var best := -1.0
	var least := INF
	for side: float in [-1.0, 1.0]:
		var spot := Stargate.on_way(at, side, 0.0)
		var way := spot.normalized()
		var flat := PlanetMap.from_sphere(way)
		var cost: float = PlanetMap.radius * way.angle_to(walker.beside_walls(way)) * 4.0 + flat.length() * 0.05 + (100.0 if world.is_wet(flat) else 0.0)
		if cost < least:
			least = cost
			best = side
	return best


## 별문으로 뛰어든다. 문 속의 빛이 화면을 덮을 즈음에 done 을 부른다
func enter_gate(done: Callable) -> void:
	var door := _door()
	_hide_title()
	_landing = true
	walker.stop()
	walker.frozen = true
	Sfx.play("whoosh")
	if door.is_empty() or Settings.value("calm"):
		done.call()
		return
	var at: Transform3D = door["at"]
	var side := _door_side(at, false)
	var from: Vector3 = walker.hero.global_position
	var up := at.basis.y.normalized()
	var face := Walker.tangent(at.origin - from, up)
	walker.perch_middle = at * Vector3(0.0, 0.6, 0.0)
	walker.reach = minf(walker.reach, 34.0)
	walker.hero.feel("happy", 3.0)
	walker.hero.bob()
	var move := func(part: float) -> void:
		var spot := from.lerp(Stargate.on_way(at, side, part), smoothstep(0.0, 0.5, part)) if part < 0.5 else Stargate.on_way(at, side, part)
		walker.perch = Transform3D(Basis.looking_at(face, up), spot)
	move.call(0.0)
	var tween := create_tween()
	tween.tween_method(move, 0.0, 1.0, 0.75).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
	tween.parallel().tween_callback(done).set_delay(0.45)
	tween.tween_callback(func() -> void: walker.hero.visible = false)


## 별문에서 걸어 나온다. 여럿이면 저마다 옆으로 비켜 선다
func _come_through() -> void:
	var at: Transform3D = _door()["at"]
	var side := _door_side(at, true)
	var aside: float = [0.0, 3.0, -3.0, 5.6][clampi(_main.link.seat, 0, 3)]
	var end: Vector3 = walker.beside_walls(Stargate.on_way(at, side, 0.0, aside).normalized())
	var flat := PlanetMap.from_sphere(end)
	var door := PlanetMap.from_sphere(at.origin.normalized())
	walker.put(flat, flat - door)
	# 카메라는 문 앞쪽 비스듬한 데서 문과 걸어 나오는 얼굴을 함께 본다
	var out: Vector3 = walker.heading
	var look := out
	var most := -INF
	for turn: float in [2.3, -2.3, 1.9, -1.9, 2.7, -2.7]:
		walker.ahead = out.rotated(walker.normal, turn)
		var worth: float = minf(walker.room_behind(), 4.0) - absf(absf(turn) - 2.3)
		if worth > most + 0.01:
			most = worth
			look = walker.ahead
	walker.ahead = look
	walker.reach = 44.0
	walker.tilt = 0.24
	walker.hero.visible = true
	_show_title(false)
	if Settings.value("calm"):
		_step_out()
		return
	walker.frozen = true
	var up := at.basis.y.normalized()
	var face := Walker.tangent(end * at.origin.length() - at.origin, up)
	walker.perch_middle = end * at.origin.length()
	var move := func(part: float) -> void:
		walker.perch = Transform3D(Basis.looking_at(face, up), Stargate.on_way(at, side, 1.0 - part, aside))
	move.call(0.0)
	var tween := create_tween()
	tween.tween_interval(0.35)
	tween.tween_callback(func() -> void: walker.hero.bob())
	tween.tween_method(move, 0.0, 1.0, 0.75).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(func() -> void:
		walker.perch = null
		walker.put(flat, flat - door)
		walker.ahead = look
		walker.glide()
		_step_out()
	)


## 이륙 장면을 보여 준 뒤 done 을 부른다.
func depart(done: Callable) -> void:
	_landing = true
	walker.frozen = true
	walker.hero.visible = false
	walker.reach = 84.0
	walker.tilt = 0.16
	if Settings.value("calm"):
		Sfx.play("liftoff")
		done.call()
		return
	for person: Dictionary in folk.people:
		person["node"].wave(6.0)
	_ship.lift(_show_count, done)


## 하늘에 큼직하게 셋, 둘, 하나.
func _show_count(index: int) -> void:
	if is_instance_valid(_title):
		_title.queue_free()
	var word := Ui.sticker(Ui.title(Say.t(COUNTS[index]), 132), 26)
	word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	word.set_anchors_preset(Control.PRESET_CENTER_TOP)
	word.grow_horizontal = Control.GROW_DIRECTION_BOTH
	word.offset_top = 70
	_ui.add_child(word)
	_title = word
	word.pivot_offset = word.get_combined_minimum_size() * 0.5
	word.scale = Vector2.ONE * 0.6
	var tween := word.create_tween()
	tween.tween_property(word, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if index == 3:
		tween.tween_interval(0.8)
		tween.tween_property(word, "modulate:a", 0.0, 0.3)


const TITLE_WIDTH := 800.0


## 도착한 곳의 이름을 하늘에 잠깐 띄운다. 처음 온 곳이면 한마디를 덧붙인다.
func _show_title(first: bool, stay: float = 5.0) -> void:
	_title = Ui.column(6)
	_title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_title.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_title.offset_top = 58
	_ui.add_child(_title)
	_title.modulate.a = 0.0
	var tween := _title.create_tween()
	tween.tween_interval(0.5)
	tween.tween_callback(_fill_title.bind(first, _title))  # 양옆의 종이가 이곳의 글로 바뀐 다음에 폭을 잰다
	tween.tween_property(_title, "modulate:a", 1.0, 0.4)
	tween.tween_interval(stay if first else 2.2)
	tween.tween_property(_title, "modulate:a", 0.0, 0.4)
	tween.tween_callback(_title.queue_free)


## 놀던 중에 접어도 도착 안내가 양옆 종이에 덮이지 않게 한다. 사라지는 시간은 그대로 둔다.
func refit() -> void:
	if is_instance_valid(_title) and _title.has_meta("first_visit"):
		_fill_title.call_deferred(_title.get_meta("first_visit"), _title)


func _fill_title(first: bool, current: Control) -> void:
	if not is_instance_valid(current) or _title != current or current.is_queued_for_deletion():
		return
	current.set_meta("first_visit", first)
	Ui.clear(current)
	var wide := TITLE_WIDTH
	var center := current.get_parent_area_size().x * 0.5
	if Touch.on and (Touch.grow > 1.1 or Touch.side > 0.0):
		# 작은 화면에서는 이름표와 할 일 종이가 커서, 그 사이의 하늘에 들어가게 쓴다
		var sky: Vector2 = _main.hud.sky()
		wide = clampf(sky.y - sky.x - 60.0, 420.0, TITLE_WIDTH)
		center = (sky.x + sky.y) * 0.5
	var words: String = _session.worlds.title(_place) if garden == null else _session.catalog.short_name(_place)
	var name_ := Ui.sticker(Ui.title(words, Ui.fitted(words, "title", 84, wide)), 20)
	name_.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	current.add_child(name_)
	if _session.worlds.is_exo(_place) or garden != null:
		# 마을 이름은 상상이라, 행성의 진짜 이름을 함께 보여 준다. 내 행성에서는 어느 별 곁의 어느 철인지 적는다.
		var real := Ui.sticker(Ui.text(_session.catalog.short_name(_place) if garden == null else _session.worlds.title(_place), 34, Ui.INK, true), 12)
		real.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		current.add_child(real)
	if first:
		# 양쪽 종이에 닿지 않게 한 문장에 한 줄씩 쓴다.
		var slip := Ui.paper(24, 14)
		slip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		slip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var said: String = _session.worlds.arrive_text(_place).replace(". ", ".\n").replace("。", "。\n").trim_suffix("\n")
		var line := _arrival_line(said, wide)
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.add_theme_constant_override("line_spacing", 5)
		slip.add_child(line)
		current.add_child(slip)
	# 같은 크기의 글로 바꾸면 최소 크기 변경 신호가 오지 않는다. 내용을 채운 뒤 직접 맞춘다.
	current.reset_size()
	current.position.x = center - current.size.x * 0.5


## 폭은 실제로 쓰는 크기로 잰다. 크게 키워서 재면 엔진이 글자마다 그 크기의 그림을 만들어 끝까지 쥐고 있다(글자 하나에 2MB).
static func _arrival_line(said: String, wide: float) -> Label:
	if Array(said.split("\n")).any(func(part: String) -> bool: return Ui.fitted(part, "text", Ui.BODY, wide) < Ui.BODY):
		return Ui.para(said, wide - 60.0)
	return Ui.text(said)


## 도착 장면에서 만날 이웃을 소개하는 한 줄. 이 이웃에게 온 편지가 가방에 있으면 그렇게 알린다
func _show_friend(index: int) -> void:
	var name_: String = folk.people[index]["name"]
	var slip := Ui.paper(30, 16)
	slip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var words := Say.t("%s에게 온 편지가 가방에 있어요.") % name_ if index == _wanted() else Say.t("저기 %s 손을 흔들어요.") % Korean.josa(name_, "이")
	var line := Ui.text(words, Ui.fitted(words, "bold", 34, 1100.0), Ui.INK, true)
	slip.add_child(line)
	slip.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	slip.grow_horizontal = Control.GROW_DIRECTION_BOTH
	slip.grow_vertical = Control.GROW_DIRECTION_BEGIN
	slip.offset_bottom = -70
	slip.offset_top = -70
	slip.modulate.a = 0.0
	_ui.add_child(slip)
	_title = slip
	slip.create_tween().tween_property(slip, "modulate:a", 1.0, 0.25)


func _show_help() -> void:
	if not Settings.value("show_help") or _session.state()["ship"]["body_id"] != Schema.EARTH or int(_session.state()["mail"]) > 0:
		return
	if Touch.on:
		_main.hud.show_help([[["stick"], Say.t("걷기")], [["tap"], Say.t("그리로 가기")], [["drag"], Say.t("둘러보기")], [["pinch"], Say.t("가까이, 멀리")]])
		return
	_main.hud.show_help([[["W", "A", "S", "D"], Say.t("걷기")], [["Space"], Say.t("뛰기")], [["F"], Say.t("말 걸기")], [["M"], Say.t("지도")]])


# ───────────────────────── 숨은 물건과 길동무 ─────────────────────────

func _hide_things(land: Dictionary) -> void:
	var got: Array = Schema.bond_of(_session.state(), _place)["found"]
	var limit := 460
	if world.look.has("water"):
		limit = int(float(world.look["water"]["start"])) - 30
	var spots: Array = Terrain.treasure_spots(_place, int(land.get("seed", 1)), int(land.get("generator_version", Terrain.GENERATOR_VERSION)),
			_session.balance.found_count(_place), 60, limit)
	for index: int in range(spots.size()):
		if index in got:
			continue
		var angle := deg_to_rad(spots[index].y * 0.1)
		var flat: Vector2 = world.dry_near(Vector2(cos(angle), sin(angle)) * float(spots[index].x))
		var node := Node3D.new()
		var box := Clay.prop("giftbox")
		box.scale = Vector3.ONE * 2.3
		node.add_child(box)
		var glint := BodyStyle.glow_quad(11.0, Color("#ffe6a0"), 0.55, 2.6)
		glint.position.y = 2.2
		node.add_child(glint)
		add_child(node)
		_hidden.append({"id": index, "way": PlanetMap.normal_at(flat.x, flat.y), "node": node, "flat": flat, "at": world.seat("giftbox", flat, 1.0, Vector2.ZERO, 0.0, 2.3)[0]})


func _look_for_things() -> void:
	for index: int in range(_hidden.size() - 1, -1, -1):
		var thing: Dictionary = _hidden[index]
		var node: Node3D = thing["node"]
		var bounce := 0.0 if Settings.value("calm") else absf(sin(_time * 1.6 + index)) * 0.5
		var at: Transform3D = thing["at"]
		var stood := at.basis.orthonormalized()
		node.transform = Transform3D(stood * Basis(Vector3.UP, _time * 0.5), at.origin + stood.y * bounce)
		if walker.distance_to(thing["way"]) > PICK_REACH or walker.frozen:
			continue
		if _session.dispatch({"type": "COLLECT", "place_id": _place, "item_id": thing["id"]})["ok"]:
			var items: Array = _session.worlds.found(_place)["items"]
			_main.toast(str(items[thing["id"]][1]), "info")
			walker.hero.feel("wow", 1.8)
			walker.hero.cheer(1.2)
			_pop_gift(node)
			if _asked == thing["id"]:
				_asked = -1
			_hidden.remove_at(index)


## 찾은 꾸러미가 머리 위로 통 튀어 올라 빙글 돌고 가방으로 쏙 들어간다.
func _pop_gift(node: Node3D) -> void:
	if Settings.value("calm"):
		node.queue_free()
		return
	var from: Vector3 = node.position
	var stood: Basis = node.basis
	var tween := create_tween()
	tween.tween_method(func(part: float) -> void:
		var up: Vector3 = walker.normal
		var home: Vector3 = walker.hero.global_position
		var over := home + up * 10.5
		var rise := 1.0 - pow(1.0 - clampf(part / 0.38, 0.0, 1.0), 3.0)
		var drop := smoothstep(0.74, 1.0, part)
		node.position = from.lerp(over, rise).lerp(home + up * 4.0, drop)
		node.basis = (Basis(up, part * 11.0) * stood).scaled(Vector3.ONE * maxf((1.0 + 0.35 * sin(PI * clampf(part / 0.74, 0.0, 1.0))) * (1.0 - drop), 0.01))
	, 0.0, 1.0, 1.35)
	tween.tween_callback(node.queue_free)


# ── 보물찾기 ──

## 보물이 묻힌 자리. 집·상징물·못·큰 바위·시설을 피해, 숨은 물건 다음 차례의 자리를 쓴다.
func _bury() -> Vector2:
	var land: Dictionary = _session.state()["colonies"].get(_place, {})
	var limit := 460
	if world.look.has("water"):
		limit = int(float(world.look["water"]["start"])) - 30
	var count: int = _session.balance.found_count(_place)
	var spots: Array = Terrain.treasure_spots(_place, int(land.get("seed", 1)), int(land.get("generator_version", Terrain.GENERATOR_VERSION)), count + 12, 60, limit)
	var walls: Array = world.walls()
	if yard != null:
		walls.append_array(yard.walls)
	var flat := Vector2.INF
	for index: int in range(count, spots.size()):
		flat = Vector2.from_angle(deg_to_rad(spots[index].y * 0.1)) * float(spots[index].x)
		if not world.is_wet(flat) and world.open_at(flat, 4.0) and walls.all(func(wall: Dictionary) -> bool: return WorldScene.gap(flat, wall["flat"]) > float(wall["radius"]) + (4.0 if wall.get("small", false) else 9.0)):
			return flat
	return flat


## 보물 지도를 펼친다. 지도를 가진 이웃에게 받은 다음부터 볼 수 있다.
func open_map_sheet() -> void:
	if _landing or _digging or indoors() or not _session.bond.hunting(_session.state(), _place):
		return
	_hide_title()
	_talking = -1
	walker.end_talk()
	var here: Vector2 = walker.flat()
	var ahead: Vector2 = PlanetMap.from_sphere(walker.normal + walker.tangent(walker.ahead, walker.normal) * 0.02) - here
	var sheet := TreasureMap.new()
	sheet.setup_map(_main, _place, {"spot": _buried, "hero": here, "turn": -PI * 0.5 - ahead.angle(), "homes": world.homes.map(func(home: Dictionary) -> Vector2: return home["flat"]),
			"landmark": world.landmark, "ponds": world.ponds(), "shore": world.shore(),
			"hills": world.scenery.hills, "streams": world.scenery.streams, "scenery": world.scenery.look})
	sheet.sets_out.connect(func() -> void:
		walker.turn_toward(PlanetMap.normal_at(_buried.x, _buried.y))
		walker.look_again()
	)
	_main.open_sheet(sheet)


## 가까워질수록 온도계가 오르고, 걷는 동안 똑딱 소리가 빨라진다.
func _feel_warmth(delta: float) -> void:
	if playing != null and playing.mode == "seek":
		_main.hud.show_hunt(playing.warm, false)
		return
	var step := -1
	if not _landing and not _digging and _main.sheet() == null and _session.bond.hunting(_session.state(), _place):
		var far: float = walker.distance_to(PlanetMap.normal_at(_buried.x, _buried.y))
		step = WARMTH.filter(func(near: float) -> bool: return far <= near).size()
		_beep -= delta
		if step >= 2 and _beep <= 0.0 and walker.walked - _heard > 1.5:
			_heard = walker.walked
			_beep = lerpf(0.2, 1.0, clampf((far - DIG_REACH) / WARMTH[1], 0.0, 1.0))
			Sfx.play("tick", 0.55, lerpf(1.5, 0.8, clampf(far / WARMTH[1], 0.0, 1.0)))
	_main.hud.show_hunt(step)


## 폴짝폴짝 세 번 구르면 흙이 튀고, 상자가 쑥 솟아 뚜껑이 열린다.
func dig() -> void:
	if _digging or not _session.bond.hunting(_session.state(), _place):
		return
	_digging = true
	walker.stop()
	var spot: Vector2 = PlanetMap.from_sphere(walker.normal + walker.tangent(walker.ahead, walker.normal).rotated(walker.normal, -0.75) * 5.4 / PlanetMap.radius)      # 주인공에게 가리지 않게 오른쪽 앞에 솟는다
	walker.turn_toward(PlanetMap.normal_at(spot.x, spot.y))
	var calm: bool = Settings.value("calm")
	var tween := create_tween()
	if not calm:
		for beat: int in range(3):
			tween.tween_callback(func() -> void:
				walker.hero.skip()
				walker.stamp_ground()
				Sfx.play("thud", 0.7, 0.9 + beat * 0.14)
			)
			tween.tween_interval(0.46)
	tween.tween_callback(func() -> void: _put_chest(spot, calm))
	tween.tween_interval(0.05 if calm else 1.5)
	tween.tween_callback(func() -> void:
		_digging = false
		if _session.dispatch({"type": "DIG", "place_id": _place})["ok"]:
			walker.hero.feel("wow", 2.6)
			walker.hero.cheer(1.6)
			_main.open_treasure(_place, true)
	)


## 땅 위에 상자를 올린다. opened: 이미 열려 있는 상자로 둘지
func _put_chest(spot: Vector2, opened: bool) -> void:
	_chest = Node3D.new()
	var box := Clay.prop("treasurebox")
	_chest.add_child(box)
	var lid: Node3D = box.get_node("lid")
	var glow := BodyStyle.glow_quad(3.4, Color("#ffe6a0"), 0.6, 2.4)
	glow.position = Vector3(0, 1.1, 0)
	box.add_child(glow)
	add_child(_chest)
	var toward: Vector2 = walker.flat() - spot if not opened else -spot
	_chest.transform = world.stand(spot, 0.0, toward, 0.0, CHEST_SCALE)
	_see.add(_chest)
	if opened:
		lid.rotation.x = LID_OPEN
		return
	glow.visible = false
	box.position.y = -1.9
	Sfx.play("build")
	walker.stamp_ground()
	var tween := create_tween()
	tween.tween_property(box, "position:y", 0.0, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(0.15)
	tween.tween_callback(func() -> void: glow.visible = true)
	tween.tween_property(lid, "rotation:x", LID_OPEN, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# ── 행성 돌림판 ──

## 로켓에서 내려선 자리를 바라보게 세운다.
func _stand_wheel() -> void:
	_wheel_flat = world.wheel
	_wheel = Clay.prop("planetwheel")
	add_child(_wheel)
	_wheel.transform = world.wheel_at


func _lay_mat() -> void:
	_mat = Clay.prop("yardmat")
	add_child(_mat)
	_mat.transform = world.mat_at


## 별길 문은 착륙장을 바라본다. 문 너머로 봉투 계단이 하늘로 오른다.
func _stand_road_door() -> void:
	_road_door = RoadGame.door()
	add_child(_road_door)
	_road_door.transform = world.stand(world.road_door, 0.0, world.road_way)


## 지구 우체국 옆의 분류대. 앞면이 착륙장을 본다
func _stand_rack() -> void:
	if world.rack == Vector2.INF:
		return
	_rack = LostRack.new()
	add_child(_rack)
	_rack.transform = world.rack_at
	_rack.fill(_session.state(), _session.worlds.world_ids())


## 내 행성에서 부친 짝문
func _stand_gate() -> void:
	if world.gate == Vector2.INF:
		return
	_gate = Stargate.make(true)
	add_child(_gate)
	_gate.transform = world.gate_at


## 주인을 찾은 봉투를 꽂거나, 다음 편지를 꺼내 본다
func open_rack() -> void:
	_hide_title()
	if _new_mails() > 0:
		_put_mails()
	else:
		_main.open_lost("shelf")


## 아직 분류대에 꽂지 않은 봉투의 수
func _new_mails() -> int:
	var lost: Dictionary = _session.state()["lost"]
	return lost["done"].size() - int(lost["shelf"])


func _put_mails() -> void:
	var state: Dictionary = _session.state()
	if not _session.dispatch({"type": "LOST_SHELVE"})["ok"]:
		return
	walker.stop()
	walker.peek(world.rack_at.origin.normalized(), 2.6)
	walker.hero.feel("happy", 3.0)
	var seconds: float = _rack.add_new(state, func() -> void: Sfx.play("stamp", 0.7))
	await get_tree().create_timer(seconds).timeout
	if not is_inside_tree():
		return
	walker.hero.cheer(1.4)
	var left: int = LostMail.all().size() - state["lost"]["done"].size()
	_main.toast(Say.t("분류대에 봉투를 꽂았어요. 주인을 기다리는 편지가 %d통 남았어요.") % left if left > 0 else Say.t("분류대가 가득 찼어요. 지워진 편지가 모두 주인을 찾았어요!"), "letter")


## 이곳의 누구와도 아직 인사하지 않았다. 이웃과 하는 놀이는 인사한 다음에 열린다
func _all_strangers() -> bool:
	return Schema.bond_of(_session.state(), _place)["greeted"].is_empty()


## 가까이 있는 이웃과 함께 별길을 달린다. 아직 아무와도 인사하지 않았으면 그 이웃에게 먼저 데려간다.
## 전에는 달리기를 마치고 별까지 받은 다음에야 인사부터 하라고 해서, 모은 연료가 없던 일이 되었다(2027-01-01, 아홉 번째 심사).
func open_road(forced_tier: int = -1) -> void:
	if forced_tier < 0 and _all_strangers():
		_main.toast(Say.t(HELLO_FIRST))
		_walk_to_person(_runner())
		return
	var wait: int = _session.bond.game_wait(_session.state(), _place)
	if wait > 0:
		_main.toast(Say.t("이웃이 숨을 고르고 있어요. %d초 뒤에 또 달려요.") % wait)
		return
	play_game(_runner(), forced_tier, "starroad")


## 별길을 같이 달릴 이웃. 가장 가까이 있는 이다
func _runner() -> int:
	return maxi(folk.nearest(walker.normal, INF), 0)


func open_wheel() -> void:
	_hide_title()
	var sheet := WheelSheet.new()
	sheet.setup_wheel(_main, _place)
	sheet.turned.connect(func(angle: float) -> void: (_wheel.get_node("disc") as Node3D).rotation.z = angle)
	sheet.won.connect(func() -> void:
		walker.hero.feel("wow", 5.0)
		walker.hero.cheer(1.8)
	)
	_main.open_sheet(sheet)


## 놀이 보따리를 푼다. 가까이 있는 이웃과 지구의 마당 놀이를 한다. 이웃이 쉬는 동안에도 할 수 있다.
func open_bundle() -> void:
	_hide_title()
	var sheet := BundleSheet.new()
	sheet.setup_bundle(_main, _place)
	sheet.wants_game.connect(func(id: String) -> void: _main.blink(play_yard.bind(id), true))
	_main.open_sheet(sheet)


func play_yard(id: String, forced_tier: int = -1) -> void:
	play_game(maxi(folk.nearest(walker.normal, INF), 0), forced_tier if forced_tier >= 0 else _session.bond.yard_tier(_session.state(), _place, id), id, true)


## 부탁을 들어준 다른 별의 이웃이 길동무로 따라온다. 셋까지.
func _bring_friends(state: Dictionary) -> void:
	var from: Array = []
	for other: String in state["bonds"]:
		if other != _place and other != Schema.EARTH and state["bonds"][other]["gift"]:
			from.append(other)
	from = from.slice(maxi(from.size() - 3, 0))
	for index: int in range(from.size()):
		var wish: Dictionary = _session.worlds.wish(from[index])
		var who: int = int(wish.get("from", 0))
		var made: Array = Neighbours.figure_of(from[index], who, _session.worlds.neighbour(from[index], who, _session.captain_id()))
		var node := Figure.new()
		add_child(node)
		made[1]["size"] = float(made[1]["size"]) * 0.72
		node.setup(made[0], made[1])
		var guide := Walker.new()
		node.add_child(guide)
		_friends.append({"node": node, "way": walker.normal, "slot": index, "made": made, "step": Company.new().setup(guide)})


func _walk_friends(delta: float) -> void:
	var side: Vector3 = walker.heading.cross(walker.normal).normalized()
	for friend: Dictionary in _friends:
		var slot: int = friend["slot"]
		var beside: Vector2 = COMPANY[slot % COMPANY.size()]
		var spot: Vector3 = (walker.normal + (side * beside.x - walker.heading * beside.y) / PlanetMap.radius).normalized()
		# 서 있는 이웃과 겹치지 않게 비켜선다.
		for other: Vector3 in folk.ways():
			var close: float = PlanetMap.radius * spot.angle_to(other)
			if close < 6.5:
				spot = (spot + walker.tangent(spot - other, spot) * (6.5 - close) / PlanetMap.radius).normalized()
		var way: Vector3 = friend["way"]
		# 집과 나무도 비켜 간다
		spot = walker.beside_walls(spot)
		var gap := PlanetMap.radius * way.angle_to(spot)
		var node: Node3D = friend["node"]
		var before := way
		way = friend["step"].step(way, spot, walker.walls, delta)
		friend["way"] = way
		node.walk_speed = 1.0 if gap > Company.NEAR else 0.0
		if walker.hero.is_hopping() and not node.is_hopping():
			node.hop(0.5)
		var flat := PlanetMap.from_sphere(friend["way"])
		var toward: Vector3 = walker.tangent(way - before if not way.is_equal_approx(before) else walker.normal - way, way)
		var basis := PlanetMap.basis_for(friend["way"], toward)
		var ground: Array = world.foothold(flat)
		friend["up"] = (friend.get("up", ground[0]) as Vector3).lerp(ground[0], 1.0 - exp(-10.0 * delta)).normalized()
		node.transform = Transform3D(Basis(Quaternion(friend["way"], friend["up"])) * basis * Basis.from_scale(node.scale), friend["way"] * (PlanetMap.radius + float(ground[1])))
		node.visible = walker.hero.visible


# ───────────────────────── 매 프레임 ─────────────────────────

## 산꼭대기에 처음 오르면 진짜 산 이야기를 한 줄 들려준다. 내릴 때마다 한 번이다.
func _reach_top() -> void:
	if _topped or _landing or world.scenery.climb(walker.normal) < 0.8:
		return
	_topped = true
	walker.hero.feel("wow", 2.4)
	walker.hero.cheer()
	Sfx.play("found")
	_main.toast(Say.t("꼭대기예요!") + " " + (Land.top(_place) if Land.has(_place) else Say.t("마을이 한눈에 내려다보여요.")), "info")


## 그림 엽서에 담을 사진을 찍는다. 찍는 몇 장 동안만 하늘을 사진기에 맡긴다. view: far 행성 전체, near 주인공 곁
## 사진은 남에게 보내는 것이다. 착륙장의 도장에 직접 적은 이름이 있으면 찍는 동안만 낱말 이름으로 바꾸어 쓴다
func take_photo(view: String, turn: float, size: Vector2i) -> Image:
	while posing:                         # 덮은 엽서의 사진을 아직 찍는 중이면 기다린다
		await get_tree().process_frame
	posing = true
	var own: bool = _place == Own.PLANET
	if own:
		await world.pad.wear(Own.public_name(_session.state()["home"]))
	var lens: Node3D = Lookout.new().setup(world, walker.hero, walker.walls)
	add_child(lens)
	walker.camera.make_current()
	var image: Image = await lens.photograph(view, turn, size)
	if own:
		world.pad.wear(Own.name_of(_session.state()["home"]))
	posing = false
	lens.queue_free()
	return image


func _process(delta: float) -> void:
	_time += delta
	if _dirty:
		_dirty = false
		if yard != null:
			yard.sync(_session.state())
			_refresh_walls()
		if garden != null:
			garden.sync(_session.state())
			guest.sync(_session.state())
			walker.mats = garden.mats
			if playing.broken():
				_main.close_sheet()
				_main.toast(Say.t("그사이에 길이 달라졌어요."))
		if desk != null:
			desk.sync(_session.state())
			_refresh_walls()
		doors.refresh()
		if not _boxed and stage == null and _session.balance.has_box(_place, Schema.bond_of(_session.state(), _place)):
			_raise_box()
		if crew != null:
			_match_finds()
	_keep_crew(delta)
	walker.frozen = _landing or _digging or _main.overlay_open() or indoors() or (desk != null and desk.riding)
	if posing or doors.inside != null:
		return
	if stage != null:
		# 놀이하는 동안에는 무대가 하늘과 카메라를 맡는다.
		folk.update(delta, walker.normal, _talking)
		return
	if gazing != null:
		gazing.update(delta)
		return
	if riding != null:
		riding.update(delta)
		return
	if watching != null:
		if _main.sheet() != null and not _main.sheet() is WatchSheet:
			_end_watch()                  # 보는 사이에 다른 종이가 펴졌다(친구가 떠나자고 했다)
			return
		walker.update(delta)
		if guest != null:
			guest.update(delta)
		folk.update(delta, walker.normal, -1)
		_walk_friends(delta)
		watching.update(delta)
		return
	walker.company = folk.ways()
	walker.elbows = folk.rooms()
	walker.shake = _ship.shake
	if _talking >= 0:
		walker.show_above(_paper_edge())
	if arrival != null and _main.overlay_open():
		_hide_title()
		_end_arrival()               # 장면을 보다가 지도나 메뉴를 펼쳤다
	if _ship.busy():
		# 카메라가 로켓을 따라 고개를 든다.
		walker.raise = minf(_ship.height * 0.62, 88.0)
	walker.update(delta)
	_reach_top()
	if guest != null and not _landing:
		guest.update(delta)
	folk.update(delta, walker.normal, _talking)
	_walk_friends(delta)
	if resting >= 0:
		_rest(delta)
	floor_.update(delta)
	_chat(delta)
	_offer(delta)
	_look_for_things()
	if garden != null:
		if _inking and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			_lift_pen()                   # 종이 위에서 손을 떼어 뗀 소식이 여기까지 오지 않았다
		garden.aim(walker)
		playing.update(delta)
	if desk != null:
		desk.update(delta)
	world.follow(walker.camera.global_transform, walker.normal if arrival == null else arrival.up, walker.hero.global_position, delta)
	var feet: Array = [Vector4(walker.hero.global_position.x, walker.hero.global_position.y, walker.hero.global_position.z, 2.5)]
	for one: Dictionary in folk.people + _friends:
		var at: Vector3 = one["node"].global_position
		if at.distance_to(walker.hero.global_position) < 60.0:
			feet.append(Vector4(at.x, at.y, at.z, 2.5))
	Clay.tread(feet)
	var seen: Array = [walker.head()] if arrival == null else arrival.focus.duplicate()
	if walker.dancing:
		seen.append(walker.hero.global_position + walker.normal * walker.SIZE * 0.35)      # 구르는 발과 누워 추는 몸도 보이게
	if _talking >= 0:
		seen.append(folk.people[_talking]["node"].global_position + folk.way_of(_talking) * float(folk.people[_talking]["node"].scale.x) * 1.4)
	for person: Dictionary in folk.people:
		if person["called"]:
			seen.append(person["node"].global_position + folk.way_of(person["index"]) * float(person["node"].scale.x))
	world.part_view(walker.camera.global_position, seen, delta)
	_see.update(walker.camera.global_position, seen, delta)
	if yard != null and Engine.get_process_frames() % 15 == 0:
		yard.mark_nearest(walker.flat())
	_feel_warmth(delta)
	_find_use()
	_show_pins()
	if walker.walked > 60.0:
		_main.hud.hide_help()


## 막 지은 시설이 화면에 안 보이면 카메라가 잠깐 가서 보여 준다. 보러 가면 참.
func _go_see(flat: Vector2) -> bool:
	var way := PlanetMap.normal_at(flat.x, flat.y)
	var spot: Vector3 = way * (PlanetMap.radius + world.height_at(flat.x, flat.y) + 5.0)
	var camera: Camera3D = walker.camera
	if walker.distance_to(way) < 60.0 and PlanetMap.in_sight(camera.global_position, spot) and not camera.is_position_behind(spot) \
			and Rect2(90, 170, 1150, 760).has_point(camera.unproject_position(spot)):
		return false
	walker.peek(way)
	return true


## 이야기하는 동안 둘이 가끔 몸을 움직인다. 편지를 읽는 동안에도 가만히 서 있지 않는다.
func _chat(delta: float) -> void:
	if _talking < 0:
		return
	_chat_wait -= delta
	if _chat_wait > 0.0:
		return
	_chat_wait = randf_range(2.6, 4.4)
	var node: Node3D = folk.people[_talking]["node"]
	match randi() % 4:
		0:
			node.bob()
		1:
			node.wave(1.1)
		2:
			walker.hero.bob(0.18)
		_:
			node.bob(0.16)
			walker.hero.wave(0.9)


## 외계행성에 우체통이 서는 순간: 빈 받침대 자리에 빨간 우체통이 튀어나오고 이웃들이 좋아한다.
func _raise_box() -> void:
	_boxed = true
	world.change_symbol("starbox")
	_see.add(world.symbol)
	Sfx.play("build")
	_all_feel("wow", 3.0)
	for person: Dictionary in folk.people:
		person["node"].cheer(2.4)
	walker.hero.cheer(2.0)
	if not Settings.value("calm"):
		var full: Transform3D = world.symbol.transform
		world.symbol.transform = full.scaled_local(Vector3(1.25, 0.05, 1.25))
		var tween := create_tween()
		tween.tween_property(world.symbol, "transform", full, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _refresh_walls() -> void:
	var spots: Array = world.walls()
	spots.append({"flat": Vector2.ZERO, "radius": SHIP_RADIUS})
	if yard != null:
		spots.append_array(yard.walls)
	if garden != null:
		spots.append_array(garden.solid)
	if desk != null:
		spots.append_array(desk.walls)
	if _chest != null:
		spots.append({"flat": _buried, "radius": 1.6})
	var key: String = str(spots.size()) if garden == null else garden.shape
	if key != _walls_key:
		_walls_key = key
		walker.set_walls(spots)
		# 이웃은 숨은 물건을 밟고 서지 않는다. 주인공은 다가가 주워야 하므로 막지 않는다
		var kept: Array = _hidden.map(func(thing: Dictionary) -> Dictionary: return {"normal": thing["way"], "angle": 3.4 / PlanetMap.radius, "near": cos(3.4 / PlanetMap.radius)})
		kept.append_array(doors.kept_clear())
		folk.mind(walker.walls + kept)
		_buried = _bury()


func _find_use() -> void:
	_use = _pick(_uses())
	_main.hud.prompt(_use.get("words", ""))


## 여기서 할 수 있는 일들 [{kind, words, far}]. far 는 0 이면 바로 앞, 1 이면 겨우 닿는 거리다. 2 를 더한 것은 다른 할 일이 없을 때만 고른다.
func _uses(pressed_ship: bool = false) -> Array:
	var out: Array = []
	if walker.frozen or _main.sheet() != null:
		return out
	out.append_array(doors.uses(walker.flat()))
	var door: Dictionary = out[0] if not out.is_empty() else {}
	var state: Dictionary = _session.state()
	if _session.bond.hunting(state, _place) and walker.distance_to(PlanetMap.normal_at(_buried.x, _buried.y)) <= DIG_REACH:
		out.append({"kind": "dig", "words": Say.t("여기 파 보기"), "far": -2.0})
	var here: Vector2 = walker.flat()
	# 지금 찾아온 이웃이 곁에 있으면 그 이웃이 먼저다. 다른 이웃이 더 가까이 걸어와도 대신 대답하지 않는다
	var near: int = _wanted()
	if near < 0 or near >= folk.people.size() or walker.distance_to(folk.way_of(near)) > TALK_REACH:
		near = folk.nearest(walker.normal, TALK_REACH)
	if near >= 0:
		var name_: String = folk.people[near]["name"]
		var words := Say.t("%s에게 말 걸기") % name_
		var far: float = walker.distance_to(folk.way_of(near)) / TALK_REACH
		var post: Dictionary = _session.bond.delivery(state)
		if not post.is_empty() and post["to"] == _place and post["to_name"] == name_ and not post.get("shows", false):
			words = Say.t("%s에게 편지 건네기") % name_
			far *= 0.5          # 편지를 받을 이웃은 곱절 가까이 있는 것으로 친다
		# 첫 편지를 받을 때까지는 말 걸기가 먼저다
		var first: bool = _place == Schema.EARTH and not state["first_letter"]
		# 문 앞에 이웃도 서 있으면 바라보는 쪽이 먼저다. 다가가 마주 본 이웃을 두고 집에 들어가지 않게
		if not door.is_empty() and walker.turn_to(folk.way_of(near)) < minf(walker.turn_to(door["house"]), PI / 3.0):
			door["far"] = maxf(door["far"], far + 0.01)
		out.append({"kind": "talk", "index": near, "words": words, "far": -1.0 if first else far})
	if garden != null:
		out.append_array(garden.uses(here))
	if desk != null:
		out.append_array(desk.uses(here))
	for stand: Array in [["wheel", _wheel_flat, WHEEL_REACH], ["road", world.road_door, ROAD_REACH], ["bundle", world.mat, MAT_REACH], ["rack", world.rack, RACK_REACH], ["gate", world.gate, GATE_REACH]] if garden == null else []:
		var far: float = here.distance_to(stand[1]) / float(stand[2])
		if far >= 1.0:
			continue
		match stand[0]:
			"wheel": out.append({"kind": "wheel", "words": Say.t("행성 돌림판 돌리기"), "far": far})
			"road" when _road_door != null:
				out.append({"kind": "road", "words": Say.t("%s에게 먼저 인사하기") % folk.people[_runner()]["name"] if _all_strangers() else Games.verb("starroad"), "far": far})
			"bundle": out.append({"kind": "bundle", "words": Say.t("놀이 보따리 풀기"), "far": far})
			"gate": out.append({"kind": "gate", "words": Say.t("별문으로 내 행성에 가기"), "far": far})
			"rack":
				if _rack != null and LostMail.open(state, _session.worlds.world_ids()):
					var found := _new_mails() > 0          # 꽂으러 온 것이니 곁에 누가 서 있어도 먼저다
					out.append({"kind": "rack", "words": Say.t("찾은 봉투 꽂기") if found else Say.t("지워진 편지 살펴보기"), "far": far - 1.0 if found else far})
	if here.length() < SHIP_REACH and (pressed_ship or not _just_arrived()):
		out.append({"kind": "ship", "words": Say.t("집으로 돌아가기") if _session.calling() else Say.t("지도 펴고 떠날 곳 고르기"), "far": 2.0})
	if garden == null and world.landmark != Vector2.INF and here.distance_to(world.landmark) < 21.0:
		out.append({"kind": "place", "words": Say.t("이곳 이야기 읽기"), "far": 3.0})
	return out


## 가장 바짝 다가선 것. 이웃은 멀리서도 닿으므로, 이웃부터 고르면 분류대나 돌림판 바로 앞에서도 먼 이웃이 뽑혔다.
static func _pick(uses: Array) -> Dictionary:
	var best := {}
	for one: Dictionary in uses:
		if best.is_empty() or one["far"] < best["far"]:
			best = one
	return best


## 막 내려서 아직 아무와도 인사하지 않은 때. 다시 떠나라고 권하기보다 이웃을 먼저 만나게 한다.
## (지도는 M 으로 언제든 펼 수 있다.)
func _just_arrived() -> bool:
	var state: Dictionary = _session.state()
	if not Schema.bond_of(state, _place)["greeted"].is_empty():
		return false
	return walker.walked < 30.0 or (_place == Schema.EARTH and int(state["mail"]) == 0)


func use() -> void:
	if doors.inside != null:                      # 집 안에서는 화면의 알림도 방의 일을 한다
		doors.inside.use()
		return
	match _use.get("kind", ""):
		"talk": _talk_ashore(_use["index"])
		"ship": _main.open_map()
		"place": open_place()
		"dig": dig()
		"wheel": open_wheel()
		"road": open_road()
		"bundle": open_bundle()
		"rack": open_rack()
		"gate": _main.pass_gate(Own.PLANET)
		"desk": desk.use(_use)
		"music": ride()
		"sun": _gather_sun()
		"thing": use_thing(_use["index"])
		"door": doors.enter(_use["door"])
		"home": _main.open_home()


## 지금 만나야 할 이웃. 첫 편지를 받을 때까지는 국장님이고, 그다음부터는 편지를 받을 이웃이다. 없으면 -1
func _wanted() -> int:
	var state: Dictionary = _session.state()
	if _place == Schema.EARTH and not state["first_letter"]:
		return 0
	var post: Dictionary = _session.bond.delivery(state)
	return folk.find(post["to_name"]) if not post.is_empty() and post["to"] == _place else -1


func _show_pins() -> void:
	var pins: Array = []
	if playing != null and not playing.mode.is_empty():
		pins = playing.pins()
	elif not _landing and _talking < 0 and floor_.id.is_empty() and not _main.overlay_open():
		var state: Dictionary = _session.state()
		var target := _wanted()
		# 첫 편지를 받을 때까지는 국장님만 가리킨다. 돌림판과 보따리와 별길은 그다음에 이름을 알린다
		var starting: bool = _place == Schema.EARTH and not state["first_letter"]
		var greeted: Array = Schema.bond_of(state, _place)["greeted"]
		# 새 이웃 한 명만 만나면 우표값이 풀리는 때에는, 쪽지를 기다리지 않고 가장 가까운 새 이웃을 가리킨다
		if _sought in greeted or not _session.navigation.postage.one_more(state):
			_sought = -1
		elif _sought < 0 and target < 0 and _main.duel == null and guest == null and desk == null:
			_sought = _newcomer()
		for person: Dictionary in folk.people if guest == null else []:
			var index: int = person["index"]
			var way: Vector3 = folk.way_of(index)
			var gap: float = walker.distance_to(way)
			var at: Vector3 = person["node"].global_position + way * float(person["node"].scale.x) * 2.75
			if index == target:
				pins.append({"key": "post", "at": at, "icon": "letter", "ink": Ui.POSTBOX, "filled": true, "edge": gap > 20.0, "up": way,
						"words": person["name"] if gap < 20.0 else "%s %s" % [person["name"], Say.metres(str(int(gap)))]})
			elif index == _sought:
				pins.append({"key": "sought", "at": at, "icon": "talk", "ink": Ui.POSTBOX, "filled": true, "edge": gap > 20.0, "up": way,
						"words": person["name"] if gap < 20.0 else "%s %s" % [person["name"], Say.metres(str(int(gap)))]})
			elif gap < 90.0 and index not in greeted and not starting:
				pins.append({"key": "n%d" % index, "at": at, "icon": "talk", "ink": Ui.AIRBLUE, "up": way, "words": person["name"]})
			elif gap < 34.0:
				pins.append({"key": "n%d" % index, "at": at, "up": way, "words": person["name"]})
		var reach: float = HINT_REACH * _session.balance.perk(_session.captain_id() if _session.just_for_fun else _session.hero_id(), "notice_percent", 100) / 100.0
		for thing: Dictionary in _hidden:
			var far: float = walker.distance_to(thing["way"])
			var known: bool = thing["id"] == _asked
			if far < reach or known:
				pins.append({"key": "t%d" % thing["id"], "at": thing["node"].global_position + thing["way"] * 7.0, "icon": "gift", "ink": Ui.STAR_DEEP,
						"edge": known, "up": thing["way"], "words": Say.metres(str(int(far)))})
		if yard != null:
			for pile: Dictionary in yard.open_piles():
				var near: float = walker.distance_to(pile["way"])
				pins.append({"key": "d%s" % pile["id"], "at": pile["way"] * (PlanetMap.radius + 13.0), "ink": Ui.STAR_DEEP, "edge": pile["first"], "up": pile["way"],
						"words": pile["name"] if near < 40.0 else "%s %s" % [pile["name"], Say.metres(str(int(near)))]})
		if not starting and walker.flat().distance_to(_wheel_flat) < 34.0:
			pins.append({"key": "wheel", "at": PlanetMap.to_sphere(_wheel_flat.x, _wheel_flat.y, 12.6), "up": PlanetMap.normal_at(_wheel_flat.x, _wheel_flat.y), "words": Say.t("행성 돌림판")})
		if desk != null:
			pins.append_array(desk.pins())
		elif not starting and walker.flat().distance_to(world.road_door) < 38.0:
			pins.append({"key": "road", "at": PlanetMap.to_sphere(world.road_door.x, world.road_door.y, 14.5), "up": PlanetMap.normal_at(world.road_door.x, world.road_door.y), "words": Games.name_of("starroad")})
		if _gate != null and walker.flat().distance_to(world.gate) < 40.0:
			pins.append({"key": "gate", "at": _gate.transform * Vector3(0.0, Stargate.TALL + 0.35, 0.0), "up": PlanetMap.normal_at(world.gate.x, world.gate.y), "words": Say.t("별문")})
		if not starting:
			pins.append_array(doors.pins(walker.flat()))
		if garden != null:
			pins.append_array(garden.pins(walker))
			pins.append_array(guest.pins(walker))
		elif not starting and walker.flat().distance_to(world.mat) < 34.0:
			pins.append({"key": "bundle", "at": PlanetMap.to_sphere(world.mat.x, world.mat.y, 6.4), "up": PlanetMap.normal_at(world.mat.x, world.mat.y), "words": Say.t("놀이 보따리")})
		if _rack != null and LostMail.open(state, _session.worlds.world_ids()):
			var waits := _new_mails()
			if waits > 0 or walker.flat().distance_to(world.rack) < 34.0:
				var pin := {"key": "rack", "at": world.rack_at * Vector3(0.0, LostRack.TALL + 1.6, 0.0), "up": world.rack_at.origin.normalized(), "words": Say.t("편지 분류대")}
				if waits > 0:
					pin.merge({"icon": "letter", "ink": Ui.STAR_DEEP, "edge": true})
				pins.append(pin)
		if crew != null:
			pins.append_array(crew.pins(walker))
		if walker.flat().length() > 70.0:
			pins.append({"key": "ship", "at": Vector3(0, PlanetMap.radius + 20.0, 0), "icon": "rocket", "edge": true, "up": Vector3.UP, "words": Say.t("로켓")})
	var covers: Array = _main.hud.covers()
	if _main.sheet() != null and not pins.is_empty():          # 걸으며 쓰는 종이(꾸미기, 기지)에도 이름표가 가리지 않게
		covers.append(_main.sheet().panel.get_global_rect())
	if announcing:
		covers.append(_title.get_global_rect().grow(10.0))
	if not pins.is_empty() and walker.hero.is_visible_in_tree():
		# 달에서 절구의 이름표가 집배원의 헬멧 위로 오기도 한다.
		var head: Vector3 = walker.head()
		var height: Vector3 = walker.normal * Walker.SIZE * 0.66
		var face := _silhouette(walker.camera, head - height, head + height, Walker.SIZE * 0.76)
		if face.has_area():
			covers.append(face)
	if not pins.is_empty() and walker.distance_to(Vector3.UP) < 100.0:
		var hull := _ship_box(walker.camera, _ship.body.global_position)
		if hull.has_area():
			covers.append(hull)
	_pins.show_pins(pins, walker.camera, covers)


## 착륙장 너머에 있는 국장님을 가리킬 때도 로켓을 따로 누를 수 있게 비운다.
static func _ship_box(camera: Camera3D, base: Vector3) -> Rect2:
	return _silhouette(camera, base, base + Vector3.UP * SHIP_HEIGHT, SHIP_RADIUS)


static func _silhouette(camera: Camera3D, base: Vector3, top: Vector3, radius: float) -> Rect2:
	var middle := base.lerp(top, 0.5)
	if not camera.is_position_in_frustum(middle) or camera.is_position_behind(base) or camera.is_position_behind(top):
		return Rect2()
	var side := camera.global_basis.x * radius
	var box := Rect2(camera.unproject_position(base), Vector2.ZERO)
	box = box.expand(camera.unproject_position(top))
	return box.expand(camera.unproject_position(middle + side)).expand(camera.unproject_position(middle - side))


# ───────────────────────── 할 일 ─────────────────────────

## 종이를 편 채 마주 선다. 말할 때마다 입이 움직이고, 좋아하면 둘이 함께 폴짝인다
func _face_to_face(sheet: TalkSheet, index: int) -> void:
	_hide_title()
	_talking = index
	walker.stop()
	walker.begin_talk(folk.way_of(index), folk.people[index]["node"])
	folk.lens = walker.talk_lens()
	var node: Node3D = folk.people[index]["node"]
	sheet.spoke.connect(func(seconds: float) -> void: node.talk(seconds))
	sheet.cheered.connect(func(face: String) -> void:
		if face in QUIET:
			# 뭉클하거나 졸린 말에는 폴짝이지 않고 가만히 듣는다
			node.feel(face, 10.0)
			walker.hero.feel("calm", 7.0)
			_chat_wait = 9.0
			return
		node.feel(face, 3.0)
		walker.hero.feel("happy", 2.4)
		walker.cheer_in_view(node, 1.6)
		walker.cheer_in_view(walker.hero, 1.2)
	)
	sheet.wants_dance.connect(func() -> void:
		_main.close_sheet()
		toggle_dance(index)
	)
	_chat_wait = 3.0


func talk_to(index: int) -> void:
	if guest != null:
		_talk_to_guest()
		return
	_main.say_now("", [Say.t(HELLO_FIRST)])          # 인사하러 왔으니 그 쪽지는 지난 일이다
	var sheet := TalkSheet.new()
	_face_to_face(sheet, index)
	var node: Node3D = folk.people[index]["node"]
	var bond: Dictionary = Schema.bond_of(_session.state(), _place)
	var just_met := "%s:%d" % [_place, index]        # 방금 처음 만난 이웃이 곧바로 '다시 만난 듯' 반기지는 않는다
	if index not in bond["greeted"]:
		_main.greeted_again.append(just_met)
	elif not _main.greeted_again.has(just_met) and not _main.greeted_again.has(_place):
		sheet.remembered = Greetings.on_return(bond, index, not Alien.tongue(_place).is_empty())
		if not sheet.remembered.is_empty():
			_main.greeted_again.append(_place)
	_hill_shown = false
	sheet.gestured.connect(func(kind: String) -> void:
		if kind == "away":
			# 편지 이야기를 마치고 다른 이야기로 넘어간다
			_letter.put_away()
			walker.close_up = false
			return
		_chat_wait = 4.0
		if kind.begins_with("hello:") or kind.begins_with("again:"):
			_chat_wait = 6.0
			_main.greeted_again.append(_place)
			_act_hello(kind.get_slice(":", 1), index, kind.begins_with("again:"))
			if kind.begins_with("hello:"):
				_show_hill(sheet, index, 2.7 if kind.get_slice(":", 1) in ["wave", "echo"] else 5.2)
		elif kind == "word":
			_show_hill(sheet, index, 1.8)
		elif kind == "hand":
			# 국장님이 첫 편지를 건넨다
			node.wave(1.2)
			node.feel("happy", 2.4)
			walker.hero.feel("wow", 2.4)
			walker.hero.bob(0.3)
			_letter.offer(node, 0.9)
			_chat_wait = 60.0
		elif kind == "show":
			# 주소가 지워진 봉투를 내밀어 보인다
			_letter.offer(walker.hero)
			node.feel("wow", 1.6)
			_chat_wait = 60.0
		elif kind == "give":
			# 편지를 건네면 받아서 펼쳐 읽는다
			_letter.give(walker.hero, node, true)
			node.feel("wow", 2.0)
			walker.close_up = true
			_chat_wait = 60.0           # 읽는 동안에는 손을 흔들지 않는다
		elif kind == "lend":
			# 서윤의 봉투를 건네면 두 손에 들고 들여다본다
			_letter.give(walker.hero, node, false, true)
			node.feel("wow", 2.0)
			walker.close_up = true
			_chat_wait = 60.0
		elif kind == "reply":
			# 읽고 기뻐한 다음 답장을 내민다
			_letter.offer(node, 1.7)
			walker.close_up = true
			_chat_wait = 60.0
		elif kind == "take":
			_letter.give(node, walker.hero, false)
			walker.hero.feel("happy", 2.0)
			walker.close_up = false
		elif kind == "echo":
			walker.hero.talk(1.0)
			node.feel("surprise", 1.2)
			node.bob(0.6)
		else:
			walker.hero.bob(0.4)
			walker.cheer_in_view(node, 1.6)
	)
	sheet.wants_game.connect(func(id: String) -> void: play_game(index, -1, id))
	sheet.wants_sky.connect(func() -> void: _main.blink(gaze.bind(index)))
	sheet.wants_map.connect(open_map_sheet)
	sheet.wants_chart.connect(func() -> void:
		_main.close_sheet()
		_main.open_map()
	)
	sheet.came_home.connect(func() -> void: _main.open_homecoming())
	sheet.demo_over.connect(func() -> void: _main.open_demo_end())
	sheet.asked_hint.connect(func() -> void: sheet.tell_hint(_give_hint()))
	sheet.setup_talk(_main, _place, index)
	_main.open_sheet(sheet, false)


## 이야기 종이의 윗변이 화면 어디쯤인가(0 맨 위, 1 맨 아래)
func _paper_edge() -> float:
	var sheet: Control = _main.sheet()
	if not (sheet is TalkSheet) or sheet.panel.size.y < 1.0:
		return walker.paper
	return sheet.panel.global_position.y / maxf(sheet.get_viewport_rect().size.y, 1.0)


## 첫인사의 몸짓을 둘이 해 보인다. 땅에 그린 그림은 이야기가 끝나면 지운다.
func _act_hello(kind: String, index: int, again: bool) -> void:
	var ground := Color(str(world.look["ground"][3]))
	var bright := ground.get_luminance()
	_rub_out()
	_drawing = HelloAct.play(kind, {"place": _place, "hero": walker.hero, "node": folk.people[index]["node"], "hero_id": _session.hero_id(), "world": world,
			"folk": folk.people.map(func(person: Dictionary) -> Node3D: return person["node"]),
			"lens": walker.talk_lens(), "hero_way": walker.normal, "node_way": folk.way_of(index),
			"ink": ground.darkened(clampf(1.0 - 0.2 / bright, 0.62, 0.85)) if bright > 0.35 and _place not in Doodles.LIGHT else ground.lightened(0.72)}, again)
	if _drawing != null:
		add_child(_drawing)


## '산'이라는 말을 가르쳐 준 이웃은 진짜 산이 있는 쪽을 가리키고, 카메라가 그 산을 잠깐 보여 준다. 한 번 이야기할 때 한 번만 한다.
## 낱말이 종이에 보일 때만 한다. 휴대폰에서는 몸짓을 주고받는 동안 낱말이 접혀 있어서, 인사말과 함께 나올 때 보여 준다.
func _show_hill(sheet: Control, index: int, wait: float) -> void:
	if _hill_shown or world.scenery.hills.is_empty() or _session.worlds.neighbour(_place, index, _session.captain_id()).get("means", "") != "산":
		return
	var node: Node3D = folk.people[index]["node"]
	var hill: Dictionary = world.scenery.hills.reduce(func(near: Dictionary, one: Dictionary) -> Dictionary:
		return one if folk.way_of(index).angle_to(one["way"]) < folk.way_of(index).angle_to(near["way"]) else near)
	if _hill_wait != null:
		_hill_wait.kill()
	_hill_wait = node.create_tween()
	_hill_wait.tween_interval(wait)
	_hill_wait.tween_callback(func() -> void:
		if _talking != index or not is_instance_valid(sheet) or not sheet.shows_word():
			return
		_hill_shown = true
		_chat_wait = maxf(_chat_wait, 5.0)
		node.point(Walker.tangent(hill["way"] - folk.way_of(index), folk.way_of(index)), 3.4)
	)
	_hill_wait.tween_interval(1.1)
	_hill_wait.tween_callback(func() -> void:
		if _talking == index and _hill_shown:
			walker.glance(hill, 1.9)
	)


func _rub_out() -> void:
	if is_instance_valid(_drawing):
		_drawing.fade()
	_drawing = null


func open_place() -> void:
	if garden != null:
		_main.open_home()
		return
	_hide_title()
	var sheet := PlaceSheet.new()
	sheet.setup_place(_main, _place, world.sky_sentence())
	_main.open_sheet(sheet)


## 기지 글쇠. 내 행성에서는 꾸미기 종이를 편다.
func toggle_base() -> void:
	if indoors():
		doors.toggle_decor()
		return
	if garden != null:
		if _main.sheet() is GardenSheet:
			_main.close_sheet()
		else:
			decorate()
		return
	if yard == null:
		_main.toast(Say.t("%s 모두가 함께 쓰는 곳이라 기지를 짓지 않아요.") % Korean.josa(_session.worlds.title(_place), "은"))
		return
	if _main.sheet() is BaseSheet:
		_main.close_sheet()
		return
	_hide_title()
	var sheet := BaseSheet.new()
	sheet.setup_base(_main, _place, yard)
	_main.open_sheet(sheet, false)


## 지금 이야기하는 이웃이 존댓말을 쓰는가(국장님, 달그락). 첫인사의 말끝으로 안다.
func _polite() -> bool:
	if _talking < 0:
		return false
	var hello: String = Say.source(str(_session.worlds.neighbour(_place, _talking, _session.captain_id()).get("hello", ""))).rstrip(" .!?…~'")
	return hello.ends_with("요") or hello.ends_with("니다")


## 방금 이곳에 편지를 전하고 처음 놀았다. 답장을 읽을 때 미뤄 둔 다음 편지 이야기를 이제 꺼낸다.
func _tell_next_letter() -> void:
	var mail: int = int(_session.state()["mail"])
	var next: Dictionary = _session.worlds.delivery(mail)
	if mail > 0 and _session.worlds.delivery(mail - 1)["to"] == _place and not next.is_empty():
		if next.get("shows", false):
			_main.toast(Say.t("이웃들의 그림이 봉투에 모였어요. 달로 돌아가 절구에게 보여 줘요."), "letter")
			return
		_main.toast(Say.t("다음 편지는 %s에 사는 %s에게 가요. '%s'") % [Say.named(_session.catalog.short_name(next["to"])), next["to_name"], next["title"]], "letter")


## 연료는 모자란데 같은 놀이만 되풀이하는 사람에게 국장님이 쪽지를 보낸다. 별을 따고 기뻐하는 모습이 지나간 다음에 편다.
## 그사이에 다른 종이를 펼쳤으면 다음 놀이가 끝난 뒤로 미룬다.
func _send_slip() -> void:
	await get_tree().create_timer(2.6).timeout
	if not is_inside_tree() or _landing or _main.sheet() != null or _main.overlay_open() or not _session.navigation.postage.stuck(_session.state()):
		return
	_session.dispatch({"type": "READ_SLIP", "slip": "neighbour"})
	var sheet := ChiefSlip.new()
	sheet.looks.connect(func() -> void:
		_main.close_sheet()
		_sought = _newcomer()
		if _sought >= 0:
			walker.peek(folk.way_of(_sought), 2.6)
	)
	sheet.setup_slip(_session)
	_main.open_sheet(sheet, false)


## 주소가 지워진 편지를 처음 맡기거나 빛 우체통을 알려 준다. 여기서 전할 편지가 없고 한동안 아무 일이 없을 때 국장님이 쪽지를 보낸다.
func _offer(delta: float) -> void:
	var busy: bool = _use.get("kind", "") not in ["", "ship", "place"]      # 분류대나 돌림판 앞에 서서 막 누르려는 참이면 끼어들지 않는다
	busy = busy or _main.sheet() != null           # 춤, 꾸미기, 달리기처럼 걸으며 쓰는 종이도 밀어내지 않는다(2027-01-01, 춤을 배우는 도중에 끼어들었다)
	if busy or _landing or _digging or _talking >= 0 or _main.overlay_open() or _main.duel != null or _session.just_for_fun or _session.visiting():
		_idle = 0.0
		return
	_idle += delta
	if _idle < OFFER_WAIT:
		return
	_idle = 0.0
	var state: Dictionary = _session.state()
	var letter := LostMail.first(state, _session.worlds.world_ids())
	if _wanted() >= 0 or _session.navigation.postage.stuck(state):
		return
	if letter.is_empty():
		if LostMail.refunds(state, _place):
			return                # 지워진 봉투를 보여 주러 온 참이다. 다른 권유는 다음에 한다
		if LightMail.first(state):
			_offer_light()
		elif state["home"].is_empty() and _session.home.open(state) and "home" not in state["slips"]:
			_offer_home()
		return
	_session.dispatch({"type": "READ_SLIP", "slip": "lost"})
	var sheet := ChiefSlip.new()
	sheet.looks.connect(func() -> void:
		if _session.dispatch({"type": "LOST_TAKE", "letter": letter["id"]})["ok"]:
			_main.open_lost("letter")
	)
	sheet.setup_slip(_session, "lost")
	_main.open_sheet(sheet, false)


func _offer_light() -> void:
	_session.dispatch({"type": "READ_SLIP", "slip": "light"})
	var sheet := ChiefSlip.new()
	sheet.looks.connect(func() -> void: _main.open_light(Schema.MOON))
	sheet.setup_slip(_session, "light")
	_main.open_sheet(sheet, false)


## 편지를 몇 통 전한 다음, 지도 건너편에 이름 없는 별이 있다고 알려 준다.
func _offer_home() -> void:
	_session.dispatch({"type": "READ_SLIP", "slip": "home"})
	var sheet := ChiefSlip.new()
	sheet.looks.connect(func() -> void: _main.open_home())
	sheet.setup_slip(_session, "home")
	_main.open_sheet(sheet, false)


## 아직 인사하지 않은 이웃 가운데 가장 가까운 이. 없으면 -1
func _newcomer() -> int:
	var greeted: Array = Schema.bond_of(_session.state(), _place)["greeted"]
	var left: Array = folk.people.map(func(person: Dictionary) -> int: return person["index"]).filter(func(index: int) -> bool: return index not in greeted)
	left.sort_custom(func(a: int, b: int) -> bool: return walker.distance_to(folk.way_of(a)) < walker.distance_to(folk.way_of(b)))
	return left[0] if not left.is_empty() else -1


## 가장 가까운 숨은 물건 쪽을 알려 주고 표시를 켠다.
func _give_hint() -> String:
	var best := -1
	var closest := 1.0e9
	for thing: Dictionary in _hidden:
		var far: float = walker.distance_to(thing["way"])
		if far < closest:
			closest = far
			best = thing["id"]
	if best < 0 and _polite():
		return Say.t("숨은 물건은 이제 없어요. 벌써 다 찾았는걸요!")
	if best < 0:
		return Say.t("숨은 물건은 이제 없어. 네가 다 찾았는걸!")
	_asked = best
	if _polite():
		return Say.t("저쪽 %d미터쯤에서 뭔가 반짝이는 걸 봤어요. 화면에 표시해 둘게요.") % int(round(closest / 10.0) * 10.0)
	return Say.t("저쪽 %d미터쯤에서 뭔가 반짝이는 걸 봤어. 화면에 표시해 둘게.") % int(round(closest / 10.0) * 10.0)


## forced_tier 는 검증 도구가 어려움을 정해 열어 볼 때만 쓴다.
## other: 이곳의 이름난 놀이 말고 다른 것을 할 때(이곳의 몸 놀이, 별길 달리기)
func play_game(index: int, forced_tier: int = -1, other: String = "", bundle: bool = false) -> void:
	var id: String = other if not other.is_empty() else _session.worlds.game(_place)
	if not Games.has(id):
		return
	var state: Dictionary = _session.state()
	var person: Dictionary = _session.worlds.neighbour(_place, index, _session.captain_id())
	var level: int = _session.balance.bond_level(int(Schema.bond_of(state, _place)["points"]))
	_enter_stage(index, person)
	_began = int(state["tick"])
	var game := Games.create(id)
	game.setup_game(_main, {"place": _place, "hero": _session.hero_id(), "person": person, "index": index, "stage": stage, "tier": forced_tier if forced_tier >= 0 else clampi(int(level * 0.75), 0, 2)})
	game.finished.connect(func(stars: int) -> void: _finish_game(stars, index, id if bundle else ""))
	game.pay = _pay.bind(id if bundle else "")
	game.wants_fresh.connect(func() -> void: _main.blink(play_game.bind(index, forced_tier, other, bundle), true))
	_main.open_sheet(game)
	_main.hush(game.quiet_music)


## 착륙장을 놀이 무대로 바꾼다. 로켓과 걷던 인형들은 잠깐 자리를 비운다.
func _enter_stage(index: int, person: Dictionary, host: String = "", from: String = "") -> void:
	_leave_stage()
	# 별 보기에서 돌아오는 동안 놀이가 시작되면 새 카메라를 넘겨주기 전에 밤하늘부터 접는다.
	_leave_gaze()
	_hide_title()
	_talking = -1
	walker.end_talk()
	var hero: String = _session.hero_id() if host.is_empty() else host
	var gravity: Variant = _session.catalog.get_body(_place).get("surface_gravity_ms2")
	stage = Stage.new()
	add_child(stage)
	stage.setup(world, {
		"place": _place if from.is_empty() else from, "hero": hero, "person": person, "index": index, "people": _session.worlds.neighbours(_place if from.is_empty() else from, _session.captain_id()),
		"helmet": world.look.get("helmet", true) and hero not in ["dalgrak", "kkomul"],
		"gravity": _session.worlds.weight(_place, gravity),
	})
	for node: Node3D in _stage_hides():
		node.visible = false
	_pins.show_pins([], stage.camera)


func _leave_stage() -> void:
	if stage == null:
		return
	remove_child(stage)
	stage.queue_free()
	stage = null
	for node: Node3D in _stage_hides():
		node.visible = true
	walker.look_again()
	walker.camera.make_current()


## 하던 놀이·별 보기·이야기를 모두 접는다(깃발 대결에서 승부가 났을 때).
func wrap_up() -> void:
	_leave_stage()
	_leave_gaze()
	_talking = -1
	walker.end_talk()


## 해가 진 쪽으로 자리를 옮겨 이웃과 나란히 앉아 별을 본다.
func gaze(index: int) -> void:
	_leave_stage()
	_leave_gaze()
	_hide_title()
	_talking = -1
	walker.end_talk()
	var hero: String = _session.hero_id()
	var person: Dictionary = _session.worlds.neighbour(_place, index, _session.captain_id())
	var sky: Dictionary = _session.worlds.sky(_place)
	gazing = Stargaze.new()
	add_child(gazing)
	gazing.setup(world, {
		"place": _place, "hero": hero, "person": person, "index": index, "galaxy": sky.get("galaxy", false), "rise": sky.get("rise", false), "veiled": sky.has("veil"),
		"helmet": world.look.get("helmet", true) and hero not in ["dalgrak", "kkomul"],
		"walls": yard.walls if yard != null else [], "friends": _friends.map(func(friend: Dictionary) -> Array: return friend["made"]),
	})
	for node: Node3D in _stage_hides():
		node.visible = false
	_pins.show_pins([], gazing.camera)
	var sheet := SkySheet.new()
	var shapes: Array = [] if sky.get("galaxy", false) else SkyShapes.of_place(_place, sky, world.here_ly)
	sheet.setup_sky(_main, _place, person, gazing, shapes, world.here_ly.length())
	_main.open_sheet(sheet)


## 눈을 감은 사이 다시 별 보기를 골랐으면 새로 펼친 돗자리를 남긴다.
func _fold_sky() -> void:
	if not _main.sheet() is SkySheet:
		_leave_gaze()


func _leave_gaze() -> void:
	if gazing == null:
		return
	remove_child(gazing)
	gazing.queue_free()
	gazing = null
	for node: Node3D in _stage_hides():
		node.visible = true
	walker.camera.make_current()


func _stage_hides() -> Array:
	var all: Array = [_ship, walker, folk]
	for made: Node3D in [_wheel, _mat, _road_door, _gate]:
		if made != null:
			all.append(made)
	if yard != null:
		all.append_array(yard.piles)
	if _chest != null:
		all.append(_chest)
	if _rack != null:
		all.append(_rack)
	if desk != null:
		all.append(desk)
	if crew != null:
		all.append(crew)
	if garden != null:
		for id: int in garden.things:
			all.append(garden.things[id]["node"])
		all.append_array(garden.laid.standing())
	for friend: Dictionary in _friends:
		all.append(friend["node"])
	for thing: Dictionary in _hidden:
		all.append(thing["node"])
	return all


func _hide_title() -> void:
	if is_instance_valid(_title):
		_title.queue_free()


## bundle: 놀이 보따리에서 꺼낸 놀이의 이름. 이웃의 놀이면 빈 글
## 놀이를 마치면 할 일. 결과 종이가 받을 것을 미리 적는 데도 쓴다
func _pay(stars: int, bundle: String) -> Dictionary:
	if not bundle.is_empty():
		return {"type": "YARD", "place_id": _place, "game": bundle, "stars": stars}
	return {"type": "PLAY", "place_id": _place, "stars": stars, "began": _began}


func _finish_game(stars: int, index: int, bundle: String = "") -> void:
	_main.hush(false)
	_main.close_sheet()
	if stars < 0:
		return
	if bundle.is_empty():
		var fresh: bool = int(Schema.bond_of(_session.state(), _place)["plays"]) == 0
		_session.dispatch(_pay(stars, ""))
		if fresh:
			_tell_next_letter()
		elif _main.duel == null and _session.navigation.postage.stuck(_session.state()):
			_send_slip()
	else:
		_session.dispatch(_pay(stars, bundle))
	var guest: Node3D = folk.people[index]["node"]
	if stars == 0:
		walker.hero.feel("oops", 2.2)
		guest.feel("happy", 2.2)
		return
	if stars >= 3:
		# 별 셋을 따면 둘이 이곳의 춤으로 기뻐한다
		guest.dance(Dances.of_place(_place), 4.6)
		walker.hero.dance(Dances.of_place(_place), 4.6)
		guest.feel("happy", 4.6)
		walker.hero.feel("wow", 2.4)
		return
	guest.cheer(1.8)
	walker.hero.cheer(1.4)


# ───────────────────────── 입력 ─────────────────────────

func _unhandled_input(event: InputEvent) -> void:
	if _landing and (_ship.busy() or arrival != null) and not _main.overlay_open():
		# 바쁜 사람은 아무 단추나 눌러 장면을 건너뛴다.
		if event.is_action_pressed("u360_jump") or event.is_action_pressed("u360_use") or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
			if arrival != null:
				arrival.skip()
			else:
				_ship.skip()
		return
	if resting >= 0 and _look_from_seat(event):
		get_viewport().set_input_as_handled()
		return
	if _landing or gazing != null or riding != null or watching != null or indoors() or _main.overlay_open():
		return
	if garden != null and not garden.kind.is_empty() and event.is_action_pressed("u360_use"):
		put_down()
	elif garden != null and not garden.pen.is_empty() and event.is_action_pressed("u360_use"):
		garden.pace(walker)
	elif playing != null and not playing.mode.is_empty() and event.is_action_pressed("u360_use"):
		_play_act()
	elif garden != null and garden.hole >= 0 and _main.sheet() is GardenSheet and event.is_action_pressed("u360_use"):
		_main.sheet().deeper()
	elif event.is_action_pressed("u360_use"):
		use()
	elif event is InputEventMouseButton:
		_on_button(event)
	elif event is InputEventMouseMotion:
		_on_motion(event)
	elif event is InputEventPanGesture:
		walker.zoom(1.0 + event.delta.y * 0.05)
	else:
		return
	# 할 일이 화면을 바꾸면 이 자리는 이미 창에서 떨어져 있다.
	if is_inside_tree():
		get_viewport().set_input_as_handled()


## 앉아 있는 동안에는 끌어서 둘러보고, 돌려서 가까이 멀리 본다
func _look_from_seat(event: InputEvent) -> bool:
	if event is InputEventMouseMotion and event.button_mask != 0:
		walker.drag(event.relative)
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		walker.zoom(0.88 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.14)
	elif event is InputEventPanGesture:
		walker.zoom(1.0 + event.delta.y * 0.05)
	else:
		return false
	_drift_wait = 8.0
	return true


func _on_button(event: InputEventMouseButton) -> void:
	match event.button_index:
		MOUSE_BUTTON_WHEEL_UP:
			if event.pressed:
				walker.zoom(0.88)
		MOUSE_BUTTON_WHEEL_DOWN:
			if event.pressed:
				walker.zoom(1.14)
		MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE:
			if event.pressed:
				_press = event.position
				_button = event.button_index
				_dragging = false
				return
			if _inking:
				_lift_pen()
				return
			var clicked := not _dragging and _press != Vector2.INF
			_press = Vector2.INF
			_dragging = false
			if not clicked:
				return
			if garden != null and not garden.kind.is_empty():
				if event.button_index == MOUSE_BUTTON_RIGHT:
					garden.rotate_ghost()
				elif event.button_index == MOUSE_BUTTON_LEFT:
					_garden_click(event.position)
			elif garden != null and garden.pen == garden.RUB and event.button_index == MOUSE_BUTTON_LEFT:
				_rub_at(event.position)
			elif yard != null and not yard.build_type.is_empty():
				if event.button_index == MOUSE_BUTTON_RIGHT:
					_choose_build("")
				elif event.button_index == MOUSE_BUTTON_LEFT:
					_build_click(event.position)
			elif event.button_index == MOUSE_BUTTON_LEFT:
				_walk_to_click(event.position)


## 두 손가락을 벌리고 오므려 가까이 또는 멀리 본다
func pinch(times: float) -> void:
	if not _landing and gazing == null and riding == null:
		_dragging = true                  # 손가락을 뗄 때 땅을 누른 것으로 치지 않는다
		_drop_pen()
		walker.zoom(times)


## 걷는 손이 넘보지 않을 자리. 땅에 선을 긋는 동안에는 잉크판 바로 위만 걷는 손이고, 나머지는 붓이다
func covered(_at: Vector2) -> bool:
	return garden != null and not garden.pen.is_empty()


## 땅에 선을 긋는 동안에는 한 손가락이 붓이라, 두 손가락을 나란히 끌어 둘러본다
func look_around(by: Vector2) -> void:
	if garden != null and not garden.pen.is_empty() and not _landing and riding == null:
		_dragging = true
		_drop_pen()
		walker.drag(by)


## 걸어 다닐 수 있는 때인가. 화면의 걷는 막대와 뛰기 도장을 이때만 놓는다
func on_foot() -> bool:
	return not _landing and gazing == null and riding == null and not doors.busy


## 집 안에 있거나 문을 여닫는 중인가
func indoors() -> bool:
	return doors.busy or doors.inside != null


## 방에 들어갔거나 나왔다
func on_inside(on: bool) -> void:
	_hide_title()
	_pins.visible = not on
	if not on:
		walker.camera.make_current()
	_dirty = true


## 걷는 막대 쪽에서 톡 누른 것. 지을 시설을 골라 두었으면 화면 왼쪽의 땅에서도 자리를 고른다.
func tap(at: Vector2) -> void:
	if doors.inside != null:
		doors.inside.tap(at)
		return
	if _landing or gazing != null or riding != null or _main.overlay_open():
		return
	if garden != null and not garden.kind.is_empty():
		_garden_click(at)
	elif garden != null and garden.pen == garden.RUB:
		_rub_at(at)
	elif yard != null and not yard.build_type.is_empty():
		_build_click(at)
	else:
		_walk_to_click(at)


## 지을 시설을 골라 둔 채로 땅을 눌렀다.
func _build_click(at: Vector2) -> void:
	var cell := _cell_under(at)
	if Touch.on and Touch.fingers() and cell != _aimed:
		_aimed = cell                 # 손끝이 자리를 가리므로 한 번은 보여 주고, 한 번 더 누르면 짓는다
		yard.show_hover(cell)
		Sfx.play("tick")
	elif cell.x >= 0:
		_aimed = Vector2i(-1, -1)
		if yard.build_at(cell):
			_all_feel("wow", 2.6)
			walker.hero.cheer()
		yard.show_hover(cell)


func _on_motion(event: InputEventMouseMotion) -> void:
	if _press != Vector2.INF:
		if not _dragging and event.position.distance_to(_press) > (Touch.mm(1.6) if Touch.on else 8.0):
			_dragging = true
			_inking = garden != null and not garden.pen.is_empty() and _button == MOUSE_BUTTON_LEFT and not garden.pacing
			if _inking:
				var from := _ground_under(_press)
				if from != Vector3.INF:
					garden.touch_brush(PlanetMap.from_sphere(from))
		if _inking:
			var to := _ground_under(event.position)
			if to != Vector3.INF:
				garden.draw_to(PlanetMap.from_sphere(to))
		elif _dragging:
			walker.drag(event.relative)
	elif garden != null and not garden.pen.is_empty():
		var under := Vector3.INF if Touch.on else _ground_under(event.position)
		if under != Vector3.INF:
			garden.hover(PlanetMap.from_sphere(under))
	elif garden != null and not garden.kind.is_empty():
		var hit := Vector3.INF if Touch.on else _ground_under(event.position)
		if hit != Vector3.INF:
			garden.point(PlanetMap.from_sphere(hit), walker)
	elif yard != null and not yard.build_type.is_empty() and get_viewport().get_visible_rect().has_point(event.position):          # 손가락을 떼도 고른 칸의 그림자는 남는다
		var cell := _cell_under(event.position)
		if cell != yard.hover:
			yard.show_hover(cell)


## 붓을 뗐다. 그은 것을 땅에 남긴다
func _lift_pen() -> void:
	_inking = false
	_press = Vector2.INF
	_dragging = false
	if garden.lift_brush():
		walker.hero.feel("happy", 1.2)


## 긋던 손가락에 다른 손가락이 더해졌다. 둘러보려는 것이라 긋던 것은 버린다
func _drop_pen() -> void:
	if _inking:
		_inking = false
		garden.forget_stroke()


func _rub_at(at: Vector2) -> void:
	var hit := _ground_under(at)
	if hit != Vector3.INF:
		garden.rub(PlanetMap.from_sphere(hit))


func _choose_build(type: String) -> void:
	_aimed = Vector2i(-1, -1)
	yard.choose(type)
	var sheet: Control = _main.sheet()
	if sheet != null and sheet.has_method("on_state"):
		sheet.call("on_state", _session.state())


## 화면의 한 점 아래에 보이는 땅. 산비탈을 누르면 산 너머가 아니라 그 비탈이다.
func _ground_under(screen: Vector2) -> Vector3:
	var camera: Camera3D = walker.camera
	return PlanetMap.land_hit(camera.project_ray_origin(screen), camera.project_ray_normal(screen),
			func(flat: Vector2) -> float: return maxf(world.height_at(flat.x, flat.y), world.level))


func _cell_under(screen: Vector2) -> Vector2i:
	var hit := _ground_under(screen)
	return Vector2i(-1, -1) if hit == Vector3.INF else PlanetMap.cell_of(PlanetMap.from_sphere(hit))


## 가까이에서 말을 건다. 냇물에 잠긴 채나 다리 난간 뒤에서 이야기하지 않도록 마른 자리로 먼저 비켜선다.
## 가다가 막혀 같은 자리에서 다시 눌렀으면 그대로 이야기한다.
func _talk_ashore(index: int) -> void:
	var stuck: bool = _waded != Vector3.INF and walker.distance_to(_waded) < 1.5
	_waded = Vector3.INF if walker.dry_here() or stuck else walker.normal
	if _waded == Vector3.INF:
		talk_to(index)
	else:
		_walk_to_person(index)


## 맡은 편지를 받을 이웃에게 간다(할 일 종이를 눌렀을 때)
func see_addressee() -> void:
	if not walker.frozen and _main.sheet() == null:
		_walk_to_pin("post")


## 화면의 이 자리에, 건네려고 내민 봉투가 있는가
func letter_at(at: Vector2) -> bool:
	var spot: Vector3 = _letter.spot()
	return spot != Vector3.INF and walker.camera.unproject_position(spot).distance_to(at) < get_viewport().get_visible_rect().size.y * 0.085


## 이웃에게 다가가 말을 건다.
func _walk_to_person(index: int) -> void:
	if guest != null and guest.seat() >= 0:
		_walk_to_pin("g%d" % guest.seat())            # 앉아 있는 손님에게는 곁에 가서 앉는다
		return
	var person: Dictionary = folk.people[index]
	var way: Vector3 = folk.way_of(index)
	if guest != null and not (person["route"] as Array).is_empty():
		way = PlanetMap.normal_at(person["goal"].x, person["goal"].y)            # 물건을 보러 걷는 손님은 그 앞에서 만난다
	walker.walk_to(walker.talk_spot(way), func() -> void:
		if folk.people.is_empty():
			return
		if walker.distance_to(folk.way_of(index)) < TALK_REACH + 4.0:
			talk_to(index)
		elif guest != null and guest.ready_to_talk():
			_walk_to_person.call_deferred(index)            # 가는 사이에 손님이 자리를 옮겼다
	)


## 이름표가 가리키는 곳으로 간다. 이름표가 아니면 거짓
func _walk_to_pin(key: String) -> bool:
	if key.is_empty():
		return false
	if playing != null and not playing.mode.is_empty():
		return playing.walk(key)
	if key.begins_with("k_") and desk != null:
		return desk.walk(key)
	if key == "post":
		if _wanted() < 0:
			return false
		_walk_to_person(_wanted())
	elif key == "sought":
		if _sought < 0:
			return false
		_walk_to_person(_sought)
	elif key == "ship":
		if walker.flat().length() < SHIP_REACH:
			walker.stop()
			_use_now.call_deferred("ship")
		else:
			_walk_and_use(Vector3.UP, "ship")
	elif key == "wheel":
		_walk_and_use(PlanetMap.normal_at(_wheel_flat.x, _wheel_flat.y), "wheel")
	elif key == "road":
		_walk_and_use(PlanetMap.normal_at(world.road_door.x, world.road_door.y), "road")
	elif key == "bundle":
		_walk_and_use(PlanetMap.normal_at(world.mat.x, world.mat.y), "bundle")
	elif key == "rack" and _rack != null:
		_walk_and_use(world.rack_at.origin.normalized(), "rack")
	elif key in ["inn", "hall"]:
		_walk_and_use(doors.porch_way("inn" if key == "inn" else "post"), "door")
	elif key == "gate" and _gate != null:
		_walk_and_use(PlanetMap.normal_at(world.gate.x, world.gate.y), "gate")
	elif key == "place":
		_walk_and_use(PlanetMap.normal_at(world.landmark.x, world.landmark.y), "place")
	elif key in ["music", "sun", "home"] and garden != null:
		var stand: Vector2 = {"music": world.wheel, "sun": world.mat, "home": world.landmark}[key]
		_walk_and_use(PlanetMap.normal_at(stand.x, stand.y), key)
	elif key.begins_with("guest"):
		_walk_to_person(0)
	elif key.begins_with("g") and garden != null and garden.things.has(int(key.substr(1))):
		var id := int(key.substr(1))
		var spot: Vector2 = garden.things[id]["flat"]
		walker.walk_to(PlanetMap.normal_at(spot.x, spot.y), func() -> void: use_thing.call_deferred(id))
	elif key.begins_with("n") and key.substr(1).is_valid_int():
		_walk_to_person(int(key.substr(1)))
	elif key.begins_with("t") and key.substr(1).is_valid_int():
		for thing: Dictionary in _hidden:
			if thing["id"] == int(key.substr(1)):
				walker.walk_to(thing["way"])
	elif key.begins_with("d") and yard != null:
		for pile: Dictionary in yard.open_piles():
			if key == "d%s" % pile["id"]:
				walker.walk_to(pile["way"])
	else:
		return false
	return true


## 물건 앞까지 걸어가서, 닿으면 그 물건을 바로 쓴다.
func _walk_and_use(way: Vector3, kind: String) -> void:
	walker.walk_to(way, func() -> void: _use_now.call_deferred(kind))


## 걸음 셈이 끝난 다음에 쓴다. 지도를 펴면 이 화면이 통째로 치워지기 때문이다.
func _use_now(kind: String) -> void:
	if not is_inside_tree():
		return
	# 로켓을 직접 눌렀을 때만 첫인사 전에도 M처럼 지도를 연다. 먼저 떠나라고 안내하지는 않는다.
	for one: Dictionary in _uses(kind == "ship"):
		if one["kind"] == kind:
			_use = one
			use()
			return


# ── 내 행성의 손님 ──

func _talk_to_guest() -> void:
	if not guest.ready_to_talk() or guest.seat() >= 0:
		return
	guest.heard = true
	var sheet := GuestSheet.new()
	_face_to_face(sheet, 0)
	sheet.wants_decorate.connect(func() -> void:
		_main.close_sheet()
		_decorate_for(_session.state()["home"]["guest"]["need"])
	)
	sheet.setup_guest(_main, garden.laid.brook_kind())
	_main.open_sheet(sheet, false)


## 부탁에 쓸 물건을 바로 손에 든다. 다 놓였고 선이 남았으면 그 붓을, 자리만 안 맞으면 놓아 둔 것을 다시 든다
func _decorate_for(need: Dictionary) -> void:
	decorate()
	var sheet: Control = _main.sheet()
	var still: Array = Guests.still(_session.state()["home"], need)
	if not still.is_empty():
		sheet.hold(still[0])
	elif not Guests.pen(need).is_empty():
		sheet.take_pen(Guests.pen(need))
	else:
		sheet.fetch(Guests.stray(_session.state()["home"], need))


## 목표 쪽지를 누르면 손님에게 간다
func see_guest() -> void:
	if guest == null or not guest.ready_to_talk() or _landing:
		return
	_main.close_sheet()
	if walker.distance_to(folk.way_of(0)) < TALK_REACH:
		_talk_ashore(0)
	else:
		_walk_to_person(0)


## 놓아 둔 물건을 쓴다. 의자에는 앉고, 방명록은 펴고, 나머지는 옮기려고 든다
func use_thing(id: int) -> void:
	if garden == null or not garden.things.has(id):
		return
	match garden.things[id]["kind"]:
		"bench", "mat":
			rest_on(id)
		"house", "tent", "igloo", "lighthouse":
			if doors.opens(garden.things[id]):
				doors.enter({"kind": "home", "id": id})
		"playstand":
			open_stand(id)
		"stargate":
			open_gates(id)
		"guestbook":
			_hide_title()
			var sheet := VisitorsSheet.new()
			sheet.setup_visitors(_main)
			sheet.wants_move.connect(func() -> void:
				_main.close_sheet()
				decorate(id)
			)
			_main.open_sheet(sheet)
		_:
			decorate(id)


## 별문 노선도
func open_gates(id: int) -> void:
	_hide_title()
	var sheet := GateSheet.new()
	sheet.setup_gates(_main)
	sheet.wants_go.connect(func(place: String) -> void: _main.pass_gate(place))
	sheet.wants_move.connect(func() -> void:
		_main.close_sheet()
		decorate(id)
	)
	_main.open_sheet(sheet)


## 의자나 돗자리에 앉는다. 손님이 앉아 있으면 그 곁이다
func rest_on(id: int) -> void:
	if _landing or resting >= 0:
		return
	_hide_title()
	var thing: Dictionary = garden.things[id]
	resting = id
	_view_before = Vector2(walker.reach, walker.tilt)
	_drift_wait = 0.0
	var seat := Guest.place_at(thing, 1)
	walker.sit(seat, (seat.origin + Guest.place_at(thing, 0).origin) * 0.5, REST_REACH)
	walker.hero.feel("calm", 6.0)
	Sfx.play("wood", 0.6)
	var sheet := SeatSheet.new()
	sheet.setup_seat(garden.name_of(thing["kind"]), garden.mine())
	sheet.tell(folk.people[0]["name"] if guest.seat() == id else "")
	_seat_sheet = sheet
	sheet.wants_move.connect(func() -> void:
		_main.close_sheet()
		decorate(id)
	)
	_main.open_sheet(sheet, false)


## 앉아 있는 동안 카메라가 아주 천천히 둘레를 돈다. 손으로 둘러보면 한동안 멈춘다
func _rest(delta: float) -> void:
	if not garden.things.has(resting):
		_main.close_sheet()
		return
	walker.perch = Guest.place_at(garden.things[resting], 1)
	if is_instance_valid(_seat_sheet):
		_seat_sheet.tell(folk.people[0]["name"] if guest.seat() == resting else "")
	_drift_wait -= delta
	if _drift_wait <= 0.0 and not Settings.value("calm"):
		walker.ahead = walker.ahead.rotated(walker.normal, delta * 0.035)


func _get_up() -> void:
	if resting < 0:
		return
	var thing: Dictionary = garden.things.get(resting, {})
	resting = -1
	walker.reach = _view_before.x
	walker.tilt = _view_before.y
	var here: Vector2 = walker.flat()
	if not thing.is_empty():
		var front: Vector2 = PlanetMap.from_sphere(walker.normal + walker.heading * 0.02) - here
		here = (thing["flat"] as Vector2) + front.normalized() * (float(HomeThings.of(thing["kind"])["room"]) * 0.1 + 1.0) + (here - (thing["flat"] as Vector2)) * 0.6
	walker.rise(here)
	walker.step_aside()


# ── 놀이 푯말 ──

## 푯말의 종이를 편다. note 는 방금 한 놀이의 결과
func open_stand(id: int, note: String = "") -> void:
	if _landing or garden == null or not garden.things.has(id):
		return
	_hide_title()
	var sheet := PlaySheet.new()
	sheet.setup_play(_main, id, note)
	sheet.wants_move.connect(func() -> void:
		_main.close_sheet()
		decorate(id)
	)
	sheet.wants_make.connect(func(kind: String) -> void: _play_on_foot("lay" if kind == "route" else "hide", id))
	sheet.wants_game.connect(func(of: String, tier: int) -> void: _main.blink(play_hung.bind(id, of, tier), true))
	sheet.wants_play.connect(play_stand.bind(id))
	_main.open_sheet(sheet)


## 걸려 있는 놀이를 한다
func play_stand(id: int) -> void:
	var play := Stand.of(_session.state(), id)
	match play.get("kind", ""):
		"route": _play_on_foot("run", id, play["spots"])
		"stars": _play_on_foot("seek", id, play["spots"])
		"game": _main.blink(play_hung.bind(id, play["of"], play["tier"]), true)


## 걸어 다니며 하는 일을 시작한다. 달리기와 찾기는 늘 푯말 앞에서 떠난다
func _play_on_foot(mode: String, id: int, spots: Array = []) -> void:
	_main.close_sheet()
	if mode in ["run", "seek"]:
		_main.blink(func() -> void:
			if garden.things.has(id):
				_stand_before(id)
				_open_slip(mode, id, spots)
		, true)
	else:
		_open_slip(mode, id, spots)


func _open_slip(mode: String, id: int, spots: Array) -> void:
	playing.begin(mode, id, spots)
	var slip := PlaySlip.new()
	slip.setup_slip(_main, playing)
	slip.wants_act.connect(_play_act)
	slip.wants_finish.connect(_play_finish)
	_main.open_sheet(slip, false)


## 푯말 앞에 푯말을 등지고 선다
func _stand_before(id: int) -> void:
	var stood: Transform3D = garden.things[id]["stood"]
	var flat: Vector2 = garden.things[id]["flat"]
	var front := (PlanetMap.from_sphere(stood * Vector3(0, 0, -2.0)) - flat).normalized()
	walker.put(flat + front * (float(HomeThings.of(Stand.KIND)["room"]) * 0.1 + 2.0), front)
	walker.step_aside()


func _play_act() -> void:
	var trouble: String = playing.act()
	if not trouble.is_empty():
		Sfx.play("error", 0.6)
		_main.toast(trouble)


## 다 골랐으면 달려 보고, 다 숨겼으면 바로 건다
func _play_finish() -> void:
	if not playing.enough():
		return
	var id: int = playing.stand
	var spots: Array = playing.spots.duplicate(true)
	if playing.mode == "lay":
		_play_on_foot("run", id, spots)
		return
	_main.close_sheet()
	_hang(id, {"kind": "stars", "mark": spots.size(), "spots": spots}, Say.t("별을 다 숨겼어요. 손님이 찾으러 올 거예요."))


## 땅 위의 놀이가 끝났다
func _play_over(mark: int) -> void:
	var id: int = playing.stand
	var spots: Array = playing.spots.duplicate(true)
	_main.close_sheet()
	walker.hero.cheer(1.4)
	var play := Stand.of(_session.state(), id)
	if not _session.visiting() and (play.get("kind") != "stars"):
		_hang(id, {"kind": "route", "mark": mark, "spots": spots}, Say.t("내 기록 %s, 푯말에 걸었어요."))
	else:
		_report(id, mark)


## 있는 놀이를 푯말에서 한다. 상대는 와 있는 손님이고, 없으면 그 놀이를 가르쳐 준 마을의 이웃이다
func play_hung(id: int, of: String, tier: int) -> void:
	if not Games.has(of) or not garden.things.has(id):
		return
	var from: String = Race.HOMES[of]
	var index := 0
	var visitor: Dictionary = Guest.of(_session.state())
	if not visitor.is_empty() and guest.ready_to_talk():
		from = visitor["from"]
		index = visitor["who"]
	var person: Dictionary = _session.worlds.neighbour(from, index, _session.captain_id())
	_enter_stage(index, person, "", from)
	var game := Games.create(of)
	game.setup_game(_main, {"place": from, "ground": _place, "solo": true, "hero": _session.hero_id(), "person": person, "index": index, "stage": stage, "tier": tier})
	game.finished.connect(func(stars: int) -> void:
		_main.hush(false)
		_main.close_sheet()
		if stars < 0 or not garden.things.has(id):
			return
		if _session.visiting():
			_report(id, stars)
		elif stars == 0:
			open_stand(id, Say.t("별을 하나도 못 땄어요. 다시 해 볼까요?"))
		else:
			_hang(id, {"kind": "game", "of": of, "tier": tier, "mark": stars}, Say.t("내 기록 %s, 푯말에 걸었어요."))
	)
	game.wants_fresh.connect(func() -> void: _main.blink(play_hung.bind(id, of, tier), true))
	_main.open_sheet(game)
	_main.hush(game.quiet_music)


## 놀이를 건다. 같은 놀이를 다시 했으면 더 나은 기록만 남는다. told 의 %s 에는 기록이 들어간다
func _hang(id: int, made: Dictionary, told: String) -> void:
	var command := {"type": "HOME_HANG", "id": id, "of": "", "tier": 0, "ease": 1, "spots": []}.merged(made, true)
	var old := Stand.of(_session.state(), id)
	if not old.is_empty() and ["kind", "of", "tier", "spots"].all(func(key: String) -> bool: return old[key] == command[key]):
		command["ease"] = old["ease"]
		if Stand.ready(old) and Stand.better(command, old["mark"], command["mark"]):
			open_stand(id, Say.t("이번에는 %s. 먼저 세운 기록이 더 좋아서 그대로 둘게요.") % PlaySheet.mark_words(command, command["mark"]))
			return
	var done: Dictionary = _session.dispatch(command)
	if not done["ok"]:
		_main.toast(done["message"])
		return
	Sfx.play("mission", 0.7)
	open_stand(id, told % PlaySheet.mark_words(command, command["mark"]) if "%s" in told else told)


## 놀러 온 친구가 한 놀이의 기록을 알린다
func _report(id: int, mark: int) -> void:
	var play := Stand.of(_session.state(), id)
	if not Stand.ready(play):
		return
	var won := Stand.beats(play, mark)
	if not _session.visiting():
		open_stand(id)
		return
	_main.prize = Cards.played(_session.card["id"], play, mark) if _session.calling() else 0
	if _main.prize > 0:
		Records.add_parcel(_main.prize)
	var done: Dictionary = _session.dispatch({"type": "HOME_PLAY", "id": id, "mark": mark, "who": _session.hero_id()})
	if not done["ok"]:
		_main.toast(done["message"])
		return
	Sfx.play("mission" if won else "good", 0.7)
	walker.hero.feel("wow" if won else "oops", 2.6)
	open_stand(id, (Say.t("이겼어요! 내 기록은 %s.") if won else Say.t("아쉬워요. 내 기록은 %s.")) % PlaySheet.mark_words(play, mark))


## 놀러 온 이웃이 놀이를 해 봤다
func _tell_tried(_id: int, won: bool) -> void:
	var name_: String = folk.people[0]["name"] if not folk.people.is_empty() else ""
	_main.news((Say.t("%s 놀이 푯말에서 이겼어요!") if won else Say.t("%s 놀이 푯말의 놀이를 해 봤어요.")) % Korean.josa(name_, "이"), "gift" if won else "info")


## 방방이 움푹 들어갔다 튕겨 준다
func _bounce(mat: Dictionary) -> void:
	Sfx.play("pop", 0.55, 0.8)
	var node: Node3D = garden.things[mat["id"]]["node"]
	if Settings.value("calm"):
		return
	var stood: Transform3D = garden.things[mat["id"]]["stood"]
	node.transform = stood * Transform3D(Basis.from_scale(Vector3(1.03, 0.55, 1.03)), Vector3.ZERO)
	node.create_tween().tween_property(node, "transform", stood, 0.4).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


# ── 내 행성 꾸미기 ──

## 꾸미기 종이를 편다. id 를 주면 놓여 있던 그 물건을 든 채로 연다
func decorate(id: int = -1) -> void:
	if garden == null or not garden.mine():
		_main.toast(Shared.refusal("HOME_PUT"))
		return
	_hide_title()
	if garden.things.has(id) and garden.things[id]["kind"] == "kiln":
		stoke()
		return
	var sheet := GardenSheet.new()
	sheet.setup_garden(_main, garden)
	sheet.wants_put.connect(put_down)
	_main.open_sheet(sheet, false)
	if garden.things.has(id):
		sheet.hold(garden.things[id]["kind"], id)


## 가마를 연다
func stoke() -> void:
	garden.drop()
	var sheet := KilnSheet.new()
	sheet.setup_kiln(_main)
	sheet.wants_thing.connect(func(kind: String) -> void:
		var stands := -1
		for one: int in garden.things:
			if kind == "kiln" and garden.things[one]["kind"] == kind:
				stands = one
		_main.close_sheet()
		decorate()
		_main.sheet().hold(kind, stands)
	)
	_main.open_sheet(sheet)


## 바다 위로 놓은 길을 지웠을 때 그 위에 서 있던 이를 가까운 뭍으로 옮긴다
func _keep_dry() -> void:
	var here: Vector2 = walker.flat()
	if not _landing and world.is_deep(here):
		var land: Vector2 = world.dry_near(here)
		walker.put(land, here - land)
	elif not _landing:
		walker.step_aside()


## 들고 있는 물건을 지금 자리에 놓는다.
func put_down() -> void:
	var trouble: String = garden.put()
	if not trouble.is_empty():
		_main.toast(trouble)
		return
	walker.hero.feel("happy", 1.6)
	if garden.kind == Stargate.MODEL and Gates.links(_session.state()).is_empty():
		_main.toast(Say.t("별문 앞에 서면 이웃 마을에 짝문을 부칠 수 있어요."))
	if _main.sheet() is GardenSheet:
		_main.sheet().placed()


## 손가락으로는 한 번 눌러 자리를 보고, 같은 자리를 한 번 더 누르면 놓는다. 마우스는 보이는 자리에 바로 놓는다.
func _garden_click(at: Vector2) -> void:
	var hit := _ground_under(at)
	if hit == Vector3.INF:
		return
	var flat := PlanetMap.from_sphere(hit)
	var again: bool = garden.flat != Vector2.INF and garden.flat.distance_to(flat) < 5.0
	if Touch.on and Touch.fingers() and not again:
		garden.point(flat, walker)
		Sfx.play("tick")
		return
	if not again:
		garden.point(flat, walker)
		garden.aim(walker)
	put_down()


func _gather_sun() -> void:
	if _session.home.gathered(_session.state()) <= 0:
		var spare: int = _session.home.pace(_session.state()["home"])
		_main.toast(Say.t("햇빛을 모으는 중이에요. 연료 하나가 모이는 데 %d초쯤 걸려요.") % spare)
		return
	if _session.dispatch({"type": "HOME_FUEL"})["ok"]:          # 알림은 명령의 답으로 뜬다
		Sfx.play("star")
		walker.hero.cheer(1.4)


## 하늘로 올라가 행성 오르골을 듣는다.
func ride() -> void:
	if garden == null or riding != null:
		return
	_hide_title()
	riding = MusicRide.new()
	add_child(riding)
	riding.setup(world, garden.things.values(), walker.camera, _main.music)
	for node: Node3D in [walker, folk]:
		node.visible = false
	_pins.show_pins([], riding.camera)
	var sheet := RideSheet.new()
	sheet.setup_ride(garden.things.size(), garden.mine())
	sheet.wants_post.connect(func() -> void:
		_main.close_sheet()
		_main.open_post()
	)
	_main.open_sheet(sheet, false)
	_main.hud.set_quiet(2)


func _end_ride() -> void:
	if riding == null:
		return
	riding.finish()
	remove_child(riding)
	riding.queue_free()
	riding = null
	for id: int in garden.things:
		garden.things[id]["node"].transform = garden.things[id]["stood"]
	for node: Node3D in [walker, folk]:
		node.visible = true
	walker.camera.make_current()


# ── 가만히 보기 ──

func can_watch() -> bool:
	return not _landing and not _digging and stage == null and gazing == null and riding == null and watching == null and not indoors()


## 글과 단추를 걷고 행성을 구경한다. 이웃과 시간은 하던 대로 흐른다.
func watch() -> void:
	if not can_watch():
		return
	_hide_title()
	_get_up()
	watching = Watching.new()
	add_child(watching)
	watching.setup(world, walker.hero, folk.people, garden.things.values().map(func(thing: Dictionary) -> Vector2: return thing["flat"]) if garden != null else [],
			walker.walls, walker.camera.global_transform)
	watching.step()
	watching.turned.connect(_next_scene)
	_pins.show_pins([], watching.camera)
	var sheet := WatchSheet.new()
	sheet.setup_watch()
	sheet.wants_next.connect(_next_scene)
	_main.open_sheet(sheet, false)
	_main.hud.set_quiet(2)


func _next_scene() -> void:
	_main.blink(func() -> void:
		if watching != null and _main.sheet() is WatchSheet:
			watching.step()
	, true)


## 걷던 자리로 돌아온다. 산이나 강을 보았으면 진짜 산과 강 이야기를 한 줄 들려준다
func _end_watch() -> void:
	if watching == null:
		return
	var told: bool = Land.has(_place) and (watching.seen.has("river") or watching.seen.has("peak"))
	watching.finish()
	remove_child(watching)
	watching.queue_free()
	watching = null
	walker.camera.make_current()
	if told and _main.sheet() == null:
		_main.toast(Land.top(_place), "info")


## 이름표 말고 몸통을 눌러도 되는 물건들: [이름표 글쇠, 서 있는 평면 자리, 높이, 반 너비]
func _bodies() -> Array:
	if garden != null:
		return [["ship", Vector2.ZERO, SHIP_HEIGHT, SHIP_RADIUS]] + garden.bodies()
	var bodies: Array = [["ship", Vector2.ZERO, SHIP_HEIGHT, SHIP_RADIUS], ["wheel", _wheel_flat, 12.0, 4.6], ["road", world.road_door, 14.0, 7.0], ["bundle", world.mat, 4.0, 4.2]]
	if desk != null:
		bodies.remove_at(2)                 # 별길 문이 없다
		bodies.append_array(desk.bodies())
	bodies.append_array(doors.bodies())
	if world.landmark != Vector2.INF:
		bodies.append(["place", world.landmark, 13.0, 6.0])
	if _rack != null and LostMail.open(_session.state(), _session.worlds.world_ids()):
		bodies.append(["rack", world.rack, LostRack.TALL, 5.0])
	if _gate != null:
		bodies.append(["gate", world.gate, Stargate.TALL * Stargate.SIZE, 5.0])
	return bodies


## 이 점에 보이는 이웃이나 물건의 이름표 글쇠. 겹치면 가까운 것
func _body_at(screen: Vector2) -> String:
	var camera: Camera3D = walker.camera
	var found := ""
	var closest := INF
	for person: Dictionary in folk.people:
		var node: Node3D = person["node"]
		var up: Vector3 = node.global_position.normalized()
		var gap := camera.global_position.distance_to(node.global_position)
		if gap >= closest or not node.is_visible_in_tree() or camera.is_position_behind(node.global_position) or not PlanetMap.in_sight(camera.global_position, node.global_position + up * node.scale.x * 1.8):
			continue
		if _person_hit(camera, screen, node.global_position, node.global_position + up * node.scale.x * 2.2):
			found = "n%d" % person["index"]
			closest = gap
	for body: Array in _bodies():
		var flat: Vector2 = body[1]
		var ground: float = world.height_at(flat.x, flat.y)
		var foot := PlanetMap.to_sphere(flat.x, flat.y, ground)
		var top := PlanetMap.to_sphere(flat.x, flat.y, ground + float(body[2]))
		var away := camera.global_position.distance_to(foot)
		if away >= closest or away > 150.0 or camera.is_position_behind(foot) or camera.is_position_behind(top) or not PlanetMap.in_sight(camera.global_position, top):
			continue
		if _object_hit(camera, screen, foot, top, float(body[3])):
			found = body[0]
			closest = away
	return found


## 머리가 카메라 뒤로 넘어가면 화면에 비친 키가 수만 화소까지 늘어난다.
## 손끝에서 보는 방향이 실제 몸통에 닿는지 잰다. 키의 62%까지 누르는 여유는 그대로다.
static func _person_hit(camera: Camera3D, screen: Vector2, foot: Vector3, head: Vector3) -> bool:
	var middle := foot.lerp(head, 0.5) - camera.project_ray_origin(screen)
	var ray := camera.project_ray_normal(screen)
	var along := middle.dot(ray)
	var radius := foot.distance_to(head) * 0.62
	return along > 0.0 and middle.distance_squared_to(ray * along) < radius * radius


static func _object_hit(camera: Camera3D, screen: Vector2, foot: Vector3, top: Vector3, width: float) -> bool:
	var eye := camera.project_ray_origin(screen)
	var end := eye + camera.project_ray_normal(screen) * camera.far
	var pair := Geometry3D.get_closest_points_between_segments(eye, end, foot.lerp(top, 0.12), top)
	return pair[0].distance_squared_to(pair[1]) < width * width


## 땅을 누르면 걸어가고, 이웃이나 물건이나 이름표를 누르면 그리로 다가간다.
func _walk_to_click(screen: Vector2) -> void:
	# 종이 아래 이름표가 비켜도 그 뒤 물건을 눌러 놀이가 열리지 않게 한다.
	if announcing and _title.get_global_rect().has_point(screen):
		return
	if _walk_to_pin(_pins.key_at(screen)):
		return
	if _walk_to_pin(_body_at(screen)):
		return
	var hit := _ground_under(screen)
	if hit != Vector3.INF:
		walker.walk_to(hit.normalized())
