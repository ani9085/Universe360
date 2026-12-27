extends Control
## 이웃들의 글자. 글자마다 말마다 정한 뼈대(첫소리) 위에 표시(홀소리)와 꼬리(끝소리)를 붙여 그린다.
## 같은 소리는 늘 같은 글자다. 지구의 어느 글자도 아니다.

const Ui := preload("res://src/ui/ui_kit.gd")
const Alien := preload("res://src/content/alien.gd")
const SPOTS: Array = [Vector2(0.5, 0.06), Vector2(0.94, 0.3), Vector2(0.94, 0.74), Vector2(0.06, 0.3), Vector2(0.06, 0.74), Vector2(0.5, 0.5)]

var _raw := ""
var _hand: Array = ["orbit", "dot", ""]
var _tall := 34.0
var _ink := Ui.INK
var _on := ""
var _v := ""


static func width_of(raw: String, tall: float) -> float:
	return raw.length() * tall * 1.02 + tall * 0.1


func setup(raw: String, how: Dictionary, tall: float = 34.0, ink: Color = Ui.INK) -> Control:
	_raw = raw
	_hand = how["hand"]
	_on = how["on"]
	_v = how["v"]
	_tall = tall
	_ink = ink
	custom_minimum_size = Vector2(width_of(raw, tall), tall * 1.16)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	return self


func set_ink(ink: Color) -> void:
	_ink = ink
	queue_redraw()


func _draw() -> void:
	var wide := maxf(_tall * 0.085, 2.0)
	for index: int in range(_raw.length()):
		var bits: Array = Alien.parts(_raw[index])
		var at := Vector2(_tall * (0.08 + 1.02 * index), _tall * 0.08)
		if bits.is_empty():
			continue
		var on := _on.find(Alien.ON[int(bits[0])])
		var mid := _v.find(Alien.MID[int(bits[1])])
		on = on if on >= 0 else int(bits[0]) % 4
		mid = mid if mid >= 0 else int(bits[1]) % 5
		for line: PackedVector2Array in _bone(_hand[0], on):
			_stroke(line, at, wide)
		_mark(_hand[1], at + SPOTS[mid % SPOTS.size()] * _tall, wide)
		if int(bits[2]) > 0:
			var end := at + Vector2(0.62, 0.98) * _tall
			if int(bits[2]) % 2 == 0:
				draw_line(end, end + Vector2(0.24, 0.0) * _tall, _ink, wide, true)
			else:
				draw_circle(end, wide * 0.8, _ink, true, -1.0, true)
	var last := _tall * (0.02 + 1.02 * _raw.length())
	match _hand[2]:
		"base":
			draw_line(Vector2(_tall * 0.08, _tall * 1.11), Vector2(last, _tall * 1.11), _ink, wide * 0.55, true)
		"top":
			draw_line(Vector2(_tall * 0.08, _tall * 0.03), Vector2(last, _tall * 0.03), _ink, wide * 0.8, true)
		"thread":
			draw_line(Vector2(_tall * 0.02, _tall * 0.58), Vector2(last, _tall * 0.58), Color(_ink, 0.45), wide * 0.5, true)


func _stroke(line: PackedVector2Array, at: Vector2, wide: float) -> void:
	var out := PackedVector2Array()
	for point: Vector2 in line:
		out.append(at + (Vector2(0.14, 0.16) + point * Vector2(0.72, 0.7)) * _tall)
	draw_polyline(out, _ink, wide, true)
	draw_circle(out[0], wide * 0.5, _ink, true, -1.0, true)
	draw_circle(out[-1], wide * 0.5, _ink, true, -1.0, true)


func _mark(kind: String, at: Vector2, wide: float) -> void:
	match kind:
		"dot":
			draw_circle(at, wide * 0.95, _ink, true, -1.0, true)
		"ring":
			draw_arc(at, wide * 1.15, 0.0, TAU, 16, _ink, wide * 0.6, true)
		"two":
			for side: float in [-1.0, 1.0]:
				draw_circle(at + Vector2(side * wide * 0.95, 0.0), wide * 0.68, _ink, true, -1.0, true)
		"bar":
			draw_line(at - Vector2(wide * 1.5, 0.0), at + Vector2(wide * 1.5, 0.0), _ink, wide * 0.9, true)
		"tick":
			draw_line(at + Vector2(-wide, wide), at + Vector2(wide, -wide), _ink, wide * 0.9, true)


