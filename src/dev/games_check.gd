extends Node
## 모든 놀이를 어려움 세 단계로 끝까지 스스로 해 본다.  godot --path . -- --games[=<이름,이름…>]
## 이름 자리에 abroad 를 적으면 외계행성에서 하는 놀이를, 이름난 행성을 돌며 한 번씩 모두 해 본다.
## 놀이마다 별을 몇 개 받았는지, 놀이 속 시간으로 몇 초 걸렸는지 적는다. 다시 하기와 도중에 그만두기도 한 번씩 해 본다.
## 운이 섞인 놀이(LUCK)는 잘해도 질 수 있다. 진 판은 통과에 넣지 않고 '짐'으로 따로 세며, 난이도는 tests/suites/test_games.gd 가 이길 확률로 잰다.

const Schema := preload("res://src/contracts/schema.gd")
const Exo := preload("res://src/catalog/exo_catalog.gd")
const ExoWorlds := preload("res://src/content/exo_worlds.gd")
const Games := preload("res://scenes/games/registry.gd")
const RELAYS := ["gaiabh1", "cygx1", "sgra"]
const Leftovers := preload("res://src/dev/leftovers.gd")
const Say := preload("res://src/core/say.gd")
const LUCK := ["yut", "balloon"]
const LIMIT := 260.0            ## 놀이 속 시간으로 이만큼 지나도 안 끝나면 실패

var _main: Node
var _only: PackedStringArray = []
var _failed := 0
var _passed := 0
var _lost := 0
var _wrong := {}                ## 다른 말로 볼 때 남은 우리말과 잘린 글


func setup(main: Node, argument: String) -> void:
	_main = main
	if "=" in argument:
		_only = argument.get_slice("=", 1).split(",")


func _ready() -> void:
	await get_tree().create_timer(0.5).timeout
	Engine.time_scale = 4.0
	for id: String in Games.GAMES:
		if not _only.is_empty() and id not in _only:
			continue
		for tier: int in range(3):
			await _try(id, tier)
	if "abroad" in _only:
		var tried := {}
		for place: String in ExoWorlds.famous().keys() + Exo.ids().slice(0, 900):
			var id: String = _main.session.worlds.game(place)
			var key := "%s%s" % [id, Exo.traits(place)["method"] == 2 if id == "transit" else ""]
			if tried.has(key):
				continue
			tried[key] = true
			for tier: int in range(3):
				await _try(id, tier, place)
	Engine.time_scale = 1.0
	print("놀이 검사 끝: 통과 %d, 짐 %d, 실패 %d" % [_passed, _lost, _failed])
	get_tree().quit(1 if _failed > 0 else 0)


func _try(id: String, tier: int, place: String = "") -> void:
	if place.is_empty():
		place = _place_of(id, tier)
	_put(place, id != "slingshot")
	await _frames(8)
	var game := _open(id, place, tier)
	await _frames(20)
	var input_note := ""
	if tier == 1:
		input_note = await _by_hand(game)      # 진짜 글쇠와 마우스 사건으로 시작해 본다
	else:
		game.start_play()
	game.auto = true
	var seconds := await _until_result(game)
	var stars: int = game._earned if game.phase == "result" else -1
	var lost := stars == 1 and id in LUCK
	var good := (stars >= 2 or lost) and input_note.is_empty()
	var note := input_note
	if good and tier == 0:
		# 다시 하기 → 도중에 그만두기
		await _frames(30)
		game.restart()
		await _frames(40)
		if game.phase not in ["ready", "play"] or game.time > 20.0:
			good = false
			note = " 다시 하기가 되지 않음(%s)" % game.phase
		game.close()
	else:
		await _frames(30)
		game.leave()
	await _frames(30)
	if _main.sheet() != null:
		good = false
		note += " 종이가 닫히지 않음"
	if good and lost:
		_lost += 1
	elif good:
		_passed += 1
	else:
		_failed += 1
	if Exo.has(place):
		note += "  (%s)" % Exo.official(place)
	print("%s  %-14s 어려움 %d  별 %d  %5.1f초%s" % [("짐  " if lost else "통과") if good else "실패", id, tier, stars, seconds, note])


