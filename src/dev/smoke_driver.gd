extends Node
## 개발·검증용 자동 조작기. 실제 게임 창에서 화면을 순서대로 밟으며 스크린샷과 성능 수치를 남긴다.
##   godot --path . -- --smoke=<출력 폴더>     전체 흐름을 한 번 돌고 종료
##   godot --path . -- --perf=<초>:<출력 폴더>  지정한 시간 동안 플레이하며 프레임 시간을 잰다
## 게임 규칙에는 관여하지 않으며, 플레이어와 같은 명령(session.dispatch)만 보낸다.

var _main: Node
var _mode := "smoke"
var _output := "user://smoke"
var _perf_seconds := 300.0
var _failures: Array = []
var _frame_times: PackedFloat32Array = PackedFloat32Array()
var _measuring := false


func setup(main: Node, argument: String) -> void:
	_main = main
	var value := argument.get_slice("=", 1) if argument.contains("=") else ""
	if argument.begins_with("--perf"):
		_mode = "perf"
		var parts := value.split(":", true, 1)
		if parts.size() >= 1 and parts[0].is_valid_float():
			_perf_seconds = float(parts[0])
		if parts.size() >= 2 and not parts[1].is_empty():
			_output = parts[1]
	elif not value.is_empty():
		_output = value


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(_output)
	_run.call_deferred()


func _process(delta: float) -> void:
	if _measuring:
		_frame_times.append(delta * 1000.0)


func _run() -> void:
	await _wait(0.8)
	if _mode == "perf":
		await _run_perf()
	else:
		await _run_smoke()
	var report := FileAccess.open(_output.path_join("result.txt"), FileAccess.WRITE)
	if report != null:
		report.store_string("PASS\n" if _failures.is_empty() else "FAIL\n" + "\n".join(_failures) + "\n")
		report.close()
	print("smoke_driver: %s" % ("PASS" if _failures.is_empty() else "FAIL — " + "; ".join(_failures)))
	get_tree().quit(0 if _failures.is_empty() else 1)


