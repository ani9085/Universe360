extends "res://scenes/ui/sheet.gd"
## 만든이의 행성의 기송관 노선도. 가운데가 마을, 둘레 넷이 놀이가 열리는 정거장, 아래 가운데가 행성의 반대쪽 끝이다.
## 정거장 앞에서 열면 타는 곳이고, 지도 글쇠로 열면 이 행성의 지도를 겸해서 하얀 구멍으로 나가는 단추가 함께 있다.

const Maker := preload("res://src/content/maker.gd")
const Games := preload("res://scenes/games/registry.gd")

const WIDE := 960.0
const STOP := Vector2(296, 92)
const HIGH := 372.0

var _main: Node
var _yard: Node3D
var _at := -1
var _map: Control


func setup_tubes(main: Node, yard: Node3D, at: int) -> void:
	_main = main
	_yard = yard
	_at = at
	setup(Say.t("기송관 노선도"), WIDE + 80.0, {"subtitle": Say.t("유리통에 들어가 서면 바람이 저쪽 정거장까지 밀어 줘요.") if at >= 0 else Say.t("우주 지도에는 없는 곳이라, 여기서는 이 노선도가 지도예요.")})
	_map = Control.new()
	_map.custom_minimum_size = Vector2(WIDE, HIGH)
	_map.draw.connect(_draw_map)
	body.add_child(_map)
	var maker: Dictionary = main.session.state()["maker"]
	var first: Control = null
	for index: int in range(Maker.STATIONS):
		var made := _stop(index, maker)
		made.position = _spot(index) - STOP * 0.5
		_map.add_child(made)
		if first == null and not made.disabled:
			first = made
	body.add_child(Ui.para(Say.t("파리 땅속에는 정말로 편지를 나르는 기송관이 있었어요. 가장 길 때는 427킬로미터나 되었고, 1984년까지 썼어요."), WIDE, Ui.SMALL, Ui.INK_SOFT))
	if at < 0:
		var foot := Ui.row(16)
		var out := Ui.action(Say.t("하얀 구멍으로 나가기"), func() -> void: main.leave_desk())
		var told := Ui.para(Say.t("로켓을 타면 하얀 구멍으로 튀어나가요. 들어온 블랙홀 곁으로 돌아가요."), WIDE - 16.0 - out.get_combined_minimum_size().x, Ui.BODY)
		told.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		foot.add_child(told)
		out.set_meta("act", "leave")
		foot.add_child(out)
		body.add_child(foot)
		keep_in_reach(foot)
	if first != null:
		Ui.focus(first)


func _spot(index: int) -> Vector2:
	var left := STOP.x * 0.5
	var right := WIDE - left
	var middle := WIDE * 0.5
	return [Vector2(middle, HIGH * 0.5 - 46.0), Vector2(left, STOP.y * 0.5), Vector2(right, STOP.y * 0.5), Vector2(right, HIGH - STOP.y * 0.5), Vector2(left, HIGH - STOP.y * 0.5), Vector2(middle, HIGH - STOP.y * 0.5)][index]


func _stop(index: int, maker: Dictionary) -> Button:
	var here := index == _at
	var made := Ui.choice("", here, func() -> void: _yard.ride(index, _at))
	made.size = STOP
	made.custom_minimum_size = STOP
	made.disabled = here
	made.set_meta("stop", index)
	var ink := Ui.PAPER if here else Ui.INK
	if here:
		made.add_theme_stylebox_override("disabled", made.get_theme_stylebox("normal"))
	var name_ := Maker.stop_name(index)
	var words := Ui.text(name_, Ui.fitted(name_, "bold", Ui.BODY + 2, STOP.x - 40.0), ink, true)
	var lines := Ui.column(4)
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	lines.position = Vector2(20, 0)
	lines.size = Vector2(STOP.x - 40.0, STOP.y - 4.0)
	lines.add_child(words)
	var under := Ui.row(10)
	under.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if index in [1, 2, 3, 4]:
		var play := Games.name_of(Maker.games(int(maker["round"]))[index - 1])
		under.add_child(Ui.text(play, Ui.fitted(play, "text", Ui.SMALL, STOP.x - 130.0), ink))
		under.add_child(Ui.stars(Maker.stars(maker, "game%d" % (index - 1)), 3, 20.0))
	else:
		var said := Say.t("지금 여기예요") if here else (Say.t("만든이와 게시판이 있어요") if index == 0 else Say.t("행성의 반대쪽 끝이에요"))
		under.add_child(Ui.text(said, Ui.fitted(said, "text", Ui.SMALL, STOP.x - 40.0), ink))
	lines.add_child(under)
	made.add_child(lines)
	return made


## 놋쇠 관. 마을에서 다섯 갈래로 뻗는다
func _draw_map() -> void:
	var from := _spot(0)
	for index: int in range(1, Maker.STATIONS):
		var to := _spot(index)
		var way := PackedVector2Array()
		for step: int in range(25):
			way.append(from.bezier_interpolate(Vector2(lerpf(from.x, to.x, 0.55), from.y), Vector2(to.x, lerpf(from.y, to.y, 0.25)), to, step / 24.0))
		_map.draw_polyline(way, Ui.WOOD_DEEP, 18.0, true)
		_map.draw_polyline(way, Ui.STAR, 12.0, true)
		_map.draw_polyline(way, Ui.PAPER, 3.0, true)
