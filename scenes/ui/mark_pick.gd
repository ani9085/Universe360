extends HBoxContainer
## 서윤의 봉투 한가운데에 그릴 그림 세 장. 하나를 누르면 그 그림을 그린다.

signal picked(mark: String)

const Schema := preload("res://src/contracts/schema.gd")
const Doodles := preload("res://src/content/doodles.gd")
const Say := preload("res://src/core/say.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const Crayon := preload("res://scenes/ui/crayon.gd")

const NAMES := {"steps": "나란한 발자국", "rabbits": "토끼 두 마리", "hands": "손잡은 두 사람"}
const CARD := Vector2(210, 132)
const NAME := 34.0


func setup(times: float = 1.0) -> Control:
	add_theme_constant_override("separation", 14)
	for mark: String in Schema.MARKS:
		add_child(_card(mark, CARD * times))
	return self


func _card(mark: String, size_: Vector2) -> Button:
	var card := Ui.button("", func() -> void: picked.emit(mark))
	card.custom_minimum_size = size_
	card.tooltip_text = Say.t(NAMES[mark])
	var art := Control.new()
	Ui.full(art)
	art.draw.connect(func() -> void:
		var room := art.size - Vector2(24, NAME + 22)
		Crayon.doodle(art, Doodles.mark(mark), Vector2(art.size.x * 0.5, 14 + room.y * 0.5), room, Crayon.BLACK, 3.4, 3)
	)
	card.add_child(art)
	var name_ := Ui.text(Say.t(NAMES[mark]), Ui.fitted(Say.t(NAMES[mark]), "bold", Ui.SMALL, size_.x - 14.0), Ui.INK, true)
	name_.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	name_.offset_top = -NAME
	name_.offset_bottom = -6
	name_.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card.add_child(name_)
	card.resized.connect(art.queue_redraw)
	return card
