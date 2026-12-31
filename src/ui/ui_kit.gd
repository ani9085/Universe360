extends RefCounted
## 항공서간 UI 꾸러미. 색·글꼴·크기를 역할 이름으로 정하고, 자주 쓰는 종이 부품을 만든다.
## 원칙(docs/design.md 8절): 빨강은 그 화면에서 지금 할 일 하나, 겨자색은 별과 친밀도, 파랑은 고른 것과 연결.

const Say := preload("res://src/core/say.gd")
const Sfx := preload("res://src/ui/sfx.gd")
const Settings := preload("res://src/ui/settings.gd")
const Icons := preload("res://src/ui/icons.gd")
const Touch := preload("res://src/ui/touch.gd")

const PAPER := Color("#e6f2f9")
const PAPER_SHADE := Color("#d3e6f2")
const PAPER_EDGE := Color("#a3c3d7")   ## 선에만 쓴다(글자 금지)
const STAMP_PAPER := Color("#f7fbfd")
const INK := Color("#1a2b49")
const INK_SOFT := Color("#495c77")
const POSTBOX := Color("#c73429")
const POSTBOX_PRESS := Color("#a3241b")
const AIRBLUE := Color("#285b9a")
const STAR := Color("#efb229")
const STAR_DEEP := Color("#8f5d14")
const NIGHT := Color("#0e1626")
const CLEAR := Color(0, 0, 0, 0)

## 글자 크기 단계
const DISPLAY := 120
const HERO := 72
const TITLE := 40
const HEAD := 28
const BODY := 22
const SMALL := 18

const RESOURCE_INKS := {
	"ore": Color("#9a4a24"), "metal": Color("#4d6176"), "ice": Color("#1f6f93"),
	"silicon": Color("#5d5a7e"), "parts": Color("#8a5a10"), "fuel": Color("#1f7052"),
}

const PAPER_PAD := 28                 ## 종이 그림에서 그림자가 차지하는 폭
const THICK := 4                      ## 단추의 두께
const WOOD := Color("#dfae72")         ## 놀이의 자와 판
const WOOD_DEEP := Color("#9a6430")
const PAINT_BLUE := Color("#86b3d6")   ## 나무 자에 칠한 파란 칸
const PAINTS := {"red": Color("#cf5b43"), "orange": Color("#e58f3c"), "yellow": Color("#efc54a"), "blue": Color("#7fb0dc")}      ## 별에 색칠하는 물감 넷
const SOIL := Color("#e3bf9c")          ## 땅속의 세 층(흙심). 위에 INK 로 글을 쓴다
const ROCK := Color("#c9d3a0")
const METAL := Color("#c6cfd9")
const POSTBOX_DEEP := Color("#7f1a13")
const AIRBLUE_DEEP := Color("#173c69")

static var _theme: Theme
static var _fonts: Dictionary = {}
static var _papers: Dictionary = {}


# ── 글꼴 ──

## 한자를 쓰는 말은 글자가 너무 많아 글꼴을 함께 싣지 않고, 이 컴퓨터에 있는 글꼴을 빌려 쓴다. 앞에 적은 것부터 찾는다.
const LOCAL_FACES := {
	"ja": ["Yu Gothic UI", "Yu Gothic", "Meiryo", "BIZ UDPGothic", "MS PGothic", "Hiragino Sans", "Noto Sans CJK JP"],
	"zh": ["Microsoft YaHei UI", "Microsoft YaHei", "DengXian", "SimHei", "PingFang SC", "Noto Sans CJK SC"],
	"tw": ["Microsoft JhengHei UI", "Microsoft JhengHei", "PingFang TC", "PingFang HK", "Noto Sans CJK TC", "Noto Sans CJK HK"],
}
const LOCAL_LETTER := {"ja": ["UD Digi Kyokasho NP-R", "UD Digi Kyokasho N-R", "Yu Gothic UI", "Yu Gothic", "Meiryo"], "zh": ["KaiTi", "Microsoft YaHei UI", "Microsoft YaHei"],
		"tw": ["DFKai-SB", "BiauKai", "Microsoft JhengHei UI", "Microsoft JhengHei"]}