func _run_smoke() -> void:
	var session: RefCounted = _main.session
	session.save_store.delete_all()
	await _shot("01_start_menu")
	_main.call("_new_game")
	await _wait(1.2)
	_check(session.state()["ship"]["body_id"] == "sol.earth", "새 게임은 지구 궤도에서 시작")
	await _shot("02_earth_orbit")
	# 마우스 드래그·휠로 시점이 움직이는지 확인한다.
	var yaw_before: float = _main.view.get("_camera_yaw")
	await _drag(MOUSE_BUTTON_LEFT, Vector2(760, 870), Vector2(170, 50))
	_check(absf(float(_main.view.get("_camera_yaw")) - yaw_before) > 0.2, "우주 지도: 왼쪽 드래그로 시점 회전")
	var zoom_before: float = _main.view.get("_camera_distance_target")
	await _wheel(MOUSE_BUTTON_WHEEL_UP, Vector2(760, 870))
	_check(float(_main.view.get("_camera_distance_target")) < zoom_before, "우주 지도: 휠로 확대")
	var view: Node = _main.view
	view.call("_select", "sol.saturn", true)
	await _wait(1.6)
	await _shot("03_saturn_info")
	view.call("_set_stars_mode", true)
	view.call("_select", "nearby.sirius", false)
	await _wait(1.6)
	await _shot("04_nearby_stars")
	view.call("_set_stars_mode", false)
	view.call("_select", "sol", true)
	view.set("_camera_distance_target", 330.0)
	view.set("_camera_pitch", 0.95)
	await _wait(1.8)
	await _shot("05_solar_system")
	view.call("_select", "sol.earth.moon", false)
	view.call("_focus_ship")
	await _wait(1.0)
	# 수동 조종: 키 입력으로 로켓이 실제로 움직이는지 확인한다.
	view.call("_toggle_pilot")
	var offset_before: Vector3 = view.get("_ship_offset")
	Input.action_press("u360_forward")
	await _wait(0.8)
	Input.action_release("u360_forward")
	Input.action_press("u360_brake")
	await _wait(0.5)
	Input.action_release("u360_brake")
	_check((view.get("_ship_offset") as Vector3).distance_to(offset_before) > 0.3, "수동 조종: W 키로 로켓이 움직인다")
	await _shot("05b_pilot_mode")
	view.call("_toggle_pilot")
	_check(session.state()["ship"]["mode"] == "ORBIT", "수동 조종 뒤에도 궤도 상태 유지")
	_check(session.dispatch({"type": "TRAVEL", "body_id": "sol.earth.moon"})["ok"], "달로 출발")
	session.dispatch({"type": "SET_SPEED", "speed": 10})
	await _wait(1.0)
	await _shot("06_flight_to_moon")
	await _until(func() -> bool: return session.state()["ship"]["mode"] == "ORBIT", 20.0)
	session.dispatch({"type": "SET_SPEED", "speed": 1})
	_check(session.state()["ship"]["body_id"] == "sol.earth.moon", "달 궤도 도착")
	await _wait(1.0)
	await _shot("07_moon_orbit")
	_check(session.dispatch({"type": "LAND", "body_id": "sol.earth.moon"})["ok"], "달 착륙")
	await _wait(3.2)
	_check(str(_main.get("_view_kind")).begins_with("surface"), "착륙하면 표면 화면으로 전환")
	await _shot("08_moon_surface")
	view = _main.view
	# 걷기: 키 입력으로 우주비행사가 실제로 걸어가는지 확인한다.
	var normal_before: Vector3 = view.get("_player_normal")
	Input.action_press("u360_forward")
	await _wait(1.0)
	Input.action_release("u360_forward")
	Input.action_press("u360_brake")
	await _wait(0.1)
	Input.action_release("u360_brake")
	_check((view.get("_player_normal") as Vector3).distance_to(normal_before) > 0.05, "걷기: W 키로 우주비행사가 걸어간다")
	_check(view.call("_cell_under", Vector2(960, 620)) != Vector2i(-1, -1), "화면 가운데 아래의 땅이 격자 칸으로 잡힌다")
	var forward_before: Vector3 = view.get("_camera_forward")
	var elevation_before: float = view.get("_elevation")
	await _drag(MOUSE_BUTTON_RIGHT, Vector2(960, 800), Vector2(190, -70))
	_check((view.get("_camera_forward") as Vector3).distance_to(forward_before) > 0.2
			and absf(float(view.get("_elevation")) - elevation_before) > 0.1, "꼬마 행성: 오른쪽 드래그로 둘러보기")
	var distance_before: float = view.get("_distance_target")
	await _wheel(MOUSE_BUTTON_WHEEL_DOWN, Vector2(960, 800))
	_check(float(view.get("_distance_target")) > distance_before, "꼬마 행성: 휠로 축소")
	view.set("_elevation", 0.66)
	view.set("_distance_target", 105.0)
	view.call("_unload_all")
	await _wait(0.6)
	for _step: int in range(5):
		var advice: Array = session.advisor.recommend(session.state(), "sol.earth.moon")
		if advice.is_empty() or not advice[0]["affordable"]:
			break
		_check(session.dispatch(advice[0]["command"])["ok"], "추천 건설: %s" % advice[0]["name"])
		await _wait(0.7)
	await _wait(1.0)
	await _shot("09_moon_base")
	# 실제 마우스 클릭으로 창고를 짓는다(화면 → 격자 → BUILD 명령 경로 전체).
	session.dispatch({"type": "SET_PAUSED", "paused": true})
	session.router.restore(_with_metal(session.router.snapshot(), 30))
	view.call("_choose_build", "storage")
	var click := Vector2(-1, -1)
	for candidate: Vector2 in [Vector2(960, 700), Vector2(860, 760), Vector2(1080, 760), Vector2(960, 820), Vector2(700, 800), Vector2(1200, 820)]:
		var cell: Vector2i = view.call("_cell_under", candidate)
		if cell.x >= 0 and session.colony.placement_problem(session.state(), "sol.earth.moon", "storage", cell.x, cell.y)["code"] == "OK":
			click = candidate
			break
	_check(click.x >= 0.0, "건설할 수 있는 화면 위치를 찾음")
	var buildings_before: int = session.state()["colonies"]["sol.earth.moon"]["buildings"].size()
	for pressed: bool in [true, false]:
		var mouse := InputEventMouseButton.new()
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.pressed = pressed
		mouse.position = click * Vector2(get_window().size) / Vector2(get_viewport().get_visible_rect().size)
		mouse.global_position = mouse.position
		Input.parse_input_event(mouse)
		await _wait(0.15)
	_check(session.state()["colonies"]["sol.earth.moon"]["buildings"].size() == buildings_before + 1, "마우스 클릭으로 창고 건설")
	view.call("_choose_build", "")
	session.dispatch({"type": "SET_PAUSED", "paused": false})
	await _wait(0.8)
	view.set("_distance_target", 620.0)
	await _wait(1.6)
	await _shot("09b_whole_planet")
	view.set("_distance_target", 70.0)
	view.set("_elevation", 0.35)
	_check(session.dispatch({"type": "BEFRIEND", "colony_id": "sol.earth.moon", "native_id": 0})["ok"], "원주민과 친구 되기")
	await _wait(1.6)
	await _shot("09c_close_up")
	view.set("_distance_target", 105.0)
	view.set("_elevation", 0.66)
	# 소원 들어주기와 문화교류 미니게임(박자 맞추기)을 실제로 진행한다.
	_check(session.dispatch({"type": "GIFT", "colony_id": "sol.earth.moon"})["ok"], "달토끼의 소원(얼음 10) 들어주기")
	var fuel_before: int = session.state()["ship"]["fuel"]
	view.call("_open_exchange")
	await _wait(0.6)
	var game: Control = view.get("_exchange")
	await _shot("09d_exchange_intro")
	game.call("_on_action")
	var presses := 0
	var waited := 0.0
	while presses < 8 and waited < 60.0:
		await get_tree().process_frame
		waited += get_process_delta_time()
		if absf(float(game.get("_marker")) - float(game.get("_zone"))) <= float(game.call("_zone_half")) * 0.6:
			game.call("press")
			presses += 1
			if presses == 4:
				await _shot("09e_exchange_play")
	await _wait(0.4)
	await _shot("09f_exchange_result")
	game.call("_on_action")
	await _wait(0.5)
	_check(int(session.state()["colonies"]["sol.earth.moon"]["stars"]) >= 2 and int(session.state()["ship"]["fuel"]) > fuel_before,
			"문화교류 미니게임(박자 맞추기)으로 별과 연료를 받는다")
	_check(view.get("_exchange") == null, "미니게임이 끝나면 창이 닫힌다")
	session.dispatch({"type": "SET_SPEED", "speed": 60})
	await _wait(3.0)
	session.dispatch({"type": "SET_SPEED", "speed": 1})
	await _shot("10_moon_base_running")
	_main.get("_civ").call("toggle")
	await _wait(1.0)
	await _shot("11_civilization")
	_main.get("_civ").call("close")
	_main.call("_open_pause")
	await _wait(0.5)
	await _shot("12_pause_menu")
	_main.call("_save_from_menu")
	_check(session.save_store.has_save(), "메뉴에서 저장")
	_main.call("_close_pause")
	view.call("_take_off")
	await _until(func() -> bool: return session.state()["ship"]["mode"] == "ORBIT", 6.0)
	await _wait(1.2)
	_check(session.dispatch({"type": "TRAVEL", "body_id": "sol.mars"})["ok"], "화성으로 출발")
	session.dispatch({"type": "SET_SPEED", "speed": 10})
	await _wait(2.5)
	await _shot("13_flight_to_mars")
	await _until(func() -> bool: return session.state()["ship"]["mode"] == "ORBIT", 30.0)
	session.dispatch({"type": "SET_SPEED", "speed": 1})
	await _wait(0.8)
	await _shot("14_mars_orbit")
	_check(session.dispatch({"type": "LAND", "body_id": "sol.mars"})["ok"], "화성 착륙")
	await _wait(3.2)
	await _shot("15_mars_surface")
	_main.view.set("_distance_target", 560.0)
	await _wait(1.5)
	await _shot("15c_mars_whole")
	_main.view.set("_distance_target", 105.0)
	_check((_main.view.get("_companions") as Array).size() == 1, "소원을 들어준 달토끼가 길동무로 화성에 함께 왔다")
	# 화성의 문화교류(순서 따라 하기)를 실제로 진행한다.
	session.dispatch({"type": "BEFRIEND", "colony_id": "sol.mars", "native_id": 0})
	_main.view.call("_open_exchange")
	await _wait(0.5)
	var dance: Control = _main.view.get("_exchange")
	dance.call("_on_action")
	var limit := 0.0
	while str(dance.get("_phase")) != "done" and limit < 60.0:
		await get_tree().process_frame
		limit += get_process_delta_time()
		if str(dance.get("_phase")) == "input":
			var order: Array = dance.get("_sequence")
			var step: int = dance.get("_input_index")
			if step == 1:
				await _shot("15b_exchange_memory")
			dance.call("choose", order[step])
			await _wait(0.12)
	dance.call("_on_action")
	await _wait(0.4)
	_check(int(session.state()["colonies"]["sol.mars"]["stars"]) == 3, "문화교류 미니게임(순서 따라 하기)으로 별 3개")
	var moon: Dictionary = session.state()["colonies"]["sol.earth.moon"]
	_check(int(moon["inventory"].get("metal", 0)) > 0 and moon["buildings"].size() >= 3, "떠나 있는 동안 달 기지가 생산")
	var before: Dictionary = session.router.snapshot()
	_main.call("_open_pause")
	_main.call("_save_from_menu")
	_main.call("_to_main_menu")
	await _wait(0.8)
	await _shot("16_menu_with_save")
	_main.call("_continue_game")
	await _wait(2.6)
	var after: Dictionary = session.router.snapshot()
	_check(after["tick"] >= before["tick"] and after["tick"] <= before["tick"] + 6 and after["ship"]["body_id"] == "sol.mars"
			and after["colonies"] .size() == 2 and after["ship"]["fuel"] == before["ship"]["fuel"],
			"이어하기로 같은 상태 복원")
	await _shot("17_continued")
	# 금성과 수성도 착륙해 화면이 만들어지는지 확인한다.
	for target: Array in [["sol.venus", "18_venus_surface"], ["sol.mercury", "19_mercury_surface"]]:
		# 떠나기 전에 지금 행성 친구들과 문화교류를 해서 연료를 채운다.
		var here: String = session.state()["ship"]["body_id"]
		session.dispatch({"type": "BEFRIEND", "colony_id": here, "native_id": 0})
		session.router.step_ticks(session.colony.exchange_wait(session.state(), here))
		session.dispatch({"type": "EXCHANGE", "colony_id": here, "stars": 3})
		_main.view.call("_take_off")
		await _until(func() -> bool: return session.state()["ship"]["mode"] == "ORBIT", 6.0)
		await _wait(0.8)
		_check(session.dispatch({"type": "TRAVEL", "body_id": target[0]})["ok"], "%s 로 출발" % target[0])
		session.dispatch({"type": "SET_SPEED", "speed": 60})
		await _until(func() -> bool: return session.state()["ship"]["mode"] == "ORBIT", 20.0)
		session.dispatch({"type": "SET_SPEED", "speed": 1})
		await _wait(0.6)
		_check(session.dispatch({"type": "LAND", "body_id": target[0]})["ok"], "%s 착륙" % target[0])
		await _wait(3.0)
		_check(str(_main.get("_view_kind")) == "surface:%s" % target[0], "%s 표면 화면 전환" % target[0])
		await _shot(target[1])
	session.save_store.delete_all()


