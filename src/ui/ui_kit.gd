extends RefCounted
## UI 공통 도구: 테마, 색, 자주 쓰는 컨트롤 생성기. 모든 화면이 같은 모양을 쓰도록 한다.
## 글꼴은 번들하지 않고 시스템의 한글 글꼴(맑은 고딕 등)을 사용한다.

const Sfx := preload("res://src/ui/sfx.gd")

const TEXT := Color(0.91, 0.94, 0.98)
const DIM := Color(0.58, 0.65, 0.75)
const ACCENT := Color(0.37, 0.83, 1.0)
const WARM := Color(1.0, 0.81, 0.44)
const GOOD := Color(0.49, 0.88, 0.56)
const BAD := Color(1.0, 0.48, 0.42)
const PANEL := Color(0.035, 0.055, 0.105, 0.9)
const PANEL_SOLID := Color(0.04, 0.06, 0.115, 0.985)
const LINE := Color(0.22, 0.34, 0.5, 0.75)
const BUTTON := Color(0.1, 0.17, 0.29, 0.95)
const BUTTON_HOVER := Color(0.15, 0.26, 0.43, 0.98)
const BUTTON_PRESSED := Color(0.2, 0.42, 0.6, 1.0)
const BUTTON_DISABLED := Color(0.08, 0.1, 0.15, 0.8)

const RESOURCE_COLORS := {
	"ore": Color(0.88, 0.55, 0.33), "metal": Color(0.72, 0.78, 0.86), "ice": Color(0.6, 0.88, 1.0),
	"silicon": Color(0.72, 0.62, 0.92), "parts": Color(0.98, 0.83, 0.42), "fuel": Color(0.55, 0.95, 0.7),
}

static var _theme: Theme
static var _font: Font


static func font() -> Font:
	if _font == null:
		var system := SystemFont.new()
		system.font_names = PackedStringArray([
			"Malgun Gothic", "맑은 고딕", "Noto Sans CJK KR", "Noto Sans KR", "Apple SD Gothic Neo",
			"NanumGothic", "sans-serif",
		])
		system.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		system.hinting = TextServer.HINTING_LIGHT
		system.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
		system.allow_system_fallback = true
		_font = system
	return _font


static func theme() -> Theme:
	if _theme != null:
		return _theme
	var built := Theme.new()
	built.default_font = font()
	built.default_font_size = 20
	built.set_color("font_color", "Label", TEXT)
	built.set_constant("line_spacing", "Label", 4)
	built.set_stylebox("panel", "PanelContainer", box(PANEL, 18, 16, LINE))
	built.set_stylebox("panel", "Panel", box(PANEL, 10, 0, LINE))
	built.set_stylebox("normal", "Button", box(BUTTON, 12, 12, LINE, 8))
	built.set_stylebox("hover", "Button", box(BUTTON_HOVER, 12, 12, ACCENT, 8))
	built.set_stylebox("pressed", "Button", box(BUTTON_PRESSED, 12, 12, ACCENT, 8))
	built.set_stylebox("disabled", "Button", box(BUTTON_DISABLED, 12, 12, Color(0.2, 0.24, 0.3, 0.6), 8))
	built.set_stylebox("focus", "Button", box(Color(0, 0, 0, 0), 12, 12, ACCENT, 8, 2))
	built.set_color("font_color", "Button", TEXT)
	built.set_color("font_hover_color", "Button", Color.WHITE)
	built.set_color("font_pressed_color", "Button", Color.WHITE)
	built.set_color("font_focus_color", "Button", Color.WHITE)
	built.set_color("font_disabled_color", "Button", Color(0.45, 0.5, 0.58))
	built.set_stylebox("background", "ProgressBar", box(Color(0.08, 0.11, 0.18, 0.95), 5, 0, LINE))
	built.set_stylebox("fill", "ProgressBar", box(ACCENT.darkened(0.15), 5, 0, Color(0, 0, 0, 0)))
	built.set_color("font_color", "ProgressBar", TEXT)
	built.set_font_size("font_size", "ProgressBar", 16)
	built.set_stylebox("panel", "TooltipPanel", box(PANEL_SOLID, 6, 10, ACCENT))
	built.set_color("font_color", "TooltipLabel", TEXT)
	built.set_font_size("font_size", "TooltipLabel", 17)
	built.set_constant("separation", "HBoxContainer", 10)
	built.set_constant("separation", "VBoxContainer", 8)
	built.set_stylebox("separator", "HSeparator", line_box())
	built.set_constant("separation", "HSeparator", 10)
	built.set_color("font_color", "CheckButton", TEXT)
	built.set_color("font_color", "CheckBox", TEXT)
	built.set_stylebox("normal", "LineEdit", box(Color(0.06, 0.09, 0.15, 0.95), 6, 10, LINE))
	_theme = built
	return _theme


