extends Node
## 개발용 화면 찍기.  godot --path . -- --shots=<폴더>:<이름>[,<이름>…]
## 이름: title, pick, settings, tonight=<도시>/when=<세계시>/seek=<이웃>…, light[=0], w=<세계>[@초](처음 온 별의 도착 장면은 arrive=<세계>@초)[/walk=<m>][/lift=<초>][/talk=<번호>][/base][/place], letter=<id>, album[=<장>], game=<이름>[/tier=<n>][/t=<초>], gaze=<세계>[/page=<쪽>], map…

const Touch := preload("res://src/ui/touch.gd")
const EpicDouble := preload("res://src/dev/epic_double.gd")
const WindowSize := preload("res://src/dev/window_size.gd")
const Leftovers := preload("res://src/dev/leftovers.gd")
const Exo := preload("res://src/catalog/exo_catalog.gd")
const Say := preload("res://src/core/say.gd")
const Schema := preload("res://src/contracts/schema.gd")
const LightMail := preload("res://src/content/light_mail.gd")
const WallClock := preload("res://src/core/wall_clock.gd")
const SurfaceView := preload("res://scenes/surface/surface_view.gd")
const PlanetMap := preload("res://scenes/surface/planet_projection.gd")
const Maker := preload("res://src/content/maker.gd")
const Cards := preload("res://src/home/cards.gd")
const Postcard := preload("res://src/home/postcard.gd")
const Nicknames := preload("res://src/content/nicknames.gd")
const Own := preload("res://src/content/own_world.gd")
const Guests := preload("res://src/content/home_guests.gd")
const Things := preload("res://src/content/home_things.gd")
const NightSheet := preload("res://scenes/ui/night_sheet.gd")

var _main: Node
var _folder := ""
var _names: PackedStringArray = []
var quiet := false                        ## 손으로 해 보기(hands.gd)가 장면만 빌려 쓸 때


func setup(main: Node, argument: String) -> void:
	_main = main
	var rest := argument.trim_prefix("--shots=")
	var cut := rest.rfind(":")
	_folder = rest.substr(0, cut)
	_names = rest.substr(cut + 1).split(",")


func _ready() -> void:
	if quiet:
		return
	# 모니터가 꺼져 있으면 수직 동기가 초당 몇 장까지 느려져서, 검사할 때는 끄고 60장으로 묶는다
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 60
	WindowSize.hold(get_window())
	DirAccess.make_dir_recursive_absolute(_folder)
	await wait(0.6)
	var number := 0
	for name_: String in _names:
		number += 1
		var began := Time.get_ticks_msec()
		await _go(name_)
		if not _fold().is_empty():           # 놀던 기기를 접거나 폈다가 찍는다: --touch=phone --fold=pad
			Touch.fold(get_window(), _fold())
			await wait(0.8)
		await RenderingServer.frame_post_draw
		var image := get_viewport().get_texture().get_image()
		var file := "%s/%02d_%s.png" % [_folder, number, name_.replace("/", "_").replace("=", "-").replace("@", "-").replace(":", "-")]
		image.save_png(file)
		if not _fold().is_empty():
			Touch.fold(get_window(), "phone" if _fold() == "pad" else "pad")
			await wait(0.3)
		print("찍음 %s  (%d ms, 그리기 %d, 삼각형 %d, FPS %d, 한 장 %.1f ms, 그림 %d MB, 모형 %d MB)" % [file.get_file(), Time.get_ticks_msec() - began,
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), Engine.get_frames_per_second(),
				RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) >> 20, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED) >> 20])
		for words: String in Leftovers.find(_main):
			print("  우리말 남음: ", words.replace("\n", " / "))
		for words: String in Leftovers.spilled(_main):
			print("  ", words.replace("\n", " / "))
	get_tree().quit()


