extends Node3D
## 점토 인형 하나. 모형(assets/models/<이름>.res)의 조각을 이어 붙이고, 걷기·숨쉬기·눈 깜빡임·손짓을 셈으로 움직인다.
## 앞은 -Z, 발은 y=0, 키는 약 2. 크기는 바깥에서 scale 로 정한다.

const Clay := preload("res://scenes/common/clay.gd")
const Moves := preload("res://scenes/characters/dance_moves.gd")
const Beat := preload("res://src/ui/beat.gd")
const Settings := preload("res://src/ui/settings.gd")
const STRETCH := 0.10        ## 공중에서 허리 위로 몸이 늘어나는 비율
const BREATH := 0.012        ## 숨을 들이쉴 때 더 늘어나는 비율

## 어깨에서 오른손 안쪽까지. tools/models/heroes.py, starfolk.py 에서 손을 빚은 자리다.
const GRIP := {
	"haru": Vector3(0.265, -0.285, -0.065),
	"moa": Vector3(0.255, -0.275, -0.062),
	"bori": Vector3(0.17, -0.24, -0.08),
	"nabi": Vector3(0.16, -0.25, -0.07),
	"dalgrak": Vector3(0.215, -0.265, -0.045),
	"kkomul": Vector3(0.22, -0.16, -0.12),
	"wolfpup": Vector3(0.17, -0.26, -0.08),
}
const BLINK_SECONDS := 0.13
const HOLDING: Array = [Vector3(1.25, 0, -0.3), Vector3(1.25, 0, 0.3)]      ## 가슴 앞에서 두 손으로 물건을 드는 팔
## 표정: eyes 갈아 끼울 눈, mouth 입, blush 볼, mark 머리 위 표시, grow 눈 크기, one 한쪽 눈만
const FACES := {
	"happy": {"eyes": "eye_joy", "mouth": "open", "blush": true},
	"love": {"eyes": "eye_heart", "mouth": "open", "blush": true, "mark": "heart"},
	"wow": {"eyes": "eye_star", "mouth": "open", "mark": "spark"},
	"wink": {"eyes": "eye_joy", "mouth": "cat", "one": true, "blush": true, "mark": "spark"},
	"oops": {"eyes": "eye_tight", "mouth": "sad", "mark": "drop"},
	"teary": {"eyes": "eye_teary", "mouth": "sad"},
	"calm": {"eyes": "eye_shut", "mouth": "smile", "blush": true},
	"hum": {"eyes": "eye_shut", "mouth": "smile", "blush": true, "mark": "note"},
	"sleep": {"eyes": "eye_shut", "mouth": "oh", "mark": "zzz"},
	"surprise": {"grow": 1.28, "mouth": "oh", "mark": "bang"},
	"curious": {"grow": 1.12, "mouth": "cat", "mark": "ask"},
	"sly": {"eyes": "eye_sly", "mouth": "smirk", "blush": true},
	"feign": {"eyes": "eye_aside", "mouth": "pout", "mark": "note"},
	"tease": {"eyes": "eye_joy", "mouth": "tongue", "one": true, "blush": true},
}
## 같은 기분도 저마다 다르게 짓는 표정. 모아의 찡긋은 메롱이다
const OWN_FACES := {"moa": {"wink": "tease"}}
## 물건을 들고 추는 춤. 박마다 물건이 있는 자리 [몸 가운데를 원점으로 한 자리, 기울기(도)] 와 그때의 표정
const ACTS := {"moa": {"part": "letter", "size": 0.40, "beats": 6.0, "at": [
	[0.0, Vector3(0.62, 0.88, -0.34), Vector3(4, -30, -14), "curious"],
	[2.0, Vector3(0.46, 0.16, 0.42), Vector3(0, 40, 24), "feign"],
	[4.0, Vector3(0.0, 0.42, -0.62), Vector3(10, 0, 0), "sly"],
]}}
## 입만 바꾸던 기분(set_mood)에 어울리는 눈
const MOOD_EYES := {"sad": {"eyes": "eye_teary"}, "oh": {"grow": 1.18}}
const FLOWING: Array = ["note", "heart", "zzz"]      ## 하나씩 이어서 떠오르는 표시. 나머지는 하나만 톡 뜬다
const MARK_SIZE := 0.26

var model: String = ""
var rig: Dictionary = {}
signal stepped(left: bool)   ## 발이 땅에 닿을 때
signal landed                ## 뛰었다가 내려앉을 때

var walk_speed := 0.0        ## 0 = 서 있음, 1 = 보통 걸음
var gravity_scale := 1.0     ## 뛸 때의 중력(지구 = 1)
var lively := true           ## 끄면 가만히 있는다(움직임 줄이기, 사진 찍기)
var flying := 0.0            ## 0 = 땅, 1 = 날기. 팔을 뒤로 모으고 다리를 뻗는다. 날개 있는 이웃은 크게 퍼덕인다
var leaping := 0.0           ## 1 = 멀리뛰기로 떠 있음. 다리를 앞뒤로 크게 벌리고 두 팔을 활짝 든다
var stride_foot := 0         ## 멀리 뛸 때 앞으로 뻗는 발

var seated := 0.0            ## 1 = 다리를 앞으로 뻗고 바닥에 앉기
var tugging := 0.0           ## 1 = 두 손을 앞으로 모으고 몸을 뒤로 젖혀 줄 당기기
var crouching := 0.0         ## 1 = 무릎을 굽혀 웅크리기
var kicking := 0.0           ## 1 = stride_foot 의 발을 앞으로 차올린다
var arm_pose: Array = []     ## 놀이가 정한 두 팔의 자세 [오른팔 회전, 왼팔 회전]. 비었으면 평소처럼
var north := Vector3.ZERO    ## 나침이의 코가 가리킬 쪽(월드 방향). 0 이면 살랑거리기만 한다
var beat_shift := 0.0        ## 춤이 음악보다 앞서거나 늦은 박(줄지어 추는 춤, 그림 검사)
var swell := 0.0             ## 부풀이가 숨을 더 들이마신 만큼(0 = 평소)

