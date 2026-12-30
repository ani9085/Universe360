extends "res://scenes/games/game_sheet.gd"
## 놀이 보따리에서 꺼내는 마당 놀이 다섯의 뼈대. 규칙은 src/content/yard.gd
## 어느 마을에서 하든 그곳의 진짜 중력으로 떨어진다. 너무 느리거나 빨라서 시간을 달리 보여 줄 때는 화면에 그렇게 적는다.

const Yard := preload("res://src/content/yard.gd")
const SHOW := 3.5                         ## 진짜 1 m 를 무대에서는 이만큼으로 보인다(인형 키가 7이므로)
const TUNE: Array = [523.3, 587.3, 659.3, 784.0, 880.0, 1046.5, 1174.7, 1318.5]      ## 잇달아 맞출 때 오르는 소리(도레미솔라)

var g: float = Yard.EARTH
var known := true                         ## 중력이 알려진 곳인가. 함께 떠서 도는 곳은 아주 조금만 준다(게임 설정)


func feel_gravity() -> void:
	if _main == null:
		return                       # 글만 볼 때(검사)는 지구로 친다
	var real: Variant = _main.session.catalog.get_body(ground).get("surface_gravity_ms2")
	known = real != null and _main.session.worlds.afloat(ground).is_empty()
	g = _main.session.worlds.weight(ground, real) * Yard.EARTH


## 이곳의 중력을 한 줄로. 지구와 같거나 모르면 빈 글
func here_words() -> String:
	var share := g / Yard.EARTH
	if not known or absf(share - 1.0) < 0.03:
		return ""
	return " " + Say.t("이곳의 중력은 지구의 %s배예요.") % times_of(share)


static func times_of(share: float) -> String:
	return Say.fit("%.2f" % share if share < 1.0 else "%.1f" % share)


static func meters_of(far: float) -> String:
	return Say.metres("%.1f" % far)


## 시간을 몇 배로 보여 주는지. 진짜 빠르기면 빈 글
func pace_words(pace: float) -> String:
	if not known:
		return ""
	if pace > 1.2:
		return Say.t("진짜보다 %s배 빠르게 보여 줘요") % Say.fit("%.1f" % pace)
	if pace < 0.84:
		return Say.t("진짜보다 %s배 느리게 보여 줘요") % Say.fit("%.1f" % (1.0 / pace))
	return ""


## 왼쪽 아래에 붙이는 쪽지
func slip(c: Control, lines: Array) -> void:
	var told: Array = lines.filter(func(words: String) -> bool: return not words.is_empty())
	if told.is_empty():
		return
	var font := Ui.font("bold")
	var wide := 0.0
	for words: String in told:
		Say.drawn(words)
		wide = maxf(wide, font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.SMALL).x)
	var left := maxf(28.0, _thumbs.left_room() + 24.0 if _thumbs != null and _thumbs.visible else Touch.side + 28.0)
	var area := Rect2(left, c.size.y - 40.0 - told.size() * 30.0, wide + 36.0, told.size() * 30.0 + 14.0)
	c.draw_style_box(_pip_paper(), area)
	for row: int in range(told.size()):
		c.draw_string(font, area.position + Vector2(18, 30.0 + row * 30.0), told[row], HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.SMALL, Ui.INK)


## 누를 때를 알리는 두 고리. 바깥 고리가 줄어들어 노란 고리와 겹치는 순간(due 0)이 그때다.
func timing_ring(c: Control, middle: Vector2, due: float, hot: bool, key: String, wide: float = 46.0, from: float = 0.8) -> void:
	if due > from or due < -0.25:
		return
	c.draw_circle(middle, wide, Color(Ui.STAR, 0.55 if hot else 0.16), true, -1.0, true)
	for ring: Array in [[wide, Ui.STAR, 8.0], [wide * (1.0 + maxf(due, 0.0) * 2.8), Ui.STAR if hot else Ui.PAPER, 6.0]]:
		c.draw_arc(middle, ring[0], 0, TAU, 64, Ui.INK, float(ring[2]) + 5.0, true)
		c.draw_arc(middle, ring[0], 0, TAU, 64, ring[1], ring[2], true)
	if not key.is_empty():
		key_at(c, key, middle + Vector2(0, wide + 36.0), hot)


## 화면에 적는 글쇠 이름. 혼자 할 때는 화살표와 Space
func key_name(who: int, name_: String) -> String:
	if duo:
		return cap(who, name_)
	return {"act": "Space", "left": "←", "right": "→"}.get(name_, name_)


## 위 가운데에 놓는 칸 나눈 점수판. cells: [[작은 글, 큰 글, 켜졌나], …]
func cells_at(c: Control, y: float, cells: Array, each: float, tall: float = 76.0, edge: Color = Ui.CLEAR) -> Rect2:
	var area := Rect2((c.size.x - each * cells.size()) * 0.5, y, each * cells.size(), tall)
	c.draw_style_box(_pip_paper(), area)
	if edge.a > 0.0:
		c.draw_rect(Rect2(area.position, Vector2(8, area.size.y)), edge)
	for slot: int in range(cells.size()):
		var cell: Array = cells[slot]
		var middle := area.position.x + each * (slot + 0.5)
		if slot > 0:
			c.draw_line(Vector2(middle - each * 0.5, area.position.y + 12), Vector2(middle - each * 0.5, area.end.y - 12), Ui.PAPER_EDGE, 2.0)
		if cell[2]:
			c.draw_rect(Rect2(middle - each * 0.5 + 12.0, area.end.y - 9.0, each - 24.0, 5.0), Ui.STAR)
		words_at(c, cell[0], Vector2(middle, area.position.y + 20.0), Ui.SMALL, Ui.INK if cell[2] else Ui.INK_SOFT, "bold", Ui.CLEAR, 0, each - 16.0)
		words_at(c, cell[1], Vector2(middle, area.position.y + 48.0), 30, Ui.INK, "bold", Ui.CLEAR, 0, each - 16.0)
	return area


## 그늘 없이 늘 밝은 점토 막대
static func rod(radius: float, tall: float, color: Color, glow: float = 0.12) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = tall
	mesh.radial_segments = 12
	mesh.rings = 1
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = Clay.material("clay")
	node.set_instance_shader_parameter("tint", color)
	node.set_instance_shader_parameter("warm_glow", glow)
	return node


## 두 점을 잇는 막대(줄)로 놓는다. 높이가 1인 막대만 쓴다.
static func stretch(node: Node3D, from: Vector3, to: Vector3) -> void:
	var way := to - from
	if way.length() < 0.001:
		node.visible = false
		return
	node.visible = true
	var up := way.normalized()
	var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	node.transform = Transform3D(Basis(side, way, side.cross(up)), (from + to) * 0.5)