## text 화면 글, bold 굵은 글, title 제목, letter 편지, logo 게임 이름(말이 바뀌어도 그대로)
static func font(kind: String = "text") -> Font:
	if _fonts.has(kind):
		return _fonts[kind]
	var made: Font
	if LOCAL_FACES.has(Say.tongue) and kind != "logo":
		var local := SystemFont.new()
		local.font_names = PackedStringArray(LOCAL_LETTER[Say.tongue] if kind == "letter" else LOCAL_FACES[Say.tongue])
		local.font_weight = 700 if kind in ["title", "bold"] else 500
		local.fallbacks = [_noto(700 if kind in ["title", "bold"] else 480)]
		_fonts[kind] = local
		return local
	match kind:
		"title", "logo":
			made = load("res://assets/fonts/BMEULJIRO.ttf")
		"letter":
			made = load("res://assets/fonts/BMYEONSUNG.ttf")
		_:
			made = _noto(700 if kind == "bold" else 480)
	if made is FontFile:
		# é, ñ 은 이 글꼴의 획으로 만든 글자로, 그 밖에 없는 글자는 화면 글꼴로
		var accents: FontFile = load("res://assets/fonts/U360LetterAccents.ttf" if kind == "letter" else "res://assets/fonts/U360SignboardAccents.ttf")
		accents.set_script_support_override("Latn", true)      # 작은 글꼴이라 엔진이 로마자 글꼴로 알아보지 못하고 뒤로 미룬다
		made.fallbacks = [accents, font()]
	_fonts[kind] = made
	return made


## 다른 말로 하고 있을 때도 폴란드 글자를 제대로 적는 굵은 글꼴(말 우표)
static func polish_font() -> Font:
	if not _fonts.has("polish"):
		_fonts["polish"] = _noto(700, true)
	return _fonts["polish"]


static func _noto(weight: int, polish_too := Say.tongue == "pl") -> FontVariation:
	var made := FontVariation.new()
	made.base_font = load("res://assets/fonts/NotoSansKR-VF.ttf")
	made.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
	if not polish_too:
		return made
	# 이 글꼴에는 폴란드 글자가 없어서, 같은 획으로 폴란드 글자를 만들어 더한 로마자 글꼴을 먼저 쓴다(tools/build_accents.py)
	var polish := FontVariation.new()
	polish.base_font = load("res://assets/fonts/U360Text%d.ttf" % weight)
	polish.fallbacks = [made]
	return polish