var _all := Node3D.new()              ## 몸과 다리를 함께 담는 곳. 춤출 때 통째로 돌고 기운다
var _body := Node3D.new()
var _head := Node3D.new()
var _arms: Array[Node3D] = []
var _legs: Array[Node3D] = []
var _tail: Node3D
var _eyes: Array[Node3D] = []
var _mouth: MeshInstance3D
var _bubble: Array[Node3D] = []
var _held: Node3D
var _time := 0.0
var _phase := 0.0
var _next_blink := 1.0
var _blink := 0.0
var _hop := -1.0
var _hop_height := 0.7
var _hop_seconds := 0.6
var _wave := 0.0
var _cheer := 0.0
var _talk := 0.0
var _mood := "smile"
var _whole := false                   ## 머리와 몸이 한 덩어리인 이웃
var _look := Vector2.ZERO
var _look_target := Vector2.ZERO
var _seed := 0.0
var _lamp: MeshInstance3D
var _face: Node3D                    ## 눈과 입이 붙는 곳. 모로 누운 이웃은 얼굴도 함께 눕는다
var _spinning: Dictionary = {}       ## 몸 아래에서 도는 조각(팽이 치마) {조각: 1초에 도는 바퀴}
var _ring: Node3D                    ## 허리에서 빙빙 도는 고리
var _ears: Array[Node3D] = []        ## 저마다 쫑긋거리는 귀
var _needle: Node3D                  ## 나침이의 코

var _feel := ""                      ## 지금 짓고 있는 표정(FACES). 비었으면 평소 얼굴
var _feel_left := 0.0
var _eye_grow := 1.0
var _eye_kind := ""                  ## 갈아 끼운 눈. 비었으면 제 눈
var _blush: Array[Node3D] = []
var _marks: Array = []               ## 머리 위에 떠 있는 표시 [{node, age, long, side, turn}]
var _mark := ""                      ## 이어서 떠오를 표시
var _mark_in := 0.0
var _marked := 0
var _dance := ""
var _prop: Node3D                    ## 춤추는 동안 든 물건(ACTS)
var _dance_left := 0.0
var _away := 0.0                     ## 등을 돌린 만큼(0 앞, 1 뒤)
var _dance_on := 0.0                 ## 0 = 평소, 1 = 춤. 그 사이는 부드럽게 섞는다
var _pose := Moves.Pose.new()
var _steady := false                 ## 움직임 줄이기: 박마다 한 자세씩만 바꾼다
var _turned := 0.0                   ## 춤이 시작될 때까지 이미 돌아가 있던 바퀴(라디안)
var _corners: Array = []             ## 조각마다 바깥으로 나온 점들 [조각, 점들]. 춤추며 기울 때 땅에 묻히지 않게 본다
static var _corner_kept: Dictionary = {}
static var _cheeks: Dictionary = {}  ## 모형 → 볼 자리 [{at, out}]


## look 의 키: tint(Color), size(float), accessory(조각 이름), helmet(bool), seed(float)
func setup(name_: String, look: Dictionary = {}) -> Node3D:
	model = name_
	name = name_.capitalize()
	var found := Clay.bundle(name_)
	if found.is_empty():
		return self
	rig = found["rig"]
	_seed = float(look.get("seed", randf() * 10.0))
	_time = _seed * 1.7
	_next_blink = 0.6 + fmod(_seed * 3.1, 3.0)
	var pivots: Dictionary = rig.get("pivots", {})
	var parts: Dictionary = found["parts"]
	var hip := _pivot(pivots, "body")
	_body.position = hip
	add_child(_all)
	_all.add_child(_body)
	_body.add_child(Clay.part(name_, "body"))
	if parts.has("head"):
		_head.position = _pivot(pivots, "head") - hip
		_body.add_child(_head)
		_head.add_child(Clay.part(name_, "head"))
	else:
		_whole = true
		_head.position = Vector3.ZERO
		_body.add_child(_head)
	_face = _head
	if rig.has("face_turn"):
		_face = Node3D.new()
		_face.rotation_degrees.z = float(rig["face_turn"])
		_head.add_child(_face)
	for sign_: float in [1.0, -1.0]:
		for limb: String in ["arm", "leg"]:
			if not parts.has(limb) or (sign_ < 0.0 and limb == "arm" and rig.get("one_arm", false)):
				continue
			var holder := Node3D.new()
			var at := _pivot(pivots, limb)
			at.x *= sign_
			var mesh := Clay.part(name_, limb)
			mesh.scale.x = sign_
			holder.add_child(mesh)
			if limb == "arm":
				holder.position = at - hip
				_body.add_child(holder)
				_arms.append(holder)
			else:
				holder.position = at
				_all.add_child(holder)
				_legs.append(holder)
	if parts.has("ear"):
		for sign_: float in [1.0, -1.0]:
			var holder := Node3D.new()
			var at := _pivot(pivots, "ear")
			at.x *= sign_
			var mesh := Clay.part(name_, "ear")
			mesh.scale.x = sign_
			holder.position = at - hip - _head.position
			holder.add_child(mesh)
			_head.add_child(holder)
			_ears.append(holder)
	for extra: String in parts:
		if extra in ["body", "head", "arm", "leg", "tail", "ear"]:
			continue
		var node := Clay.part(name_, extra)
		var on_head: bool = extra in rig.get("on_head", [])
		node.position = _pivot(pivots, extra) - (hip + _head.position if on_head else hip)
		(_head if on_head else _body).add_child(node)
		if rig.get("blink", "") == extra:
			_lamp = node
		if rig.get("needle", "") == extra:
			_needle = node
		if rig.get("spin", {}).has(extra):
			_spinning[node] = float(rig["spin"][extra])
		if rig.get("hula", {}).get("part", "") == extra:
			_ring = node
			node.position = Vector3(0, float(rig["hula"]["at"]), 0) - hip
			node.rotation_degrees.x = -float(rig["hula"]["tilt"])
	if parts.has("tail"):
		_tail = Node3D.new()
		_tail.position = _pivot(pivots, "tail") - hip
		_tail.add_child(Clay.part(name_, "tail"))
		_body.add_child(_tail)
	_add_face(hip)
	_add_gear(hip)
	if look.has("accessory"):
		_add_accessory(look["accessory"], hip, look.get("accessory_scale", 1.0))
	if look.has("tint"):
		set_tint(look["tint"])
	scale = Vector3.ONE * float(look.get("size", 1.0))
	set_helmet(bool(look.get("helmet", false)))
	return self


static func _pivot(pivots: Dictionary, key: String) -> Vector3:
	return Clay.to_vector(pivots[key]) if pivots.has(key) else Vector3.ZERO


