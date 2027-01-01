extends Node3D
## 만든이의 행성에 놓인 것들과 거기서 하는 일. 규칙은 src/bond/maker_desk.gd, 할 일의 목록은 src/content/maker.gd 에 있다.
##   기송관 정거장 여섯, 그 곁의 놀이 푯말 넷, 할 일 게시판, 블랙홀이 삼킨 편지 열둘, 재료 상자 아홉
## 정거장은 늘 같은 자리에 있고, 편지와 상자와 별의 자리는 판마다 새로 뽑는다. 땅의 씨앗과 판의 번호로만 뽑아서 함께 온 친구의 화면에서도 같다.

const Say := preload("res://src/core/say.gd")
const Schema := preload("res://src/contracts/schema.gd")
const Maker := preload("res://src/content/maker.gd")
const Home := preload("res://src/home/home.gd")
const Race := preload("res://src/content/race.gd")
const Games := preload("res://scenes/games/registry.gd")
const Korean := preload("res://src/core/korean.gd")
const PlanetMap := preload("res://scenes/surface/planet_projection.gd")
const DeskPlay := preload("res://scenes/surface/desk_play.gd")
const PlaySlip := preload("res://scenes/ui/play_slip.gd")
const BoardSheet := preload("res://scenes/ui/desk_board_sheet.gd")
const TubeSheet := preload("res://scenes/ui/tube_sheet.gd")
const QuizSheet := preload("res://scenes/ui/desk_quiz_sheet.gd")
const PaintSheet := preload("res://scenes/ui/desk_paint_sheet.gd")
const WishSheet := preload("res://scenes/ui/desk_wish_sheet.gd")
const Shared := preload("res://src/link/shared_trip.gd")
const BodyStyle := preload("res://scenes/space/body_style.gd")
const Clay := preload("res://scenes/common/clay.gd")
const Settings := preload("res://src/ui/settings.gd")
const Sfx := preload("res://src/ui/sfx.gd")
const Ui := preload("res://src/ui/ui_kit.gd")

const TUBE_SIZE := 2.5
const TUBE_REACH := 8.0
const SIGN_SIZE := 3.0
const SIGN_REACH := 6.0
const BOARD_SIZE := 3.0
const BOARD_REACH := 9.0
const CRATE_SIZE := 2.4
const CRATE_REACH := 6.0
const LETTER_REACH := 5.0
const SEEN := 80.0                     ## 이만큼 안에 있으면 이름표가 뜬다(m)
const HOP := 0.55                      ## 기송관에 빨려 올라가는 시간(초)

var stops: Array = []                  ## 정거장 [{flat, way, at}]. 0 은 마을
var signs: Array = []                  ## 놀이 푯말 [{flat, way, of}]. 정거장 1~4 의 곁
var letters: Dictionary = {}           ## 아직 줍지 않은 편지 {번호: {flat, way, node}}
var heaps: Dictionary = {}             ## 아직 열지 않은 상자
var stars: Array = []                  ## 떨어진 별의 자리(0.1 m)
var board: Dictionary = {}
var walls: Array = []
var playing: Node3D
var _doing := ""                       ## 걸어 다니며 하는 중인 할 일(run, seek)
var riding := false                    ## 기송관을 타는 중

var _view: Node3D
var _main: Node
var _session: RefCounted
var _world: Node3D
var _walker: Node3D
var _clock := 0.0
var _lifting: Tween                    ## 통 안에서 빨려 올라가는 움직임
var _asked: Dictionary = {}            ## 주우려고 알린 편지. 대답이 올 때까지 다시 알리지 않는다