static func theme() -> Theme:
	if _theme != null:
		return _theme
	var built := Theme.new()
	built.default_font = font()
	built.default_font_size = BODY
	built.set_color("font_color", "Label", INK)
	built.set_constant("line_spacing", "Label", 6)
	built.set_stylebox("panel", "PanelContainer", paper_style("paper", 24, 18))
	built.set_stylebox("panel", "TooltipPanel", box(INK, 14, 8))
	built.set_color("font_color", "TooltipLabel", PAPER)
	built.set_font_size("font_size", "TooltipLabel", SMALL)
	built.set_constant("separation", "HBoxContainer", 12)
	built.set_constant("separation", "VBoxContainer", 12)
	for kind: String in ["VScrollBar", "HScrollBar"]:
		built.set_stylebox("scroll", kind, box(PAPER_SHADE, 5, 5))
		built.set_stylebox("grabber", kind, box(PAPER_EDGE, 5, 5))
		built.set_stylebox("grabber_highlight", kind, box(AIRBLUE, 5, 5))
		built.set_stylebox("grabber_pressed", kind, box(AIRBLUE, 5, 5))
	# 크기를 고르는 막대: 먹선 길, 고른 만큼 파랑, 먹색 손잡이
	var track := outline(INK_SOFT, 0, 5, 2, STAMP_PAPER)
	built.set_stylebox("slider", "HSlider", track)
	var filled := box(AIRBLUE, 0, 5)
	built.set_stylebox("grabber_area", "HSlider", filled)
	built.set_stylebox("grabber_area_highlight", "HSlider", filled)
	built.set_stylebox("focus", "HSlider", outline(AIRBLUE, 0, 0, 3))
	built.set_icon("grabber", "HSlider", _small_icon("knob", 26, INK))
	built.set_icon("grabber_highlight", "HSlider", _small_icon("knob", 26, AIRBLUE))
	built.set_icon("grabber_disabled", "HSlider", _small_icon("knob", 26, INK_SOFT))
	built.set_icon("tick", "HSlider", _small_icon("notch", 14, INK_SOFT))
	var line_edit := box(STAMP_PAPER, 14, 10)
	line_edit.border_color = INK
	line_edit.set_border_width_all(2)
	built.set_stylebox("normal", "LineEdit", line_edit)
	var focus := line_edit.duplicate() as StyleBoxFlat
	focus.border_color = AIRBLUE
	focus.set_border_width_all(3)
	built.set_stylebox("focus", "LineEdit", focus)
	built.set_color("font_color", "LineEdit", INK)
	built.set_color("font_placeholder_color", "LineEdit", INK_SOFT)
	built.set_color("caret_color", "LineEdit", INK)
	_theme = built
	return _theme


## 테마의 그림은 화면 크기에 맞춰 줄지 않아서, 쓸 크기 그대로 찍어 둔다.
static func _small_icon(name: String, size: int, color: Color) -> Texture2D:
	var image := (Icons.texture(name, size, color) as ImageTexture).get_image()
	image.clear_mipmaps()
	image.resize(size, size, Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(image)


static func box(color: Color, side: int = 0, top: int = 0, corner: int = 3) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(corner)
	style.content_margin_left = side
	style.content_margin_right = side
	style.content_margin_top = top
	style.content_margin_bottom = top
	style.anti_aliasing = true
	return style


## 결이 있는 진짜 종이. 그림자와 종이 두께까지 그림에 들어 있다(tools/ui_paper.py). kind: paper | stamp_paper
static func paper_style(kind: String = "paper", side: int = 0, top: int = 0) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	if not _papers.has(kind):
		_papers[kind] = load("res://assets/things/%s.png" % kind)      # 그리는 동안 사라지지 않게 쥐고 있는다
	style.texture = _papers[kind]
	style.set_texture_margin_all(PAPER_PAD + 12)
	style.set_expand_margin_all(PAPER_PAD)
	style.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	style.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	style.content_margin_left = side
	style.content_margin_right = side
	style.content_margin_top = top
	style.content_margin_bottom = top
	return style


## 두께가 있는 단추. 아랫변이 두껍고, 누르면(down) 그만큼 내려앉는다. 어느 쪽이든 차지하는 자리는 같다.
static func raised(fill: Color, edge: Color, side: int, top: int, down: bool = false, line: int = 0) -> StyleBoxFlat:
	var style := box(fill, side, top, 6)
	style.border_color = edge
	style.set_border_width_all(line)
	style.border_width_bottom = maxi(line, 1) + (0 if down else THICK)
	style.expand_margin_top = -THICK if down else 0
	style.content_margin_top = top - 2 + (THICK if down else 0)
	style.content_margin_bottom = top + 2 - (THICK if down else 0)
	return style


static func outline(color: Color, side: int = 0, top: int = 0, width: int = 2, fill: Color = CLEAR) -> StyleBoxFlat:
	var style := box(fill, side, top)
	style.border_color = color
	style.set_border_width_all(width)
	return style


# ── 글 ──

static func text(words: String, size: int = BODY, color: Color = INK, bold: bool = false) -> Label:
	var label := Label.new()
	label.text = Say.tight(words)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	if bold:
		label.add_theme_font_override("font", font("bold"))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


## 화면 제목(을지로체).
## 폭에 들어가는 글자 크기. 말에 따라 같은 이름이 갑절까지 길어진다.
static func fitted(words: String, kind: String, size: int, width: float) -> int:
	var wide := font(kind).get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	return size if wide <= width else int(size * width / wide)


## 손글씨 여러 줄이 칸에 들어가는 글자 크기. 낱말이 두 줄로 끊기지 않을 만큼 줄인다.
## 띄어 쓰지 않는 말(일본말, 중국말)은 어느 글자에서나 줄을 바꾸므로 높이만 본다.
static func penned(words: String, room: Vector2, most: int, least: int = 13) -> int:
	var pen := font("letter")
	var high := most
	while high > least:
		var longest := 0.0
		if Say.tongue not in Say.SQUARE:
			for word: String in words.split(" "):
				longest = maxf(longest, pen.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, high).x)
		if longest <= room.x and pen.get_multiline_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, room.x, high).y <= room.y:
			break
		high -= 1
	return high