func _add_face(hip: Vector3) -> void:
	var origin := hip + _head.position
	if rig.has("face_turn"):
		origin.x = 0.0      # 누운 얼굴은 머리 한가운데를 기준으로 왼쪽·오른쪽을 잰다
	for eye: Array in rig.get("eyes", []):
		for sign_: float in ([1.0, -1.0] if absf(eye[0]) > 0.001 else [1.0]):
			var holder := Node3D.new()
			holder.position = Vector3(eye[0] * sign_, eye[1], eye[2]) - origin
			holder.scale = Vector3.ONE * float(eye[3])
			holder.set_meta("size", float(eye[3]))
			holder.set_meta("own", eye[4])
			holder.set_meta("side", sign_ if absf(eye[0]) > 0.001 else 1.0)
			holder.set_meta("shut", false)
			# 옆으로 갈수록 얼굴을 따라 살짝 돌려 붙인다
			holder.rotation.y = -sign_ * atan2(absf(eye[0]), absf(eye[2])) * 0.55
			if rig.get("eyes_flip", false):
				holder.rotation.z = PI
			holder.add_child(Clay.part("gear", eye[4]))
			_face.add_child(holder)
			_eyes.append(holder)
	if rig.get("mouth") != null:
		_mouth = Clay.part("gear", rig["mouth"][4])
		_mouth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_mouth.position = Vector3(rig["mouth"][0], rig["mouth"][1], rig["mouth"][2]) - origin
		_mouth.scale = Vector3.ONE * float(rig["mouth"][3])
		_mouth.rotation_degrees.x = float(rig["mouth"][5]) if rig["mouth"].size() > 5 else 0.0
		if rig.get("eyes_flip", false):
			_mouth.rotation.z = PI
		if rig["mouth"].size() > 6:
			var lit := StandardMaterial3D.new()
			lit.albedo_color = Color(rig["mouth"][6])
			lit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_mouth.material_override = lit
		_face.add_child(_mouth)
		_mood = rig["mouth"][4]


## 집배원의 모자·가방·목도리·유리 헬멧
func _add_gear(hip: Vector3) -> void:
	var origin := hip + _head.position
	if rig.get("cap") != null:
		var cap := Clay.part("gear", "cap")
		cap.position = Vector3(rig["cap"][0], rig["cap"][1], rig["cap"][2]) - origin
		cap.scale = Vector3.ONE * float(rig["cap"][3])
		cap.rotation_degrees = Vector3(rig["cap"][4], 0, rig["cap"][5])
		_head.add_child(cap)
	if rig.get("scarf") != null:
		var scarf := Clay.part("gear", "scarf")
		scarf.position = Vector3(rig["scarf"][0], rig["scarf"][1], rig["scarf"][2]) - hip
		scarf.scale = Vector3.ONE * float(rig["scarf"][3])
		_body.add_child(scarf)
		var end := Clay.part("gear", "scarf_tail")
		end.position = scarf.position + Vector3(-0.17, -0.02, -0.29) * float(rig["scarf"][3])
		end.rotation_degrees = Vector3(-8, 0, -10)
		_body.add_child(end)
	if rig.get("bag") != null:
		var bag := Clay.part("gear", "bag")
		bag.position = Vector3(rig["bag"][0], rig["bag"][1], rig["bag"][2]) - hip
		bag.scale = Vector3.ONE * float(rig["bag"][3])
		bag.rotation_degrees.y = float(rig["bag"][4])
		_body.add_child(bag)
	if rig.get("badge") != null:
		var badge := Clay.part("gear", "letter")
		badge.position = Vector3(rig["badge"][0], rig["badge"][1], rig["badge"][2]) - hip
		badge.scale = Vector3.ONE * float(rig["badge"][3])
		badge.rotation_degrees.x = float(rig["badge"][4])
		_body.add_child(badge)
	if rig.get("bubble") != null:
		var glass := Clay.part("gear", "bubble")
		glass.position = Vector3(rig["bubble"][0], rig["bubble"][1], rig["bubble"][2]) - origin
		glass.scale = Vector3.ONE * float(rig["bubble"][3])
		glass.sorting_offset = 2.0
		var collar := Clay.part("gear", "collar")
		collar.position = Vector3(0, 1.0, 0) - hip
		collar.scale = Vector3(0.44, 0.44, 0.42)
		_head.add_child(glass)
		_body.add_child(collar)
		_bubble = [glass, collar]


## 몸에 무언가를 매단다(날개 따위). at 은 발밑을 원점으로 한 인형 좌표.
func wear(node: Node3D, at: Vector3) -> void:
	node.position = at - _pivot(rig.get("pivots", {}), "body")
	_body.add_child(node)


func _add_accessory(part_name: String, hip: Vector3, size: float) -> void:
	var spots: Dictionary = rig.get("spots", {})
	var spot: Array = spots.get(part_name, spots.get("top", [0, 1.9, 0, 1.0]))
	var node := Clay.part("trinkets", part_name)
	var on_body: bool = spots.has(part_name) and spot.size() > 4 and spot[4] == "body"
	node.position = Vector3(spot[0], spot[1], spot[2]) - (hip if on_body else hip + _head.position)
	node.scale = Vector3.ONE * float(spot[3]) * size
	(_body if on_body else _head).add_child(node)


## 공기 없는 곳에서는 유리 헬멧을 쓴다. 로봇과 물곰은 쓰지 않는다.
func set_helmet(on: bool) -> void:
	for node: Node3D in _bubble:
		node.visible = on


## 턱 밑의 높이(발밑에서 잰 인형 좌표). 카메라가 두 얼굴을 종이 위에 담을 때 쓴다.
func chin() -> float:
	var low := INF
	for part: Node3D in _eyes + ([_mouth] if _mouth != null else []):
		low = minf(low, (_face.basis * part.position).y if _face != _head else part.position.y)
	var hip := _pivot(rig.get("pivots", {}), "body")
	return hip.y + _head.position.y + float(rig.get("hover", 0.0)) + low - 0.2 if low < INF else crown() * 0.4


## 정수리의 높이. 유리 헬멧을 썼으면 헬멧의 꼭대기
func crown() -> float:
	var top := float(rig.get("height", 1.9)) + float(rig.get("hover", 0.0))
	if not _bubble.is_empty() and _bubble[0].visible:
		var glass := _bubble[0] as MeshInstance3D
		top = maxf(top, _pivot(rig.get("pivots", {}), "body").y + _head.position.y + glass.position.y + glass.mesh.get_aabb().end.y * glass.scale.y)
	return top


func set_tint(color: Color) -> void:
	for node: Node in find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh.material_override is ShaderMaterial and str(mesh.name) in ["body", "head", "arm", "leg", "tail"]:
			mesh.set_instance_shader_parameter("tint", color)


# ── 몸짓 ──

func wave(seconds: float = 1.6) -> void:
	_wave = seconds


func cheer(seconds: float = 1.6, ceiling: float = INF) -> void:
	_cheer = seconds
	if _feel.is_empty():
		feel("happy", seconds + 0.5)
	skip(ceiling)


## 다시 하기에서 앞 판의 축하가 새 놀이의 표정이나 걸음을 덮지 않게 한다.
func end_cheer() -> void:
	stop_dance()
	_cheer = 0.0
	_hop = -1.0
	relax()
	for mark: Dictionary in _marks:
		mark["node"].queue_free()
	_marks.clear()


