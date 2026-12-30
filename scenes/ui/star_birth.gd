extends "res://scenes/ui/sheet.gd"
## 별 모으기. 내 별을 처음 만들 때의 장면이다.
## 가스와 먼지를 저어 가운데로 모으면 끌어당기는 힘이 세지고, 눌린 가운데가 뜨거워지고, 켜면 별이 된다.
## 남은 먼지는 고리가 되었다가 뭉쳐 행성이 된다. 모은 무게가 별의 색을 정한다(진짜 별도 그렇다).
## 틀리는 일은 없다. 언제든 건너뛸 수 있고, 켠 별도 다음 종이에서 바꿀 수 있다.

signal gathered(star: String)       ## 별이 켜졌고 이제 행성을 빚을 차례
signal skipped

const Settings := preload("res://src/ui/settings.gd")
const Sfx := preload("res://src/ui/sfx.gd")
const Own := preload("res://src/content/own_world.gd")
const BodyStyle := preload("res://scenes/space/body_style.gd")
const ExoLooks := preload("res://scenes/surface/exo_looks.gd")
const StarField := preload("res://scenes/common/star_field.gd")
const DustCloud := preload("res://scenes/common/dust_cloud.gd")
const HomePicture := preload("res://scenes/ui/home_picture.gd")
const SystemScene := preload("res://scenes/cosmos/system_scene.gd")
const StarGauge := preload("res://scenes/ui/star_gauge.gd")

const WIDE := 1240.0
const ACTS := 300.0
const SAID := WIDE - 80.0 - ACTS - 30.0
const CLUMPS := 520
const CLUMPS_SMALL := 360            ## 휴대폰과 태블릿, 가볍게 보기에서
const EYE := Vector3(0, 4.1, 7.6)
const FOV := 44.0
const DEEP := Color("#6b2413")       ## 막 데워지기 시작한 가운데
const EMBER := Color("#ff7a38")      ## 켜지기 바로 전. 별의 제 색은 켜야 드러난다
const PLANET := 0.3
const NOTES := 14

var phase := "gather"                ## gather 모으기, light 켜지는 중, planet 행성이 뭉치는 중, done
var star := ""                       ## 켠 별

var _box: SubViewportContainer
var _camera: Camera3D
var _dust: DustCloud
var _core: MeshInstance3D
var _paint: ShaderMaterial
var _glow: MeshInstance3D
var _halo: ShaderMaterial
var _planet: MeshInstance3D
var _touch: MeshInstance3D
var _haze: Array = []
var _told: Label
var _gauge: StarGauge
var _acts: VBoxContainer
var _act: Button
var _said := ""
var _shine := 0.0                    ## 별이 켜진 정도 0에서 1
var _right := Vector3.RIGHT
var _up := Vector3.UP
var _low := 0.0                      ## 아래 종이에 가리지 않게 구름을 화면 위쪽으로 올린 만큼
var _hand := Vector2.ZERO            ## 화면 점으로 센 손의 자리
var _last := Vector2.INF
var _here := false                   ## 손이 구름 위에 있다
var _note := 0
var _hush := 0.0


func setup_birth() -> void:
	setup("", WIDE, {"side": "bottom", "shade": false, "head": false})
	_box = _build_stage()
	Ui.full(_box, false)
	add_child(_box)
	move_child(_box, 0)
	_box.gui_input.connect(_feel)
	var line := Ui.row(30)
	body.add_child(line)
	var left := Ui.column(10)
	left.custom_minimum_size.x = SAID
	line.add_child(left)
	_told = Ui.para("", SAID, Ui.BODY)
	_told.custom_minimum_size.y = 62.0
	_told.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	left.add_child(_told)
	_gauge = StarGauge.new().setup(SAID)
	left.add_child(_gauge)
	_acts = Ui.column(12)
	_acts.custom_minimum_size.x = ACTS
	_acts.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_child(_acts)
	_offer("", Callable())
	_tell()


func _ready() -> void:
	super()
	_camera.make_current()
	get_tree().root.disable_3d = true         # 뒤의 세계는 다 가려지므로 그리지 않는다


func _exit_tree() -> void:
	get_tree().root.disable_3d = false


# ── 무대 ──