func setup(view: Node3D, session: RefCounted, main: Node) -> Node3D:
	_view = view
	_main = main
	_session = session
	_world = view.world
	_walker = view.walker
	var maker: Dictionary = session.state()["maker"]
	var round_ := int(maker.get("round", 1))
	_choose_spots(int(session.state()["colonies"].get(Maker.PLACE, {}).get("seed", 1)), round_)
	for index: int in range(stops.size()):
		_put("pipestop", stops[index], TUBE_SIZE, 1.55 * TUBE_SIZE)
	for index: int in range(signs.size()):
		signs[index]["of"] = Maker.games(round_)[index]
		_put("playstand", signs[index], SIGN_SIZE, 1.6)
	board = {"flat": _world.road_door, "way": PlanetMap.normal_at(_world.road_door.x, _world.road_door.y)}
	_put("pinboard", board, BOARD_SIZE, 3.4)
	for index: int in letters:
		_put("skyletter", letters[index], 1.7, 0.0)
		_lift(letters[index], index)
	for index: int in heaps:
		_put("matcrate", heaps[index], CRATE_SIZE, 1.7)
	_world.make_room((stops + signs).map(func(spot: Dictionary) -> Dictionary: return {"flat": spot["flat"], "radius": 8.0})
			+ (letters.values() + heaps.values()).map(func(spot: Dictionary) -> Dictionary: return {"flat": spot["flat"], "radius": 4.5})
			+ stars.map(func(spot: Array) -> Dictionary: return {"flat": Home.spot(spot), "radius": 3.0}))
	for index: int in maker.get("letters", []):
		_drop(letters, index)
	for index: int in maker.get("heaps", []):
		_drop(heaps, index)
	playing = DeskPlay.new().setup(null, _world, _walker)
	playing.stops = stops.map(func(stop: Dictionary) -> Vector2: return stop["flat"])
	playing.over.connect(_play_over)
	add_child(playing)
	return self


# ── 자리 ──

func _choose_spots(seed_: int, round_: int) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = seed_ * 31 + 7
	var fixed: Array = _world.clear_spots.filter(func(spot: Dictionary) -> bool: return (spot.get("item", {}) as Dictionary).is_empty())
	var taken: Array = [{"flat": Vector2.ZERO, "radius": 24.0}]
	for spot: Array in [[_world.wheel, 9.0], [_world.mat, 9.0], [_world.road_door, 9.0]]:
		taken.append({"flat": spot[0], "radius": spot[1]})
	for home: Dictionary in _world.homes:
		taken.append({"flat": home["flat"], "radius": 14.0})
	var free := func(flat: Vector2, room: float, apart: float, others: Array) -> bool:
		return not _world.is_wet(flat) and _world.open_at(flat, room) and (fixed + taken).all(func(spot: Dictionary) -> bool: return _world.gap(flat, spot["flat"]) > float(spot["radius"]) + room) \
				and others.all(func(spot: Vector2) -> bool: return _world.gap(flat, spot) > apart)
	# 기송관: 마을 곁에 하나, 네 방향으로 하나씩, 반대쪽 끝에 하나
	var turn: float = _world.landmark.angle() if _world.landmark != Vector2.INF else 0.0
	var wants: Array = [[turn + 2.3, 46.0, 0.5]]
	for index: int in range(4):
		wants.append([turn + 0.5 + index * TAU / 4.0, 330.0, 0.25])
	wants.append([turn + 1.2, PI * PlanetMap.radius - 40.0, PI])
	var picked: Array = []
	for want: Array in wants:
		var flat := Vector2.ZERO
		for tries: int in range(400):
			var loose := 1.0 + tries * 0.02
			flat = Vector2.from_angle(float(want[0]) + dice.randf_range(-1.0, 1.0) * float(want[2]) * loose) * (float(want[1]) + dice.randf_range(-6.0, 6.0) * loose)
			if free.call(flat, 9.0, 30.0, picked):
				break
		picked.append(flat)
		taken.append({"flat": flat, "radius": 9.0})
		stops.append({"flat": flat, "way": PlanetMap.normal_at(flat.x, flat.y)})
	for index: int in range(1, 5):
		# 푯말은 정거장 앞에서 마을 쪽을 보고 섰을 때 옆에 보인다
		var home: Vector2 = -picked[index].normalized()
		var flat: Vector2 = picked[index]
		for turned: float in [1.1, -1.1, 0.7, -0.7, 1.5, -1.5, 2.0, -2.0, 0.0, PI]:
			flat = _aside(picked[index], home.rotated(turned), 11.0)
			if not _world.is_wet(flat) and _world.open_at(flat, 3.0) and fixed.all(func(spot: Dictionary) -> bool: return _world.gap(flat, spot["flat"]) > float(spot["radius"]) + 3.0):
				break
		signs.append({"flat": flat, "way": PlanetMap.normal_at(flat.x, flat.y)})
		taken.append({"flat": flat, "radius": 6.0})
	# 편지와 상자와 별은 판마다 새 자리에
	dice.seed = seed_ * 131 + round_ * 9973
	var laid: Array = []
	for index: int in range(Maker.LETTERS + Maker.HEAPS):
		var flat := Vector2.ZERO
		for tries: int in range(600):
			flat = Vector2.from_angle(dice.randf() * TAU) * PlanetMap.radius * acos(clampf(1.0 - 2.0 * dice.randf(), -0.992, 0.975))
			if flat.length() > 80.0 and free.call(flat, 4.0, 150.0 - tries * 0.2, laid):
				break
		laid.append(flat)
		(letters if index < Maker.LETTERS else heaps)[index if index < Maker.LETTERS else index - Maker.LETTERS] = {"flat": flat, "way": PlanetMap.normal_at(flat.x, flat.y)}
	var near: Array = []
	for index: int in range(Maker.STARS):
		var flat := Vector2.ZERO
		for tries: int in range(400):
			flat = Vector2.from_angle(dice.randf() * TAU) * dice.randf_range(60.0, 250.0)
			if free.call(flat, 3.0, 70.0 - tries * 0.12, near):
				break
		near.append(flat)
		stars.append(Home.pack(flat))