## 제자리에서 폴짝. 중력이 약한 곳에서도 화면 밖으로 날아가지 않을 만큼만 뛴다.
func skip(ceiling: float = INF) -> void:
	var lift := _skip_lift()
	if ceiling < INF:
		# 답장을 읽는 동안에는 팔만 들 자리가 남을 수도 있다.
		lift = minf(lift, ceiling - crown() - _stretch())
	if lift > 0.0:
		hop(lift * clampf(gravity_scale, 0.12, 1.0))


func _skip_lift() -> float:
	return minf(1.1, 0.5 / clampf(gravity_scale, 0.12, 1.0))


## 제자리에서 뛸 때 정수리가 올라가는 높이. 발이 뜨는 만큼에 허리 위로 몸이 늘어나는 길이도 더한다.
func spring() -> float:
	return _skip_lift() + _stretch()


func _stretch() -> float:
	var hip := _pivot(rig.get("pivots", {}), "body")
	var above := crown() - hip.y - float(rig.get("hover", 0.0))
	var stretch := STRETCH + (BREATH if lively else 0.0)
	return maxf(above, 0.0) * stretch


func talk(seconds: float) -> void:
	_talk = seconds


## seconds: 떠 있는 시간(지구에서). 방방처럼 높이 뛸 때만 준다
func hop(height: float = 0.7, seconds: float = 0.62) -> void:
	if _hop >= 0.0:
		return
	_hop = 0.0
	_hop_height = height / maxf(gravity_scale, 0.12) if gravity_scale < 1.0 else height
	_hop_seconds = seconds / sqrt(maxf(gravity_scale, 0.12))


## 얼굴을 가까이 비출 때의 작은 뜀. 중력이 약한 곳에서도 화면 밖으로 날아가지 않는다.
func bob(height: float = 0.22) -> void:
	hop(minf(height, 0.5 * maxf(gravity_scale, 0.12)))


## 휙 돌아서서 등을 보였다가 돌아온다.
func about_face(seconds: float = 2.4) -> void:
	var tween := create_tween()
	tween.tween_property(self, "_away", 1.0, 0.3).set_trans(Tween.TRANS_SINE)
	tween.tween_interval(seconds)
	tween.tween_property(self, "_away", 0.0, 0.3).set_trans(Tween.TRANS_SINE)


func is_hopping() -> bool:
	return _hop >= 0.0


## 높이는 부르는 쪽이 옮기고, 여기서는 떠 있는 몸짓만 한다(집 안에서 다락으로 뛰어오를 때처럼)
func soar(seconds: float) -> void:
	_hop = 0.0
	_hop_height = 0.0
	_hop_seconds = maxf(seconds, 0.2)


func alight() -> void:
	if _hop >= 0.0:
		_hop = -1.0
		landed.emit()


## 발이 다시 땅에 닿기까지 남은 시간(초). 중력마다 뜀의 길이가 다르다.
func landing_in() -> float:
	return maxf(_hop_seconds - _hop, 0.0) if is_hopping() else 0.0


## 기분: smile, open, oh, sad, cat. 바꿀 때까지 이어진다. 잠깐 짓는 표정은 feel() 이다.
func set_mood(mood: String) -> void:
	if mood == _mood and _feel.is_empty():
		return
	_mood = mood
	_feel = ""
	_mark = ""
	_show_face()


func mood_home() -> void:
	set_mood(_own_mouth())


func _own_mouth() -> String:
	return str(rig["mouth"][4]) if rig.get("mouth") != null else "smile"


# ── 표정 ──

## 잠깐 짓는 표정(FACES). seconds 가 지나면 평소 얼굴로 돌아온다.
func feel(face: String, seconds: float = 2.0) -> void:
	face = OWN_FACES.get(model, {}).get(face, face)
	if not FACES.has(face):
		return
	_feel_left = seconds
	if _feel == face:
		return
	_feel = face
	_mark = FACES[face].get("mark", "")
	_mark_in = 0.0
	_marked = 0
	_show_face()


func feeling() -> String:
	return _feel


func relax() -> void:
	if not _feel.is_empty():
		_feel = ""
		_mark = ""
		_show_face()


func _show_face() -> void:
	var face: Dictionary = FACES[_feel] if not _feel.is_empty() else MOOD_EYES.get(_mood, {})
	var mouth: String = face.get("mouth", _mood) if not _feel.is_empty() else _mood
	if _mouth != null:
		_mouth.mesh = Clay.bundle("gear")["parts"][mouth]
	_eye_kind = face.get("eyes", "")
	_eye_grow = face.get("grow", 1.0)
	for index: int in range(_eyes.size()):
		var eye := _eyes[index]
		var node := eye.get_child(0) as MeshInstance3D
		var other: bool = not _eye_kind.is_empty() and not (face.get("one", false) and index > 0)
		var part: String = _eye_kind if other else eye.get_meta("own")
		var gear := Clay.bundle("gear")
		node.mesh = gear["parts"][part]
		node.material_override = Clay.material(gear["materials"][part])
		eye.set_meta("shut", other)
		if other and eye.get_meta("own") == "eye_lamp":
			node.material_override = _lamp_ink()       # 등불 눈의 로봇은 표정도 불빛으로 짓는다
		# 질끈 감은 눈은 양쪽이 서로를 가리킨다
		node.scale.x = float(eye.get_meta("side")) if other and _eye_kind == "eye_tight" else 1.0
	var warm: bool = face.get("blush", false)
	if warm and _blush.is_empty():
		_add_blush()
	for cheek: Node3D in _blush:
		cheek.visible = warm


static var _lamp_lit: StandardMaterial3D

static func _lamp_ink() -> Material:
	if _lamp_lit == null:
		_lamp_lit = StandardMaterial3D.new()
		_lamp_lit.albedo_color = Color("#ffe08a")
		_lamp_lit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return _lamp_lit


## 눈 아래 바깥쪽 살갗을 찾아 발그레한 볼을 붙인다. 자리는 모형마다 한 번만 찾는다.
func _add_blush() -> void:
	if not _cheeks.has(model):
		_cheeks[model] = _find_cheeks()
	for cheek: Dictionary in _cheeks[model]:
		var node := Clay.part("gear", "blush")
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.position = cheek["at"]
		node.basis = cheek["basis"]
		node.scale = Vector3.ONE * float(cheek["size"])
		_face.add_child(node)
		_blush.append(node)


