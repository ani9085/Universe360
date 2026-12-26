extends Node
## 휴대폰과 태블릿에서 화면이 부드럽게 넘어가는지 보고, 3D 를 그리는 단계(src/ui/finish.gd)를 스스로 고른다.
## 버거우면 한 단계 내리고, 아주 넉넉하면 한 단계 올려 본다. 올렸다가 버거웠던 단계로는 다시 올리지 않는다.
## 찾은 단계는 설정에 남아서 다음에 켤 때 거기에서 시작한다.

const Finish := preload("res://src/ui/finish.gd")
const Settings := preload("res://src/ui/settings.gd")

const WINDOW := 4.0                ## 이만큼(초) 지켜본 다음에 정한다
const REST := 3.0                  ## 장면이 바뀌면 이만큼은 재지 않는다(그림을 올리느라 잠깐 느리다)
const GOAL := 60.0                 ## 화면을 1초에 넘기는 수. 더 빨리 넘기면 전지만 닳는다
const SLOW := 0.82                 ## 바라는 빠르기의 이만큼도 안 되면 버거운 것
const EASY_MS := 5.0               ## 그래픽 장치가 한 장에 이만큼도 안 걸리면 넉넉한 것

var busy := Callable()             ## () → 지금은 재지 않을 때인가
var _time := 0.0
var _frames := 0
var _gpu := 0.0
var _rest := REST
var _slow := 0
var _easy := 0


func _ready() -> void:
	set_process(Finish.handheld() and Finish.pinned() < 0)
	if not is_processing():
		return
	Engine.max_fps = int(GOAL)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)


func rest() -> void:
	_rest = REST
	_time = 0.0
	_frames = 0
	_gpu = 0.0


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		rest()


func _process(delta: float) -> void:
	if busy.is_valid() and busy.call():
		rest()
		return
	if _rest > 0.0:
		_rest -= delta
		return
	_time += delta
	_frames += 1
	_gpu += RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
	if _time < WINDOW:
		return
	var told := judge(_frames / _time, _gpu / _frames, _goal(), Finish.step, int(Settings.value("step_best")), Finish.HAND.size() - 1)
	_time = 0.0
	_frames = 0
	_gpu = 0.0
	_slow = _slow + 1 if told > 0 else 0
	_easy = _easy + 1 if told < 0 else 0
	if _slow >= 2:
		_slow = 0
		_turn(1)
	elif _easy >= 4:
		_easy = 0
		_turn(-1)


## 한 번 지켜본 결과: 1 버겁다, -1 넉넉하다, 0 알맞다.
## best: 이 기기에서 버겁지 않다고 알려진 가장 고운 단계. gpu 가 0 이면 이 기기는 그리는 시간을 알려 주지 않는 것이라 올려 보지 않는다.
static func judge(fps: float, gpu: float, goal: float, step: int, best: int, last: int) -> int:
	if fps < goal * SLOW:
		return 1 if step < last else 0
	return -1 if step > best and gpu > 0.0 and gpu < EASY_MS and fps > goal * 0.95 else 0


func _goal() -> float:
	var most := DisplayServer.screen_get_refresh_rate()
	return minf(GOAL, most) if most > 1.0 else GOAL


func _turn(by: int) -> void:
	var next := clampi(Finish.step + by, 0, Finish.HAND.size() - 1)
	# 내려갈 때는 지금 단계가 버거웠다는 뜻이다. 다시는 그만큼 곱게 그리지 않는다
	Settings.found_step(next, next if by > 0 else int(Settings.value("step_best")))
	print("그리기 단계 %d (3D 배율 %.2f)" % [next, Finish.sharpness()])
	rest()
