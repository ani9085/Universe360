extends Control
## 서윤이 맡긴 첫 편지의 봉투 뒷면. 한가운데에는 할머니를 떠올리며 고른 그림이, 둘레에는 편지를 받은 이웃들이 하나씩 보탠 그림이 있다.
## 그림은 전한 편지의 수(mail)에서 나온다. 따로 적어 두는 것은 한가운데의 그림(mark) 하나뿐이다.

const Schema := preload("res://src/contracts/schema.gd")
const Doodles := preload("res://src/content/doodles.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const Crayon := preload("res://scenes/ui/crayon.gd")

const WIDE := Vector2(348, 216)          ## 앞면(first_envelope.gd)과 같은 크기
const RIM := 8.0
const STEP := 26.0
const CELL := Vector2(31, 33)
const HEART := Vector2(136, 72)          ## 한가운데 그림의 크기

var shown := 0.0:              ## 그려진 그림의 수. 소수 자리는 마지막 그림을 얼마나 그렸는지
	set(value):
		shown = value
		queue_redraw()
var pictures: Array = []
var _times := 1.0


## [{place, name, lines}] 맨 앞은 한가운데의 그림, 그 뒤는 편지를 받은 차례. 국장님은 그림을 보태지 않는다
## mail 과 mark 는 친구의 컴퓨터처럼 상태가 조금 늦게 바뀌는 곳에서 방금 한 일을 바로 보여 줄 때 준다
static func gather(session: RefCounted, mail: int = -1, mark: String = "") -> Array:
	var state: Dictionary = session.state()
	var count: int = int(state["mail"]) if mail < 0 else mail
	if mark.is_empty():
		mark = state["mark"]
	var out: Array = []
	for index: int in range(mini(count, session.worlds.delivery_count())):
		var post: Dictionary = session.worlds.delivery(index)
		if post["to"] == Schema.EARTH:
			continue
		out.append({"place": post["to"], "name": post["to_name"], "lines": ([] if mark.is_empty() else Doodles.mark(mark)) if index == 0 else Doodles.of(post["to"]).get("lines", [])})
	return out


## 정말 그려진 그림의 수. 한가운데를 아직 고르지 않았으면 빈칸은 세지 않는다
static func drawn(session: RefCounted) -> int:
	return gather(session).filter(func(one: Dictionary) -> bool: return not one["lines"].is_empty()).size()


func setup(session: RefCounted, times: float = 1.0, mail: int = -1, mark: String = "") -> Control:
	_times = times
	custom_minimum_size = WIDE * times
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pictures = gather(session, mail, mark)
	shown = pictures.size()
	return self


## 마지막 그림을 지금 그려 넣는다
func add_last(seconds: float, wait: float = 0.0) -> void:
	shown = pictures.size() - 1
	var tween := create_tween()
	tween.tween_interval(wait)
	tween.tween_property(self, "shown", float(pictures.size()), seconds)


## number 번째 그림이 놓이는 자리(이 그림판의 좌표). 0 은 한가운데, 1 부터 위 왼쪽에서 시계 방향으로 돈다
func spot(number: int) -> Vector2:
	return (_seat(number) + Vector2(6, 8)) * _times


static func _seat(number: int) -> Vector2:
	if number == 0:
		return Vector2(168, 100)
	var at := number - 1
	if at < 8:                                        # 윗줄 여덟
		return Vector2(28 + at * 40, 32 + absf(at - 3.5) * -1.2)
	if at < 12:                                       # 오른쪽 넷
		return Vector2(272 + (at % 2) * 40, 77 + (at - 8) / 2 * 43)
	if at < 19:                                       # 아랫줄 일곱(오른쪽에서 왼쪽으로)
		return Vector2(300 - (at - 12) * 44, 167)
	return Vector2(66 - (at % 2) * 40, 120 - (at - 19) / 2 * 43)      # 왼쪽 넷(아래에서 위로)


func _draw() -> void:
	draw_set_transform(Vector2(6, 8) * _times, 0.018, Vector2.ONE * _times)
	var card := WIDE - Vector2(12, 16)
	draw_rect(Rect2(Vector2(2, 4), card), Color(Ui.NIGHT, 0.20))
	draw_rect(Rect2(Vector2.ZERO, card), Ui.STAMP_PAPER)
	Crayon.airmail(self, card, RIM, STEP)
	# 덮개가 접힌 자국
	for side: float in [0.0, 1.0]:
		draw_line(Vector2(card.x * side, RIM), Vector2(card.x * 0.5, card.y * 0.60), Color(Ui.PAPER_EDGE, 0.45), 1.6, true)
	for number: int in range(pictures.size()):
		var grown := clampf(shown - number, 0.0, 1.0)
		if grown <= 0.0:
			break
		var lines: Array = pictures[number]["lines"]
		if number == 0:
			Crayon.doodle(self, lines, _seat(0), HEART, Crayon.BLACK, 3.0, 3, grown)
		else:
			Crayon.doodle(self, lines, _seat(number), CELL, Crayon.STICKS[number % Crayon.STICKS.size()], 2.1, number, grown)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