## 둥근 땅 위에서 from 의 way 쪽으로 far 미터 옆
static func _aside(from: Vector2, way: Vector2, far: float) -> Vector2:
	var up := PlanetMap.normal_at(from.x, from.y)
	var ahead := PlanetMap.to_sphere(from.x + way.x, from.y + way.y) - PlanetMap.to_sphere(from.x, from.y)
	var turn := up.cross((ahead - up * ahead.dot(up)).normalized()).normalized()
	return PlanetMap.from_sphere(up.rotated(turn, far / PlanetMap.radius))


## 앞면이 착륙장 쪽을 보게 세운다. 막는 둘레 radius 가 0 이면 지나갈 수 있다
func _put(model: String, spot: Dictionary, size: float, radius: float) -> void:
	var node := Clay.prop(model)
	add_child(node)
	var flat: Vector2 = spot["flat"]
	node.transform = _world.seat(model, flat, 0.0, -flat, 0.0, size)[0]
	spot["node"] = node
	spot["at"] = node.transform
	if radius > 0.0:
		walls.append({"flat": flat, "radius": radius, "spot": spot})


func _drop(from: Dictionary, index: int) -> void:
	if not from.has(index):
		return
	from[index]["node"].queue_free()
	walls = walls.filter(func(wall: Dictionary) -> bool: return wall["spot"] != from[index])
	from.erase(index)


## 떠 있는 편지. 조금씩 오르내린다
func _lift(spot: Dictionary, index: int) -> void:
	var bob := 0.0 if Settings.value("calm") else sin(_clock * 1.8 + index * 1.3) * 0.35
	spot["node"].position = (spot["at"] as Transform3D).origin + (spot["way"] as Vector3) * (2.6 + bob)


# ── 때마다 ──

func update(delta: float) -> void:
	_clock += delta
	for index: int in letters:
		_lift(letters[index], index)
		if letters[index]["way"].dot(_walker.normal) > 0.999 and not riding and not _asked.has(index) and _walker.distance_to(letters[index]["way"]) < LETTER_REACH:
			_asked[index] = true
			_pick("letters", index)
	playing.update(delta)


## 상태가 바뀌었다. 내가 주웠거나 함께 온 친구가 주운 것을 땅에서 치운다
func sync(state: Dictionary) -> bool:
	var before := walls.size()
	for index: int in state["maker"].get("letters", []):
		_drop(letters, index)
	for index: int in state["maker"].get("heaps", []):
		_drop(heaps, index)
	var sheet: Control = _main.sheet()
	if sheet is BoardSheet:
		sheet.refresh()
	return walls.size() != before


func _pick(what: String, index: int) -> void:
	var from: Dictionary = letters if what == "letters" else heaps
	var node: Node3D = from[index]["node"]
	var done: Dictionary = _session.dispatch({"type": "MAKER_PICK", "what": what, "index": index})
	if not done["ok"] or _session.visiting():
		return                                     # 선장의 대답이 오면 sync 가 치운다
	# 주운 것은 머리 위로 떠올랐다가 가방으로 들어간다
	walls = walls.filter(func(wall: Dictionary) -> bool: return wall["spot"] != from.get(index))
	from.erase(index)
	_view._pop_gift(node)
	Sfx.play("found" if what == "letters" else "hatch", 0.6)
	_walker.hero.feel("wow", 1.6)
	if what == "letters":
		_main.news("%s  %s" % [Say.t("삼켜진 편지 %d / %d") % [_session.state()["maker"]["letters"].size(), Maker.LETTERS], Maker.letter(index)], "letter")