## 나란히 설 단추들이 한 줄에 다 들어가는 글자 크기. 모두 같은 크기를 쓴다. pad: 단추 하나의 여백과 사이
static func even(words: Array, size: int, width: float, pad: float = 62.0) -> int:
	return maxi(17, fitted("".join(PackedStringArray(words)), "bold", size, width - words.size() * pad))


static func title(words: String, size: int = TITLE, color: Color = INK) -> Label:
	var label := text(words, size, color)
	label.add_theme_font_override("font", font("title"))
	label.add_theme_constant_override("line_spacing", 2)
	return label


const SMALL_KANA := "ぁぃぅぇぉっゃゅょァィゥェォッャュョー"      ## 줄 머리에 오면 읽기 어려운 글자


const GLUE := 0x2060
static var _unit: RegEx


## 낱말 가운데서 줄이 바뀌지 않게, 붙어 있는 한글 사이에 '이음표(U+2060)'를 넣는다.
static func keep(words: String) -> String:
	words = Say.tight(words)
	if _unit == null:
		_unit = RegEx.create_from_string("(\\d) (km|cm|mm|m|kg|t|\\d{3})(?![A-Za-z\\d])")
	words = _unit.sub(words, "$1\u00a0$2", true)          # 수와 단위, 세 자리씩 띄운 수는 줄이 바뀌어도 떨어지지 않는다
	var out := PackedStringArray()
	var before := 0
	for index: int in range(words.length()):
		var letter_ := words.unicode_at(index)
		if before > 32 and letter_ > 32 and (_is_hangul(letter_) or _is_hangul(before) or words[index] in SMALL_KANA):
			out.append(String.chr(GLUE))
		out.append(words[index])
		before = letter_
	return "".join(out)


static func _is_hangul(letter_: int) -> bool:
	return letter_ >= 0xAC00 and letter_ <= 0xD7A3


## 줄이 바뀌는 글. 줄 높이는 글자 크기의 약 1.5배. 나중에 글을 바꿀 때는 keep() 을 거친다.
## 좁은 자리에 적는 이름. 한 줄에 들어갈 만큼만 줄이고, smallest 보다 작아져야 하면 그 크기로 두 줄에 나눈다
static func name_in(words: String, wide: float, biggest: int = BODY, centred: bool = false, smallest: int = SMALL) -> Label:
	var least := fitted(words, "bold", biggest, wide)
	var out := text(words, maxi(least, smallest), INK, true)
	out.custom_minimum_size.x = wide
	if centred:
		out.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if least < smallest:
		out.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		out.max_lines_visible = 2
		out.add_theme_constant_override("line_spacing", -4)
	return out


