extends PanelContainer
## 선택한 천체의 정보와 행동(자동 항법·착륙·보급). 각 수치 옆에 관측값/모델값/게임 설정을 표시한다.

signal travel_requested(body_id: String)
signal land_requested(body_id: String)
signal resupply_requested
signal focus_requested(body_id: String)

const Ui := preload("res://src/ui/ui_kit.gd")
const Schema := preload("res://src/contracts/schema.gd")
const Catalog := preload("res://src/catalog/catalog.gd")

const KIND_TEXT := {"sun": "항성 (우리 태양)", "nearby": "인근 항성", "rocky": "암석 행성", "gas": "가스 행성"}
const STATUS_COLORS := {"observed": Color(0.49, 0.88, 0.56), "modelled": Color(1.0, 0.81, 0.44), "generated": Color(0.37, 0.83, 1.0)}

var _session: RefCounted
var _column: VBoxContainer
var _key := ""
var _distance_label: Label
var _countdown_label: Label
var _progress: ProgressBar


func setup(session: RefCounted) -> void:
	_session = session
	custom_minimum_size.x = 470
	_column = Ui.vbox(7)
	add_child(_column)


## 다음 show_body 에서 내용을 다시 만들게 한다.
func invalidate() -> void:
	_key = ""


func show_body(state: Dictionary, body_id: String) -> void:
	var catalog: RefCounted = _session.catalog
	if not catalog.has_body(body_id):
		visible = false
		return
	visible = true
	var ship: Dictionary = state["ship"]
	var quote: Dictionary = _session.navigation.quote(state, body_id)
	var key := "%s|%s|%s|%s|%d|%s|%d|%d" % [body_id, ship["mode"], ship["body_id"], str(ship["destination_id"]),
			ship["fuel"], quote["code"], quote["fuel"], quote["ticks"]]
	if key != _key:
		_key = key
		_rebuild(state, body_id, quote)
	_update_dynamic(state, body_id)


func _rebuild(state: Dictionary, body_id: String, quote: Dictionary) -> void:
	Ui.clear(_column)
	_distance_label = null
	_countdown_label = null
	_progress = null
	var catalog: RefCounted = _session.catalog
	var body: Dictionary = catalog.get_body(body_id)
	var ship: Dictionary = state["ship"]

	var title := Ui.hbox(12)
	title.add_child(Ui.label(str(body.get("name_ko", body["name"])), 32, Color.WHITE))
	var english := Ui.label(str(body.get("name_en", "")), 20, Ui.DIM)
	english.size_flags_vertical = Control.SIZE_SHRINK_END
	title.add_child(english)
	_column.add_child(title)
	var kind_text: String = KIND_TEXT.get(str(body.get("subtype", "")), "위성" if body["kind"] == "moon" else "천체")
	_column.add_child(Ui.label(kind_text, 18, Ui.ACCENT))
	if body["landable"]:
		var planet: Dictionary = _session.balance.planet(body_id)
		_column.add_child(Ui.paragraph("%s — %s" % [planet.get("title", ""), planet.get("trait", "")], 17, Ui.WARM, 430))
		_column.add_child(Ui.paragraph("%s  ·  이곳 친구: %s (상상 속 원주민)" % [planet.get("fact", ""), _session.balance.native_name(body_id)], 15, Ui.DIM, 430))
	_column.add_child(Ui.separator())

	_data_row("평균 반지름", _km(body.get("radius_km")), body_id, "radius_km")
	if body["kind"] == "planet":
		_data_row("궤도 긴반지름", "%.3f au · %s km" % [float(body.get("orbit_radius_au", 0.0)), Ui.thousands(float(body["orbit_radius_km"]))],
				body_id, "orbit_radius_km")
	elif body["kind"] == "moon":
		_data_row("궤도 긴반지름", "%s km (%s 중심)" % [Ui.thousands(float(body["orbit_radius_km"])), catalog.short_name(body["parent_id"])],
				body_id, "orbit_radius_km")
	if body.get("distance_ly") != null:
		_data_row("태양에서 거리", "%.4f 광년" % float(body["distance_ly"]), body_id, "distance_ly")
	_data_row("질량", "%s kg" % Ui.scientific(float(body["mass_kg"])) if body.get("mass_kg") != null else "확인한 값 없음", body_id, "mass_kg")
	if body.get("orbital_period_days") != null:
		var days := float(body["orbital_period_days"])
		var period_text := "%.1f 일" % days if days < 1000.0 else "%.1f 년" % (days / 365.25)
		_data_row("공전 주기", period_text, body_id, "orbital_period_days")
	if body.get("rotation_period_days") != null:
		var rotation := float(body["rotation_period_days"])
		_data_row("자전 주기", "%.2f 일%s" % [absf(rotation), " (역행)" if rotation < 0.0 else ""], body_id, "rotation_period_days")
	if _session.ephemeris.has_position(body_id) and body_id != "sol":
		var line := _data_row("지금 거리", "", body_id, "position")
		_distance_label = line
	_data_row("착륙", "가능" if body["landable"] else "불가", body_id, "landable")
	_column.add_child(Ui.separator())

	# ── 행동 ──
	var here: bool = ship["body_id"] == body_id and ship["mode"] != Schema.FLIGHT
	if ship["mode"] == Schema.FLIGHT:
		_countdown_label = Ui.label("", 20, Ui.WARM)
		_column.add_child(_countdown_label)
		_progress = Ui.bar(1.0, 0.0, Ui.WARM, 12.0)
		_column.add_child(_progress)
	elif here:
		_column.add_child(Ui.label("지금 이 천체의 궤도에 있습니다.", 19, Ui.GOOD))
		if body["landable"]:
			var land := Ui.primary_button("착륙하기", func() -> void: land_requested.emit(body_id))
			_column.add_child(land)
		else:
			_column.add_child(Ui.paragraph(_no_landing_reason(body), 18, Ui.DIM, 430))
		if body_id == _session.balance.resupply_body():
			var needs_fuel: bool = ship["fuel"] < _session.balance.resupply_fuel()
			var resupply := Ui.button("지구 궤도 보급받기 (기본 연료·자재)", func() -> void: resupply_requested.emit())
			resupply.tooltip_text = "연료를 %d까지 채우고 부품 20·금속 50까지 보충해요. 더 많은 연료는 행성 친구들과 문화교류를 해서 얻어요." % _session.balance.resupply_fuel()
			if needs_fuel:
				resupply.add_theme_color_override("font_color", Ui.WARM)
			_column.add_child(resupply)
	elif quote["ok"]:
		var text := "출발! — 연료 %d · 약 %d초" % [quote["fuel"], quote["ticks"]]
		if quote["emergency"]:
			text = "비상 저속 귀환 — 남은 연료 %d · 약 %d초" % [quote["fuel"], quote["ticks"]]
		_column.add_child(Ui.primary_button(text, func() -> void: travel_requested.emit(body_id)))
		_column.add_child(Ui.label("이동 시간과 연료는 게임 규칙입니다(실제 비행 시간 아님).", 16, Ui.DIM))
	else:
		_column.add_child(Ui.paragraph(str(quote["message"]), 18, Ui.BAD if quote["code"] == "INSUFFICIENT_FUEL" else Ui.DIM, 430))
	_column.add_child(Ui.button("이 천체로 시점 이동 (F)", func() -> void: focus_requested.emit(body_id), 18))

	# ── 출처 ──
	_column.add_child(Ui.separator())
	_column.add_child(Ui.label("관측 근거 · 자료 출처", 18, Color.WHITE))
	var listed := {}
	for field: Variant in body.get("provenance", {}):
		var record: Dictionary = catalog.provenance(body_id, str(field))
		if record.is_empty() or listed.has(record["key"]):
			continue
		listed[record["key"]] = true
		var status: String = record["data_status"]
		var heading := Ui.label("● %s — %s" % [Catalog.status_label(status), str(record.get("title", record["key"]))], 16,
				STATUS_COLORS.get(status, Ui.TEXT))
		heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		heading.custom_minimum_size.x = 430
		_column.add_child(heading)
		if record.get("source_url") != null:
			_column.add_child(Ui.paragraph("   %s · 조회 %s" % [record["source_url"], str(record.get("retrieved_at", "?"))], 14, Ui.DIM, 430))
	for note: Variant in body.get("notes", []):
		_column.add_child(Ui.paragraph("※ %s" % str(note), 15, Ui.DIM, 430))