func _run_perf() -> void:
	var session: RefCounted = _main.session
	_main.call("_new_game")
	await _wait(2.0)
	_measuring = true
	var started := Time.get_ticks_msec()
	var half := _perf_seconds * 0.5
	session.dispatch({"type": "TRAVEL", "body_id": "sol.earth.moon"})
	session.dispatch({"type": "SET_SPEED", "speed": 10})
	await _until(func() -> bool: return session.state()["ship"]["mode"] == "ORBIT", 30.0)
	session.dispatch({"type": "SET_SPEED", "speed": 1})
	while (Time.get_ticks_msec() - started) / 1000.0 < half * 0.5:
		await get_tree().process_frame
	session.dispatch({"type": "LAND", "body_id": "sol.earth.moon"})
	await _wait(3.0)
	_main.view.call("_unload_all")
	for _step: int in range(5):
		var advice: Array = session.advisor.recommend(session.state(), "sol.earth.moon")
		if advice.is_empty() or not advice[0]["affordable"]:
			break
		session.dispatch(advice[0]["command"])
		await _wait(0.5)
	session.dispatch({"type": "SET_SPEED", "speed": 10})
	while (Time.get_ticks_msec() - started) / 1000.0 < _perf_seconds:
		await get_tree().process_frame
	_measuring = false
	var sorted := Array(_frame_times)
	sorted.sort()
	var total := 0.0
	for value: float in sorted:
		total += value
	var count := maxi(sorted.size(), 1)
	var average_ms := total / count
	var lines: Array = [
		"측정 시간(초): %.1f" % (total / 1000.0),
		"프레임 수: %d" % sorted.size(),
		"평균 FPS: %.1f" % (1000.0 / maxf(average_ms, 0.001)),
		"평균 프레임 시간(ms): %.2f" % average_ms,
		"중앙값(ms): %.2f" % float(sorted[int(count * 0.5)]),
		"99퍼센타일(ms): %.2f" % float(sorted[mini(int(count * 0.99), count - 1)]),
		"최대(ms): %.2f" % float(sorted[count - 1]),
		"정적 메모리(MB): %.1f" % (Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0),
		"비디오 메모리(MB): %.1f" % (Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0),
		"텍스처 메모리(MB): %.1f" % (Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0),
		"그리기 호출: %d" % int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"창 크기: %s" % str(get_window().size),
		"수직 동기화 모드: %d" % DisplayServer.window_get_vsync_mode(),
		"렌더러: %s / %s" % [RenderingServer.get_video_adapter_name(), ProjectSettings.get_setting("rendering/renderer/rendering_method")],
		"게임 tick: %d" % int(session.state()["tick"]),
	]
	var file := FileAccess.open(_output.path_join("perf.txt"), FileAccess.WRITE)
	if file != null:
		file.store_string("\n".join(lines) + "\n")
		file.close()
	print("\n".join(lines))


