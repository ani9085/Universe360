extends Control
## 펼친 종이 한 장. 편지지에는 윗변에 항공 줄무늬가 있고, 책이나 집게판에 든 종이는 그 물건이 둘레를 두른다(cover).
## 그 밑에 제목 줄과 내용이 있다. 한 화면에 하나만 펼친다(main.gd 가 지킨다).
## side: center | left | right | bottom.  top 을 주면 윗변을, floor 를 주면 아랫변을 그만큼 띄워 고정한다.  shade 를 켜면 뒤 화면을 어둡게 덮고 바깥을 누르면 닫힌다.

signal closed

const Say := preload("res://src/core/say.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const Touch := preload("res://src/ui/touch.gd")
const Stripes := preload("res://scenes/ui/stripes.gd")
const Cover := preload("res://scenes/ui/cover.gd")

var body: VBoxContainer
var panel: PanelContainer
var closable := true
var _side := "center"
var heading: Label             ## 제목 글. 종이를 그대로 두고 내용을 바꿀 때 고친다
var subheading: Label          ## 제목 아래의 짧은 설명. subtitle을 줄 때만 있다
var _head: HBoxContainer
var _scroll: ScrollContainer
var _scroll_limit := 0.0
var _top := -1.0
var _floor := -1.0
var _rise := 0.0
var _cover: Control
var _badge_art: Control
const FINE := 1.25                 ## 휴대폰에서 넘치는 종이는 이만큼 키우고 안에서 굴린다
const ONE_LOOK := 1.12                ## 이만큼만 키워도 다 들어가는 종이는 굴리지 않고 한눈에 보인다
var _grown := 1.0              ## 작은 화면에서 종이를 키운 곱
var _cap := 9.0                ## 자리가 잡힌 뒤의 곱. 쪽을 넘겨도 종이가 다시 커지지는 않는다
var _kept: Control                ## 굴리는 칸 밑에 붙박아 둔 단추
var _news := 0
var _growing := false
var _whole := false            ## 조금 작아져도 늘 한눈에 다 보여야 하는 종이(돌림판처럼 그림과 단추가 짝인 것)
var _lifted := 0.0             ## 글자판을 피해 밀어 올린 만큼


## options: side, shade(bool), closable(bool), whole(휴대폰에서도 굴리지 않고 한눈에), scroll(내용이 이 높이를 넘으면 안에서 굴림), roll(손가락으로 노는 기기에서 넘치면 안에서 굴릴지. 가운데 종이는 늘 그렇다), subtitle, cover(cover.gd 의 물건 이름)
func setup(title: String, width: float, options: Dictionary = {}) -> Control:
	_side = options.get("side", "center")
	_whole = options.get("whole", false)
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
			subheading = Ui.para(options["subtitle"], 0.0, Ui.SMALL, Ui.INK_SOFT)
			names.add_child(subheading)
		_head.add_child(names)
		if closable:
			var shut := Ui.icon_button("close", Say.t("닫기 (Esc)"), close)
			shut.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			_head.add_child(shut)
	body = Ui.column(16)
	body.custom_minimum_size.x = width - 80.0
	_scroll_limit = float(options.get("scroll", 0.0))
	if Touch.on and options.get("roll", _side == "center"):
		_scroll_limit = maxf(_scroll_limit, 1.0)
	if _scroll_limit > 0.0:
		_scroll = ScrollContainer.new()
		_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_scroll.custom_minimum_size = Vector2(width - 64.0, 0)
		_scroll.follow_focus = not Touch.on          # 손가락으로 노는 기기에서는 늘 맨 위부터 펼친다
		body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_scroll.add_child(body)
		inside.add_child(_scroll)
		body.minimum_size_changed.connect(_fit_scroll)
		_fit_scroll.call_deferred()
	else:
		inside.add_child(body)
	panel.minimum_size_changed.connect(func() -> void:
		_settle()
		_place.call_deferred()
	)
	if Touch.on:
		set_anchors_preset(Control.PRESET_TOP_LEFT)
		tree_entered.connect(func() -> void: get_parent_control().resized.connect(refit))
		add_to_group(Touch.FITS)
	else:
		resized.connect(_place)
	return self


## 화면 크기가 바뀌면 종이의 크기를 처음부터 다시 잡는다
func refit() -> void:
	_cap = 9.0
	_settle()
	_place()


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


## 휴대폰에서는 긴 종이를 안에서 굴린다. 그때 '지금 할 일' 단추가 굴려야만 보이는 곳에 숨지 않게 굴리는 칸 밑에 붙박아 둔다.
## 고른 것에 따라 단추가 바뀌는 종이는 새로 부르면 앞의 것과 바뀌고, 단추가 없어지면 let_go() 로 치운다.
func keep_in_reach(part: Control) -> void:
	let_go()
	if not is_instance_valid(_scroll) or not Touch.on or Touch.grow <= 1.1:
		return
	if part.get_parent() != null:
		part.get_parent().remove_child(part)
	part.size_flags_horizontal = Control.SIZE_SHRINK_END
	_scroll.get_parent().add_child(part)
	_kept = part


func let_go() -> void:
	if is_instance_valid(_kept):
		_kept.get_parent().remove_child(_kept)
		_kept.queue_free()
	_kept = null


func close() -> void:
	closed.emit()


func _fit_scroll() -> void:
	if Touch.on:
		_place()
	elif is_instance_valid(_scroll):
		_scroll.custom_minimum_size.y = minf(body.get_combined_minimum_size().y, _scroll_limit)


## 손가락으로 노는 기기: 종이를 화면에 들어가는 만큼 키운다. 안에서 굴리는 종이는 폭에 맞추고 굴리는 칸을 줄인다.
func _grow() -> void:
	if _growing or not is_inside_tree():
		return
	_growing = true
	var room := get_parent_area_size()
	var own := panel.get_combined_minimum_size()
	var rim := Vector2(32, 44) if _cover != null else Vector2(20, 20)
	var free := Vector2(room.x - Touch.side * 2.0, room.y) - Vector2(16, 12)
	if _side == "bottom" or _floor >= 0.0 or _top >= 0.0:
		free.y -= maxf(maxf(_floor, _top), _under())
	var want := minf(clampf(Touch.dots / Touch.PAPER, 1.0, 1.42), free.x / (own.x + rim.x))
	if is_instance_valid(_scroll):
		var inside := body.get_combined_minimum_size().y
		var chrome := own.y - _scroll.get_combined_minimum_size().y + rim.y
		var whole := free.y / (chrome + inside)
		if Touch.grow > 1.1:
			want = minf(want, whole if whole >= (0.9 if _whole else ONE_LOOK) else FINE)
		else:
			want = minf(want, maxf(whole, 1.0))
		_grown = minf(want, _cap)
		_scroll.custom_minimum_size.y = minf(inside, free.y / _grown - chrome)
	else:
		_grown = minf(minf(want, free.y / (own.y + rim.y)), _cap)
	scale = Vector2.ONE * _grown
	position = Vector2(0, -_lifted)
	size = room / _grown
	_growing = false


## 글이 줄을 다시 나누는 동안에는 키가 들쭉날쭉하다. 잠잠해지면 그때의 곱을 붙든다.
func _settle() -> void:
	if not Touch.on or not is_inside_tree():
		return
	_news += 1
	var mine := _news
	await get_tree().create_timer(0.25).timeout
	if mine == _news:
		_cap = _grown


## 아래에 펼친 종이를 아랫변에서 띄우는 만큼. 작은 화면에서는 뒤의 모습이 더 보이게 바짝 내린다.
func _under() -> float:
	return 12.0 if Touch.on and Touch.grow > 1.1 else 40.0


## 휴대폰의 글자판이 올라오면, 적고 있는 칸이 가려지지 않게 종이를 밀어 올린다.
func _process(_delta: float) -> void:
	if not Touch.on or not Touch.types():
		return
	var up := 0.0
	var field := get_viewport().gui_get_focus_owner() as LineEdit
	if field != null and is_ancestor_of(field):
		var foot := field.get_global_rect().end.y + _lifted + 24.0
		up = clampf(foot - (get_viewport_rect().size.y - Touch.keyboard()), 0.0, Touch.keyboard())
	if absf(up - _lifted) > 1.0:
		_lifted = up
		position.y = -up


func _place() -> void:
	if panel == null:
		return
	var edge := 28.0
	if Touch.on:
		_grow()
		edge = 20.0 + Touch.side / scale.x
	var area := size
	var own := panel.get_combined_minimum_size()
	panel.size = own
	match _side:
		"left":
			panel.position = Vector2(edge, (area.y - own.y) * 0.5)
		"right":
			panel.position = Vector2(area.x - own.x - edge, (area.y - own.y) * 0.5)
		"bottom":
			panel.position = Vector2((area.x - own.x) * 0.5, area.y - own.y - _under())
		_:
			panel.position = (area - own) * 0.5
	if _top >= 0.0:
		panel.position.y = _top
	elif _floor >= 0.0:
		panel.position.y = area.y - own.y - _floor
	panel.position = panel.position.round() + Vector2(0, _rise)
	if _cover != null:
		_cover.wrap(Rect2(panel.position, own))