func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func press(action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	Input.parse_input_event(event)
	await get_tree().process_frame
	event = InputEventAction.new()
	event.action = action
	event.pressed = false
	Input.parse_input_event(event)
	await get_tree().process_frame


static func _fold() -> String:
	for word: String in preload("res://src/dev/args.gd").list():
		if word.begins_with("--fold="):
			return word.get_slice("=", 1)
	return ""


## 규칙을 건너뛰고 그 자리의 상태를 만든다(찍기 전용).
static func _seed() -> int:
	for word: String in preload("res://src/dev/args.gd").list():
		if word.begins_with("--seed="):
			return int(word.trim_prefix("--seed="))
	return 360


func _stage(place: String, on_ground: bool, change: Callable = Callable(), arrives: bool = false) -> void:
	SurfaceView.skips_arrival = not arrives      # 도착 장면은 arrive= 로 찍을 때만 보여 준다
	var fresh: bool = not _main._in_game
	if fresh:
		if not _main.session.save_store.pushed_out().is_empty():
			# 보관함을 가득 채운 그림 다음에도 누군가의 여행을 지우지 않고 촬영한다.
			_main.session.just_for_fun = true
			_main.session.begin(_seed(), "haru")
			_main._enter_game()
			_main._on_state_changed(_main.session.state())
		elif not _main.start_new("haru"):
			push_error("찍기용 여행을 시작하지 못했습니다. %s" % place)
			return
	if _main.sheet() != null:
		_main.close_sheet()
	var state: Dictionary = _main.session.state()
	if fresh:
		state["world_seed"] = _seed()        # 돌릴 때마다 같은 마을이 나와야 고치기 전과 견줄 수 있다
		state["colonies"] = {}
	state["ship"]["body_id"] = place
	state["ship"]["mode"] = Schema.ORBIT
	state["ship"]["destination_id"] = null
	state["ship"]["origin_id"] = null
	state["ship"]["travel_ticks_remaining"] = 0
	state["ship"]["travel_ticks_total"] = 0
	state["ship"].merge({"drift_at": 0, "way": "", "helper": null, "slow": null}, true)
	if place not in state["discovered"]:
		state["discovered"].append(place)
	if place == Maker.PLACE and state["maker"].is_empty():
		state["maker"] = Maker.blank("gaiabh1")
	if change.is_valid():
		change.call(state)
	state["first_letter"] = state["first_letter"] or Schema.left_with_letter(state)
	if not _main.session.router.restore(state):
		push_error("찍기용 상태가 올바르지 않습니다: %s" % _main.session.game.last_error)
	if on_ground:
		_main.session.dispatch({"type": "LAND", "body_id": place})


## 만든이의 행성. desk=score<점>·board·tube[번호]·stop<번호>·match<번호>·letter<번호>·heap<번호>·quiz·quizzed·paint·painted·wish·wished·card·run·seek·map
func _desk(what: String) -> void:
	var view: Node = _main.view
	var number := int(what.lstrip("abcdefghijklmnopqrstuvwxyz"))
	match what.rstrip("0123456789"):
		"score":
			_change(func(state: Dictionary) -> void:
				for key: String in ["game0", "game1", "game2", "game3", "run", "seek", "paint", "quiz"].slice(0, ceili(number / 100.0)):
					state["maker"]["marks"][key] = 3
				state["maker"]["letters"] = [0, 1, 2, 3, 4]
				state["maker"]["heaps"] = [0, 1])
		"board": view.desk.open_board()
		"ready":
			await _desk("score840")
			view.desk.open_board()
		"tube": view.desk.open_tubes(number)
		"map": _main.open_map()
		"quiz", "quizzed":
			view.desk.open_quiz()
			if what.begins_with("quizzed"):
				_main.sheet()._choose(number)
		"paint", "painted":
			view.desk.open_paint()
			for index: int in range(5 if what == "painted" else 2):
				_main.sheet().pick(Maker.PAINTS[index % 4])
				_main.sheet().paint(_main.sheet()._stars[index])
			if what == "painted":
				_main.sheet()._check()
		"wish", "wished":
			view.desk.open_wish()
			if what == "wished":
				_main.sheet().pick("place")
		"card": _main.open_planets("sol.saturn.titan", false, true)
		"run", "seek": view.desk.start(what)
		"ran":
			# 늘 가장 가까운 정거장으로 걸어 세 곳을 돈다. 별 셋을 받을 만한 빠르기인지 적는다
			view.desk.start("run")
			await wait(1.2)
			var play: Node3D = view.desk.playing
			Engine.time_scale = 4.0
			var last := 0.0
			for tick: int in range(4000):
				if play.mode.is_empty():
					break
				last = play.time
				if view.walker.goal == Vector3.INF:
					play.walk("stop")
				await get_tree().process_frame
			Engine.time_scale = 1.0
			print("마르기 전에! %.1f초, 곧장 갈 때 %.1f초, 별 %d" % [last, play.par(), play.stars_for(int(last * 10.0))])
		"stop", "match", "letter", "heap", "pin":
			var spot: Dictionary = {"stop": view.desk.stops, "match": view.desk.signs, "letter": view.desk.letters, "heap": view.desk.heaps, "pin": [view.desk.board]}[what.rstrip("0123456789")][number]
			var front: Vector3 = (spot["at"] as Transform3D) * Vector3(0, 0, -1.0)
			var flat: Vector2 = spot["flat"]
			var out := (PlanetMap.from_sphere(front) - flat).normalized()
			view.walker.put(view.desk._aside(flat, out, 15.0), -out.rotated(0.4))
	await wait(1.6)


## 저장된 여행을 count 개 만든다. 마지막 것이 하던 여행이고 나머지는 보관함에 들어간다.
func _keep(count: int, same: String = "") -> void:
	var store: RefCounted = _main.session.save_store
	store.delete_all()
	var trips := [["nabi", "sol.saturn.titan", 11, 14], ["bori", "sol.venus", 3, 7], ["dalgrak", "sol.earth.moon", 1, 2], ["haru", "sol.mercury", 4, 9]]
	for index: int in range(count):
		var trip: Array = trips[index + trips.size() - count]
		store.put_away()
		var state: Dictionary = Schema.new_state(7)
		if same in ["marks", "twins", "plain", "far"]:
			trip = ["dalgrak", "exo:WISEP J121756.91+162640.2 A b", 12, 3] if same == "far" else ["dalgrak", "sol.earth.moon", 3, 3]
			state["world_seed"] = 738271 + index
			match same:
				"marks":
					state["mark"] = ["hands", "steps", "rabbits", ""][index]
				"twins", "far":
					state["mark"] = "hands"
		state.merge({"hero": trip[0], "mail": trip[2], "first_letter": true}, true)
		state["ship"]["body_id"] = trip[1]
		state["ship"]["mode"] = Schema.ORBIT
		state["discovered"].append_array(_main.session.worlds.world_ids().filter(func(id: String) -> bool: return id != Schema.EARTH).slice(0, trip[2]))
		var bond := Schema.new_bond()
		bond["greeted"] = range(mini(trip[3], 3))
		state["bonds"][trip[1]] = bond
		var saved: Dictionary = store.save(state)
		if not saved["ok"]:
			push_error("찍기용 저장이 올바르지 않습니다: %s" % saved["message"])


## 보관함에 꺼낼 수 없는 것을 더 넣는다.
func _add_kept(kinds: PackedStringArray) -> void:
	var store: RefCounted = _main.session.save_store
	for kind: String in kinds:
		var file := FileAccess.open(store.shelf_path(store.shelf().size() + 3), FileAccess.WRITE)
		if kind == "broken":
			file.store_string("{ 망가진 저장")
		else:
			var state: Dictionary = Schema.new_state(9)
			state.merge({"hero": "kkomul", "mail": 12, "first_letter": true}, true)
			state["ship"].merge({"body_id": "sol.neptune", "mode": Schema.ORBIT}, true)
			state["discovered"].append_array(_main.session.worlds.world_ids().filter(func(id: String) -> bool: return id != Schema.EARTH).slice(0, 12))
			file.store_string(JSON.stringify(state))
		file.close()


## 지금 상태를 고쳐 그대로 이어 간다.
func _change(change: Callable) -> void:
	var state: Dictionary = _main.session.router.snapshot()
	change.call(state)
	state["first_letter"] = state["first_letter"] or Schema.left_with_letter(state)
	if not _main.session.router.restore(state):
		push_error("찍기용 상태가 올바르지 않습니다: %s" % _main.session.game.last_error)


func _known(place: String) -> bool:
	if _main.session.catalog.has_body(place):
		return true
	push_error("찍기용 별의 주소가 없습니다. %s" % place)
	return false


func _go(name_: String) -> void:
	_main.link.leave()
	if _main.trip != null:
		_main._end_trip("")          # 별자리 길을 날고 있으면 땅으로 돌아온 다음 찍는다
	var parts := name_.split("/")
	for index: int in range(parts.size()):
		# 외계행성은 exo~Kepler-186_f 처럼 적는다(쌍점과 빈칸 대신).
		if "exo~" in parts[index]:
			var ends := parts[index].split("exo~")
			var tail := ends[1].split("@")
			parts[index] = ends[0] + Exo.id_of(tail[0].replace("_", " ")) + ("@" + tail[1] if tail.size() > 1 else "")
	var head := parts[0]
	var value := head.get_slice("=", 1) if "=" in head else ""
	var seconds := 4.4
	if "@" in value:
		seconds = float(value.get_slice("@", 1))
		value = value.get_slice("@", 0)
	if head.get_slice("=", 0) in ["gaze", "w", "arrive", "friends"] and not _known(value):
		return
	match head.get_slice("=", 0):
		"title":
			# title=1 은 하던 여행이 있는 첫 화면, title=4 는 보관함까지 찬 첫 화면
			# 뒤에 +broken 은 망가진 파일 하나, +full 은 체험판이 열지 못하는 정식 게임의 여행 하나를 더 넣는다
			# title=4/marks 는 가족이 다른 그림을 고른 경우, twins 는 다 같은 그림, plain 은 모두 미룬 경우다.
			# title=4/far 는 자료에서 이름이 가장 긴 외계행성에 가 본 가족의 여행이다.
			_keep(int(value.get_slice("+", 0)), parts[1] if parts.size() > 1 else "")
			_add_kept(value.split("+").slice(1))
			_main.show_title()
			# title=4/far/recover 는 주소가 망가진 저장과 하던 여행의 정상 예비 저장.
			if "recover" in parts:
				var store: RefCounted = _main.session.save_store
				var trip: Dictionary = store.current()
				if trip.is_empty() or not store.save(trip)["ok"]:
					push_error("찍기용 예비 저장을 만들지 못했습니다.")
					return
				trip["ship"]["body_id"] = "sol.moon"
				var broken := FileAccess.open(store.path, FileAccess.WRITE)
				if broken == null:
					push_error("찍기용 원본을 열지 못했습니다.")
					return
				broken.store_string(JSON.stringify(trip))
				broken.close()
				_main.continue_game()
			await wait(1.6)
		"kept", "leaving":
			# 지난 여행이 든 보관함, 새로 떠나기 앞에서 묻는 종이. 앞에 title=4 를 두면 가득 찬 모습
			_main.show_title()
			await wait(0.6)
			if head.begins_with("kept"):
				_main.open_sheet(_main.view.KeptSheet.new().setup_shelf(_main))
			else:
				_main.view._start_pick()
				await wait(0.8)
				_main.view._depart()
			await wait(1.2)
		"tongues":
			_main.show_title()
			await wait(0.8)
			_main.open_tongues()
			await wait(0.8)
		"opening":
			# opening=12.5 는 그때의 모습, opening=0-41 은 그동안을 통째로. 끝(38초)을 넘기면 첫 화면으로 이어지는 모습까지 찍는다
			# opening=12.5/calm 은 '움직임 줄이기'를 켜고 본다
			if "calm" in parts:
				preload("res://src/ui/settings.gd").set_value("calm", true)
			var ends := value.split("-")
			var goal := float(ends[-1])
			_main.show_opening()
			await wait(0.2)
			_main.view.jump(float(ends[0]) if ends.size() > 1 else maxf(goal - 1.4, 0.0))
			while _main.view.has_method("at") and _main.view.at() < minf(goal, 37.9):
				await wait(0.02)
			await wait(maxf(goal - 37.9, 0.0))
		"inks":
			# 결과 폴더 곁의 inks/ 에 넣어 둔 셰이더를 하나씩 공에 입혀 본다. 기기의 그래픽 드라이버가 어느 셰이더를 옮기지 못하는지 찾을 때 쓴다
			await _try_inks(_folder.get_base_dir().path_join("inks"))
		"pick":
			_main.show_title()
			await wait(0.6)
			_main.view._start_pick()
			await wait(0.3)
			_main.view._choose(int(value) if not value.is_empty() else 0)
			await wait(1.8)
		"settings":
			_main.open_pause()
			await wait(0.6)
		"tonight":
			await _tonight(value, parts)
		"light":
			# 여기부터는 가볍게 그리기로 찍는다. light=0 이면 되돌린다.
			preload("res://src/ui/settings.gd").preview_light(value != "0")
			await wait(0.3)
		"hole":
			# 블랙홀에 끌려가는 길. hole=<걸음>@<초> 이면 그만큼 다가간 다음 초만큼 기다려 찍는다
			_stage(parts[1] if parts.size() > 1 else "gaiabh1", false)
			await wait(1.6)
			for step: int in range(int(value)):
				_main.view.go_stop(-1)
				await wait(1.3 if step < int(value) - 1 else seconds)
		"w", "arrive":
			_stage(value, true, Callable(), head.begins_with("arrive"))
			await wait(seconds)
			for index: int in range(1, parts.size()):
				await _act(parts[index])
		"letter", "album":
			_stage("sol.earth.moon", true, func(state: Dictionary) -> void:
				var ids: Array = _main.session.letters.ids()
				state["letters"]["received"] = ids.slice(0, 40)
				state["letters"]["read"] = ids.slice(0, 33)
				state["letters"]["right"] = ids.slice(0, 26)
			)
			await wait(0.8)
			if head.begins_with("letter"):
				_main.open_letter(value if not value.is_empty() else "bigbang", true)
			else:
				_main.open_album(value)
			await wait(0.8)
		"game":
			await _game(value, parts)
		"gaze":
			await _gaze(value, parts)
		"map":
			await _map(value, parts)
		"indoor":
			await _indoor(value, parts)
		"mine":
			await _mine(value, parts)
		"planets":
			await _rack(value, parts)
		"card":
			_main.open_card(Exo.id_of(value.trim_prefix("exo ")) if value.begins_with("exo ") else value, parts.size() < 2 or parts[1] != "read")
			await wait(1.0)
		"trips":
			_stage("sol.earth", true, func(state: Dictionary) -> void:
				state["trips"] = {"dipper": {"best": 3}, "orion": {"best": 2}, "lyra": {"best": 1}}
			)
			await wait(0.8)
			_main.open_trips(value)
			await wait(0.8)
		"trip":
			await _trip(value, parts)
		"together":
			if value == "steam" and not _main.steam.awake():
				_main.wake_steam(StandIn.new())
			if (value in ["net", "ranks"] or "net" in parts) and not _main.net.awake():
				_main.wake_net(EpicDouble.Epic.new().setup(EpicDouble.sample("empty" in parts), "me"))
			for part: String in parts:
				if part.begins_with("badge="):
					_wear(int(part.get_slice("=", 1)))
				elif part in ["mail", "duel", "race", "game"]:
					preload("res://scenes/together/together_sheet.gd")._mode = part
				elif part.begins_with("land="):
					preload("res://src/ui/settings.gd").set_value("land", part.get_slice("=", 1))
			if value == "ranks" and "none" not in parts:
				preload("res://src/ui/records.gd").keep("jump", 2874)
				preload("res://src/ui/records.gd").keep("boxes", 23)
			_main.show_title()
			await wait(0.8)
			_main.open_together(value if not value.is_empty() else "here")
			await wait(1.0)
			if value == "ranks":
				var page: Node = _main.find_children("*", "VBoxContainer", true, false).filter(func(one: Node) -> bool: return one.has_method("fetch"))[0]
				if "sent" in parts:
					page.call("_send")
					await wait(1.2)
				if "ours" in parts:
					page.call("_choose_scope", false)
				if "boxes" in parts:
					page.call("_choose_board", "boxes")
					await wait(1.0)
			if value == "net" and "typed" in parts:
				var boxes: Array = _main.find_children("*", "LineEdit", true, false)
				(boxes[0] as LineEdit).get_parent().call("write_down", "4827 10")
				(boxes[0] as LineEdit).grab_focus()
			if "keys" in parts:         # 휴대폰의 글자판이 올라왔을 때
				var fields := _main.find_children("*", "LineEdit", true, false)
				(fields[0] as LineEdit).grab_focus()
				preload("res://src/ui/touch.gd").played_keys = 0.55
				await wait(0.4)
		"names":
			_wear(int(value) if not value.is_empty() else -1)
			_main.show_title()
			await wait(0.8)
			_main.open_names("haru", _main.close_sheet)
			await wait(1.0)
			for part: String in parts:
				if part == "spin":
					_main.sheet()._shuffle()
					await wait(0.12)
		"lands":
			_main.show_title()
			await wait(0.8)
			var lands: Control = preload("res://scenes/together/land_sheet.gd").new()
			lands.setup_lands(value if not value.is_empty() else "KR", func(_code: String) -> void: pass, _main.close_sheet)
			_main.open_sheet(lands)
			for part: String in parts:
				if part.begins_with("at="):
					lands.show_continent(int(part.get_slice("=", 1)))
			await wait(1.0)
		"lobby":
			# 방에 친구 둘이 들어온 모습. 연결은 이 컴퓨터 안에서만 연다
			_main.show_title()
			await wait(0.4)
			_open_lobby()
			if not value.is_empty():
				_main.link.kind = "net" if value.begins_with("net") else "steam"
				_main.net.number = "48271093"
				_main.link.crew = {0: "haru"} if value.ends_with("alone") else _main.link.crew
			if "badges" in parts:
				_main.link.badges = {0: 1801, 1: 512, 2: 1016}
			for part: String in parts:
				if part in ["trip", "mail", "duel", "race", "game"]:
					preload("res://scenes/together/room_sheet.gd")._mode = part
			_main.open_room()
			await wait(1.4)
		"friends":
			await _friends(value, parts)
		"room", "race":
			await _room(head.get_slice("=", 0), value, parts)
		"duel":
			await _duel(value, parts)
		_:
			push_error("찍기용 장면을 찾지 못했습니다. %s" % head)


## room=<놀이>[/seed=<세계>][/pad=<게임패드>][/t=<초>][/result]  둘이 하는 놀이.  race=<판 수>[/at=<왼쪽 칸>+<오른쪽 칸>][/cards][/open][/over]
func _room(kind: String, value: String, parts: PackedStringArray) -> void:
	_main.show_title()
	await wait(0.4)
	var heroes: Array = ["haru", "kkomul"]
	var options := {"heroes": heroes, "seed": 11}
	if kind == "race":
		options["rounds"] = int(value)
	else:
		options["game"] = value
	# room=pairmail/seed=360/t=34.2 처럼 겹침을 잰 판과 같은 땅·같은 편지로 들어간다.
	for word: String in parts:
		if word.begins_with("seed="):
			options["seed"] = int(word.get_slice("=", 1))
			options["test_world"] = options["seed"]
	_main.enter_room(options)
	await wait(2.6)
	var sheet: Control = _main.sheet()
	for index: int in range(1, parts.size()):
		var given := parts[index].get_slice("=", 1)
		match parts[index].get_slice("=", 0):
			"team":
				sheet.set_team(true)
				await wait(0.5)
			"t":
				sheet.auto = true
				sheet.start_play()
				await wait(float(given) + 0.9)
			"pad":                    # 게임패드를 잡은 것처럼. /pad=5, 둘이면 /pad=5/pad=6
				var press := InputEventJoypadButton.new()
				press.device = int(given)
				press.button_index = JOY_BUTTON_LEFT_SHOULDER
				press.pressed = true
				Input.parse_input_event(press)
				await wait(0.8)
			"hold":
				sheet.auto = false
				sheet.start_play()
				await wait(float(given) + 0.9)
			"result":
				if sheet.phase == "intro":
					sheet.start_play()
					await wait(1.2)
				sheet.finish_duo(1, true)
				await wait(3.0)
			"at":
				_main.view.race.at = [int(given.get_slice("+", 0)), int(given.get_slice("+", 1))]
				_main.view.race.played = 2
				sheet._board.place(_main.view.race.at)
				for who: int in range(2):
					sheet._tell_face(sheet._faces[who], who)
				sheet._ask_next()
				await wait(0.6)
			"cards":
				sheet.settle(0)
				await wait(4.6)
			"open":
				sheet._pick(1)
				await wait(1.2)
			"over":
				sheet._finish()
				await wait(1.0)


## duel=<행성 수>[/wheel[/arrive][/spin][/dare=<깃발>][/yes][/no][/skip]][/run=<점수>][/turn][/flag][/over]  한 컴퓨터에서 번갈아 하는 행성 깃발 대결
func _duel(value: String, parts: PackedStringArray) -> void:
	_main.show_title()
	await wait(0.4)
	_main.start_duel({"planets": int(value), "seats": [0, 1], "heroes": ["haru", "kkomul"], "seed": 8, "wheel": "wheel" in parts})
	await wait(1.6)
	var run: Node = _main.duel
	for index: int in range(1, parts.size()):
		var given := parts[index].get_slice("=", 1)
		match parts[index].get_slice("=", 0):
			"arrive":
				_main.sheet()._arrive()
				await wait(0.8)
			"spin":
				_main.sheet()._wheel.spin()
				await wait(4.0)
			"dare":
				run.choose("dare", int(given), run.rules.asker)
				await wait(0.6)
			"yes", "no":
				run.choose("answer", 1 if parts[index] == "yes" else 0, run.rules.waiting()[0])
				await wait(0.6)
			"skip":
				run.choose("skip", 0, run.rules.asker)
				await wait(0.6)
			"run":
				run.set_out()
				await wait(5.0)
				run.rules.tell(run.me, int(given))
				await wait(0.8)
			"turn":
				run.left = 0.0
				await wait(1.4)
			"flag":
				run.rules.spent[0] = 91.0
				run.rules.tell(0, 64)
				run.rules.tell(1, 42)
				run._turn = 1
				run._end_turn()
				await wait(1.4)
			"over":
				run.rules.at = run.rules.places.size() - 1
				run.rules.flags[1].append(run.rules.places[0])
				run.rules.score[1] += 1
				run.rules.told.append({"place": run.rules.places[0], "who": [1], "got": 1})
				run.rules.tell(1, 61)
				run._turn = 1
				run._end_turn()
				await wait(1.4)


func _wear(badge: int) -> void:
	preload("res://src/ui/settings.gd").set_value("badge", badge)
	_main.link.badge = badge


## 스팀이 없는 컴퓨터에서 스팀 화면을 찍을 때 끼워 넣는 것
class StandIn:
	signal lobby_created(result: int, lobby: int)
	signal lobby_joined(lobby: int, permissions: int, locked: bool, response: int)
	signal join_requested(lobby: int, friend: int)


func _open_lobby() -> void:
	_main.link.leave()
	_main.link.port = 48000 + OS.get_process_id() % 8000          # 여러 창에서 나란히 찍어도 문이 겹치지 않게
	_main.link.host("haru", "127.0.0.1")
	_main.link.crew = {0: "haru", 1: "bori", 2: "kkomul"}
	_main.link.crew_changed.emit()


## friends=<세계>[/slip][/walk][/dance]  친구 둘과 한 행성에 선 모습. /land[/seat1|seat2|seat3][/above]로 네 자리에서 본다.
func _friends(place: String, parts: PackedStringArray) -> void:
	_stage(place, true)
	await wait(3.0)
	_open_lobby()
	if "land" in parts:
		_main.link.crew[3] = "nabi"
	_main.link.begin("trip")
	await wait(0.6)
	var walker: Node3D = _main.view.walker
	if "land" in parts:
		# 네트워크상의 역할은 바꾸지 않고, 내 자리와 한 친구의 자리만 맞바꾼다.
		var mine := 0
		for other: int in [1, 2, 3]:
			if "seat%d" % other in parts:
				mine = other
		for who: int in [1, 2, 3, 0]:
			var seat := mine if who == 0 else (0 if who == mine else who)
			_main.view._face_someone(SurfaceView.STAND[seat])
			if who != 0:
				_main.link._seen(who, place, {"way": walker.normal, "heading": walker.heading, "speed": 0.0, "up": 0.0, "doing": 0})
		if "above" in parts:
			walker.tilt = 1.18
		await wait(1.2)
		return
	var ahead: Vector2 = walker.flat() + walker.flat().normalized() * 15.0
	for step: int in range(2 if "walk" in parts else 1):
		for who: int in [1, 2]:
			var flat := ahead + Vector2(-7.0 if who == 1 else 8.0, step * 1.0 + who * 1.5)
			_main.link._seen(who, place, {"way": PlanetMap.normal_at(flat.x, flat.y), "heading": -PlanetMap.normal_at(flat.x, flat.y).cross(walker.basis.x).normalized(), "speed": 0.0, "up": 0.0, "doing": 0})
		await wait(0.4)
	_main.link.carded.emit(1, 0)
	await wait(0.3)
	_main.link.carded.emit(2, 4)
	if "slip" in parts:
		_main.link.called.emit(1, {"game": "starroad", "place": place, "index": 0, "tier": 0, "easy": false, "seed": 3})
	if "dance" in parts:
		_main.view.toggle_dance()
		await wait(0.5)
		_main.link.moved.emit(1, 1, 1)
		_main.link.moved.emit(2, 4, 2)
		await wait(2.0)
	await wait(1.0)


## trip=<별자리>[/at=<몇 번째 별+구간 0~1>][/side][/home][/post][/menu]
func _trip(id: String, parts: PackedStringArray) -> void:
	_stage("sol.earth", true)
	await wait(0.6)
	_main._begin_trip(id)
	await wait(0.3)
	var sheet: Control = _main.sheet()
	var stage: Node3D = _main.trip
	stage.auto = true
	for index: int in range(1, parts.size()):
		var value := parts[index].get_slice("=", 1)
		match parts[index].get_slice("=", 0):
			"at":
				stage.jump(int(value.get_slice("+", 0)), float(value.get_slice("+", 1)) if "+" in value else 0.0)
				await wait(0.5)
			"side", "home", "post":
				if stage.mode == "fly":
					stage.jump(stage.order.size() - 1, 0.99)
					await wait(1.2)
				if parts[index] != "side":
					sheet._go_home()
				if parts[index] == "post":
					stage.dust_caught = int(stage.dust_total() * 0.6)
					sheet._post()
				await wait(4.2)
			"menu":
				sheet.close()
				await wait(0.6)
			"wait":
				await wait(float(value))


func _act(word: String) -> void:
	var view: Node = _main.view
	var value := word.get_slice("=", 1)
	match word.get_slice("=", 0):
		"lift":
			# 떠나는 장면의 몇 초째
			view.depart(func() -> void: pass)
			await wait(float(value))
		"walk":
			var walker: Node3D = view.walker
			var flat: Vector2 = walker.flat()
			var way: Vector2 = flat.normalized()
			var there := way * float(value)
			walker.put(there, way)
			await wait(1.2)
		"at":
			var angle := deg_to_rad(float(value.get_slice("+", 0)))
			var spot := Vector2(sin(angle), -cos(angle)) * float(value.get_slice("+", 1))
			view.walker.put(spot, spot.normalized() if value.get_slice_count("+") < 3 else spot.normalized().rotated(deg_to_rad(float(value.get_slice("+", 2)))))
			await wait(1.2)
		"hill":
			# 그 갈래의 산(hill=<갈래>[+<꼭대기에서 떨어진 m>]) 위에 선다
			# 번호로 고르면 산 앞, hill=번호+top 이면 꼭대기
			var kind := value.get_slice("+", 0)
			if kind.is_valid_int():
				var index := int(kind)
				if index < 0 or index >= view.world.scenery.hills.size():
					push_error("찍기용 산 번호를 찾지 못했습니다. %s" % value)
					return
				var given: Dictionary = view.world.scenery.hills[index]
				var way: Vector2 = given["flat"].normalized()
				view.walker.put(given["flat"] - way * (0.0 if value.ends_with("+top") else float(given["radius"]) + 24.0), way)
				await wait(1.2)
				return
			for hill: Dictionary in view.world.scenery.hills:
				if hill["kind"] == kind:
					var peak := PlanetMap.from_sphere((hill["way"] as Vector3) * PlanetMap.radius)
					var back := float(value.get_slice("+", 1)) if "+" in value else 0.0
					view.walker.put(peak + peak.normalized() * back, -peak.normalized())
					await wait(1.2)
					return
			push_error("찍기용 산을 찾지 못했습니다. %s" % value)
		"prop":
			# 그 모형(prop=<이름>[+<몇 번째>[+<떨어진 m>]]) 곁에 선다
			var wanted := value.get_slice("+", 0)
			var which := int(value.get_slice("+", 1)) if value.get_slice_count("+") > 1 else 0
			var away := float(value.get_slice("+", 2)) if value.get_slice_count("+") > 2 else 0.0
			var meshes: Array = preload("res://scenes/common/clay.gd").bundle(wanted).get("parts", {}).values()
			for item: Dictionary in view.world._props:
				if item["refs"].is_empty() or (item["refs"][0][0] as MultiMesh).mesh not in meshes or (item["flat"] as Vector2).length() > 150.0:
					continue
				which -= 1
				if which < 0:
					var spot: Vector2 = item["flat"]
					view.walker.put(spot - spot.normalized() * away, spot.normalized())
					await wait(1.2)
					return
			push_error("찍기용 물건을 찾지 못했습니다. %s" % value)
		"close":
			await _close_to(int(value))
			view = _main.view
		"zoom":
			view.walker.reach = float(value)
			view.walker.tilt = 0.5
			await wait(1.6)
		"tilt":
			view.walker.tilt = float(value)
			await wait(1.0)
		"visit":
			# talk 와 달리 자리를 옮기지 않고, 이웃 이름표를 눌렀을 때처럼 걸어간다.
			var index := int(value)
			view._walk_to_person(index)
			for step: int in range(100):
				if view._talking == index or view.walker.goal == Vector3.INF:
					break
				await wait(0.2)
			await wait(2.6)
			var flat: Vector2 = view.walker.flat()
			print("만남 %s %d  대화 %s  물 %s  다리 %.2f m" % [view._place, index, view._talking == index, view.world.is_wet(flat), view.world.scenery.off_bridge(flat)])
		"wade":
			# 이웃 곁의 냇물에 서서 말을 건다(wade=<번호>). wade=<번호>+in 은 말을 걸기 전, 물에 선 모습
			var index := int(value.get_slice("+", 0))
			var way: Vector3 = view.folk.way_of(index)
			var side: Vector3 = view.walker.tangent(Vector3.RIGHT, way)
			for turn: int in range(24):
				var flat := PlanetMap.from_sphere((way + side.rotated(way, TAU * turn / 24.0) * 7.0 / PlanetMap.radius).normalized())
				if view.world.stream_at(flat).is_empty() or view.world.scenery.off_bridge(flat) < 1.5:
					continue
				view.walker.put(flat, view.folk.people[index]["flat"] - flat)
				await wait(1.2)
				if not value.ends_with("+in"):
					await press("u360_use")
					await wait(3.2)
				print("물에서 말 걸기 %s %d  대화 %s  물 %s" % [view._place, index, view._talking == index, view.world.is_wet(view.walker.flat())])
				return
			push_error("찍기용 이웃 곁에 냇물이 없습니다. %s" % value)
		"talk":
			var index := int(value)
			var person: Dictionary = view.folk.people[index]
			var flat: Vector2 = person["flat"]
			view.walker.put(flat - flat.normalized() * 8.5, flat.normalized())
			await wait(0.7)
			view.talk_to(index)
			await wait(2.6)
		"reads":
			# 이야기하던 이웃이 봉투를 받아 펼쳐 읽는다(reads=<초>). offers 는 답장을 내민 모습
			view._letter.give(view.walker.hero, view.folk.people[view._talking]["node"], true)
			await wait(float(value))
		"offers":
			view._letter.offer(view.folk.people[view._talking]["node"])
			await wait(maxf(0.6, float(value)))
		"press":
			var sheet: Control = _main.sheet()
			var under: Node = sheet if sheet != null else _main._view_ui
			var buttons: Array = under.find_children("*", "BaseButton", true, false).filter(func(button: BaseButton) -> bool:
				return button.is_visible_in_tree() and not button.disabled and (value in str(button.get("text")) or Say.t(value) in str(button.get("text"))))
			if buttons.is_empty() or value.is_empty():
				push_error("찍기용 단추를 찾지 못했습니다. %s" % value)
				return
			buttons[0].pressed.emit()
			await wait(1.0)
		"wait":
			await wait(float(value))
		"won":
			# 이곳의 놀이를 별 셋으로 마치고 마을로 돌아온 지 몇 초째
			view.play_game(0)
			await wait(0.6)
			_main.sheet().finished.emit(3)
			await wait(float(value))
		"shut":
			# 펼친 종이를 접는다
			_main.close_sheet()
			await wait(0.1)
		"post":
			# 이곳으로 온 편지를 전한다. post=read 편지, post=reply 답장
			var here: String = _main.session.state()["ship"]["body_id"]
			var number := 0
			while number < _main.session.worlds.delivery_count() and _main.session.worlds.delivery(number)["to"] != here:
				number += 1
			_change(func(state: Dictionary) -> void:
				var bond := Schema.new_bond()
				bond["greeted"] = range(_main.session.balance.folk_count(here))
				state["bonds"][here] = bond
				state["mail"] = number)
			await wait(0.3)
			await _act("talk=%d" % view.folk.find(_main.session.worlds.delivery(number)["to_name"]))
			await _act("press=편지 건네기")
			if value == "reply":
				await _act("press=답장 받기")
			await wait(1.6)
		"met":
			# 이곳 이웃들과 이미 인사한 사이로 만든다. met=draw 처럼 주면 첫인사가 그 몸짓이었던 것으로 적는다
			# met=old 는 첫인사를 적어 두기 전의 저장. 0번 이웃만 만났다.
			_change(func(state: Dictionary) -> void:
				var here: String = state["ship"]["body_id"]
				var bond := Schema.new_bond()
				if value == "old":
					bond["greeted"] = [0]
					state["bonds"][here] = bond
					return
				bond["greeted"] = range(_main.session.balance.folk_count(here))
				bond["plays"] = 1
				if not value.is_empty() and value != "met":
					bond["hello"] = {"kind": value, "who": 0}
				state["bonds"][here] = bond)
		"hear":
			# 번역기를 끄고 듣기. hear=<이미 들은 마디 0..4>[+listen|+wrong|+right|+reply]  0번 이웃에게 말을 건다
			var parts := value.split("+")
			var heard := int(parts[0])
			_change(func(state: Dictionary) -> void:
				var here: String = state["ship"]["body_id"]
				var bond := Schema.new_bond()
				bond["greeted"] = range(_main.session.balance.folk_count(here))
				bond["points"] = 95
				bond["plays"] = 1
				bond["heard"] = heard
				state["bonds"][here] = bond)
			await _act("talk=0")
			if parts.size() < 2:
				return
			await _act("press=번역기 끄고 듣기")
			await wait(1.2)
			if parts[1] == "listen":
				return
			var line: Array = preload("res://src/content/hearing.gd").lines(_main.session.state()["ship"]["body_id"])[heard]
			for one: Node in _main.sheet().find_children("*", "Button", true, false):
				if one.has_meta("meaning") and (one.get_meta("meaning") == line[1]) == (parts[1] != "wrong"):
					one.pressed.emit()
					break
			await wait(3.4 if parts[1] == "wrong" else 1.4)
			if parts[1] == "reply":
				await press("ui_accept")
				await wait(1.6)
		"mark":
			# 서윤의 봉투에 그린 그림. mark=hands 처럼 준다. mark=none 이면 비워 둔다
			_change(func(state: Dictionary) -> void: state["mark"] = "" if value == "none" else value)
		"mail":
			# 전한 편지의 수
			_change(func(state: Dictionary) -> void: state["mail"] = int(value))
		"lost":
			# 주소가 지워진 편지를 들고 있는 여행. lost=<편지>+<엉뚱한 곳에 보여 준 수>+<주인을 찾은 수>+<분류대에 꽂은 수>
			# lost=l06 처럼 수를 생략하면 모두 0이다. 구분자가 없으면 get_slice 는 l06을 그대로 돌려준다.
			var parts := value.split("+")
			var held := parts[0]
			var asked := int(parts[1]) if parts.size() > 1 else 0
			var done := int(parts[2]) if parts.size() > 2 else 0
			var shelf := int(parts[3]) if parts.size() > 3 else 0
			var all: Array = preload("res://src/content/lost_mail.gd").all()
			if not all.any(func(letter: Dictionary) -> bool: return letter["id"] == held):
				push_error("찍기용 편지를 찾지 못했습니다. %s" % held)
				return
			_change(func(state: Dictionary) -> void:
				var worlds: RefCounted = _main.session.worlds
				for place: String in worlds.world_ids():
					var bond := Schema.new_bond()
					bond["greeted"] = range(mini(3, _main.session.balance.folk_count(place)))
					bond["points"] = 60
					state["bonds"][place] = bond
					if place not in state["discovered"]:
						state["discovered"].append(place)
				var others: Array = worlds.world_ids().filter(func(place: String) -> bool: return place not in [Schema.EARTH, state["ship"]["body_id"]] and all.all(func(letter: Dictionary) -> bool: return letter["id"] != held or letter["to"] != place))
				# 엉뚱하게 보여 준 첫 곳은 받는 이와 닮은 마을로
				var twin: String = all.filter(func(letter: Dictionary) -> bool: return letter["id"] == held)[0].get("alike", {}).get("place", "")
				if not twin.is_empty() and twin != state["ship"]["body_id"]:
					others.erase(twin)
					others.push_front(twin)
				state["mail"] = 8
				state["slips"] = ["neighbour", "lost"]
				state["lost"] = {"held": held, "asked": {held: others.slice(0, asked)} if asked > 0 else {}, "spent": 14,
						"done": all.map(func(letter: Dictionary) -> String: return letter["id"]).filter(func(id: String) -> bool: return id != held).slice(0, done),
						"shelf": shelf})
			if view.has_method("_find_use") and view._rack != null:
				view._rack.fill(_main.session.state(), _main.session.worlds.world_ids())
			await wait(0.4)
		"lostpage":
			# 지워진 편지의 종이. lostpage=<쪽>+<견주어 볼 곳>
			_main.open_lost(value.get_slice("+", 0))
			if value.contains("+"):
				await wait(0.3)
				_main.sheet()._compare(value.get_slice("+", 1))
			await wait(1.0)
		"beam":
			# 빛 우체통. beam=list | beam=few | beam=offer | beam=card+<곳> | beam=write+<곳>[+우표 셋] | beam=way+<곳>+<지나간 만큼 0~1>[+keep] | beam=reply+<곳>+<우표 셋>
			var parts := value.split("+")
			var where := parts[1] if parts.size() > 1 else ""
			var now := WallClock.now()
			_change(func(state: Dictionary) -> void:
				for place: String in LightMail.PLACES.slice(0, 4 if parts[0] == "few" else 13):
					var bond := Schema.new_bond()
					bond["greeted"] = [0]
					state["bonds"][place] = bond
				state["mail"] = 2
				state["slips"] = [] if parts[0] == "offer" else ["neighbour", "lost", "light"]
				var made := func(stamps: Array, sent: int, back: int, read: bool) -> Dictionary: return {"stamps": stamps, "who": 0, "sent": sent, "back": back, "read": read, "trips": 1 if read else 0}
				state["light"] = {}
				if parts[0] == "list":
					state["light"] = {"sol.earth.moon": made.call(["hum", "umbrella", "dance"], now - 90, now - 87, true), "sol.mars": made.call(["love", "scope", "kite"], now - 300, now + 620, false),
							"sol.venus": made.call(["love", "scope", "kite"], now - 900, now - 200, false), "sol.jupiter": made.call(["love", "scope", "kite"], now - 900, now + 4000, false),
							"proxima.b": made.call(["love", "scope", "kite"], now - 900, now + 268000000, false), "sol.pluto": made.call(["love", "scope", "kite"], now - 90000, now - 20, false)}
				elif parts[0] == "way":
					var trip: float = _main.session.bond.light_trip(where, now)
					state["light"][where] = made.call(["hum", "sprout", "hug"], now - int(trip * float(parts[2])), now + int(trip * (1.0 - float(parts[2]))), false)
				elif parts[0] == "reply":
					state["light"][where] = made.call(Array(parts.slice(2, 5)), now - 900, now - 1, false))
			match parts[0]:
				"offer":
					await wait(7.4)
				"card":
					_main.open_card(where)
				_:
					_main.open_light(where)
					for index: int in range(2, parts.size() if parts[0] == "write" else 2):
						_main.sheet()._choose(index - 2, parts[index])
					if parts[-1] == "keep":
						if not OS.has_feature("android"):          # 가상 휴대폰에서는 진짜 사진 폴더에 들어가는지 본다
							preload("res://scenes/ui/light_sheet.gd").folder = _folder.get_base_dir()
						await _main.sheet()._keep()
			await wait(1.0)
		"rack":
			# 지구의 분류대 앞. rack=put 이면 찾은 봉투를 꽂는다
			var spot: Vector2 = view.world.rack
			view.walker.put(spot - spot.normalized() * (7.0 if value == "put" else 17.0), spot.normalized())
			await wait(1.0)
			if value == "put":
				view.open_rack()
				await wait(1.9)
		"offer":
			# 국장님이 지워진 편지를 처음 맡기는 쪽지
			_change(func(state: Dictionary) -> void:
				state["slips"] = []
				state["lost"] = Schema.new_lost())
			await wait(7.4)
		"envelope":
			_main.open_envelope()
			await wait(1.0)
		"homecoming", "demoend":
			# 봉투가 돌아간 날(demoend 는 체험판의 끝. DEMO=1 로 띄운다). 몇 번째 장면까지 빨리 넘긴 다음 1.6초를 기다린다
			if word.begins_with("demoend"):
				_main.open_demo_end()
			else:
				_main.open_homecoming()
			for _beat: int in range(int(value)):
				await wait(0.05)
				_main.sheet().hurry()
			await wait(1.6)
		"key":
			# 글쇠를 누른 것처럼. key=album 이면 우표첩(B)
			await press("u360_" + value)
		"calm":
			# 움직임 줄이기. calm=1 켜기, calm=0 끄기(설정 파일에 남으므로 끝에 꺼 둔다)
			preload("res://src/ui/settings.gd").set_value("calm", value == "1")
		"short":
			# 편지를 전하러 가는데 연료가 모자란 때. short=<한 일 수>  0 아무것도, 1 놀이 한 판, 2 놀이와 다른 이웃과의 인사
			_change(func(state: Dictionary) -> void:
				var bond := Schema.new_bond()
				bond.merge({"greeted": [0, 1] if value == "2" else [0], "plays": mini(int(value), 1), "best": mini(int(value), 1)}, true)
				state["bonds"][state["ship"]["body_id"]] = bond
				state["mail"] = 2 if state["ship"]["body_id"] == "sol.mars" else 1
				state["ship"]["fuel"] = 3)
			await wait(1.0)
		"slip":
			# 같은 놀이만 되풀이한 사람에게 온 국장님의 쪽지. slip=look 이면 '이웃 찾아보기'까지 누른다. short=1 다음에 쓴다
			_change(func(state: Dictionary) -> void:
				state["bonds"][state["ship"]["body_id"]]["plays"] = 2
				state["ship"]["fuel"] = 0
				state["slips"] = [])
			view._finish_game(1, 0)             # 세 번째 판을 별 하나로 마쳤다
			await wait(4.4)
			if value == "look":
				_main.sheet().looks.emit()
				await wait(1.4)
		"map":
			_main.open_map()
			await wait(2.4)
		"tongue":
			_main.open_tongue(value)
			await wait(0.8)
		"river":
			# 강가에 서서 강을 비스듬히 바라본다. river=번호+강길의 어디쯤(%)
			var stream: Dictionary = view.world.scenery.streams[mini(int(value.get_slice("+", 0)), view.world.scenery.streams.size() - 1)]
			var flats: PackedVector2Array = stream["flats"]
			var index := clampi(int(flats.size() * float(value.get_slice("+", 1)) * 0.01), 1, flats.size() - 2)
			var along := (flats[index + 1] - flats[index]).normalized()
			var off := along.orthogonal() * (float(stream["wide"]) * 0.5 + 9.0)
			if (flats[index] + off).length() > (flats[index] - off).length():
				off = -off
			view.walker.put(flats[index] + off, (along - off.normalized() * 0.55).normalized())
			await wait(1.2)
		"bridge":
			var bridge: Dictionary = view.world.scenery.bridges[mini(int(value), view.world.scenery.bridges.size() - 1)]
			view.walker.put(bridge["flat"] - bridge["way"].rotated(0.35) * 24.0, bridge["way"])
			await wait(1.2)
		"step":
			# 앞으로 몇 초 걷는다
			Input.action_press("u360_forward")
			await wait(float(value))
			Input.action_release("u360_forward")
		"near":
			var person: Dictionary = view.folk.people[int(value)]
			var flat: Vector2 = person["flat"]
			view.walker.put(flat - flat.normalized() * 24.0, flat.normalized())
			await wait(1.2)
		"door":
			# 별길 문 앞. door=<초> 면 문에서 놀이를 시작해 그만큼 달린다
			var door: Vector2 = view.world.road_door
			view.walker.put(door - door.normalized() * 15.0, door.normalized())
			await wait(1.2)
			if not value.is_empty() and value != "door":
				view.open_road(1)
				_main.sheet().auto = true
				await wait(0.6)
				_main.sheet().start_play()
				await wait(float(value) + 0.9)
		"desk":
			await _desk(value)
		"see":
			# see=<가로>_<세로>_<거리>: 그 자리를 착륙장 쪽에서 바라본다
			var part := value.split("_")
			var spot := Vector2(float(part[0]), float(part[1]))
			view.walker.put(spot - spot.normalized() * float(part[2]), spot.normalized())
			await wait(1.4)
		"watch":
			await _watch(value)
		"place":
			view.open_place()
			await wait(0.7)
		"base":
			view.toggle_base()
			await wait(0.7)
		"grown":
			_grow(int(value))
			await wait(1.0)
		"behind":
			# 시설 너머에 서서 카메라가 시설에 막히는 장면.
			var node: Node3D = view.yard._nodes.values()[int(value)]
			var flat: Vector2 = node.get_meta("flat")
			view.walker.put(flat + flat.normalized() * 11.0, flat.normalized())
			await wait(1.4)
		"company":
			await _befriend(int(value))
			await wait(3.0)
		"treasure":
			view.open_map_sheet()
			await wait(1.0)
		"hunt":
			# 보물에서 몇 m 떨어진 곳에 선다
			if _main.sheet() != null:
				_main.close_sheet()
			var spot: Vector2 = view._buried
			view.walker.put(spot - spot.normalized() * float(value), spot.normalized())
			await wait(1.6)
		"dig":
			view.dig()
			await wait(float(value))
		"wheel":
			var toward: Vector2 = view._wheel_flat
			view.walker.put(toward + toward.normalized() * 9.0, -toward)
			await wait(1.4)
			if not value.is_empty():
				view.open_wheel()
				await wait(0.6)
				if float(value) > 0.0:
					_main.sheet().spin()
					await wait(float(value))
		"bundle":
			# 놀이 보따리 앞. bundle=<놀이 이름> 이면 풀어서 그 놀이를 고른다
			var mat: Vector2 = view.world.mat
			view.walker.put(mat + mat.normalized() * 9.0, -mat)
			await wait(1.4)
			if not value.is_empty() and value != "1":
				view.open_bundle()
				await wait(0.6)
				_main.sheet().pick(maxi(_main.sheet()._ids.find(value), 0), false)
				await wait(0.5)
		"stamps":
			_main.open_stamps(value)
			await wait(0.8)
			if value == "sol.earth.moon":
				_main.sheet().press_all()
				await wait(2.4)
		"dance":
			# 춤판. dance=<표정 번호> 면 그 표정을 짓는다(0 이면 콧노래)
			view.toggle_dance()
			await wait(0.5)
			if int(value) > 0:
				view.floor_.feel(int(value) - 1)
		"hits":
			# 여덟 박 가운데 몇 박을 맞추고 배운 모습
			view.floor_._sheet.show_dance(view.floor_.id, "learnt", int(value))
		"next":
			view.toggle_dance()
			await wait(0.6)
		_:
			push_error("찍기용 동작을 찾지 못했습니다. %s" % word)


## 이곳 기지가 스스로 자란 모습(찍기 전용).
func _grow(ticks: int) -> void:
	var state: Dictionary = _main.session.state()
	var base: Dictionary = state["colonies"][state["ship"]["body_id"]]
	state["research"] = 220
	base["inventory"] = {"metal": 70, "parts": 30}
	base["autopilot"] = true
	_main.session.router.restore(state)
	_main.session.router.step_ticks(ticks)


## 이곳 이웃 모두와 인사를 마치고 친밀도가 points 만큼 쌓인 상태로 다시 내린다.
func _close_to(points: int) -> void:
	var state: Dictionary = _main.session.state()
	var here: String = state["ship"]["body_id"]
	var bond: Dictionary = Schema.new_bond()
	bond["points"] = points
	bond["greeted"] = [0, 1, 2, 3, 4]
	state["bonds"][here] = bond
	state["ship"]["mode"] = Schema.ORBIT
	_main.session.router.restore(state)
	await wait(0.4)
	_main.session.dispatch({"type": "LAND", "body_id": here})
	await wait(1.0)


## 다른 곳 이웃 몇과 단짝이 된 상태로 다시 내린다(길동무 보기).
func _befriend(count: int) -> void:
	var state: Dictionary = _main.session.state()
	var here: String = state["ship"]["body_id"]
	for place: String in _main.session.worlds.world_ids():
		if count <= 0 or place == here or place == Schema.EARTH:
			continue
		var bond: Dictionary = Schema.new_bond()
		bond["points"] = 100
		bond["greeted"] = [0, 1, 2, 3, 4]
		bond["gift"] = true
		state["bonds"][place] = bond
		count -= 1
	state["ship"]["mode"] = Schema.ORBIT
	_main.session.router.restore(state)
	await wait(0.4)
	_main.session.dispatch({"type": "LAND", "body_id": here})


func _game(value: String, parts: PackedStringArray) -> void:
	const Games := preload("res://scenes/games/registry.gd")
	var place := "sol.earth"
	for id: String in _main.session.worlds.world_ids():
		if value in _main.session.worlds.games(id):
			place = id
	var tier := 0
	var seconds := 1.0
	var skip := 0.0
	var acts: Array = []
	for index: int in range(1, parts.size()):
		var word := parts[index]
		match word.get_slice("=", 0):
			"skip": skip = float(word.get_slice("=", 1))      # 앞부분은 네 배로 빨리 돌린다
			"tier": tier = int(word.get_slice("=", 1))
			"on": place = word.get_slice("=", 1)
			"t": seconds = float(word.get_slice("=", 1))
			_: acts.append(word)
	if not _known(place):
		return
	if value != "slingshot" and (not _main._in_game or _main.session.state()["ship"]["body_id"] != place):
		_stage(place, true)
		await wait(0.5)
	if _main.sheet() != null:
		_main.close_sheet()
	if value == "slingshot":
		await _open_slingshot(place, tier)
	elif value == "swingby":
		var made := Games.create(value)
		made.setup_game(_main, {"place": place, "hero": _main.session.hero_id(), "tier": tier, "first": "sol.jupiter" if place.begins_with("sol.") else ""})
		made.finished.connect(func(_stars: int) -> void: _main.close_sheet())
		_main.open_sheet(made)
	else:
		_main.view.play_game(1, tier, value)
	await wait(0.6)
	var game: Control = _main.sheet()
	if "how" in acts:
		game.show_how()              # 시범 보기
	elif not "intro" in acts:
		if "duo" in acts:
			game.set_duo(true)
		game.start_play()
	for act: String in acts:
		if act == "auto":
			game.auto = true
		elif act == "back":
			await wait(2.5)
			game.stop_how()
		elif act == "duo":
			game.set_duo(true)
		elif act == "missed":
			game._missed = ["lose", 1]      # 금성: 바위에 져야 하는데 틀린 판
		elif act == "ribbon":
			game.Records._best["swing"] = 240   # 지구: 그네에 내 기록이 매달린 모습
			game._hang_ribbon()
		elif act.begins_with("say="):
			game.say(Say.t(act.trim_prefix("say=")), 9.0)   # 이웃의 말풍선이 어디에 놓이는지
			await wait(0.4)
		elif act == "nod":
			await wait(1.0)
			game._ask_nod()                 # 금성: 고갯짓을 묻는 장면
		elif act == "wrong":
			if value == "reverse":              # 금성: 고갯짓을 거꾸로 답한 직후. nod 다음에 쓴다
				await wait(1.0)
				game._answer_nod(game._nod)
			else:                               # 일곱 자매: 다른 아이를 가리킨 직후
				while game._state != "ask":
					await get_tree().process_frame
				game._point(range(7).filter(func(seat: int) -> bool: return game._seats[seat] not in game._targets)[0])
		elif act.begins_with("wish="):
			await wait(1.0)                 # 화성: 그 부탁부터
			game._wish = game.Items.WISHES[int(act.get_slice("=", 1))]
			game._shelf = game._wish["shelf"].duplicate()
			game.write(game._title, Say.t(game._wish["words"]))
		elif act.begins_with("use="):
			await wait(1.0)                 # 화성: 이웃이 완성품을 써 보는 장면
			game._target = act.get_slice("=", 1)
			game._use()
		elif act.begins_with("sheets="):
			await wait(1.0)                 # 펄서: 기록 세 장을 견주는 물음
			game._kind = "trio"
			game._lay_sheets()
			while game._ask != act.get_slice("=", 1):
				game._asked = [["wobble"], []][int(act.get_slice("=", 1) == "wobble")]
				game.tier = {"wobble": 0, "near": 1, "heavy": 1, "two": 2}[act.get_slice("=", 1)]
				game._lay_sheets()
			game._state = "answer"
		elif act == "splash":
			game._marks_got = [-1]              # 타이탄: 한 번 퐁당한 다음 판
			game._fell = 17.0
			game._next(1)
		elif act.begins_with("result"):
			game.finish_play(int(act.get_slice("=", 1)))
	if skip > 0.0:
		Engine.time_scale = 4.0
		await get_tree().create_timer(skip).timeout
		Engine.time_scale = 1.0
	await wait(seconds)


## gaze=<세계>[/page=<쪽>][/with=<이웃>][/hero=<주인공>][/t=<초>][/company=<길동무 수>]
func _gaze(place: String, parts: PackedStringArray) -> void:
	var options := {}
	for index: int in range(1, parts.size()):
		options[parts[index].get_slice("=", 0)] = parts[index].get_slice("=", 1)
	_stage(place, true, func(state: Dictionary) -> void:
		var bond: Dictionary = Schema.new_bond()
		bond["points"] = 30
		bond["greeted"] = [0, 1, 2, 3, 4]
		state["bonds"][place] = bond
		state["hero"] = options.get("hero", "haru")
	)
	await wait(0.5)
	if options.has("company"):
		await _befriend(int(options["company"]))
		await wait(0.5)
	_main.view.gaze(int(options.get("with", 0)))
	await wait(0.4)
	for _index: int in range(int(options.get("page", 0))):
		_main.sheet()._go_on()
		await wait(0.9)
	await wait(float(options.get("t", 4.5)))


func _open_slingshot(place: String, tier: int) -> void:
	if not _main._in_game or _main.session.state()["ship"]["body_id"] != place:
		_stage(place, false)
		await wait(0.6)
	_main.view.play_slingshot(tier)


## map=<지금 있는 곳>[/ground][/mail=<편지 번호>][/pick=<고를 것>][/leave: 고른 곳으로 떠나기를 누른 모습(mail=0 이면 국장님이 첫 편지를 건넨다)][/frame][/stop=<0~7>][/zoom=<광년 자릿수>][/yaw=][/tilt=][/reach=<배>][/bare][/wait=]
## map=<떠난 곳>/fly=<갈 곳>[/p=<0~1>][/off=<x>+<y>][/catch=<통>][/drift[=ask|swingby|sail|friend]][/after=<고른 뒤 지난 틱>][/friend=<친구가 사는 곳>]
## 별 모으기에서 구름을 크게 저어 원하는 만큼 모은다
func _stir(birth: Control, heap: float) -> void:
	var angle := 0.0
	while birth._dust.heap < heap:
		angle += 0.13
		var move := InputEventMouseMotion.new()
		move.position = birth._box.size * Vector2(0.5 + 0.24 * cos(angle) * (0.4 + 0.6 * absf(sin(angle * 0.23))), 0.4 + 0.3 * sin(angle))
		birth._feel(move)
		await get_tree().process_frame


## 집 안. indoor=<post 별빛 우체국 | house | tent | igloo | lighthouse>[/at=<가로>_<앞뒤>][/seat=<몇 번째 가구>][/tilt= star= season=]
func _indoor(value: String, parts: PackedStringArray) -> void:
	get_tree().paused = false
	var options := {}
	for index: int in range(1, parts.size()):
		options[parts[index].get_slice("=", 0)] = parts[index].get_slice("=", 1) if "=" in parts[index] else ""
	if _main._in_game:
		_main._free_view()
	var inn: bool = "." in value                # 마을의 집은 행성의 이름으로
	var mine: bool = value != "post" and not inn
	_stage(Own.PLANET if mine else (value if inn else "sol.earth"), true, func(state: Dictionary) -> void:
		state["mail"] = 9
		state["first_letter"] = true
		for place: String in ["sol.earth.moon", "sol.mars", "sol.venus", "sol.mercury", "sol.jupiter"]:
			state["bonds"][place] = Schema.new_bond().merged({"points": 60, "greeted": [0, 1]}, true)
		if inn:
			state["bonds"][value] = Schema.new_bond().merged({"points": 60, "greeted": [0, 1]}, true)
		if mine:
			state["home"] = {"star": str(options.get("star", "yellow")), "reach": 2, "tilt": int(options.get("tilt", 1)), "moons": 1, "words": 312, "name": "", "since": 0, "fuel_at": 0, "next": 2}.merged(Schema.home_blank())
			state["home"]["things"] = [{"id": 1, "kind": value, "at": [900, 0], "turn": 0}]
			state["home"]["stock"] = {"clay": 5, "quartz": 2, "iron": 1}
			state["papers"] = ["sol.mars", "sol.earth", "sol.pluto"]
			if options.has("from"):          # from=<마을>[/who=1]: 부탁을 들어준 손님이 따라 들어온다
				var need: Dictionary = preload("res://src/content/home_guests.gd").GUESTS[options["from"]]["need"].duplicate()
				state["home"]["guest"] = {"from": options["from"], "who": int(options.get("who", 0)), "need": need, "again": false, "done": true, "tried": true}
				state["home"]["guest_at"] = 9000000
	)
	await wait(1.2)
	if options.has("door"):                  # 문 앞의 바깥 모습
		var home: Dictionary = _main.view.world.homes[_main.view.doors.Inns.of(value)["home"]]
		_main.view.walker.put(home["flat"] + home["door"] * 21.0 + home["door"].orthogonal() * 3.0, home["flat"])
		await wait(7.0)
		return
	if options.has("sofa"):                  # 처음 놓인 의자 대신 긴 의자
		var session: RefCounted = _main.session
		session.dispatch({"type": "HOME_OPEN", "id": 1})
		var goods := preload("res://src/content/goods.gd")
		session.dispatch({"type": "HOME_DESIGN", "design": goods.fresh("sofa")})
		var made: int = session.state()["home"]["designs"][-1]["id"]
		for item: Dictionary in session.state()["home"]["rooms"][0]["items"].duplicate():
			session.dispatch({"type": "HOME_CLEAR", "room": 1, "id": item["id"]})
		session.dispatch({"type": "HOME_SET", "room": 1, "design": made, "at": [2, -5], "turn": 0})
	_main.view.doors.enter({"kind": "home", "id": 1} if mine else {"kind": "inn" if inn else "post"})
	for _turn: int in range(60):
		if _main.view.doors.inside != null:
			break
		await wait(0.1)
	var inside: Control = _main.view.doors.inside
	if options.has("mates"):                 # mates: 같이 여행하는 친구 둘이 같은 방에 있다. 하나는 앉고 하나는 선다
		_open_lobby()
		_main.link.begin("trip")
		await wait(0.6)
		var spots: Array = [Vector2(2.2, 1.8), Vector2(-2.6, 1.6)]
		for item: Dictionary in inside.scene.room["items"]:
			if inside.Goods.seat_of(inside.Inside.design_of(inside.scene.designs, item["design"])) > 0.0:
				spots[0] = Vector2(inside.scene.nodes[item["id"]].position.x, inside.scene.nodes[item["id"]].position.z)
		var mates := preload("res://scenes/inside/mates.gd")
		for who: int in [1, 2]:
			_main.link._seen(who, _main.view._place, {"way": _main.view.doors.way(), "heading": mates.fold(spots[who - 1]), "speed": 0.0, "up": 0.0, "doing": 9 if who == 1 else 8})
		await wait(1.6)
	if options.has("at"):
		inside.flat = Vector2(float(str(options["at"]).get_slice("_", 0)), float(str(options["at"]).get_slice("_", 1)))
	if options.has("loft"):
		inside.flat = inside._ladder()[0]
		inside.leap(inside._ladder()[1], true)
		await wait(2.5)
	if options.has("jump"):                  # jump=<초>: 두루마리 밑에서 뛰고 그만큼 뒤
		inside.flat = inside.roll["at"]
		inside.jump()
		await wait(float(options["jump"]))
	if options.has("from"):
		await wait(float(options.get("after", 7.0)))
	if options.has("use"):
		inside.used.emit(options["use"])
		await wait(1.6)
	if options.has("decor"):                 # decor=<goods|wall|floor>[/pick=<몇 번째 가구>]
		var sheet: Control = _main.view.doors.decorate()
		await wait(0.3)
		sheet.show_mode(options["decor"])
		if options.has("pick"):
			sheet.choose(inside.scene.room["items"][int(options["pick"])]["id"])
	if options.has("bench"):                 # bench=<kinds|종류>[/part=<부분>][/look=<shape|paint|paper|bits|place|whole>]
		_main.view.doors.open_bench({}, {})
		await wait(0.3)
		var sheet: Control = _main.sheet()
		if options["bench"] == "rocket":
			sheet.begin(sheet.SAMPLE)
		elif options["bench"] != "kinds":
			sheet.begin(preload("res://src/content/goods.gd").fresh(options["bench"]))
		if options.has("part"):
			sheet.show_part(int(options["part"]))
		if options.has("look"):
			sheet.show_look(options["look"])
	if options.has("seat"):
		inside.sit_on(inside.scene.room["items"][int(options["seat"])]["id"])
	await wait(1.4)


## 내 별과 내 행성.  mine=birth 별 모으기(heap= 모은 만큼 0~1, lit= 켜고 나서 몇 초) · mine=ask 별을 빚는 종이 · mine=map 지도의 내 별 · mine=slip 국장님의 쪽지 · mine=land 내 행성의 땅
## 뒤에 붙이는 말: star= reach= tilt= moons= season= (고른 것), new(아직 별이 없다), name=<적은 이름>, page=<쪽>,
## things=<놓을 개수>, shelf=<쪽>, hold=<물건>, near=<물건>, sun, ride=<초>, pad(착륙장에서 물러나 본다)
func _mine(value: String, parts: PackedStringArray) -> void:
	get_tree().paused = false
	var options := {}
	for index: int in range(1, parts.size()):
		options[parts[index].get_slice("=", 0)] = parts[index].get_slice("=", 1) if "=" in parts[index] else ""
	var home := {}
	if not options.has("new"):
		home = {"star": str(options.get("star", "yellow")), "reach": int(options.get("reach", 2)), "tilt": int(options.get("tilt", 1)), "moons": int(options.get("moons", 1)),
				"words": 312, "name": str(options.get("name", "")), "since": 0, "fuel_at": 0, "next": 1}.merged(Schema.home_blank())
		if options.has("dig") or options.has("kiln") or options.has("all"):
			home.merge({"dug": 4, "stock": {"clay": 5, "sand": 3, "quartz": 2, "olivine": 4, "iron": 2}, "tried": ["clay+olivine"],
					"made": Things.crafts() if options.has("all") else ["jar", "igloo", "telescope", "compass"]}, true)
		home["gate"] = options.has("all")
		if Own.facing(home):
			home.merge({"tilt": 0, "moons": 0}, true)
	if _main.has_node("Laid"):          # post=image 가 덮어 둔 그림
		_main.get_node("Laid").free()
	if _main._in_game:
		_main._end_card()
		_main._free_view()
	_stage(Own.PLANET if value == "land" else "sol.earth", value in ["land", "slip"], func(state: Dictionary) -> void:
		state["mail"] = 6
		state["ship"]["fuel"] = 60
		state["home"] = home
		state["slips"] = ["neighbour", "lost", "light"]
		state["tick"] = int(state["tick"]) + 400
		if not home.is_empty():
			var hours: float = _main.session.balance.hours_per_tick()
			var past := roundi(Own.year_days(home) * 24.0 / hours * (float(options.get("season", 0)) + 0.4) / 4.0)
			state["tick"] = maxi(int(state["tick"]), past)
			home["since"] = int(state["tick"]) - past
			home["fuel_at"] = int(state["tick"]) - 130
			if options.has("guest"):             # guest=<놀러 온 마을>. again 이면 또 온 손님, who=<몇 번째 이웃>
				var from: String = options["guest"]
				state["bonds"][from] = Schema.new_bond().merged({"points": 60, "greeted": [0, 1]}, true)
				home["guest"] = {"from": from, "who": int(options.get("who", 0)), "again": options.has("again"), "done": false,
						"need": Guests.again(int(options["again"]), "house") if options.has("again") else Guests.GUESTS[from]["need"].duplicate()}
				if options.has("wish"):          # wish=<물건>: 누구나 그 물건을 등불 곁에 놓아 달라고 한다
					home["guest"]["need"] = {"type": "near", "of": options["wish"], "by": "lamp"}
			for index: int in range(int(options.get("visits", 0))):          # visits=<다녀간 마을 수>
				home["book"][Guests.GUESTS.keys()[index]] = 1 + index % 3
		var givers: Array = Things.order().map(func(kind: String) -> String: return str(Things.of(kind).get("from", ""))).filter(func(from: String) -> bool: return not from.is_empty())
		for from: String in givers if options.has("all") else ["sol.earth.moon", "sol.mars", "sol.venus", "sol.mercury"]:
			state["bonds"][from] = Schema.new_bond().merged({"points": 60, "greeted": [0, 1]}, true)
	)
	await wait(4.4 if value == "land" else 1.0)
	match value:
		"slip":
			await wait(7.4)
		"birth":                              # 별 모으기. heap: 모은 만큼(0~1), lit: 켜고 나서 몇 초
			_main.gather_star()
			await wait(0.6)
			await _stir(_main.sheet(), float(options.get("heap", 0.0)))
			if options.has("lit"):
				_main.sheet()._light()
				await wait(float(options["lit"]))
		"ask":
			_main.shape_home()
			await wait(0.4)
			if options.has("typed"):
				_main.sheet()._typing = true
			_main.sheet().turn_to(str(options.get("page", "star")))
		"map":
			_main.view.select(Own.PLANET, true)
			await wait(2.2)
		"land":
			var garden: Node3D = _main.view.garden
			var kinds: Array = Things.all_owned(_main.session.state(), _main.session.balance)
			var left := int(options.get("things", 0))
			for step: int in range(400):
				if left <= 0:
					break
				var kind: String = kinds[left % kinds.size()]
				var spot := Vector2.from_angle(step * 2.4) * (34.0 + step * 0.55)
				if garden.why_not(kind, spot).is_empty() and _main.session.dispatch({"type": "HOME_PUT", "kind": kind, "at": garden.Home.pack(spot), "turn": step % 24})["ok"]:
					left -= 1
			for step: int in range(int(options.get("holes", 0)) * 12):          # holes=n 은 깊이가 저마다 다른 구덩이 n 곳
				var dug: int = _main.session.home.pits(_main.session.state())
				if dug >= int(options["holes"]):
					break
				var spot := Vector2.from_angle(step * 1.7 + 0.5) * (30.0 + step * 1.3)
				if garden.why_not("pit", spot).is_empty() and _main.session.dispatch({"type": "HOME_DIG", "at": garden.Home.pack(spot), "turn": step % 24})["ok"]:
					var id: int = _main.session.state()["home"]["things"][-1]["id"]
					for deep: int in range(dug % 3):
						_main.session.dispatch({"type": "HOME_DIG", "id": id})
			if options.has("act"):
				await _visit(garden, options)
			await wait(0.6)
			var here: Vector2 = {"sun": _main.view.world.mat, "music": _main.view.world.wheel, "home": _main.view.world.landmark}.get(str(options.get("by", "")), Vector2.ZERO)
			if here != Vector2.ZERO:
				_main.view.walker.put(here - here.normalized() * 9.0, here.normalized())
			if options.has("spot"):                                              # spot=<가로>_<세로> 자리에 서서 가운데를 본다
				var flat := Vector2(float(str(options["spot"]).get_slice("_", 0)), float(str(options["spot"]).get_slice("_", 1)))
				_main.view.walker.put(flat, Vector2.from_angle(deg_to_rad(float(options.get("face", rad_to_deg((-flat).angle()))))))
			if options.has("far"):
				_main.view.walker.put(Vector2.from_angle(float(options["far"])) * 60.0, Vector2.from_angle(float(options["far"])))
			if options.has("draw"):              # draw=<걸음>: 시내, 울타리, 등불 줄, 징검돌 길을 차례로 긋는다. pen=<붓>이면 그 붓을 든 종이를 편다. night 는 밤인 쪽에 긋는다
				var turn := float(options.get("at", 0.6))
				var out := 0.0
				if options.has("night"):
					var sun: Vector3 = _main.view.world.sun_way
					turn = PlanetMap.from_sphere(-sun).angle() + float(options.get("at", 0.0))
					while out < 400.0 and PlanetMap.normal_at(cos(turn) * out, sin(turn) * out).dot(sun) > -0.3:
						out += 5.0
				var spot := func(ahead: float, side: float) -> Vector2: return Vector2.from_angle(turn) * (ahead + out) + Vector2.from_angle(turn + PI * 0.5) * side
				_main.view.walker.put(spot.call(float(options.get("back", 34.0)), float(options.get("side", 0.0))), Vector2.from_angle(turn + float(options.get("face", 0.0))))
				var plans: Array = [["brook", [[62, -46], [56, -24], [64, -4], [58, 18], [66, 44]]], ["fence", [[82, -34], [80, -12], [84, 10], [80, 32]]],
						["lights", [[40, -36], [44, -14], [42, 8], [46, 30]]], ["stones", [[26, 2], [44, -4], [62, 2], [84, -2], [104, 8], [112, 26]]]]
				for plan: Array in plans.slice(0, int(options["draw"]) if not str(options["draw"]).is_empty() else 4):
					garden.hold_pen(plan[0])
					garden.touch_brush(spot.call(plan[1][0][0], plan[1][0][1]))
					for index: int in range(1, plan[1].size()):
						for part: int in range(1, 9):
							var from: Vector2 = spot.call(plan[1][index - 1][0], plan[1][index - 1][1])
							garden.draw_to(from.lerp(spot.call(plan[1][index][0], plan[1][index][1]), part / 8.0))
					garden.lift_brush()
				garden.hold_pen("")
				if options.has("pen"):
					_main.view.decorate()
					_main.sheet()._pen = str(options["pen"])
					_main.sheet().show_mode("draw")
				_main.view.walker.tilt = float(options.get("tilt_", 0.75))
				_main.view.walker.reach = float(options.get("reach_", 40.0))
			if options.has("shelf"):
				_main.view.decorate()
				_main.sheet()._page = int(options["shelf"])
				_main.sheet().show_shelf()
			if options.has("dig"):               # dig=0 은 자리를 고르는 중, 1~3 은 그만큼 판 자리
				_main.view.decorate()
				_main.sheet().show_mode("dig")
				for step: int in range(40):
					await wait(0.12)
					if garden.problem.is_empty():
						break
					_main.view.walker.put(Vector2.from_angle(step * 0.7 + 0.3) * 46.0, Vector2.from_angle(step * 0.7))
				if int(options["dig"]) > 0:
					_main.view.put_down()
					for step: int in range(int(options["dig"]) - 1):
						_main.sheet().deeper()
					await wait(float(options.get("late", 1.6)) - 1.2 if options.has("late") else 1.6)
			if options.has("kiln"):
				_main.view.stoke()
				for stuff: String in str(options["kiln"]).split("+", false):
					_main.sheet().add_stuff(stuff)
				if options.has("burn"):
					_main.sheet().burn()
					await wait(1.4)
				if options.has("look"):
					_main.sheet()._look(str(options["look"]))
			if options.has("stand"):
				await _hang_play(garden, options)
			if options.has("gate"):
				await _gateway(garden, options)
			if options.has("post"):
				await _postcard(options)
			if options.has("hold"):
				_main.view.decorate()
				_main.sheet().hold(options["hold"])
			if options.has("ride"):
				_main.view.ride()
				await wait(float(options["ride"]))
			if options.has("watch"):
				await _watch(str(options["watch"]))
	await wait(1.2)


## watch=<장면>_<초>  가만히 보기. 장면을 고르지 않으면 첫 장면. 초를 5.6 넘게 주면 쪽지가 걷힌 모습
func _watch(value: String) -> void:
	if _main.sheet() != null:
		_main.close_sheet()
	_main.view.watch()
	var pick := value.split("_")
	if not pick[0].is_empty() and pick[0] != "watch":
		_main.view.watching.step(pick[0])
	await wait(float(pick[1]) if pick.size() > 1 else 2.0)


## stand=empty|route|stars|game(놀이 푯말의 종이) · lay|run|hide|seek(걸어 다니며). fuel=<상자> old(옮겨서 달라진 길) kinds games(고르는 쪽) note=<기록> friend(놀러 온 친구가 본 것)
func _hang_play(garden: Node3D, options: Dictionary) -> void:
	var view: Node = _main.view
	var act: String = options["stand"]
	var state: Dictionary = _main.session.state()
	var at := Vector2.from_angle(float(options.get("at", -1.2)))
	var id := -1
	for step: int in range(80):
		var spot := at.rotated(step * 0.13) * (40.0 + step * 0.2)
		if garden.why_not("playstand", spot, int(options.get("turn", 0))).is_empty():
			id = int(state["home"]["next"])
			_main.session.dispatch({"type": "HOME_PUT", "kind": "playstand", "at": garden.Home.pack(spot), "turn": int(options.get("turn", 0))})
			break
	await wait(0.4)
	var stops: Array = garden.things.keys().filter(func(one: int) -> bool: return one != id and garden.things[one]["kind"] != "bouncer").slice(0, 4)
	var hidden: Array = [[700, 0], [0, 600], [-600, 0], [0, -900]]
	var play := {"id": id, "kind": act if act in ["route", "stars", "game"] else "route", "of": "", "tier": 1, "ease": 1, "mark": 352, "spots": stops, "fuel": int(options.get("fuel", 0)), "tries": 0, "wins": 0, "top": {}}
	if act in ["stars", "seek"]:
		play.merge({"kind": "stars", "mark": 4, "spots": hidden}, true)
	elif act == "game":
		play.merge({"of": str(options.get("of", "jegi")), "mark": 3, "spots": []}, true)
	if options.has("old"):
		play["mark"] = 0
	if options.has("tries"):
		play.merge({"tries": 7, "wins": 4, "top": {"mark": 3 if act != "route" else 318, "who": "sol.jupiter"}}, true)
	if act not in ["empty", "lay", "hide"]:
		state = _main.session.state()
		state["home"]["plays"] = [play]
		state["home"]["fuel_at"] = 0
		state["tick"] = maxi(int(state["tick"]), _main.session.home.pace(state["home"]) * int(options.get("sun", 7)))
		_main.session.router.restore(state)
		await wait(0.3)
	if options.has("friend"):
		_main.session.shared = preload("res://src/link/shared_trip.gd").new().setup(_main.session, 1)
	match act:
		"lay", "hide", "run", "seek":
			view._stand_before(id)
			view._open_slip(act, id, [] if act in ["lay", "hide"] else play["spots"])
			if act == "lay":
				view.playing.spots = stops.slice(0, 2)
				for index: int in range(2):
					view.playing._mark(stops[index], "skyletter", 1.5)
				view.playing.told.emit()
			await wait(float(options.get("late", 1.0)))
		"empty", "route", "stars", "game":
			view.open_stand(id, str(options.get("note", "")))
			if options.has("kinds"):
				_main.sheet().show_kinds()
			if options.has("games"):
				_main.sheet().show_games()
		"play":                       # of=<놀이> late=<시작하고 몇 초>
			view.play_hung(id, str(options.get("of", "jegi")), int(options.get("tier", 1)))
			await wait(1.0)
			if options.has("late"):
				_main.sheet().begin_now()
				await wait(float(options["late"]))


## post=make(만드는 종이) · kept(사진 폴더에 넣은 다음) · image(엽서 그림을 그대로 화면에) · cards(받은 엽서들) · none(받은 엽서 없음) · title(첫 화면에서 편 것) · visit(놀러 가서) · reply(답장 만들기).
## view=near spin=<0~1> count=<받은 엽서 수> size=<보낼 때 줄인 폭>
func _postcard(options: Dictionary) -> void:
	var act: String = options["post"]
	if act == "friends":                       # friends=<다녀간 친구 수>
		var state: Dictionary = _main.session.router.snapshot()
		for index: int in range(int(options.get("count", 0))):
			state["home"]["friends"].append({"id": index, "who": ["bori", "nabi", "dalgrak", "kkomul", "haru"][index % 5], "plate": Nicknames.make(index, index * 2) if index % 3 != 1 else -1, "tick": int(state["tick"]) - 90 + index * 9})
		_main.session.router.restore(state)
		var book := preload("res://scenes/ui/visitors_sheet.gd").new()
		book.setup_visitors(_main, "friends")
		_main.open_sheet(book)
		return
	Cards.use("user://shots_postcards.cfg")
	for card: Dictionary in Cards.all().duplicate():
		Cards.drop(card["id"])
	_main.open_post()
	var sheet: Control = _main.sheet()
	while sheet._busy or sheet.image == null:
		await get_tree().process_frame
	if options.has("view") or options.has("spin"):
		sheet._view = str(options.get("view", "far"))
		sheet._turn = float(options.get("spin", 0.05))
		sheet._fill()
		sheet._shoot()
		while sheet._busy:
			await get_tree().process_frame
	print("엽서 %s, 담은 바이트 %d" % [sheet.image.get_size(), sheet.words().size()])
	var image: Image = sheet.image
	match act:
		"make":
			return
		"kept":
			if not OS.has_feature("android"):          # 가상 휴대폰에서는 진짜 사진 폴더에 들어가는지 본다
				sheet.folder = "user://"
			sheet.send()
			return
		"image":
			var layer := CanvasLayer.new()
			layer.layer = 90
			layer.name = "Laid"
			var art := TextureRect.new()
			art.texture = ImageTexture.create_from_image(image)
			art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			layer.add_child(art)
			_main.add_child(layer)
			art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			await wait(0.5)
			return
	_main.close_sheet()
	if act == "none":
		_main.open_cards()
		return
	var wide := int(options.get("size", 1080))
	image.resize(wide, image.get_height() * wide / image.get_width(), Image.INTERPOLATE_TRILINEAR)
	var sent := Image.new()
	sent.load_jpg_from_buffer(image.save_jpg_to_buffer(0.75))
	await _main.read_card(sent)
	var first: Dictionary = Cards.all()[0]
	for index: int in range(1, int(options.get("count", 1))):
		var other: Dictionary = _main.session.router.snapshot()
		other["home"]["words"] = Nicknames.make(index, index * 3)
		other["hero"] = ["bori", "nabi", "dalgrak", "kkomul"][index % 4]
		Cards.add(900 + index, Postcard.pack(other, 900 + index, Nicknames.make(index + 5, index) if index % 2 == 0 else -1, 0, true), 0, first["photo"] if index % 3 != 2 else PackedByteArray())
	if _main.sheet() != null and _main.sheet().get("page") != null:
		_main.sheet().page.show_cards()
	match act:
		"title":
			_main.show_title()
			_main.open_cards()
			await wait(0.6)
		"visit", "reply":
			_main.visit_card(first["id"])
			await wait(5.2)
			if act == "reply":
				var stand: Array = _main.session.state()["home"]["plays"]
				if not stand.is_empty():
					Cards.played(first["id"], stand[0], int(stand[0]["mark"]))
				_main.leave_card()
				while _main.sheet()._busy or _main.sheet().image == null:
					await get_tree().process_frame


## gate=plan(짓기 전) · stand(문 앞) · map(노선도) · take(거두기) · pick(부칠 마을 고르기) · join(부치는 중) · go(뛰어드는 중) · there(건너가서) · back(돌아와서).
## joined=<짝문이 선 마을+마을> knows=<아는 마을 수> stock=<쇠와 수정의 수> to=<갈 마을> at= turn= late=<초>
func _gateway(garden: Node3D, options: Dictionary) -> void:
	var view: Node = _main.view
	var act: String = options["gate"]
	var joined: Array = Array(str(options.get("joined", "")).split("+", false))
	var state: Dictionary = _main.session.state()
	var many := int(options.get("stock", 20))
	state["home"].merge({"stock": {"iron": many, "quartz": many}, "gate": act != "plan", "gates": joined}, true)
	for place: String in joined + _main.session.worlds.world_ids().filter(func(one: String) -> bool: return one != Own.PLANET).slice(0, int(options.get("knows", 6))):
		if not state["bonds"].has(place):
			state["bonds"][place] = Schema.new_bond().merged({"points": 60, "greeted": [0, 1]}, true)
	_main.session.router.restore(state)
	if act == "plan":
		view.decorate()
		_main.sheet().show_plan()
		return
	var at := Vector2.from_angle(float(options.get("at", 1.9)))
	var id := -1
	for step: int in range(80):
		var spot := at.rotated(step * 0.13) * (44.0 + step * 0.2)
		if garden.why_not("stargate", spot, int(options.get("turn", 0))).is_empty():
			id = int(state["home"]["next"])
			_main.session.dispatch({"type": "HOME_PUT", "kind": "stargate", "at": garden.Home.pack(spot), "turn": int(options.get("turn", 0))})
			break
	await wait(0.4)
	var door: Vector2 = garden.things[id]["flat"]
	var side: Vector2 = Vector2.from_angle(float(options.get("side", 0.6)))
	view.walker.put(door + side * 9.0, -side)
	view.walker.step_aside()
	await wait(0.8)
	var late := float(options.get("late", 0.4))
	match act:
		"map", "take", "pick", "join":
			view.open_gates(id)
			if act == "take":
				_main.sheet().show_map(true)
			elif act != "map":
				_main.sheet().show_picks()
				_main.sheet().pick(_main.sheet()._open_places()[int(options.get("one", 0))])
			if act == "join":
				await wait(0.4)
				_main.sheet().join(_main.sheet()._picked)
				await wait(late)
		"go":
			_main.pass_gate(str(options.get("to", joined[0])))
			await wait(late)
			get_tree().paused = true              # 뛰어드는 순간에 멈춰 세우고 찍는다
		"there", "back":
			_main.pass_gate(str(options.get("to", joined[0])))
			await wait(late if act == "there" else 3.5)
			if act == "back":
				_main.pass_gate(Own.PLANET)
				await wait(late)


## act=come(내려오는 중) · here(기다린다) · talk(부탁) · show(부탁한 물건을 놓은 직후) · met(이루어졌다) · gift(선물 받기 전) · thanks(받은 다음) · sit(나란히 앉기) · book(방명록).  late=<초>
func _visit(garden: Node3D, options: Dictionary) -> void:
	var view: Node = _main.view
	var act: String = options["act"]
	var need: Dictionary = _main.session.state()["home"]["guest"].get("need", {})
	if act in ["met", "gift", "thanks", "sit"]:
		var out := Vector2.from_angle(float(options.get("at", -1.2)))
		var last := Vector2.ZERO
		for kind: String in [need.get("by", ""), need["of"]]:
			if kind.is_empty():
				continue
			for step: int in range(80):
				var spot := out * 46.0 if last == Vector2.ZERO else last + Vector2.from_angle(step * 0.9) * (9.0 + step * 0.1)
				if last == Vector2.ZERO:
					spot = spot.rotated(step * 0.13)
				if garden.why_not(kind, spot, int(options.get("turn", 0))).is_empty() and _main.session.dispatch({"type": "HOME_PUT", "kind": kind, "at": garden.Home.pack(spot), "turn": int(options.get("turn", 0))})["ok"]:
					last = spot
					break
		await wait(0.3)
	match act:
		"come":
			view.guest._act = ""
			view.folk.part()
			view.guest.update(0.0)
			await wait(float(options.get("late", 1.6)))
		"met":
			await wait(float(options.get("late", 6.0)))
		"book":
			var sheet: Control = view.VisitorsSheet.new()
			sheet.setup_visitors(_main)
			_main.open_sheet(sheet)
		"show":
			view.decorate()
			_main.sheet()._show_met(need)
		"talk", "gift", "thanks", "sit":
			if act != "talk":
				await wait(5.0)
			var way: Vector3 = view.folk.way_of(0)
			view.walker.normal = view.walker.talk_spot(way)
			view.talk_to(0)
			await wait(1.6)
			if act in ["thanks", "sit"]:
				_main.sheet()._take()
				await wait(1.4)
			if act == "sit":
				_main.close_sheet()
				for step: int in range(40):          # 손님이 걸어가서 앉을 때까지
					if view.guest.seat() >= 0:
						break
					await wait(0.25)
				await wait(0.7)
				view.use_thing(int(view.guest._goes.get_slice("|", 0)))
				await wait(float(options.get("late", 1.5)))


func _map(value: String, parts: PackedStringArray) -> void:
	var place := "sol.earth" if value.is_empty() else value
	var options := {}
	for index: int in range(1, parts.size()):
		options[parts[index].get_slice("=", 0)] = parts[index].get_slice("=", 1) if "=" in parts[index] else ""
	if not _known(place) or (options.has("fly") and not _known(options["fly"])):
		return
	if _main._in_game:
		_main._free_view()
	_stage(place, options.has("ground"), func(state: Dictionary) -> void:
		state["mail"] = int(options.get("mail", 1))
		state["ship"]["fuel"] = int(options.get("fuel", 40))
		if options.has("lost"):              # lost=<지워진 편지>를 들고 지도를 본다
			state["lost"]["held"] = str(options["lost"])
		if options.has("ready"):             # ready=<편지를 맡긴 마을>: 거기서 우표 도움을 받을 만큼 했다
			state["bonds"][str(options["ready"])] = Schema.new_bond().merged({"greeted": [0, 1], "plays": 1, "best": 1}, true)
		if options.has("fly"):
			var ticks := int(_main.session.balance.route(place, options["fly"], str(state["hero"]))["ticks"])
			state["ship"]["mode"] = Schema.FLIGHT
			state["ship"]["origin_id"] = place
			state["ship"]["destination_id"] = options["fly"]
			state["ship"]["travel_ticks_total"] = ticks
			state["ship"]["travel_ticks_remaining"] = ticks
			if options.has("friend"):
				state["bonds"][str(options["friend"])] = Schema.new_bond()
				state["bonds"][str(options["friend"])]["points"] = 60
			if options.has("drift"):
				_main.session.navigation.drift.depart(state["ship"], 100, ticks)
				state["ship"]["travel_ticks_remaining"] = ticks - int(state["ship"]["drift_at"])
	)
	if options.has("ground"):
		await wait(0.4)
		_main.open_map()
	await wait(0.5)
	var view: Node3D = _main.view
	if options.has("drift"):
		match str(options["drift"]):
			"ask": view.flight.ask()
			"": view.flight._asked = true
			_:
				view.flight._asked = true
				_main.session.dispatch({"type": "CHOOSE_WAY", "way": options["drift"], "stars": 3})
				await wait(0.3)
				_main.session.router.step_ticks(int(options.get("after", 0)))
	if view.flight != null:
		if options.has("p"):
			view.flight.hold = float(options["p"])
		if options.has("off"):
			view.flight._off = Vector2(float(str(options["off"]).get_slice("+", 0)), float(str(options["off"]).get_slice("+", 1)))
		print("길의 %d%%" % int(view.flight.progress() * 100.0))
		for _index: int in range(int(options.get("catch", 0))):
			view.flight._catch()
	if options.has("pick"):
		view.select(str(options["pick"]).replace("~", ":"), options.has("frame"))
		if options.has("leave"):
			_main.depart(str(options["pick"]), false, true)
	if options.has("stop"):
		view.go_stop(int(options["stop"]))
	if options.has("zoom"):
		view._show_deep()
		view._zoom_to = float(options["zoom"])
	if options.has("yaw"):
		view._yaw_to = float(options["yaw"])
	if options.has("tilt"):
		view._tilt_to = float(options["tilt"])
	if options.has("reach"):
		view._reach_to *= float(options["reach"])
	if options.has("capsule"):
		view.open_capsule()
	_main.hud.visible = not options.has("bare")
	_main._view_ui.visible = not options.has("bare")
	await wait(float(options.get("wait", 1.8)))


func _try_inks(folder: String) -> void:
	var names := Array(DirAccess.get_files_at(folder))
	names.sort()
	var screen := _main.get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(screen, true)
	var ball := MeshInstance3D.new()
	ball.mesh = SphereMesh.new()
	_main.get_viewport().get_camera_3d().add_child(ball)
	ball.position = Vector3(0, 0, -3)
	for name: String in names:
		var ink := Shader.new()
		ink.code = FileAccess.get_file_as_string(folder.path_join(name))
		# soil_ 로 시작하면 지금 서 있는 별의 땅에, hole_ 로 시작하면 지금 보는 블랙홀에 입힌다
		var on_soil := name.begins_with("soil_") or name.begins_with("hole_")
		ball.visible = not on_soil
		var paint: ShaderMaterial = ShaderMaterial.new() if not on_soil else (_main.view.system._hole if name.begins_with("hole_") else _main.view.world._soil)
		var was := paint.shader
		paint.shader = ink
		if not on_soil:
			ball.material_override = paint
		print("입힘 %s" % name)
		await wait(1.2)
		var times: Array = []
		for _look: int in range(40):
			await get_tree().process_frame
			times.append(RenderingServer.viewport_get_measured_render_time_gpu(screen))
		times.sort()
		print("벗김 %s  한 장 %.2f ms" % [name, times[times.size() / 2]])
		if on_soil:
			paint.shader = was
	ball.queue_free()


## 별의 기억. planets=<곳, 별 이름, 상상의 별 번호, mine>/<back 가는 길, goal 꽂은 다음, find 찾기, spin 도는 중, 차례>/<연료>
func _rack(value: String, parts: PackedStringArray) -> void:
	var how := parts[1] if parts.size() > 1 else ""
	_stage("sol.earth", true, func(state: Dictionary) -> void:
		for place: Array in [[Exo.id_of("51 Peg b"), 30], ["sol.mars", 60], [Schema.MOON, 47]]:
			var bond: Dictionary = Schema.new_bond()
			bond.merge({"points": place[1], "greeted": [0, 1, 2], "best": 2, "plays": 1}, true)
			state["bonds"][place[0]] = bond
			if place[0] not in state["discovered"]:
				state["discovered"].append(place[0])
		state["mail"] = 4
		state["reached"] = {"sol.mars": 24 * 6}
		state["ship"]["fuel"] = int(parts[2]) if parts.size() > 2 else 40
	)
	await wait(0.6)
	var id := value
	if value.is_valid_int():
		id = "far:" + value
	elif not value.is_empty() and value != "mine" and not _main.session.balance.has_route(value):
		id = Exo.search(value)[0]
	if how == "goal":
		_main.session.dispatch({"type": "GOAL", "place_id": id})
		how = "back"
	_main.open_planets(id, how == "back")
	await wait(0.5)
	var sheet: Control = _main.sheet()
	if how == "find":
		sheet._flip("find")
	elif how == "spin":
		sheet._rack._free[sheet._rack.tier] = true
		sheet._rack._speed[sheet._rack.tier] = 9.0
		await wait(0.35)
		return
	elif how in ["famous", "hot", "cold", "big", "small", "been"]:
		sheet._sort(how)
	await wait(2.0)


## 오늘 밤 진짜 하늘. tonight=<도시>[/when=2026-12-31T1000][/been][/tab=1][/seek=<이웃>][/hand=<해 진 뒤 몇 시간>][/cities=<대륙>][/menu]
## when 은 게임 밖의 진짜 시각(세계시)이고, been 이면 토성과 목성과 시리우스에 다녀온 것으로 친다. menu 는 쉬는 메뉴에서 알려 주는 모습
func _tonight(city: String, parts: PackedStringArray) -> void:
	var clock := preload("res://src/core/wall_clock.gd")
	if not city.is_empty():
		preload("res://src/ui/settings.gd").set_value("city", city)
	for part: String in parts:
		if part.begins_with("when="):
			clock.shift = Time.get_unix_time_from_datetime_string(part.get_slice("=", 1).insert(13, ":") + ":00") - Time.get_unix_time_from_system()
	if "been" in parts or "menu" in parts:
		_stage("sol.earth", true, func(state: Dictionary) -> void:
			for place: String in ["sol.saturn", "sol.jupiter", "sirius.isle", "sol.earth.moon"]:
				state["bonds"][place] = Schema.new_bond().merged({"points": 20, "greeted": [0]}, true))
		await wait(1.2)
	if "menu" in parts:
		_main.open_pause()
		await wait(0.6)
		return
	_main.open_tonight()
	await wait(0.7)
	var sheet: Control = _main.sheet()
	for part: String in parts:
		var value := part.get_slice("=", 1)
		match part.get_slice("=", 0):
			"tab":
				sheet.show_tab(int(value))
			"seek":
				sheet.show_tab(0 if value.begins_with("sol.") else 1)
				sheet.choose(value)
			"hand":
				sheet.move_to(sheet.night["from"] + float(value) * 3600.0)
			"cities":
				sheet.show_cities()
				if value != part:
					sheet.show_land(int(value))
			_:
				continue
		await wait(1.1)