func _find_cheeks() -> Array:
	var out: Array = []
	var skin := (_body if _whole else _head).get_child(0) as MeshInstance3D
	if skin == null or skin.mesh == null:
		return out
	var solid := skin.mesh.generate_triangle_mesh()
	var drop: float = -1.0 if not rig.get("eyes_flip", false) else 1.0
	for eye: Node3D in _eyes:
		var size: float = eye.get_meta("size")
		var side: float = eye.get_meta("side") * drop * -1.0
		if absf(eye.position.x) < 0.001:
			continue
		for out_far: float in [2.1, 1.6, 1.1]:
			var spot := _face.transform * Vector3(eye.position.x + side * size * out_far, eye.position.y + drop * size * 2.3, -4.0)
			var hit := solid.intersect_ray(spot, Vector3(0, 0, 1))
			if hit.is_empty() or (hit["normal"] as Vector3).z > -0.30:
				continue
			var normal: Vector3 = _face.basis.inverse() * (hit["normal"] as Vector3)
			var up := Vector3.UP - normal * normal.y
			out.append({"at": _face.transform.affine_inverse() * (hit["position"] as Vector3), "size": size * 1.25,
					"basis": Basis(up.cross(-normal).normalized(), up.normalized(), -normal).orthonormalized()})
			break
	return out


## 머리 위에 표시 하나를 띄운다: note, heart, zzz, spark, bang, ask, drop
func pop_mark(kind: String, seconds: float = 1.4) -> void:
	if not is_inside_tree():
		return
	var node := Clay.part("gear", "mark_" + kind)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.scale = Vector3.ONE * 0.001
	add_child(node)
	_marked += 1
	var flowing := kind in FLOWING
	_marks.append({"node": node, "age": 0.0, "long": seconds, "flow": flowing, "side": (1.0 if _marked % 2 == 0 else -1.0) if flowing else 0.55, "turn": randf() * TAU})


func _run_marks(delta: float, up: float) -> void:
	if not _mark.is_empty() and (_marked == 0 or _mark in FLOWING):
		_mark_in -= delta
		if _mark_in <= 0.0:
			_mark_in = 0.75 if _mark != "zzz" else 1.5
			pop_mark(_mark, 1.7 if _mark != "zzz" else 2.6)
	if _marks.is_empty():
		return
	var camera := get_viewport().get_camera_3d()
	var top := float(rig.get("height", 1.9)) + up
	for index: int in range(_marks.size() - 1, -1, -1):
		var mark: Dictionary = _marks[index]
		var node: Node3D = mark["node"]
		mark["age"] = float(mark["age"]) + delta
		var age: float = mark["age"]
		var left: float = float(mark["long"]) - age
		if left <= 0.0:
			node.queue_free()
			_marks.remove_at(index)
			continue
		var grown := minf(age / 0.16, 1.0)
		var big := MARK_SIZE * (grown + 0.35 * sin(grown * PI)) * minf(left / 0.22, 1.0)
		var sway := sin(age * 3.0 + float(mark["turn"])) if lively else 0.0
		var rise := age * 0.34 if mark["flow"] else 0.06 * minf(age * 6.0, 1.0)
		node.position = Vector3(0, top + 0.18 + rise, 0)
		if camera == null:
			continue
		# 카메라에서 보아 머리의 오른쪽·왼쪽 위에, 늘 앞얼굴로
		var here := camera.global_basis.orthonormalized()
		var wide := global_basis.get_scale().x
		node.global_position += here.x * (float(mark["side"]) * (0.36 if mark["flow"] else 0.62) + (sway * 0.07 if mark["flow"] else 0.0)) * wide
		node.global_basis = (here * Basis(Vector3.UP, PI) * Basis(Vector3.BACK, sway * 0.14)).scaled(Vector3.ONE * maxf(big, 0.001) * wide)


# ── 춤 ──

## 춤을 춘다(dance_moves.gd). 이미 추고 있으면 그 춤으로 넘어간다.
func dance(id: String, seconds: float = 1.0e9) -> void:
	if _dance.is_empty():
		Moves.strike(id, Beat.now() + beat_shift, _pose)
		_turned = snappedf(_pose.yaw, TAU)
	_dance = id
	_dance_left = seconds
	_steady = not lively or bool(Settings.value("calm"))


func dancing() -> String:
	return _dance


func stop_dance() -> void:
	if _dance.is_empty():
		return
	_dance = ""
	_pose.yaw = wrapf(_pose.yaw - _turned, -PI, PI)
	_pose.twist = wrapf(_pose.twist, -PI, PI)
	_turned = 0.0


## 춤의 자세를 온몸에 섞는다. 멈춘 뒤에는 마지막 자세에서 스르르 돌아온다.
func _move_to_beat(delta: float) -> void:
	if not _dance.is_empty():
		_dance_left -= delta
		if _dance_left <= 0.0:
			stop_dance()
	_dance_on = move_toward(_dance_on, 0.0 if _dance.is_empty() else 1.0, delta * 4.0)
	_act(delta)
	if _dance_on <= 0.0:
		if _all.transform != Transform3D.IDENTITY:
			_all.transform = Transform3D.IDENTITY
		if seated > 0.0 or tugging > 0.0 or swell > 0.0:
			_keep_above()
		return
	if not _dance.is_empty():
		var beat := Beat.now() + beat_shift
		Moves.strike(_dance, beat if not _steady else snappedf(beat, 1.0), _pose)
	var on := smoothstep(0.0, 1.0, _dance_on)
	var p := _pose
	# 본디 침대에 누워 있는 이웃은 넘어지거나 뒤집히지 않고 요람처럼 흔들린다
	var lying: bool = rig.has("face_turn")
	var roll := p.roll if not lying else clampf(p.roll, -0.16, 0.16)
	var turn := Basis(Vector3.UP, (p.yaw - _turned) * on) * Basis(Vector3.BACK, roll * on) * Basis(Vector3.RIGHT, p.pitch * on)
	if lying:
		turn *= Basis(Vector3.RIGHT, sin(p.twist) * 0.34 * on)
	elif p.twist != 0.0:
		turn *= Basis(Vector3.UP, (p.twist if _dance.is_empty() else wrapf(p.twist, -PI, PI)) * on)
	var size := lerpf(1.0, p.size, on)
	var tall := p.tall * on
	_all.transform = Transform3D(turn * Basis.from_scale(Vector3(1.0 - tall * 0.5, 1.0 + tall, 1.0 - tall * 0.5) * size),
			Vector3(p.side, minf(p.lift, 0.12) if lying else p.lift, p.ahead) * on)
	var wings: bool = rig.get("wings", false)
	for index: int in range(_arms.size()):
		var sign_ := 1.0 if index == 0 else -1.0
		var out := p.out_r if index == 0 else p.out_l
		var fwd := p.fwd_r if index == 0 else p.fwd_l
		if wings:
			out = maxf(out, fwd * 0.6) * 0.42
			fwd = 0.0
		_arms[index].rotation = _arms[index].rotation.lerp(Vector3(-fwd, 0, sign_ * out), on)
	if rig.get("walk", "") != "roll":
		for index: int in range(_legs.size()):
			_legs[index].rotation.x = lerpf(_legs[index].rotation.x, p.leg_r if index == 0 else p.leg_l, on)
	if _whole:
		_body.rotation += Vector3(p.head.x, clampf(p.head.y, -0.5, 0.5), p.head.z * 0.6) * on
	else:
		_head.rotation = _head.rotation.lerp(p.head, on * 0.85)
	_keep_above()