static func para(words: String, width: float = 0.0, size: int = BODY, color: Color = INK) -> Label:
	var label := text(keep(words), size, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_constant_override("line_spacing", int(size * 0.12))
	if width > 0.0:
		label.custom_minimum_size.x = width
	return label


## 편지 글(연성체). 손글씨 꼴이라 한 단계 크게 쓴다.
static func letter(words: String, width: float, size: int = 30, color: Color = INK) -> Label:
	var label := para(words, width, size, color)
	label.add_theme_font_override("font", font("letter"))
	label.add_theme_constant_override("line_spacing", int(size * 0.42))
	return label


## 나란히 세울 이름표들의 폭: 가장 긴 이름에 맞추되 least 보다 좁지 않게
static func widest(names: Array, size: int, least: float) -> float:
	var out := least
	for name_: String in names:
		out = maxf(out, ceilf(font().get_string_size(name_, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x))
	return out


## 하늘 위에 붙인 스티커 같은 글씨. 어떤 하늘에서도 읽히게 짙은 테두리를 두른다.
static func sticker(label: Label, edge: int = 14) -> Label:
	label.add_theme_color_override("font_color", PAPER)
	label.add_theme_color_override("font_outline_color", INK)
	label.add_theme_constant_override("outline_size", edge)
	return label


# ── 단추 ──

## 그 화면에서 지금 할 일. 한 화면에 하나만 둔다.
static func action(words: String, callback: Callable = Callable(), size: int = BODY) -> Button:
	var button := _button(words, callback, size)
	button.add_theme_font_override("font", font("bold"))
	button.add_theme_stylebox_override("normal", raised(POSTBOX, POSTBOX_DEEP, 26, 13))
	button.add_theme_stylebox_override("hover", raised(POSTBOX_PRESS, POSTBOX_DEEP, 26, 13))
	button.add_theme_stylebox_override("pressed", raised(POSTBOX_PRESS, POSTBOX_DEEP, 26, 13, true))
	button.add_theme_stylebox_override("disabled", raised(PAPER_SHADE, PAPER_EDGE, 26, 13, true))
	_paint_text(button, PAPER)
	return button


## 그 밖의 행동. 잉크 테두리를 두른 흰 종이 단추.
static func button(words: String, callback: Callable = Callable(), size: int = BODY) -> Button:
	var made := _button(words, callback, size)
	_plain(made)
	return made


## 고를 수 있는 항목. 고른 것은 파란 바탕이 된다.
static func choice(words: String, chosen: bool, callback: Callable = Callable(), size: int = BODY) -> Button:
	var made := button(words, callback, size)
	if chosen:
		mark_chosen(made, true)
	return made


static func mark_chosen(target: Button, chosen: bool) -> void:
	if not chosen:
		_plain(target)
		return
	for state: String in ["normal", "hover", "pressed"]:
		target.add_theme_stylebox_override(state, raised(AIRBLUE, AIRBLUE_DEEP, 24, 13, true))
	_paint_text(target, PAPER)


static func _plain(target: Button) -> void:
	target.add_theme_stylebox_override("normal", raised(STAMP_PAPER, INK, 24, 13, false, 2))
	target.add_theme_stylebox_override("hover", raised(PAPER_SHADE, INK, 24, 13, false, 2))
	target.add_theme_stylebox_override("pressed", raised(PAPER_SHADE, INK, 24, 13, true, 2))
	target.add_theme_stylebox_override("disabled", raised(CLEAR, PAPER_EDGE, 24, 13, true, 2))
	_paint_text(target, INK)


## 밑줄 있는 글 단추.
static func link(words: String, callback: Callable = Callable(), size: int = BODY, color: Color = AIRBLUE) -> LinkButton:
	var made := LinkButton.new()
	made.text = words
	made.underline = LinkButton.UNDERLINE_MODE_ALWAYS
	made.add_theme_font_size_override("font_size", size)
	for state: String in ["font_color", "font_focus_color"]:
		made.add_theme_color_override(state, color)
	for state: String in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		made.add_theme_color_override(state, INK if color == AIRBLUE else color)
	made.add_theme_color_override("font_disabled_color", INK_SOFT)
	made.add_theme_stylebox_override("focus", outline(AIRBLUE, 4, 2, 3))
	made.focus_mode = Control.FOCUS_ALL
	made.pressed.connect(func() -> void: Sfx.play("click"))
	if callback.is_valid():
		made.pressed.connect(callback)
	return made


## 그림만 있는 단추. words 는 도움말과 읽기 도구가 쓰는 이름이다.
static func icon_button(icon_name: String, words: String, callback: Callable = Callable(), size: float = 26.0) -> Button:
	var made := _button("", callback, BODY)
	made.icon = Icons.texture(icon_name, size)
	made.tooltip_text = words
	made.add_theme_stylebox_override("normal", box(CLEAR, 10, 10))
	made.add_theme_stylebox_override("hover", box(PAPER_SHADE, 10, 10))
	made.add_theme_stylebox_override("pressed", box(PAPER_EDGE, 10, 10))
	made.add_theme_stylebox_override("disabled", box(CLEAR, 10, 10))
	made.add_theme_color_override("icon_disabled_color", Color(1, 1, 1, 0.35))
	made.add_theme_constant_override("icon_max_width", int(size))
	return made


static func _button(words: String, callback: Callable, size: int) -> Button:
	var made := Button.new()
	made.text = Say.tight(words)
	made.add_theme_font_size_override("font_size", size)
	made.add_theme_stylebox_override("focus", outline(AIRBLUE, 0, 0, 3))
	made.focus_mode = Control.FOCUS_ALL
	made.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	made.pressed.connect(func() -> void: Sfx.play("click"))
	if callback.is_valid():
		made.pressed.connect(callback)
	made.button_down.connect(func() -> void: _press(made, 0.96))
	made.button_up.connect(func() -> void: _press(made, 1.0))
	return made


static func _press(target: Button, size: float) -> void:
	if target.disabled or Settings.value("calm") or not target.is_inside_tree():
		return
	target.pivot_offset = target.size * 0.5
	target.create_tween().tween_property(target, "scale", Vector2.ONE * size, 0.15).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)


static func _paint_text(target: Button, color: Color) -> void:
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		target.add_theme_color_override(state, color)
	target.add_theme_color_override("font_disabled_color", INK_SOFT)


## 화살표나 게임패드로 한 칸 옮겼는가. 막대는 기울이고 있는 동안 소식이 이어지므로 처음 기울인 때만 센다.
static func nudged(event: InputEvent, action: String) -> bool:
	return event.is_action_pressed(action, true) and (event is not InputEventJoypadMotion or Input.is_action_just_pressed(action))


## 글쇠로 바로 누를 수 있게 초점을 준다. 테두리는 글쇠를 쓰기 시작해야 보인다.
static func focus(target: Control) -> void:
	var id := target.get_instance_id()          # 초점을 주기 전에 종이가 접힐 수 있어 번호로 기억한다
	(func() -> void:
		var found := instance_from_id(id) as Control
		if found != null and found.is_inside_tree():
			found.grab_focus(true)
	).call_deferred()


# ── 작은 부품 ──

static func icon(icon_name: String, size: float = 24.0, color: Color = INK) -> TextureRect:
	var made := TextureRect.new()
	if Icons.has_thing(icon_name):
		# 모형을 찍은 물건은 조금 크게 놓아야 옆의 글자와 무게가 맞는다. 아직 비어 있다는 뜻의 옅은 색이면 흐리게 둔다
		made.texture = Icons.thing(icon_name)
		size = round(size * 1.35)
		if color == PAPER_EDGE:
			made.self_modulate = Color(0.62, 0.72, 0.82, 0.55)
	else:
		made.texture = Icons.texture(icon_name, size, color)
	made.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	made.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	made.custom_minimum_size = Vector2(size, size)
	made.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	made.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return made


## 별 점수. 받은 별은 점토 별, 못 받은 별은 자리만 남은 옅은 별이다.
static func stars(got: int, all: int = 3, size: float = 44.0) -> HBoxContainer:
	var line := row(4)
	for slot: int in range(all):
		var star := TextureRect.new()
		star.texture = Icons.thing("star", slot >= got)
		star.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		star.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		star.custom_minimum_size = Vector2(size, size)
		star.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_child(star)
	return line


const TURNS := {"↑": 0.0, "→": 90.0, "↓": 180.0, "←": -90.0}


## 손가락으로 노는 기기에서 글쇠 그림 대신 놓는 표시. tap | drag | pinch | stick | 화살표. 그 밖의 글쇠는 '누르기'로 보인다.
static func finger(name: String, size: int = SMALL) -> Control:
	var made: TextureRect
	if TURNS.has(name):
		made = icon("arrow", size * 1.5, AIRBLUE)
		made.pivot_offset_ratio = Vector2(0.5, 0.5)
		made.rotation_degrees = TURNS[name]
		var seat := Control.new()            # 줄 세우는 상자는 돌린 것을 되돌려 놓으므로 한 겹 싼다
		seat.custom_minimum_size = made.custom_minimum_size
		seat.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		seat.mouse_filter = Control.MOUSE_FILTER_IGNORE
		made.size = made.custom_minimum_size
		seat.add_child(made)
		return seat
	if name == "stick":
		return icon("knob_wood", size * 1.5)
	if name == "Space" and Touch.bells:
		return icon("bell", size * 1.5)
	return icon(name if name in ["drag", "pinch", "undo"] else "tap", size * 1.75, INK)


## 작은 화면에서는 이름표를 붙은 모서리 쪽으로 키운다. corner: 왼쪽 위 (0,0) … 오른쪽 아래 (1,1)
static func enlarge(tag: Control, corner: Vector2, times: float = 0.0) -> void:
	tag.pivot_offset_ratio = corner
	tag.scale = Vector2.ONE * (times if times > 0.0 else Touch.grow)


## 글쇠 그림. 손가락으로 노는 기기에서는 손가락 표시가 된다.
static func key(name: String, size: int = SMALL) -> Control:
	if name == "pad_act":                # 게임패드의 단추 넷 가운데 아래쪽
		return icon(name, size * 1.6, INK)
	if Touch.on:
		return finger(name, size)
	var cap := PanelContainer.new()
	var style := outline(INK, 9, 1, 2, STAMP_PAPER)
	style.border_width_bottom = 4
	cap.add_theme_stylebox_override("panel", style)
	var label := text(name, size, INK, true)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.custom_minimum_size.x = size * 0.8
	cap.add_child(label)
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return cap


static func paper(side: int = 24, top: int = 18) -> PanelContainer:
	var made := PanelContainer.new()
	made.add_theme_stylebox_override("panel", paper_style("paper", side, top))
	return made


static func shade(side: int = 20, top: int = 16) -> PanelContainer:
	var made := PanelContainer.new()
	made.add_theme_stylebox_override("panel", box(PAPER_SHADE, side, top))
	return made


static func column(gap: int = 12) -> VBoxContainer:
	var made := VBoxContainer.new()
	made.add_theme_constant_override("separation", gap)
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return made


static func row(gap: int = 12) -> HBoxContainer:
	var made := HBoxContainer.new()
	made.add_theme_constant_override("separation", gap)
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return made


static func gap(height: float) -> Control:
	var made := Control.new()
	made.custom_minimum_size = Vector2(0, height)
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return made


static func spring() -> Control:
	var made := Control.new()
	made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	made.size_flags_vertical = Control.SIZE_EXPAND_FILL
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return made


static func full(node: Control, ignore_mouse: bool = true) -> Control:
	node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if ignore_mouse:
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


## 켜고 끄는 항목. 이름은 켜졌을 때의 모습을 말한다.
static func toggle(words: String, on: bool, callback: Callable) -> Button:
	var made := _button(words, Callable(), BODY)
	made.toggle_mode = true
	made.button_pressed = on
	made.alignment = HORIZONTAL_ALIGNMENT_LEFT
	made.add_theme_constant_override("h_separation", 14)
	made.add_theme_constant_override("icon_max_width", 56)
	for state: String in ["normal", "pressed", "hover", "hover_pressed"]:
		var back := box(PAPER_SHADE if state.begins_with("hover") else CLEAR, 0, 8)
		back.expand_margin_left = 10
		back.expand_margin_right = 10
		made.add_theme_stylebox_override(state, back)
	_paint_text(made, INK)
	made.focus_mode = Control.FOCUS_ALL
	made.icon = Icons.texture("switch_on" if on else "switch_off", 56)
	made.toggled.connect(func(pressed: bool) -> void:
		made.icon = Icons.texture("switch_on" if pressed else "switch_off", 56)
		callback.call(pressed)
	)
	return made


# ── 움직임 ──

## 나타나기: 흐림과 12px 올라오기, 300ms. 움직임 줄이기에서는 흐림만.
static func enter(node: Control, delay: float = 0.0, shift: Vector2 = Vector2(0, 12)) -> void:
	node.modulate.a = 0.0
	var tween := node.create_tween().set_parallel()
	tween.tween_property(node, "modulate:a", 1.0, 0.3).set_delay(delay).set_ease(Tween.EASE_OUT)
	if not Settings.value("calm") and not node.get_parent() is Container:
		var home := node.position
		node.position = home + shift
		tween.tween_property(node, "position", home, 0.3).set_delay(delay).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)


