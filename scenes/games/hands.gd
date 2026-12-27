extends Node3D
## 가위바위보 장갑 손 하나. 구호에 맞춰 흔들리다가 고른 모양을 내민다.

const Clay := preload("res://scenes/common/clay.gd")
const SHAPES := ["scissors", "rock", "paper"]
const NAMES := ["가위", "바위", "보"]
const SIZE := 3.1

var shape := 1
var home := Vector3.ZERO
var _parts: Array = []
var _time := 0.0
var _bounce := 0.0
var _push := 0.0
var _fall := 0.0


## 0 가위 1 바위 2 보.  a 가 b 를 이기면 1, 지면 -1, 비기면 0
static func judge(a: int, b: int) -> int:
	if a == b:
		return 0
	return 1 if (a - b + 3) % 3 == 1 else -1


## 그 손을 이기는 손
static func beats(shape_: int) -> int:
	return (shape_ + 1) % 3


func setup(at: Vector3, turn: float) -> Node3D:
	home = at
	position = at
	rotation.y = turn
	for name_: String in SHAPES:
		var part := Clay.part("hands", name_)
		part.scale = Vector3.ONE * SIZE
		part.position.y = -0.7 * SIZE
		add_child(part)
		_parts.append(part)
	show_shape(1)
	return self


func show_shape(number: int) -> void:
	shape = number
	for slot: int in range(_parts.size()):
		_parts[slot].visible = slot == number


## 구호 한 박: 위로 튀었다 내려온다.
func beat() -> void:
	_bounce = 1.0


func win() -> void:
	_push = 1.0


func lose() -> void:
	_fall = 1.0


func rest() -> void:
	_push = 0.0
	_fall = 0.0


func update(delta: float, calm: bool = false) -> void:
	_time += delta
	_bounce = move_toward(_bounce, 0.0, delta * 3.2)
	var lift := sin((1.0 - _bounce) * PI) * 1.5 if _bounce > 0.0 else 0.0
	var idle := 0.0 if calm else sin(_time * 2.2 + home.x) * 0.16
	position = home + Vector3(-signf(home.x) * _push * 0.9, lift + idle - _fall * 0.9, _push * 1.2)
	rotation.z = signf(home.x) * -_fall * 0.7 + (0.0 if calm else sin(_time * 1.7) * 0.04)
	scale = Vector3.ONE * (1.0 + _push * 0.14 - _fall * 0.12)
