extends Node3D
## 편지 한 통이 손에서 손으로 건너가는 장면. 내민 봉투가 둥글게 날아가고, 받은 이는 펼쳐서 두 손에 들고 읽는다.
## 어느 별에서나 같은 순서다: 내밀기(offer) → 건네기(give) → 읽기 → 답장 내밀기(offer) → 받아 넣기(take).

const Clay := preload("res://scenes/common/clay.gd")
const Rack := preload("res://scenes/surface/lost_rack.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const Settings := preload("res://src/ui/settings.gd")

const FLY := 0.62              ## 건너가는 데 걸리는 시간(초)
const HIGH := 4.2              ## 그때 떠오르는 높이(m)
const OPEN_AFTER := 0.55       ## 받고 나서 펼칠 때까지(초)
const PAPER := Color("#f4f8fb")

static var _sheet: ArrayMesh

var _mail: Node3D              ## 손에 들었거나 날아가는 것
var _by: Node3D                ## 들고 있는 이
var _from := Transform3D.IDENTITY
var _to: Node3D
var _reads := false            ## 받은 이가 펼쳐서 읽는가. 아니면 가방에 넣는다
var _keeps := false            ## 받은 이가 봉투째 들고 들여다보는가
var _fly := -1.0
var _wait: Tween


## who 가 봉투를 내민다. after 초 뒤에(기뻐하던 두 팔을 내린 다음에) 꺼낸다
func offer(who: Node3D, after: float = 0.0) -> void:
	clear()
	if after <= 0.0 or Settings.value("calm"):
		_hold(who, Clay.part("gear", "letter"), 0.3)
		return
	_wait = create_tween()
	_wait.tween_interval(after)
	_wait.tween_callback(func() -> void: _hold(who, Clay.part("gear", "letter"), 0.3))


## 내민 봉투를 건넨다. 아직 내밀지 않았으면 from 이 바로 건넨다
func give(from: Node3D, to: Node3D, reads: bool, keeps: bool = false) -> void:
	if _fly >= 0.0:
		return
	if _mail == null or _by != from:
		clear()
		_hold(from, Clay.part("gear", "letter"), 0.3)
	_to = to
	_reads = reads
	_keeps = keeps
	if Settings.value("calm"):
		_arrive()
		return
	_from = global_transform.affine_inverse() * _mail.global_transform
	_mail.reparent(self)
	_let_go()
	_fly = 0.0


## 들고 있던 것을 집어넣는다. 날아가던 봉투는 마저 간다
func put_away() -> void:
	if _fly < 0.0:
		clear()


func clear() -> void:
	if _wait != null:
		_wait.kill()
	_wait = null
	_fly = -1.0
	_let_go()
	if is_instance_valid(_mail):
		_mail.queue_free()
	_mail = null


func holder() -> Node3D:
	return _by if is_instance_valid(_mail) else null


## 내민 봉투가 있는 자리. 없거나 날아가는 중이면 INF
func spot() -> Vector3:
	return _mail.global_position if is_instance_valid(_mail) and _fly < 0.0 else Vector3.INF


func flying() -> bool:
	return _fly >= 0.0


func _exit_tree() -> void:
	clear()


func _process(delta: float) -> void:
	if _fly < 0.0:
		return
	if not is_instance_valid(_to) or not is_instance_valid(_mail):
		clear()
		return
	_fly += delta / FLY
	var part := clampf(_fly, 0.0, 1.0)
	var goal := global_transform.affine_inverse() * _to.global_transform * Transform3D(Basis.from_scale(Vector3.ONE), _to.palm(0.1))
	var soft := smoothstep(0.0, 1.0, part)
	var up := (_to.global_basis.y as Vector3).normalized()
	var at := _from.origin.lerp(goal.origin, soft) + global_basis.inverse() * up * HIGH * 4.0 * part * (1.0 - part)
	var turn := _from.basis.orthonormalized().get_rotation_quaternion().slerp(goal.basis.orthonormalized().get_rotation_quaternion(), soft)
	var spin := Basis(Vector3.FORWARD, sin(part * PI) * 0.5)
	_mail.transform = Transform3D((Basis(turn) * spin).scaled_local(Vector3.ONE * lerpf(_from.basis.get_scale().x, goal.basis.get_scale().x, soft)), at)
	if part >= 1.0:
		_arrive()


func _arrive() -> void:
	_fly = -1.0
	if is_instance_valid(_mail):
		_mail.queue_free()
	_mail = null
	var to := _to
	_hold(to, Clay.part("gear", "letter"), 0.1)
	to.bob(0.18)
	if _wait != null:
		_wait.kill()
	if _keeps:
		to.look(0.0, -0.22)
		return
	_wait = create_tween()
	_wait.tween_interval(OPEN_AFTER if _reads else 0.7)
	if _reads:
		_wait.tween_callback(func() -> void:
			_hold(to, _page(), 0.16)
			to.look(0.0, -0.22)
		)
		return
	# 가방에 넣는다: 허리 옆으로 내려가며 작아진다
	_wait.tween_callback(func() -> void:
		if is_instance_valid(_mail):
			var tween := _mail.create_tween().set_parallel()
			tween.tween_property(_mail, "scale", Vector3.ONE * 0.2, 0.28)
			tween.tween_property(_mail, "position", _mail.position + Vector3(0.3, -0.35, 0.1), 0.28).set_ease(Tween.EASE_IN)
	)
	_wait.tween_interval(0.3)
	_wait.tween_callback(clear)


func _hold(who: Node3D, mail: Node3D, far: float) -> void:
	_let_go()
	if is_instance_valid(_mail):
		_mail.queue_free()
	_mail = mail
	_by = who
	who.wear(mail, who.palm(far))
	who.arm_pose = who.HOLDING
	if not Settings.value("calm"):
		var full := mail.scale
		mail.scale = full * 0.6
		mail.create_tween().tween_property(mail, "scale", full, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _let_go() -> void:
	if is_instance_valid(_by):
		_by.arm_pose = []
		_by.look(0.0)
	_by = null


## 펼친 편지 한 장. 세 번 접었던 자국이 있고, 읽는 쪽(+Z)에는 글줄이, 등 쪽에는 항공우편 줄무늬가 있다
static func _page() -> MeshInstance3D:
	if _sheet == null:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var size := Vector3(0.52, 0.2, 0.018)
		for fold: int in range(3):
			var lean := [-0.22, 0.0, 0.22][fold] as float
			var at := Vector3(0, (1 - fold) * 0.194, 0.022 if fold != 1 else 0.0)
			Rack.board(tool, at, size, PAPER, 0.006, lean)
			for line: int in range(3):
				if fold == 0 and line == 0:
					continue
				var y := (1 - line) * 0.056
				Rack.board(tool, at + Vector3(-0.02 if line < 2 else -0.07, y, 0.014 - y * lean), Vector3(0.38 if line < 2 else 0.28, 0.014, 0.008), Color("#7c89ad"), 0.002, lean)
		for index: int in range(7):
			for row: float in [-1.0, 1.0]:
				Rack.board(tool, Vector3((index - 3) * 0.072, row * 0.268, 0.038), Vector3(0.046, 0.036, 0.028), [Ui.POSTBOX, Ui.AIRBLUE][index % 2], 0.004, -row * 0.22)
		_sheet = tool.commit()
	var node := MeshInstance3D.new()
	node.mesh = _sheet
	node.material_override = Clay.material("clay")
	node.rotation.x = -0.35
	node.scale = Vector3.ONE * 1.18
	return node