## 물건을 들고 추는 춤: 물건을 박에 맞는 자리로 옮기고, 그때의 표정을 짓는다.
func _act(delta: float) -> void:
	if not ACTS.has(_dance) or _dance != model or _held != null:
		if _prop != null and _dance_on <= 0.4:
			_prop.queue_free()
			_prop = null
		return
	var act: Dictionary = ACTS[_dance]
	var b := fposmod(Beat.now() + beat_shift, float(act["beats"]))
	var now: Array = act["at"][0]
	for step: Array in act["at"]:
		if b >= float(step[0]):
			now = step
	var goal := Transform3D(Basis.from_euler((now[2] as Vector3) * PI / 180.0) * Basis.from_scale(Vector3.ONE * float(act["size"])), now[1])
	if _prop == null:
		_prop = Clay.part("gear", act["part"])
		_body.add_child(_prop)
		_prop.transform = goal
	_prop.transform = _prop.transform.interpolate_with(goal, 1.0 - exp(-delta * 16.0))
	if _feel != now[3]:
		feel(now[3], minf(_dance_left, 2.5))


## 눕거나 기울거나 팔을 늘어뜨린 자세에서 손발이 땅에 묻히지 않게, 가장 낮은 곳이 땅에 닿을 만큼 온몸을 든다.
## 데굴데굴 구를 때는 팔꿈치와 배가 번갈아 땅을 짚는 것처럼 보인다.
func _keep_above() -> void:
	if _corners.is_empty():
		for skin: MeshInstance3D in _all.find_children("*", "MeshInstance3D", true, false):
			if skin.mesh is ArrayMesh and skin.material_override != Clay.material("glass"):
				_corners.append([skin, _corners_of(skin.mesh)])
	var low := 0.0
	for one: Array in _corners:
		var skin: Node3D = one[0]
		if not is_instance_valid(skin) or not skin.visible:
			continue
		var at := skin.transform
		var above := skin.get_parent()
		while above != self:
			at = (above as Node3D).transform * at
			above = above.get_parent()
		# 높이만 셈한다
		var row := Vector3(at.basis.x.y, at.basis.y.y, at.basis.z.y)
		for spot: Vector3 in one[1]:
			low = minf(low, row.dot(spot) + at.origin.y)
	_all.position.y -= low


## 모형에서 바깥으로 가장 멀리 나온 점들
static func _corners_of(mesh: ArrayMesh) -> PackedVector3Array:
	if _corner_kept.has(mesh):
		return _corner_kept[mesh]
	var spots: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var ways: Array = []
	for x: int in [-1, 0, 1]:
		for y: int in [-1, 0, 1]:
			for z: int in [-1, 0, 1]:
				if x != 0 or y != 0 or z != 0:
					ways.append(Vector3(x, y, z))
	var best := PackedVector3Array()
	best.resize(ways.size())
	var far := PackedFloat32Array()
	far.resize(ways.size())
	far.fill(-INF)
	for index: int in range(0, spots.size(), maxi(spots.size() / 700, 1)):
		var spot := spots[index]
		for number: int in range(ways.size()):
			var reach := spot.dot(ways[number])
			if reach > far[number]:
				far[number] = reach
				best[number] = spot
	_corner_kept[mesh] = best
	return best


## 한 팔을 곧게 뻗어 way(월드 방향) 쪽을 가리키고 그쪽을 바라본다. 등 뒤라도 가까운 쪽 팔을 쓴다.
func point(way: Vector3, seconds: float) -> void:
	var to := (global_basis.orthonormalized().inverse() * way).normalized()
	var right := to.x >= 0.0 or _arms.size() < 2
	var turn := atan2(-to.z, to.x) if right else atan2(to.z, -to.x)
	var rest := Vector3(0, 0, 0.12)
	arm_pose = [Vector3(0, turn, 1.62), -rest] if right else [rest, Vector3(0, turn, -1.62)]
	_wave = 0.0
	_cheer = 0.0
	look(atan2(-to.x, -to.z))
	var tween := create_tween()
	tween.tween_interval(seconds)
	tween.tween_callback(func() -> void:
		arm_pose = []
		look(0.0)
	)


## 고개를 돌려 바라본다(왼쪽/오른쪽, 위/아래, 라디안)
func look(yaw: float, pitch: float = 0.0) -> void:
	_look_target = Vector2(clampf(yaw, -1.1, 1.1), clampf(pitch, -0.5, 0.5))


## 가슴 앞, 두 손으로 물건을 드는 자리(발밑을 원점으로 한 인형 좌표). far: 몸에서 더 내민 거리
func palm(far: float = 0.0) -> Vector3:
	var hip := _pivot(rig.get("pivots", {}), "body")
	var front := 0.4
	var belly := _body.get_node_or_null("body") as MeshInstance3D
	if belly != null and belly.mesh != null:
		front = -belly.mesh.get_aabb().position.z - hip.z
	if _ring != null:
		return Vector3(0.0, chin() + 0.14, -front - 0.16 - far)        # 허리에 고리를 두른 이웃은 고리 위로 들어 올린다
	return Vector3(0.0, chin() - (0.2 if _mouth != null else 0.42), -front - 0.08 - far)        # 부리는 눈보다 한참 아래까지 내려온다


## 손에 들되 기울기는 놀이가 정하는 물건을 위한 세계 좌표. 팔의 흔들림도 따라간다.
func hand_point(right: bool = true) -> Vector3:
	var index := 0 if right else 1
	if _arms.size() <= index or not GRIP.has(model):
		return to_global(palm())
	var where: Vector3 = GRIP[model]
	if not right:
		where.x = -where.x
	return _arms[index].to_global(where)


## 줄을 몸 옆에 끼고 잡을 때 어깨부터 손까지의 너비. 크기가 다른 이웃도 같은 줄을 잡는다.
func rope_side() -> float:
	if _arms.is_empty() or not GRIP.has(model):
		return 0.5 * scale.x
	var grip: Vector3 = GRIP[model]
	return (_arms[0].position.x + grip.x) * scale.x