# ── 할 수 있는 일과 이름표 ──

func uses(here: Vector2) -> Array:
	var out: Array = []
	var add := func(what: String, index: int, flat: Vector2, reach: float, words: String) -> void:
		var far: float = _world.gap(here, flat) / reach
		if far < 1.0:
			out.append({"kind": "desk", "what": what, "index": index, "words": words, "far": far * 0.6})
	add.call("board", 0, _world.road_door, BOARD_REACH, Say.t("할 일 게시판 보기"))
	for index: int in range(stops.size()):
		add.call("tube", index, stops[index]["flat"], TUBE_REACH, Say.t("기송관 타기"))
	for index: int in range(signs.size()):
		add.call("match", index, signs[index]["flat"], SIGN_REACH, Say.t("%s 하기") % Korean.josa(Games.name_of(signs[index]["of"]), "을"))
	for index: int in heaps:
		add.call("heap", index, heaps[index]["flat"], CRATE_REACH, Say.t("재료 상자 열기"))
	return out


func use(one: Dictionary) -> void:
	match one["what"]:
		"board": open_board()
		"tube": open_tubes(one["index"])
		"match": play_match(one["index"])
		"heap": _pick("heaps", one["index"])


func pins() -> Array:
	var out: Array = []
	var add := func(key: String, spot: Dictionary, high: float, words: String, icon: String, reach: float) -> void:
		var gap: float = _walker.distance_to(spot["way"])
		if gap >= reach:
			return
		var flat: Vector2 = spot["flat"]
		var pin := {"key": key, "at": PlanetMap.to_sphere(flat.x, flat.y, _world.height_at(flat.x, flat.y) + high), "up": spot["way"], "words": words if gap < 40.0 else "%s %s" % [words, Say.metres(str(int(gap)))]}
		if not icon.is_empty():
			pin.merge({"icon": icon, "ink": Ui.STAR_DEEP})
		out.append(pin)
	# 첫 할 일을 고르기 전과 소원을 빌 수 있을 때는 게시판이 지금 할 일이다. 어디에 있든 빨갛게 가리킨다
	var maker: Dictionary = _session.state()["maker"]
	var score := Maker.score(maker)
	var now: bool = score == 0 or score >= Maker.GOAL and not maker["wished"]
	add.call("k_board", {"flat": _world.road_door, "way": PlanetMap.normal_at(_world.road_door.x, _world.road_door.y)}, 13.0, Say.t("할 일 게시판"), "star", 1.0e9 if now else 60.0)
	if now and not out.is_empty():
		out[0].merge({"ink": Ui.POSTBOX, "filled": true, "edge": true}, true)
	for index: int in range(stops.size()):
		add.call("k_tube%d" % index, stops[index], 18.0, Maker.stop_name(index), "", SEEN)
	for index: int in range(signs.size()):
		add.call("k_match%d" % index, signs[index], 9.0, Games.name_of(signs[index]["of"]), "star", 40.0)
	for index: int in letters:
		add.call("k_letter%d" % index, letters[index], 7.0, Say.t("삼켜진 편지"), "letter", SEEN)
	for index: int in heaps:
		add.call("k_heap%d" % index, heaps[index], 6.5, Say.t("재료 상자"), "box", SEEN)
	return out


## 눌러서 고를 수 있는 물건 [이름표 글쇠, 자리, 높이, 폭]
func bodies() -> Array:
	var out: Array = [["k_board", _world.road_door, 10.0, 5.0]]
	for index: int in range(stops.size()):
		out.append(["k_tube%d" % index, stops[index]["flat"], 14.0, 3.6])
	for index: int in range(signs.size()):
		out.append(["k_match%d" % index, signs[index]["flat"], 6.0, 2.6])
	for index: int in heaps:
		out.append(["k_heap%d" % index, heaps[index]["flat"], 3.2, 2.6])
	for index: int in letters:
		out.append(["k_letter%d" % index, letters[index]["flat"], 4.5, 2.4])
	return out


