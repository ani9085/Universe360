extends Control
## 지워진 편지의 글. 몇 마디는 잉크 얼룩에 가려 있다가 받는 이를 찾으면 걷힌다.
## 진짜 글을 그대로 적고 그 위에 얼룩을 덮으므로, 얼룩이 걷혀도 줄이 바뀌지 않는다.

const Say := preload("res://src/core/say.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const LostMail := preload("res://src/content/lost_mail.gd")
const Ink := preload("res://scenes/ui/ink.gd")

var clean := 0.0:
	set(value):
		clean = value
		_cover.queue_redraw()
var _label: Label
var _cover := Control.new()
var _hidden: Array = []


func setup(body: String, wide: float, high: int) -> Control:
	body = Say.tight(body)
	_hidden = LostMail.blots(body)
	_label = Ui.letter(LostMail.bare(body), wide, high)
	add_child(_label)
	_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cover.draw.connect(_draw_blots)
	add_child(_cover)
	_label.minimum_size_changed.connect(_fit)
	_label.resized.connect(_fit)
	_fit()
	return self


func _fit() -> void:
	custom_minimum_size = _label.get_combined_minimum_size()
	_label.size = custom_minimum_size
	_cover.size = custom_minimum_size
	_cover.queue_redraw()


## 가려진 말의 네모. 줄이 바뀌면 줄마다 하나씩이다
func covered() -> Array:
	# 라벨의 글에는 낱말이 끊기지 않게 하는 보이지 않는 글자(Ui.keep)가 끼어 있어서 그만큼 번호가 밀린다
	var seen: Array[int] = []
	for index: int in range(_label.text.length()):
		if _label.text.unicode_at(index) != Ui.GLUE:
			seen.append(index)
	var out: Array = []
	for span: Array in _hidden:
		var area := Rect2()
		for index: int in range(span[0], span[1]):
			var box: Rect2 = _label.get_character_bounds(seen[index])
			if box.size.x <= 0.0:
				continue
			if area.size.x > 0.0 and absf(box.position.y - area.position.y) > 4.0:
				out.append(area)
				area = Rect2()
			area = box if area.size.x <= 0.0 else area.merge(box)
		if area.size.x > 0.0:
			out.append(area)
	return out


func _draw_blots() -> void:
	var left := 1.0 - clean
	if left <= 0.0:
		return
	var ink := Ink.new()
	var number := 0
	for area: Rect2 in covered():
		number += 1
		var box := Rect2(area.position + Vector2(-3, area.size.y * 0.14), Vector2(area.size.x + 6.0, area.size.y * 0.74))
		_cover.draw_rect(box, Color(Ui.PAPER, left))
		var steps := maxi(ceili(box.size.x / (box.size.y * 0.42)), 2)
		for step: int in range(steps):
			var far := box.size.y * (0.56 + sin(step * 1.7 + number * 3.0) * 0.07)
			var side := minf(far * 0.85, box.size.x * 0.5)          # 옆에 있는 보이는 글자까지 덮지 않는다
			var at := box.position + Vector2(lerpf(side, box.size.x - side, step / float(steps - 1)), box.size.y * (0.5 + sin(step * 2.4 + number) * 0.07))
			_blot(ink, at, far, left, step + number * 5)
	ink.flush(_cover)


func _blot(ink: Ink, at: Vector2, radius: float, left: float, shake: int) -> void:
	var points := PackedVector2Array()
	for index: int in range(20):
		var angle := TAU * index / 20.0
		points.append(at + Vector2.from_angle(angle) * radius * (1.0 + sin(angle * 3.0 + shake) * 0.12 + sin(angle * 5.0 + shake * 2.0) * 0.08))
	ink.blob(at, points, Color(Ui.INK.lerp(Ui.AIRBLUE, 0.35), left))