func _build_stage() -> SubViewportContainer:
	var box := SubViewportContainer.new()
	box.stretch = true
	var port := SubViewport.new()
	port.own_world_3d = true
	port.msaa_3d = Viewport.MSAA_DISABLED if Touch.on else Viewport.MSAA_4X
	port.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	box.add_child(port)
	var stage := Node3D.new()
	port.add_child(stage)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#070a17")
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.glow_enabled = true
	environment.glow_intensity = 0.5
	environment.glow_hdr_threshold = 1.15
	var world := WorldEnvironment.new()
	world.environment = environment
	stage.add_child(world)
	stage.add_child(StarField.create(Vector3.ZERO, SystemScene.galactic_turn(), 900.0, {"faint": 5.6, "gain": 0.6}))
	for puff: Array in [[Vector3(-2.0, 0.2, -1.4), 7.5, "#8a4a78"], [Vector3(2.2, -0.2, -1.2), 7.0, "#3f5da6"], [Vector3(0.4, 0.5, 0.6), 6.0, "#a8644a"]]:
		var haze := BodyStyle.glow_quad(puff[1], Color(str(puff[2])), 0.2, 1.5)
		haze.position = puff[0]
		stage.add_child(haze)
		_haze.append(haze.material_override)
	_dust = DustCloud.new()
	_dust.setup(CLUMPS_SMALL if Touch.on or Settings.value("light") else CLUMPS)
	stage.add_child(_dust)
	_paint = BodyStyle.sun_material(3000.0)
	_core = HomePicture._ball(1.0, _paint)
	stage.add_child(_core)
	_glow = BodyStyle.glow_quad(1.0, DEEP, 0.0, 2.8)
	_halo = _glow.material_override
	stage.add_child(_glow)
	_touch = BodyStyle.glow_quad(1.7, Color("#9fc0f0"), 0.09, 1.6)
	_touch.visible = false
	stage.add_child(_touch)
	_camera = Camera3D.new()
	_camera.fov = FOV
	_camera.near = 0.05
	_camera.far = 6400.0
	stage.add_child(_camera)
	_camera.look_at_from_position(EYE, Vector3.ZERO)
	_right = _camera.basis.x
	_up = _camera.basis.y
	return box


# ── 손 ──