## 이름표를 눌렀다. 걸어가서 닿으면 바로 쓴다
func walk(key: String) -> bool:
	var what := key.trim_prefix("k_").rstrip("0123456789")
	var number := key.trim_prefix("k_" + what)
	var index := int(number) if number.is_valid_int() else 0
	var way := Vector3.INF
	match what:
		"board": way = PlanetMap.normal_at(_world.road_door.x, _world.road_door.y)
		"tube": way = stops[index]["way"]
		"match": way = signs[index]["way"]
		"letter": way = letters[index]["way"] if letters.has(index) else way
		"heap": way = heaps[index]["way"] if heaps.has(index) else way
	if way == Vector3.INF:
		return false
	_walker.walk_to(way, func() -> void: _reach.call_deferred(what, index))
	return true


func _reach(what: String, index: int) -> void:
	if not is_inside_tree() or _main.sheet() != null or not playing.mode.is_empty():
		return
	for one: Dictionary in uses(_walker.flat()):
		if one["what"] == what and one["index"] == index:
			use(one)
			return


# ── 종이 ──

func open_board() -> void:
	var sheet := BoardSheet.new()
	sheet.setup_board(_main, self)
	_main.open_sheet(sheet)


## 기송관 노선도. at 은 지금 앞에 선 정거장이고, 지도 글쇠로 폈으면 -1
func open_tubes(at: int = -1) -> void:
	var sheet := TubeSheet.new()
	sheet.setup_tubes(_main, self, at)
	_main.open_sheet(sheet)


func open_wish() -> void:
	if _session.visiting():
		_main.toast(Shared.refusal("CAPTAIN_ONLY"), "error")
		return
	var sheet := WishSheet.new()
	sheet.setup_wish(_main)
	_main.open_sheet(sheet)


func open_quiz() -> void:
	var sheet := QuizSheet.new()
	sheet.setup_quiz(_main, Maker.quiz(int(_session.state()["maker"]["round"])))
	sheet.done.connect(func(stars_: int) -> void: _mark("quiz", stars_))
	_main.open_sheet(sheet)


func open_paint() -> void:
	var kelvins: Dictionary = Maker.kelvins(_session.catalog)
	var sheet := PaintSheet.new()
	sheet.setup_paint(_main, Maker.drawn(int(_session.state()["maker"]["round"]), kelvins), kelvins)
	sheet.done.connect(func(stars_: int) -> void: _mark("paint", stars_))
	_main.open_sheet(sheet)


# ── 기송관 ──

## to 정거장으로 날아간다. 통 안에서 위로 빨려 올라가고, 눈을 감았다 뜨면 저쪽 정거장이다
func ride(to: int, from: int = -1) -> void:
	if riding:
		return
	_main.close_sheet()
	_walker.stop()                         # 걸어가던 곳이 남아 있으면 저쪽에 내려서 되돌아 걸어간다
	Sfx.play("whoosh")
	if from < 0 or Settings.value("calm"):
		_main.blink(_step_out_at.bind(to), true)
		return
	riding = true
	var tube: Transform3D = stops[from]["at"]
	var up := tube.basis.y.normalized()
	var start: Vector3 = _walker.hero.global_position
	var inside := tube * Vector3(0.0, 0.36, 0.0)
	var face: Vector3 = _walker.tangent(tube * Vector3(0.0, 0.0, -1.0) - tube.origin, up)
	_walker.perch_middle = inside + up * 3.0
	_walker.hero.feel("wow", 2.0)
	_walker.hero.bob()
	var move := func(part: float) -> void:
		var spot := start.lerp(inside, smoothstep(0.0, 0.5, part)) + up * 11.0 * pow(maxf(part - 0.5, 0.0) * 2.0, 3.0)
		_walker.perch = Transform3D(Basis.looking_at(face, up), spot)
	move.call(0.0)
	_lifting = create_tween()
	_lifting.tween_method(move, 0.0, 1.0, HOP * 2.0)
	_lifting.parallel().tween_callback(func() -> void: _main.blink(_step_out_at.bind(to), true)).set_delay(HOP * 1.3)