## 손을 줄 높이로 내민다. 몸이 젖혀진 만큼은 팔에서 빼고, 짧은 팔도 앞으로 향할 만큼 남긴다.
func grasp(height: float) -> void:
	if _arms.is_empty() or not GRIP.has(model):
		arm_pose = [Vector3(1.3, 0, 0), Vector3(1.3, 0, 0)]
		return
	var grip: Vector3 = GRIP[model]
	var reach := Vector2(grip.y, grip.z).length()
	var rise := height / scale.y - to_local(_arms[0].global_position).y
	var tilt := acos(clampf(-rise / reach, -0.85, 0.85)) - atan2(-grip.z, -grip.y) - _body.rotation.x
	arm_pose = [Vector3(tilt, 0, 0), Vector3(tilt, 0, 0)]


func hold(node: Node3D) -> void:
	drop()
	_held = node
	if _arms.size() > 0:
		_arms[0].add_child(node)


func drop() -> void:
	if _held != null:
		_held.queue_free()
		_held = null


## 나침이의 코. 몸을 어디로 돌려도 별 쪽을 가리키고, 멈출 때는 바늘처럼 살랑거린다.
func _point_needle(delta: float, calm: float) -> void:
	var goal := 0.0
	if north != Vector3.ZERO:
		var here := _body.global_basis.orthonormalized().inverse() * north
		if Vector2(here.x, here.y).length() > 0.08:
			goal = atan2(-here.x, here.y)
	goal += (sin(_time * 2.6 + _seed) * 0.10 + sin(_time * 7.1) * 0.03) * calm
	_needle.rotation.z = lerp_angle(_needle.rotation.z, goal, 1.0 - exp(-delta * 5.0))


## 팽이 치마와 허리 고리. 신날수록 빨리 돈다.
func _turn_parts(delta: float, walking: float) -> void:
	if not lively:
		return
	var pace := 1.0 + 0.9 * walking + (1.6 if _cheer > 0.0 or _hop >= 0.0 else 0.0)
	for node: Node3D in _spinning:
		node.rotation.y -= delta * TAU * float(_spinning[node]) * pace
	if _ring != null:
		var hula: Dictionary = rig["hula"]
		var way := Vector3(sin(_time * 5.2), 0, cos(_time * 5.2))
		_ring.position = Vector3(0, float(hula["at"]), 0) - _pivot(rig.get("pivots", {}), "body") + way * float(hula["shift"])
		_ring.basis = Basis(way.cross(Vector3.UP).normalized(), deg_to_rad(float(hula["tilt"]))) * Basis(Vector3.UP, -_time * 5.2 * 0.8)