func _feel(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_here = event.pressed or not Touch.on
		_hand = event.position
		_last = Vector2.INF              # 새로 짚은 자리까지의 거리는 저은 것이 아니다
	elif event is InputEventMouseMotion:
		_here = true
		_hand = event.position


## 화면 점을 구름이 떠 있는 판 위의 자리로
func _place_of(dot: Vector2) -> Vector2:
	return Vector2(dot.x - _box.size.x * 0.5, _box.size.y * 0.5 - dot.y) * _unit() + Vector2(0, _low)


## 구름이 떠 있는 곳에서 화면 한 점의 길이
func _unit() -> float:
	return 2.0 * EYE.length() * tan(deg_to_rad(FOV) * 0.5) / maxf(_box.size.y, 1.0)


## 구름의 가운데를 종이 위로 남은 자리의 가운데에 맞춘다. 휴대폰에서는 종이가 커서 더 올라간다
func _raise() -> void:
	_low = (panel.position.y * 0.5 - _box.size.y * 0.5) * _unit()
	_camera.v_offset = _low


## 글쇠와 게임패드의 막대로도 손을 움직인다
func _steer(delta: float) -> void:
	var way := Vector2(Input.get_axis("u360_left", "u360_right"), Input.get_axis("u360_forward", "u360_back"))
	if way.length() < 0.2:
		return
	if not _here:
		_here = true
		_hand = _box.size * Vector2(0.5, 0.4)
	_hand = (_hand + way.limit_length() * _box.size.y * 0.62 * delta).clamp(Vector2.ZERO, _box.size)


func _process(delta: float) -> void:
	super(delta)
	var step := minf(delta, 0.05)
	_raise()
	var way := Vector2.ZERO
	var hand := Vector2.ZERO
	if phase == "gather":
		_steer(step)
		hand = _place_of(_hand)
		if _here and _last != Vector2.INF:
			way = (hand - _last) / maxf(step, 0.001)
		_last = hand if _here else Vector2.INF
	_touch.visible = _here and phase == "gather"
	_touch.position = _right * hand.x + _up * hand.y
	_dust.step(step, _right, _up, hand, way)
	_dress(step)
	if phase == "gather":
		_gauge.heap = _dust.heap
		_sing(way.length(), step)
		_tell()
	elif phase == "planet" and _dust.grown >= 0.97:
		phase = "done"


## 저으면 바람이 일고, 모일수록 음이 하나씩 올라간다
func _sing(speed: float, delta: float) -> void:
	_hush -= delta
	if speed > 2.0 and _hush <= 0.0:
		_hush = 0.55
		Sfx.play("whoosh", 0.14, 0.7 + 0.5 * _dust.heap)
	var note := int(_dust.heap * NOTES)
	if note > _note:
		_note = note
		Sfx.pluck("glass", 3 + note, 0.55)


# ── 모습 ──

## 모인 만큼 가운데가 커지고 데워진다. 켜면 별의 크기와 색이 된다
func _dress(delta: float) -> void:
	var heap := _dust.heap
	var kind := star if not star.is_empty() else (Own.star_of(heap) if heap >= Own.GATHER["red"] else "red")
	var color := BodyStyle.star_color(float(Own.STARS[kind]["kelvin"]))
	var warm := smoothstep(0.03, 0.55, heap)
	var shown := DEEP.lerp(EMBER, warm).lerp(color, _shine)
	var big: float = lerpf(lerpf(0.05, 0.4, sqrt(heap)), HomePicture.STAR_SIZE[kind] * 0.6, _shine)
	_core.scale = Vector3.ONE * lerpf(_core.scale.x, big, 1.0 - exp(-6.0 * delta))
	_dust.core = _core.scale.x * 0.8
	_paint.set_shader_parameter("energy", lerpf(lerpf(0.35, 1.5, warm), 1.15, _shine))
	_paint.set_shader_parameter("color_hot", shown.lerp(Color.WHITE, lerpf(0.12 * warm, 0.3, _shine)))
	_paint.set_shader_parameter("color_cool", shown.darkened(lerpf(0.4, 0.16, _shine)))
	var swell := 0.0 if Settings.value("calm") else sin(PI * _shine) * 0.8
	_glow.scale = Vector3.ONE * (_core.scale.x * lerpf(6.4, 8.4, _shine) + swell * 2.4)
	_halo.set_shader_parameter("color", shown)
	_halo.set_shader_parameter("strength", lerpf(0.25 + 0.55 * warm, 0.75, _shine) + swell * 0.3)
	for haze: ShaderMaterial in _haze:
		haze.set_shader_parameter("strength", 0.2 * (1.0 - 0.6 * heap) * (1.0 - 0.75 * _shine))
	if _planet != null:
		_planet.position = Vector3(cos(_dust.lump), 0.0, sin(_dust.lump)) * DustCloud.RING
		_planet.scale = Vector3.ONE * maxf(PLANET * pow(_dust.grown, 0.34), 0.001)
		_planet.rotate_y(delta * 0.5)


# ── 말과 단추 ──

func _tell() -> void:
	var now := Own.star_of(_dust.heap)
	var key := now
	if now.is_empty():
		key = "hot" if _dust.heap >= 0.16 else ("pull" if _dust.heap >= 0.05 else "start")
	if key == _said:
		return
	_said = key
	match key:
		"start": _say(Say.t("별과 별 사이에는 가스와 먼지가 떠다녀요. 휘저어서 가운데로 모아 보세요."))
		"pull": _say(Say.t("모일수록 더 세게 끌어당겨요. 이제 저절로도 조금씩 모여요."))
		"hot": _say(Say.t("서로 눌리면서 가운데가 점점 뜨거워져요."))
		_:
			_say(Say.t("지금 켜면: %s. 무게는 해의 %s배예요.") % [star_name(now), Say.fit(("%.1f" % float(Own.STARS[now]["mass"])).trim_suffix(".0"))]
					+ ("" if now == Own.STAR_ORDER[-1] else " " + Say.t("더 모으면 더 뜨겁고 밝은 별이 돼요.")))
			if _act == null:
				_offer(Say.t("별 켜기"), _light)


func _say(words: String) -> void:
	_told.text = Ui.keep(Say.tight(words))


static func star_name(kind: String) -> String:
	return {"red": Say.t("붉은 별"), "orange": Say.t("주황 별"), "yellow": Say.t("노란 별"), "white": Say.t("푸른 흰 별")}[kind]


## 오른쪽의 단추. 할 일이 없을 때는 건너뛰기만 있다
func _offer(words: String, call: Callable) -> void:
	Ui.clear(_acts)
	_act = null
	if not words.is_empty():
		_act = Ui.action(words, call, 26)
		_act.size_flags_horizontal = Control.SIZE_SHRINK_END
		_acts.add_child(_act)
		for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			_act.set_focus_neighbor(side, NodePath("."))       # 화살표와 막대로는 먼지를 젓는다. 젓다가 초점이 건너뛰기로 옮겨 가지 않게 한다
	if phase == "gather":
		var skip := Ui.link(Say.t("모으지 않고 고르기"), func() -> void: skipped.emit(), Ui.BODY)
		skip.size_flags_horizontal = Control.SIZE_SHRINK_END
		_acts.add_child(skip)
	if _act != null:
		Ui.focus(_act)


func _light() -> void:
	if phase != "gather":
		return
	star = Own.star_of(_dust.heap)
	phase = "light"
	_offer("", Callable())
	_gauge.visible = false
	_told.custom_minimum_size.y = 62.0 + 10.0 + _gauge.custom_minimum_size.y       # 눈금의 자리까지 글이 써서 종이가 들썩이지 않는다
	_say(Say.t("별이 켜졌어요! 가운데에서 수소가 헬륨으로 바뀌면서 빛이 나요."))
	Sfx.play("ignite", 0.5)
	Sfx.play("star")
	_dust.clear_out(0.9)
	var home: Dictionary = Own.FIRST.merged({"star": star}, true)
	var paint := BodyStyle.material_of(ExoLooks.body_of(Own.traits_of(home)))
	paint.set_shader_parameter("sun_position", Vector3.ZERO)
	_planet = HomePicture._ball(1.0, paint)
	_planet.scale = Vector3.ONE * 0.001
	_core.get_parent().add_child(_planet)
	var tween := create_tween()
	tween.tween_property(self, "_shine", 1.0, 2.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_interval(0.9)
	tween.tween_callback(_form)


func _form() -> void:
	phase = "planet"
	_say(Say.t("남은 먼지는 서로 달라붙어 행성이 돼요. 진짜 우주에서는 수천만 년이 걸려요."))
	Sfx.play("good", 0.7)
	_offer(Say.t("행성 빚기"), func() -> void: gathered.emit(star))