## 정거장 앞에 마을 쪽을 보고 선다
func _step_out_at(index: int) -> void:
	if _lifting != null:
		_lifting.kill()                    # 저쪽에 내린 다음에 다시 통 속으로 끌려가지 않게
	riding = false
	_walker.perch = null
	_walker.stop()
	var flat: Vector2 = stops[index]["flat"]
	var out := (PlanetMap.from_sphere((stops[index]["at"] as Transform3D) * Vector3(0, 0, -1.0)) - flat).normalized()
	var spot := _aside(flat, out, 6.4)
	_walker.put(spot, _aside(flat, out, 9.0) - spot)
	_walker.step_aside()
	# 카메라가 유리통 속에 서지 않게 비스듬한 쪽에서 본다
	var ahead: Vector3 = _walker.heading
	var look := ahead
	var most := -INF
	for turn: float in [1.0, -1.0, 1.5, -1.5]:
		_walker.ahead = ahead.rotated(_walker.normal, turn)
		var worth: float = minf(_walker.room_behind(), 6.0) - absf(turn)
		if worth > most + 0.01:
			most = worth
			look = _walker.ahead
	_walker.ahead = look
	_walker.hero.cheer(1.0)
	Sfx.play("pop", 0.7)


# ── 할 일 ──

func start(key: String) -> void:
	match key:
		"quiz":
			open_quiz()
		"paint":
			open_paint()
		"run", "seek":
			_main.close_sheet()
			_main.blink(func() -> void:
				if key == "run":
					_step_out_at(0)
				_open_slip(key)
			, true)
		_:
			if key.begins_with("game"):          # 그 정거장으로 데려다준다
				ride(int(key.substr(4)) + 1)


func _open_slip(mode: String) -> void:
	_doing = mode
	playing.begin(mode, 0, [1, 2, 3, 4] if mode == "run" else stars)
	var slip := PlaySlip.new()
	slip.setup_slip(_main, playing)
	_main.open_sheet(slip, false)


func _play_over(mark: int) -> void:
	var key := _doing
	_main.close_sheet()
	_walker.hero.cheer(1.4)
	if key == "run":
		var told := Say.t("%s초 만에 돌아왔어요!") % ("%.1f" % (mark * 0.1))
		var got: int = playing.stars_for(mark)
		_mark("run", got, told if got >= 3 else told + " " + Say.t("%d초 안에 돌아오면 별이 셋이에요.") % playing.best())
	else:
		_mark("seek", Maker.right_stars(mark), Say.t("별 다섯 개를 모두 제자리에 붙였어요!"))


## 종이를 덮었다. 별을 찾던 중이면 찾은 만큼 셈한다
func on_sheet_closed() -> void:
	var found: int = playing.at if playing.mode == "seek" else 0
	playing.clear()
	if Maker.right_stars(found) > 0:
		_mark("seek", Maker.right_stars(found), Say.t("별 %d개를 제자리에 붙였어요.") % found)


## 정거장의 놀이. 초벌이가 기송관을 타고 날아와 겨룬다
func play_match(index: int, tier: int = -1) -> void:
	var of: String = signs[index]["of"]
	var from: String = Race.HOMES[of]
	var person: Dictionary = _session.worlds.neighbour(Maker.PLACE, index + 1, _session.captain_id())
	_view._enter_stage(index + 1, person)
	var level: int = _session.balance.bond_level(int(Schema.bond_of(_session.state(), Maker.PLACE)["points"]))
	var game := Games.create(of)
	game.setup_game(_main, {"place": from, "ground": Maker.PLACE, "solo": true, "hero": _session.hero_id(), "person": person, "index": index + 1, "stage": _view.stage,
			"tier": tier if tier >= 0 else clampi(int(level * 0.75), 0, 2)})
	game.finished.connect(func(got: int) -> void:
		_main.hush(false)
		_main.close_sheet()
		if got > 0:
			_mark("game%d" % index, got)
		elif got == 0:
			_main.toast(Say.t("별을 하나도 못 땄어요. 푯말 앞에서 언제든 다시 겨룰 수 있어요."))
	)
	game.wants_fresh.connect(func() -> void: _main.blink(play_match.bind(index, tier), true))
	_main.open_sheet(game)
	_main.hush(game.quiet_music)


## 결과를 적는다. 더 나은 결과만 남고, 얻은 점수는 session.notice 가 알린다
func _mark(key: String, got: int, told: String = "") -> void:
	if not told.is_empty():
		_main.news(told, "star")
	if _session.dispatch({"type": "MAKER_MARK", "key": key, "stars": got})["ok"] and got > 0:
		Sfx.play("mission", 0.7)
		_walker.hero.feel("wow", 2.4)