## 사라지기: 150ms 뒤 없앤다.
static func leave(node: Control) -> void:
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tween := node.create_tween()
	tween.tween_property(node, "modulate:a", 0.0, 0.15).set_ease(Tween.EASE_OUT)
	tween.tween_callback(node.queue_free)


static func clear(node: Node) -> void:
	for child: Node in node.get_children():
		node.remove_child(child)
		child.queue_free()


static func resource_color(resource: String) -> Color:
	return RESOURCE_INKS.get(resource, INK)


# ── 숫자 ──

## 1234567 → "1,234,567"
static func thousands(value: float) -> String:
	return Say.number(value)


## 큰 수를 그 말의 단위로. 384400 → "38만", 4.3e6 → "430만", "4.3 million"
static func korean_number(value: float) -> String:
	var amount := absf(value)
	var sign_ := "-" if value < 0.0 else ""
	if Say.tongue != "ko" and Say.tongue not in Say.SQUARE and amount >= 1.0e4:
		return Say.large(value)
	for unit: Array in Say.COUNTS[Say.tongue]:
		var size: float = unit[0]
		if amount >= size:
			var count := amount / size
			if count >= 100.0:
				return sign_ + unit[1] % thousands(round(count))
			if count >= 10.0:
				return sign_ + unit[1] % str(int(round(count)))
			var tenth := snappedf(count, 0.1)
			return sign_ + unit[1] % (str(int(tenth)) if is_equal_approx(tenth, round(tenth)) else "%.1f" % tenth)
	if amount >= 10.0 or is_equal_approx(amount, round(amount)):
		return sign_ + thousands(amount)
	return Say.fit("%s%.*f" % [sign_, 1 if amount >= 1.0 else 2, amount])


## 5.97217e24 → "5.972 × 10²⁴"
static func scientific(value: float, digits: int = 3) -> String:
	if value == 0.0:
		return "0"
	var exponent := int(floor(log(absf(value)) / log(10.0)))
	var superscripts := {"0": "⁰", "1": "¹", "2": "²", "3": "³", "4": "⁴", "5": "⁵", "6": "⁶", "7": "⁷", "8": "⁸", "9": "⁹", "-": "⁻"}
	var raised := ""
	for character: String in str(exponent):
		raised += superscripts.get(character, character)
	return Say.fit("%.*f × 10%s" % [digits, value / pow(10.0, exponent), raised])