func _place_of(id: String, tier: int) -> String:
	for place: String in _main.session.worlds.world_ids():
		if _main.session.worlds.game(place) == id:
			return place
	for place: String in ExoWorlds.famous():
		if _main.session.worlds.game(place) == id:
			return place
	return ["sol.earth", "sol.saturn.titan", "trappist1.e"][tier] if id == "swingby" else RELAYS[tier]


func _open(id: String, place: String, tier: int) -> Control:
	if id in ["slingshot", "swingby"]:
		if id == "slingshot" and _main.view.has_method("play_slingshot"):
			_main.view.play_slingshot(tier)
		else:
			var made := Games.create(id)
			made.setup_game(_main, {"place": place, "hero": _main.session.hero_id(), "tier": tier})
			made.finished.connect(func(_stars: int) -> void: _main.close_sheet())
			_main.open_sheet(made)
	else:
		_main.view.play_game(tier % maxi(_main.session.worlds.neighbours(place, _main.session.hero_id()).size(), 1), tier)
	return _main.sheet()


## 시작 단추를 Enter 로 누르고, 놀이가 시작되면 화살표와 마우스가 놀이까지 닿는지 본다.
func _by_hand(game: Control) -> String:
	_key(KEY_ENTER, true)
	await _frames(2)
	_key(KEY_ENTER, false)
	var waited := 0
	while game.phase != "play" and waited < 240:
		await get_tree().process_frame
		waited += 1
	if game.phase != "play":
		return " Enter 로 시작되지 않음(%s)" % game.phase
	_key(KEY_A, true)
	await _frames(2)
	var heard: bool = game.held.has("left")
	_key(KEY_A, false)
	await _frames(2)
	if not heard or game.held.has("left"):
		return " 글쇠가 놀이에 닿지 않음"
	var seen := [0]
	var count := func(event: InputEvent) -> void:
		if event is InputEventMouseMotion:
			seen[0] += 1
	game.gui_input.connect(count)
	var move := InputEventMouseMotion.new()
	move.position = get_viewport().get_visible_rect().size * 0.5 * get_viewport().get_screen_transform().get_scale()
	move.global_position = move.position
	Input.parse_input_event(move)
	await _frames(3)
	game.gui_input.disconnect(count)
	return "" if seen[0] > 0 else " 마우스가 놀이에 닿지 않음"


static func _key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)


func _until_result(game: Control) -> float:
	var seconds := 0.0
	var frame := 0
	while game.phase != "result" and seconds < LIMIT:
		await get_tree().process_frame
		seconds += get_process_delta_time()
		frame += 1
		if frame % 20 == 0:
			_read_screen(game)
	await _frames(30)
	_read_screen(game)
	return seconds


## 우리말이 아닌 말로 돌릴 때: 화면에 남은 우리말과 잘린 글을 놀이마다 한 번씩 적는다.
func _read_screen(game: Control) -> void:
	if Say.tongue == "ko":
		return
	for words: String in Leftovers.find(_main) + Leftovers.spilled(game):
		if not _wrong.has(words):
			_wrong[words] = true
			_failed += 1
			print("실패  글: %s" % words)


func _frames(count: int) -> void:
	for _number: int in range(count):
		await get_tree().process_frame


## 규칙을 건너뛰고 그 자리에 세운다(검사 전용).
func _put(place: String, on_ground: bool) -> void:
	if not _main._in_game:
		_main.start_new(["haru", "bori", "nabi", "dalgrak", "kkomul"][randi() % 5])
	var state: Dictionary = _main.session.state()
	if state["ship"]["body_id"] == place and (state["ship"]["mode"] == Schema.SURFACE) == on_ground:
		return
	state["ship"]["body_id"] = place
	state["ship"]["mode"] = Schema.ORBIT
	state["ship"]["destination_id"] = null
	state["ship"]["origin_id"] = null
	state["ship"]["travel_ticks_remaining"] = 0
	state["ship"]["travel_ticks_total"] = 0
	if place not in state["discovered"]:
		state["discovered"].append(place)
	if not _main.session.router.restore(state):
		push_error("검사용 상태가 올바르지 않습니다: %s" % _main.session.game.last_error)
	if on_ground:
		_main.session.dispatch({"type": "LAND", "body_id": place})
