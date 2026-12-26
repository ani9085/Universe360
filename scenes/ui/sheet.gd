extends Control
## 펼친 종이 한 장. 편지지에는 윗변에 항공 줄무늬가 있고, 책이나 집게판에 든 종이는 그 물건이 둘레를 두른다(cover).
## 그 밑에 제목 줄과 내용이 있다. 한 화면에 하나만 펼친다(main.gd 가 지킨다).
## side: center | left | right | bottom.  top 을 주면 윗변을, floor 를 주면 아랫변을 그만큼 띄워 고정한다.  shade 를 켜면 뒤 화면을 어둡게 덮고 바깥을 누르면 닫힌다.

signal closed

const Say := preload("res://src/core/say.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const Stripes := preload("res://scenes/ui/stripes.gd")
const Cover := preload("res://scenes/ui/cover.gd")

var body: VBoxContainer
var panel: PanelContainer
var closable := true
var _side := "center"
var heading: Label             ## 제목 글. 종이를 그대로 두고 내용을 바꿀 때 고친다
var _head: HBoxContainer
var _scroll: ScrollContainer
var _scroll_limit := 0.0
var _top := -1.0
var _floor := -1.0
var _rise := 0.0
var _cover: Control
var _badge_art: Control


## options: side, shade(bool), closable(bool), scroll(내용이 이 높이를 넘으면 안에서 굴림), subtitle, cover(cover.gd 의 물건 이름)
func setup(title: String, width: float, options: Dictionary = {}) -> Control:
	_side = options.get("side", "center")
	closable = options.get("closable", true)
	_top = float(options.get("top", -1.0))
	_floor = float(options.get("floor", -1.0))
	Ui.full(self)
	if options.get("shade", _side == "center"):
		var shade := ColorRect.new()
		shade.color = Color(Ui.NIGHT, 0.5)
		Ui.full(shade, false)
		shade.gui_input.connect(func(event: InputEvent) -> void:
			if closable and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				close()
		)
		add_child(shade)
	panel = Ui.paper(0, 0)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var bound: bool = options.has("cover")
	if bound:
		_cover = Cover.new().setup(options["cover"])
		add_child(_cover)
	add_child(panel)
	if bound:
		_badge_art = _cover.badge()
		add_child(_badge_art)
	var stack := Ui.column(0)
	panel.add_child(stack)
	if not bound:
		stack.add_child(Stripes.new())
	var margin := MarginContainer.new()
	for edge: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + edge, 40)
	margin.add_theme_constant_override("margin_top", 34 if bound else 24)
	margin.add_theme_constant_override("margin_bottom", 34)
	stack.add_child(margin)
	var inside := Ui.column(20)
	margin.add_child(inside)
	_head = Ui.row(16)
	inside.add_child(_head)
	_head.visible = options.get("head", true) and (not title.is_empty() or closable)
	if _head.visible:
		var names := Ui.column(4)
		names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if not title.is_empty():
			heading = Ui.title(title)
			names.add_child(heading)
		if options.has("subtitle"):
			names.add_child(Ui.para(options["subtitle"], 0.0, Ui.SMALL, Ui.INK_SOFT))
		_head.add_child(names)
		if closable:
			var shut := Ui.icon_button("close", Say.t("닫기 (Esc)"), close)
			shut.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			_head.add_child(shut)
	body = Ui.column(16)
	body.custom_minimum_size.x = width - 80.0
	_scroll_limit = float(options.get("scroll", 0.0))
	if _scroll_limit > 0.0:
		_scroll = ScrollContainer.new()
		_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_scroll.custom_minimum_size = Vector2(width - 64.0, 0)
		_scroll.follow_focus = true
		body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_scroll.add_child(body)
		inside.add_child(_scroll)
		body.minimum_size_changed.connect(_fit_scroll)
		_fit_scroll.call_deferred()
	else:
		inside.add_child(body)
	panel.minimum_size_changed.connect(func() -> void: _place.call_deferred())
	resized.connect(_place)
	return self


## 나타나기: 흐림과 12px 올라오기. 내용이 바뀌어 자리를 다시 잡아도 어긋나지 않게 올라온 만큼을 따로 센다.
func _ready() -> void:
	var tween := create_tween().set_parallel()
	for part: Control in [_cover, panel, _badge_art]:
		if part != null:
			part.modulate.a = 0.0
			tween.tween_property(part, "modulate:a", 1.0, 0.3).set_ease(Tween.EASE_OUT)
	if not Ui.Settings.value("calm"):
		tween.tween_method(func(rise: float) -> void:
			_rise = rise
			_place()
		, 12.0, 0.0, 0.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	_place()


## 제목 줄 오른쪽에 붙이는 것(닫기 단추 앞).
func add_to_head(node: Control) -> void:
	node.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_head.add_child(node)
	if closable:
		_head.move_child(node, _head.get_child_count() - 2)


func close() -> void:
	closed.emit()


func _fit_scroll() -> void:
	if is_instance_valid(_scroll):
		_scroll.custom_minimum_size.y = minf(body.get_combined_minimum_size().y, _scroll_limit)


func _place() -> void:
	if panel == null:
		return
	var area := size
	var own := panel.get_combined_minimum_size()
	panel.size = own
	match _side:
		"left":
			panel.position = Vector2(28, (area.y - own.y) * 0.5)
		"right":
			panel.position = Vector2(area.x - own.x - 28, (area.y - own.y) * 0.5)
		"bottom":
			panel.position = Vector2((area.x - own.x) * 0.5, area.y - own.y - 40)
		_:
			panel.position = (area - own) * 0.5
	if _top >= 0.0:
		panel.position.y = _top
	elif _floor >= 0.0:
		panel.position.y = area.y - own.y - _floor
	panel.position = panel.position.round() + Vector2(0, _rise)
	if _cover != null:
		_cover.wrap(Rect2(panel.position, own))