func _update_dynamic(state: Dictionary, body_id: String) -> void:
	var ship: Dictionary = state["ship"]
	if _distance_label != null:
		var from_id: String = ship["body_id"]
		if from_id == body_id:
			_distance_label.text = "궤도에 있음"
		else:
			var kilometers: float = _session.ephemeris.distance_km(from_id, body_id, _session.current_jd())
			if kilometers < 0.0:
				_distance_label.text = "계산할 수 없음"
			else:
				var au: float = kilometers / _session.ephemeris.au_km()
				_distance_label.text = "%s km (%.3f au) — %s 기준" % [Ui.thousands(kilometers), au,
						_session.catalog.short_name(from_id)]
	if _countdown_label != null and ship["mode"] == Schema.FLIGHT:
		_countdown_label.text = "%s(으)로 비행 중 — 도착까지 %d초" % [
				_session.catalog.short_name(str(ship["destination_id"])), int(ship["travel_ticks_remaining"])]
		_progress.max_value = maxi(int(ship["travel_ticks_total"]), 1)
		_progress.value = int(ship["travel_ticks_total"]) - int(ship["travel_ticks_remaining"])


## "이름 · 값 · [상태]" 한 줄을 붙이고 값 라벨을 돌려준다.
func _data_row(name: String, value: String, body_id: String, field: String) -> Label:
	var line := Ui.hbox(10)
	var left := Ui.label(name, 18, Ui.DIM)
	left.custom_minimum_size.x = 112
	line.add_child(left)
	var right := Ui.label(value, 18, Ui.TEXT)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.add_child(right)
	var record: Dictionary = _session.catalog.provenance(body_id, field)
	if not record.is_empty():
		var status: String = record["data_status"]
		var tag := Ui.label(Catalog.status_label(status), 14, STATUS_COLORS.get(status, Ui.DIM))
		tag.mouse_filter = Control.MOUSE_FILTER_STOP
		tag.tooltip_text = "%s\n%s" % [str(record.get("title", "")), str(record.get("license_note", ""))]
		line.add_child(tag)
	_column.add_child(line)
	return right


func _km(value: Variant) -> String:
	if value == null:
		return "확인한 값 없음"
	return "%s km" % Ui.thousands(float(value))


func _no_landing_reason(body: Dictionary) -> String:
	if body["kind"] == "star":
		return "항성에는 착륙할 수 없습니다."
	if body.get("subtype") == "gas":
		return "가스 행성에는 단단한 표면이 없어 착륙할 수 없습니다."
	return "지구는 고향 별이라 보급만 받을 수 있어요."