func _process(delta: float) -> void:
	_time += delta
	var walking := clampf(walk_speed, 0.0, 1.6)
	var pace := floori(_phase / PI)
	_phase += delta * (5.0 + 5.5 * walking) * (1.0 if walking > 0.02 else 0.0)
	if floori(_phase / PI) != pace and _hop < 0.0:
		stepped.emit(pace % 2 == 0)
	var calm := 1.0 if lively else 0.0
	var stride := sin(_phase) * 0.72 * minf(walking, 1.0)
	var breathe := sin(_time * 2.1) * BREATH * calm

	# 몸: 숨쉬기와 걸음의 오르내림
	var bob := absf(sin(_phase)) * 0.055 * minf(walking, 1.0)
	var squash := 0.0
	var lift := 0.0
	if _hop >= 0.0:
		_hop += delta
		var t := _hop / _hop_seconds
		if t >= 1.0:
			_hop = -1.0
			squash = 0.0
			landed.emit()
		else:
			lift = 4.0 * _hop_height * t * (1.0 - t)
			squash = -STRETCH * sin(t * PI) + 0.16 * (smoothstep(0.86, 1.0, t))
	var bouncy: bool = rig.get("walk", "") == "bob"
	if bouncy:
		# 통통 튀거나 꿈틀거리며 걷는 이웃
		bob = absf(sin(_phase)) * 0.13 * minf(walking, 1.0)
		squash += cos(_phase * 2.0) * 0.055 * minf(walking, 1.0)
		stride *= 0.45
	elif rig.get("walk", "") == "float":
		# 굴러가거나 떠다니는 이웃은 몸이 오르내리지 않는다
		bob = 0.0
	var hip := _pivot(rig.get("pivots", {}), "body")
	lift += float(rig.get("hover", 0.0)) * (1.0 + sin(_time * 1.7 + _seed) * 0.32 * calm)
	_turn_parts(delta, minf(walking, 1.0))
	if seated > 0.0 and not _legs.is_empty():
		lift -= maxf(_pivot(rig.get("pivots", {}), "leg").y - 0.12, 0.0) * seated
	_body.position = hip + Vector3(0, bob + lift - 0.24 * crouching, 0)
	_body.scale = Vector3(1.0 + squash * 0.6 - breathe * 0.5, 1.0 - squash + breathe, 1.0 + squash * 0.6 - breathe * 0.5)
	if rig.has("puff"):
		# 부풀이는 숨을 크게 쉰다. 신나면 더 빨리 부푼다.
		_body.scale *= 1.0 + float(rig["puff"]) * (0.5 - 0.5 * cos(_time * (4.2 if _cheer > 0.0 else 1.3) + _seed)) * calm + swell
	_body.rotation.z = sin(_phase) * 0.045 * minf(walking, 1.0) + sin(_time * 1.35 + _seed) * float(rig.get("sway", 0.0)) * calm
	_body.rotation.x = -0.07 * minf(walking, 1.0)
	if rig.get("walk", "") == "float":
		_body.rotation.x = 0.0
	if tugging > 0.0:
		_body.rotation.x += 0.36 * tugging
		_body.position += Vector3(0, -0.05, 0.10) * tugging
	for index: int in range(_legs.size()):
		var sign_ := 1.0 if index == 0 else -1.0
		var leg := _legs[index]
		var base := _pivot(rig.get("pivots", {}), "leg")
		base.x *= sign_
		leg.position = base + Vector3(0, lift + maxf(0.0, sin(_phase * 1.0 + (0.0 if index == 0 else PI))) * 0.05 * minf(walking, 1.0), 0)
		if rig.get("walk", "") == "roll":
			leg.rotation.x = 0.0
			leg.get_child(0).rotation.x = 0.0
		else:
			leg.rotation.x = stride * sign_ if _hop < 0.0 else 0.35 * sign_
			leg.position.y -= 0.24 * crouching
			leg.scale = Vector3(1.0 + 0.16 * crouching, 1.0 - 0.45 * crouching, 1.0 + 0.16 * crouching)
			if flying > 0.0:
				leg.rotation.x = lerpf(leg.rotation.x, 0.22 + sin(_time * 3.0 + index * PI) * 0.16, flying)
			if leaping > 0.0:
				leg.rotation.x = lerpf(leg.rotation.x, 1.05 if index == stride_foot else -0.95, leaping)
			if seated > 0.0:
				# 앉아서 발을 까딱까딱
				leg.rotation.x = lerpf(leg.rotation.x, 1.42 + sin(_time * 2.2 + index * 1.9) * 0.08 * calm, seated)

			if kicking > 0.0:
				# 무릎을 밖으로 벌려 발 안쪽으로 찬다
				leg.rotation.x = lerpf(leg.rotation.x, 1.05 if index == stride_foot else -0.06, kicking)
			leg.rotation.z = sign_ * 0.42 * kicking if index == stride_foot else 0.0
			if tugging > 0.0:
				leg.rotation.x = lerpf(leg.rotation.x, 0.30 + 0.28 * sign_, minf(tugging, 1.0))

	# 팔: 걸을 때 엇갈려 흔들고, 인사하면 한 팔을 든다
	_wave = maxf(_wave - delta, 0.0)
	_cheer = maxf(_cheer - delta, 0.0)
	for index: int in range(_arms.size()):
		var sign_ := 1.0 if index == 0 else -1.0
		var arm := _arms[index]
		var goal := Vector3(-stride * sign_ * 0.9, 0, sin(_time * 2.1) * 0.04 * calm * sign_)
		if _cheer > 0.0:
			goal = Vector3(-0.2, 0, sign_ * (2.15 + sin(_time * 14.0) * 0.18))
		elif _wave > 0.0 and index == 0:
			goal = Vector3(-0.25, 0, 2.2 + sin(_time * 11.0) * 0.32)
		elif not arm_pose.is_empty():
			goal = arm_pose[index]
		elif _held != null and index == 0:
			goal = Vector3(-0.9, 0, 0.3)
		elif tugging > 0.0:
			goal = Vector3(-1.75, 0, sign_ * -0.34)
		elif leaping > 0.0:
			goal = Vector3(-0.5 if index == stride_foot else 0.7, 0, sign_ * 1.75) * leaping
		elif flying > 0.0:
			goal = Vector3(0.35, 0, sign_ * 0.75) * flying
		if rig.get("wings", false):
			goal = _wing_goal(sign_, walking)
		arm.rotation = arm.rotation.lerp(goal, 1.0 - exp(-delta * (30.0 if rig.get("wings", false) else 14.0)))

	for index: int in range(_ears.size()):
		# 두 귀가 따로따로 소리를 찾는다. 가끔 한쪽이 쫑긋한다.
		var twitch := pow(maxf(sin(_time * 0.9 + _seed + index * 2.6), 0.0), 18.0) * sin(_time * 30.0) * 0.16
		var turn_ := sin(_time * 0.55 + index * 2.1 + _seed) * 0.24
		_ears[index].rotation = Vector3(sin(_time * 0.7 + index * 1.3) * 0.10, (1.0 if index == 0 else -1.0) * turn_, twitch) * calm
	if _needle != null:
		_point_needle(delta, calm)
	if _lamp != null:
		# 펄서처럼 고르게 깜빡이는 등불. 눈이 편하도록 천천히, 부드럽게.
		var beat := pow(maxf(sin(_time * 2.6), 0.0), 6.0) * calm
		_lamp.set_instance_shader_parameter("warm_glow", 0.15 + 0.85 * beat)

	# 고개와 꼬리
	_look = _look.lerp(_look_target, 1.0 - exp(-delta * 7.0))
	_talk = maxf(_talk - delta, 0.0)
	var nod := sin(_time * 9.0) * 0.045 if _talk > 0.0 else 0.0
	var turned := Vector3(_look.y + nod + sin(_time * 0.9) * 0.015 * calm, _look.x + sin(_time * 0.6 + _seed) * 0.05 * calm, sin(_time * 0.75 + _seed) * 0.03 * calm)
	if _whole:
		# 머리가 따로 없는 이웃은 온몸으로 돌아본다. 얼굴만 돌리면 얇은 몸 뒤로 눈이 비친다.
		_body.rotation.x += clampf(turned.x, -0.3, 0.3)
		_body.rotation.y = clampf(turned.y, -0.7, 0.7)
		_body.rotation.z += turned.z
	else:
		_head.rotation = turned
	if _tail != null:
		if rig.get("tail", "") == "wag":
			_tail.rotation.y = sin(_time * (13.0 if _cheer > 0.0 or walking > 0.1 else 6.5)) * 0.35 * calm
		else:
			_tail.rotation = Vector3(sin(_time * 1.3) * 0.08, sin(_time * 1.9) * 0.28, 0) * calm
	if _talk > 0.0 and _mouth != null:
		_mouth.scale.y = _mouth.scale.x * (0.75 + absf(sin(_time * 13.0)) * 0.5)
	elif _mouth != null:
		_mouth.scale.y = _mouth.scale.x

	# 눈 깜빡임
	if _blink > 0.0:
		_blink -= delta
	elif lively:
		_next_blink -= delta
		if _next_blink <= 0.0:
			_blink = BLINK_SECONDS
			_next_blink = 2.2 + fmod(_time * 7.3 + _seed, 2.6)
	var open := 1.0 - 0.9 * sin(clampf(_blink / BLINK_SECONDS, 0.0, 1.0) * PI)
	for eye: Node3D in _eyes:
		var size: float = eye.get_meta("size") * _eye_grow
		eye.scale = Vector3(size, size * (1.0 if eye.get_meta("shut") else open), size)

	if not _feel.is_empty():
		_feel_left -= delta
		if _feel_left <= 0.0:
			relax()
	_move_to_beat(delta)
	if _away > 0.0:
		_all.transform = Transform3D(Basis(Vector3.UP, PI * _away) * _all.basis, _all.position)
	if not _mark.is_empty() or not _marks.is_empty():
		_run_marks(delta, _body.position.y - hip.y + _all.position.y)


## 날개 달린 이웃(백조, 날개콩)의 팔은 걸을 때 흔들지 않고 퍼덕인다.
func _wing_goal(sign_: float, walking: float) -> Vector3:
	if not lively:
		return Vector3.ZERO
	if _cheer > 0.0 or (_wave > 0.0 and sign_ > 0.0):
		return Vector3(0, 0, sign_ * (0.55 + sin(_time * 17.0) * 0.5))
	if flying > 0.0:
		return Vector3(0, 0, sign_ * (0.12 + sin(_time * 12.0) * 0.62) * flying)
	var flutter := sin(_time * 11.0) * 0.28 * minf(walking, 1.0)
	# 서 있을 때는 이따금 한 번씩 파르르
	var rest := pow(maxf(sin(_time * 0.9 + _seed), 0.0), 12.0) * sin(_time * 24.0) * 0.22
	return Vector3(0, 0, sign_ * (flutter + rest + 0.05))