static func box(color: Color, radius: int = 8, margin: int = 12, border: Color = Color(0, 0, 0, 0),
		vertical_margin: int = -1, border_width: int = 1) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.content_margin_left = margin
	style.content_margin_right = margin
	style.content_margin_top = margin if vertical_margin < 0 else vertical_margin
	style.content_margin_bottom = margin if vertical_margin < 0 else vertical_margin
	if border.a > 0.0:
		style.border_color = border
		style.set_border_width_all(border_width)
	style.anti_aliasing = true
	return style


static func line_box() -> StyleBoxLine:
	var style := StyleBoxLine.new()
	style.color = LINE
	style.thickness = 1
	return style


static func label(text: String, size: int = 20, color: Color = TEXT) -> Label:
	var created := Label.new()
	created.text = text
	created.add_theme_font_size_override("font_size", size)
	created.add_theme_color_override("font_color", color)
	created.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return created


## 줄바꿈이 필요한 긴 글.
static func paragraph(text: String, size: int = 18, color: Color = DIM, width: float = 0.0) -> Label:
	var created := label(text, size, color)
	created.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if width > 0.0:
		created.custom_minimum_size.x = width
	return created


static func button(text: String, callback: Callable = Callable(), size: int = 20) -> Button:
	var created := Button.new()
	created.text = text
	created.add_theme_font_size_override("font_size", size)
	created.focus_mode = Control.FOCUS_NONE
	# 패널을 자주 다시 그리므로, 누르는 순간 바로 동작하게 한다(뗄 때까지 기다리지 않음).
	created.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	created.pressed.connect(func() -> void: Sfx.play("click"))
	if callback.is_valid():
		created.pressed.connect(callback)
	return created


## 강조 버튼(주요 행동). 눈에 잘 띄는 노란 버튼.
static func primary_button(text: String, callback: Callable = Callable(), size: int = 22) -> Button:
	var created := button(text, callback, size)
	created.add_theme_stylebox_override("normal", box(Color(1.0, 0.74, 0.22), 14, 14, Color(1.0, 0.9, 0.6), 10, 2))
	created.add_theme_stylebox_override("hover", box(Color(1.0, 0.82, 0.36), 14, 14, Color.WHITE, 10, 2))
	created.add_theme_stylebox_override("pressed", box(Color(0.95, 0.62, 0.15), 14, 14, Color.WHITE, 10, 2))
	created.add_theme_stylebox_override("disabled", box(Color(0.45, 0.4, 0.3, 0.7), 14, 14, Color(0, 0, 0, 0), 10))
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		created.add_theme_color_override(state, Color(0.16, 0.1, 0.05))
	return created


static func panel(style: StyleBox = null) -> PanelContainer:
	var created := PanelContainer.new()
	if style != null:
		created.add_theme_stylebox_override("panel", style)
	return created


static func vbox(separation: int = 8) -> VBoxContainer:
	var created := VBoxContainer.new()
	created.add_theme_constant_override("separation", separation)
	return created


static func hbox(separation: int = 10) -> HBoxContainer:
	var created := HBoxContainer.new()
	created.add_theme_constant_override("separation", separation)
	return created


static func spacer(horizontal: bool = true) -> Control:
	var created := Control.new()
	created.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if horizontal:
		created.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		created.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return created


static func separator() -> HSeparator:
	return HSeparator.new()


static func bar(maximum: float, value: float, color: Color = ACCENT, height: float = 18.0) -> ProgressBar:
	var created := ProgressBar.new()
	created.max_value = maxf(maximum, 1.0)
	created.value = value
	created.show_percentage = false
	created.custom_minimum_size.y = height
	created.add_theme_stylebox_override("fill", box(color, 5, 0))
	created.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return created


## "이름 · 값" 한 줄.
static func row(name: String, value: String, value_color: Color = TEXT, size: int = 18) -> HBoxContainer:
	var line := hbox(12)
	var left := label(name, size, DIM)
	left.custom_minimum_size.x = 118
	line.add_child(left)
	var right := label(value, size, value_color)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.add_child(right)
	return line


static func clear(node: Node) -> void:
	for child: Node in node.get_children():
		node.remove_child(child)
		child.queue_free()


static func resource_color(resource: String) -> Color:
	return RESOURCE_COLORS.get(resource, TEXT)


## 1234567 → "1,234,567"
static func thousands(value: float) -> String:
	var whole := str(int(round(absf(value))))
	var grouped := ""
	while whole.length() > 3:
		grouped = "," + whole.substr(whole.length() - 3) + grouped
		whole = whole.substr(0, whole.length() - 3)
	return ("-" if value < 0.0 else "") + whole + grouped


## 5.97217e24 → "5.972 × 10²⁴"
static func scientific(value: float, digits: int = 3) -> String:
	if value == 0.0:
		return "0"
	var exponent := int(floor(log(absf(value)) / log(10.0)))
	var mantissa := value / pow(10.0, exponent)
	var superscripts := {"0": "⁰", "1": "¹", "2": "²", "3": "³", "4": "⁴", "5": "⁵", "6": "⁶", "7": "⁷", "8": "⁸", "9": "⁹", "-": "⁻"}
	var raised := ""
	for character: String in str(exponent):
		raised += superscripts.get(character, character)
	return "%.*f × 10%s" % [digits, mantissa, raised]