static func _arc(center: Vector2, radius: float, from: float, to: float, steps: int = 18) -> PackedVector2Array:
	var out := PackedVector2Array()
	for step: int in range(steps + 1):
		var turn := lerpf(from, to, float(step) / steps) * TAU
		out.append(center + Vector2(cos(turn), sin(turn)) * radius)
	return out


static func _line(points: Array) -> PackedVector2Array:
	return PackedVector2Array(points)


## 네모(0~1) 안의 뼈대. n: 몇째 첫소리인지
static func _bone(kind: String, n: int) -> Array:
	var c := Vector2(0.5, 0.5)
	match kind:
		"paw":          # 발자국: 큰 동그라미와 발가락
			var out: Array = [_arc(Vector2(0.5, 0.66), 0.27, 0.0, 1.0)]
			for toe: int in range(n % 4 + 1):
				var turn := -0.25 + (toe - (n % 4) * 0.5) * 0.13
				out.append(_arc(Vector2(0.5, 0.66) + Vector2(cos(turn * TAU), sin(turn * TAU)) * 0.5, 0.07, 0.0, 1.0, 10))
			return out
		"zig":
			return [[_line([Vector2(0, 0.2), Vector2(0.5, 0.0), Vector2(0.5, 1.0), Vector2(1, 0.8)])], [_line([Vector2(0, 0), Vector2(1, 0.33), Vector2(0, 0.66), Vector2(1, 1)])],
					[_line([Vector2(0, 1), Vector2(0.33, 0), Vector2(0.66, 1), Vector2(1, 0)])], [_line([Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)])]][n % 4]
		"loop":
			var flip := -1.0 if n % 2 == 1 else 1.0
			var out: Array = [_arc(c + Vector2(0.0, 0.18 * flip), 0.3, 0.0, 1.0), _line([Vector2(0.2, 0.5 - 0.5 * flip), c + Vector2(0.0, -0.12 * flip), Vector2(0.8, 0.5 - 0.5 * flip)])]
			if n >= 2:
				out.append(_arc(c + Vector2(0.0, 0.18 * flip), 0.13, 0.0, 1.0, 12))
			return out
		"step":
			return [[_line([Vector2(0, 1), Vector2(0, 0.5), Vector2(0.5, 0.5), Vector2(0.5, 0), Vector2(1, 0)])], [_line([Vector2(0, 0), Vector2(0.5, 0), Vector2(0.5, 0.5), Vector2(1, 0.5), Vector2(1, 1)])],
					[_line([Vector2(0, 0), Vector2(0, 1), Vector2(1, 1)]), _line([Vector2(0.45, 0.1), Vector2(0.45, 0.6), Vector2(1, 0.6)])], [_line([Vector2(0, 0.3), Vector2(1, 0.3)]), _line([Vector2(0.5, 0.3), Vector2(0.5, 1), Vector2(1, 1)])]][n % 4]
		"spiral":
			var out := PackedVector2Array()
			var laps := 1.1 + 0.32 * (n % 4)
			for step: int in range(37):
				var t := step / 36.0
				var turn := (t * laps + 0.25 * n) * TAU * (-1.0 if n % 2 == 1 else 1.0)
				out.append(c + Vector2(cos(turn), sin(turn)) * (0.08 + 0.42 * t))
			return [out]
		"orbit":
			var out: Array = [_arc(c, 0.46, 0.0, 1.0)]
			if n == 1:
				out.append(_line([Vector2(0.04, 0.5), Vector2(0.96, 0.5)]))
			elif n == 2:
				out.append(_arc(c, 0.2, 0.0, 1.0, 14))
			elif n >= 3:
				out.append(_line([Vector2(0.2, 0.2), Vector2(0.8, 0.8)]))
			return out
		"wave":
			var out: Array = []
			for row_: int in range([1, 2, 3, 2][n % 4]):
				var line := PackedVector2Array()
				var level: float = [[0.5], [0.3, 0.7], [0.15, 0.5, 0.85], [0.2, 0.82]][n % 4][row_]
				for step: int in range(19):
					line.append(Vector2(step / 18.0, level + sin(step / 18.0 * TAU * (1.0 if n % 4 != 3 else 0.5) + (0.0 if row_ % 2 == 0 or n != 3 else PI)) * 0.12))
				out.append(line)
			return out
		"arc":
			var out: Array = []
			for ring: int in range(2 if n < 2 else 3):
				out.append(_arc(Vector2(0.5, 0.95 if n % 2 == 0 else 0.05), 0.24 + ring * 0.22, 0.5 if n % 2 == 0 else 0.0, 1.0 if n % 2 == 0 else 0.5))
			return out
		"leaf":
			var out: Array = [_arc(Vector2(0.85, 0.5), 0.6, 0.4, 0.6), _arc(Vector2(0.15, 0.5), 0.6, -0.1, 0.1)]
			out.append(_line([Vector2(0.5, 0.15), Vector2(0.5, 1.0)]))
			for vein: int in range(n % 4):
				out.append(_line([Vector2(0.5, 0.36 + vein * 0.2), Vector2(0.72, 0.24 + vein * 0.2)]))
			return out
		"petal":
			var out: Array = []
			for petal: int in range(3 + n % 4):
				var turn := float(petal) / (3 + n % 4) - 0.25
				out.append(_arc(c + Vector2(cos(turn * TAU), sin(turn * TAU)) * 0.3, 0.17, turn + 0.55, turn + 1.45, 14))
			return out
		"bars":
			var out: Array = []
			for bar: int in range(4):
				var tall: float = [[1.0, 0.4, 0.4, 1.0], [0.4, 1.0, 0.4, 1.0], [1.0, 0.7, 0.4, 0.2], [0.4, 1.0, 1.0, 0.4]][n % 4][bar]
				out.append(_line([Vector2(0.08 + bar * 0.28, 0.5 - tall * 0.5), Vector2(0.08 + bar * 0.28, 0.5 + tall * 0.5)]))
			return out
		"drop":
			var out: Array = [_arc(Vector2(0.5, 0.64), 0.33, -0.12, 0.62), _line([Vector2(0.74, 0.41), Vector2(0.5, 0.0), Vector2(0.26, 0.41)])]
			if n == 1:
				out.append(_arc(Vector2(0.5, 0.64), 0.12, 0.0, 1.0, 12))
			elif n == 2:
				out.append(_line([Vector2(0.3, 0.64), Vector2(0.7, 0.64)]))
			elif n >= 3:
				out.append(_line([Vector2(0.5, 0.4), Vector2(0.5, 0.86)]))
			return out
		"cross":
			var out: Array = [_line([Vector2(0.5, 0.0), Vector2(0.5, 1.0)])]
			out.append(_line([Vector2(0.0, [0.5, 0.25, 0.75, 0.5][n % 4]), Vector2(1.0, [0.5, 0.25, 0.75, 0.5][n % 4])]))
			if n % 4 == 3:
				out.append(_line([Vector2(0.18, 0.18), Vector2(0.82, 0.82)]))
			elif n % 4 != 0:
				out.append(_arc(Vector2(0.5, 0.75 if n % 4 == 1 else 0.25), 0.22, 0.0, 1.0, 14))
			return out
		"grid":
			var out: Array = [_line([Vector2(0.05, 0.05), Vector2(0.95, 0.05), Vector2(0.95, 0.95), Vector2(0.05, 0.95), Vector2(0.05, 0.05)])]
			if n % 4 in [1, 3]:
				out.append(_line([Vector2(0.05, 0.5), Vector2(0.95, 0.5)]))
			if n % 4 in [2, 3]:
				out.append(_line([Vector2(0.5, 0.05), Vector2(0.5, 0.95)]))
			return out
		"poly":
			var sides := 3 + n % 4
			var out := PackedVector2Array()
			for corner: int in range(sides + 1):
				var turn := (float(corner) / sides - 0.25) * TAU
				out.append(c + Vector2(cos(turn), sin(turn)) * 0.5)
			return [out]
		"branch":
			var out: Array = [_line([Vector2(0.5, 1.0), Vector2(0.5, 0.1)])]
			for twig: int in range(n % 4 + 1):
				var side := 1.0 if twig % 2 == 0 else -1.0
				out.append(_line([Vector2(0.5, 0.75 - twig * 0.18), Vector2(0.5 + 0.38 * side, 0.5 - twig * 0.18)]))
			return out
	return [_arc(c, 0.45, 0.0, 1.0)]