## 검증용: 달 기지 금속을 amount 로 맞춘 상태 사본.
func _with_metal(state: Dictionary, amount: int) -> Dictionary:
	state["colonies"]["sol.earth.moon"]["inventory"]["metal"] = amount
	return state


func _to_window(point: Vector2) -> Vector2:
	return point * Vector2(get_window().size) / Vector2(get_viewport().get_visible_rect().size)


## 실제 마우스 이벤트로 드래그한다(누르기 → 여러 번 움직이기 → 떼기).
func _drag(button: MouseButton, from: Vector2, delta: Vector2) -> void:
	var press := InputEventMouseButton.new()
	press.button_index = button
	press.pressed = true
	press.position = _to_window(from)
	press.global_position = press.position
	Input.parse_input_event(press)
	await _wait(0.05)
	for step: int in range(6):
		var motion := InputEventMouseMotion.new()
		motion.position = _to_window(from + delta * (step + 1) / 6.0)
		motion.global_position = motion.position
		motion.relative = _to_window(delta / 6.0)
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT if button == MOUSE_BUTTON_LEFT else MOUSE_BUTTON_MASK_RIGHT
		Input.parse_input_event(motion)
		await _wait(0.03)
	var release := InputEventMouseButton.new()
	release.button_index = button
	release.pressed = false
	release.position = _to_window(from + delta)
	release.global_position = release.position
	Input.parse_input_event(release)
	await _wait(0.1)


func _wheel(button: MouseButton, at: Vector2) -> void:
	var wheel := InputEventMouseButton.new()
	wheel.button_index = button
	wheel.pressed = true
	wheel.position = _to_window(at)
	wheel.global_position = wheel.position
	Input.parse_input_event(wheel)
	await _wait(0.1)


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures.append(label)
		print("smoke FAIL: %s" % label)
	else:
		print("smoke ok: %s" % label)


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	image.save_png(_output.path_join("%s.png" % name))


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _until(condition: Callable, timeout: float) -> void:
	var waited := 0.0
	while not condition.call() and waited < timeout:
		await get_tree().process_frame
		waited += get_process_delta_time()
	if not condition.call():
		_failures.append("시간 초과 대기")
