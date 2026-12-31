extends Node
## 블랙홀에 끌려가는 길. 블랙홀 중계소에서 더 다가갈 수 없을 만큼 당겨 보거나 까만 원을 누르면 한 걸음씩 가까워진다.
##   첫걸음  배의 시계가 느려진다        둘째  배가 끌려간다. 아직 돌아 나올 수 있다        셋째  지평선을 넘어 숨은 행성으로
## 가만히 두면 배는 제자리로 돌아온다. 한 번 다녀온 뒤에는 둘째 걸음부터 시작한다.

const Say := preload("res://src/core/say.gd")
const Schema := preload("res://src/contracts/schema.gd")
const Maker := preload("res://src/content/maker.gd")
const Shared := preload("res://src/link/shared_trip.gd")
const Settings := preload("res://src/ui/settings.gd")
const Sfx := preload("res://src/ui/sfx.gd")
const Touch := preload("res://src/ui/touch.gd")

const NEAREST := 9.0                 ## 여느 때 다가갈 수 있는 데까지
const STEPS := [9.0, 7.4, 6.0]       ## 걸음마다 카메라의 거리
const PULL := 3.0                    ## 걸음 하나에 드는, 바퀴를 굴린 칸 수
const REST := 1.1                    ## 걸음 사이에 쉬는 시간(초). 바퀴를 한 번에 굴려도 글을 읽을 틈이 있다
const LET_GO := 14.0                 ## 이만큼 가만히 두면 돌아온다
const DIVE := 1.7                    ## 지평선을 넘는 장면(초)

var step := 0
var diving := false

var _view: Node3D
var _main: Node
var _session: RefCounted
var _pulled := 0.0
var _quiet := 99.0
var _told: Array = []                ## 끌려가는 동안 한 말. 다음 걸음에서는 지난 말이 되므로 거둔다


func setup(view: Node3D, session: RefCounted, main: Node) -> Node:
	_view = view
	_session = session
	_main = main
	return self


## 여기서 끌려갈 수 있는가. 대결 중이거나 체험판이면 아무 일도 없다
func open() -> bool:
	return _main.duel == null and _session.maker.open(_session.state())


func closest() -> float:
	return NEAREST if step == 0 else float(STEPS[mini(step, STEPS.size() - 1)])


func _process(delta: float) -> void:
	_quiet += delta
	if step > 0 and not diving and _quiet > LET_GO:
		let_go()


func let_go() -> void:
	step = 0
	_pulled = 0.0
	if not _told.is_empty():
		_main.say_now("", _told)
		_told.clear()


func _tell(words: String) -> void:
	_main.say_now(words, _told)
	_told = [words]


## 돌아 나오는 법. 손에 든 기기에 맞추어 말한다
static func way_out() -> String:
	if Touch.on:
		return Say.t("우주선이 끌려가요! 돌아 나오려면 두 손가락을 오므려요.")
	if not Input.get_connected_joypads().is_empty():
		return Say.t("우주선이 끌려가요! 돌아 나오려면 십자 단추 위쪽이나 ↑를 눌러요.")
	return Say.t("우주선이 끌려가요! 돌아 나오려면 마우스 휠을 아래로 굴리거나 ↑를 눌러요.")


## 다가가려고 했다. much 가 쌓여 한 걸음이 되면 참
func pull(much: float) -> bool:
	if diving or not open() or (_quiet < REST and step > 0):
		return false
	_pulled += much
	if _pulled < PULL:
		return false
	_pulled = 0.0
	_quiet = 0.0
	step = maxi(step + 1, 2 if Maker.found(_session.state()) else 1)
	match step:
		1:
			Sfx.play("tock", 0.8, 0.7)
			_tell(Say.t("배의 시계가 조금 느려졌어요. 무거운 것 곁에서는 시간이 천천히 가요."))
		2:
			Sfx.play("thud", 0.8)
			_tell(way_out())
		_:
			_fall()
	return true


func _fall() -> void:
	if _session.visiting():
		_main.toast(Shared.refusal("CAPTAIN_ONLY"), "error")
		step = 2
		return
	if not _main.friends_ready():
		step = 2
		return
	diving = true
	Sfx.play("whoosh", 1.0, 0.6)
	_tell(Say.t("여기부터는 아무도 본 적이 없어서, 이다음은 지어낸 이야기예요."))
	if Settings.value("calm"):
		_cross()
		return
	_view.dive(DIVE)
	var tween := create_tween()
	tween.tween_interval(DIVE - 0.25)
	tween.tween_callback(_cross)


func _cross() -> void:
	_main.blink(func() -> void: _session.dispatch({"type": "HOLE"}), true)
