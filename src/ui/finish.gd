extends RefCounted
## 3D 화면을 얼마나 곱게 그릴지. 글자와 종이는 어느 단계에서나 화면의 점 그대로 또렷하게 그린다.
## 컴퓨터에는 두 단계(보통, 가볍게)뿐이고 사람이 고른다. 휴대폰과 태블릿은 기기마다 힘이 크게 달라서,
## 가운데에서 시작해 pace.gd 가 화면이 넘어가는 빠르기를 보고 스스로 맞는 단계를 찾는다.

const Args := preload("res://src/dev/args.gd")

## soft: 그림자 가장자리. 가벼운 단계에서 '조금만 흐리게'(SOFT_VERY_LOW)를 쓰면 땅에 점무늬가 끼어서, 흐리지 않는 쪽을 쓴다. 그편이 더 가볍고 깨끗하다.
const DESK := [
	{"scale": 1.0, "msaa": Viewport.MSAA_4X, "atlas": 4096, "soft": RenderingServer.SHADOW_QUALITY_SOFT_LOW, "lod": 1.0, "glow": true, "shade": 1.0, "splits": true},
	{"scale": 0.7, "msaa": Viewport.MSAA_2X, "atlas": 2048, "soft": RenderingServer.SHADOW_QUALITY_HARD, "lod": 1.6, "glow": true, "shade": 1.0, "splits": true},
]
## dots: 3D 화면에 찍는 점의 수. 휴대폰은 화면의 점이 아주 촘촘해서(1mm에 16개쯤) 다 찍지 않아도 눈에 띄지 않는다.
## shade: 그림자를 그리는 거리의 곱. 행성이 작아 지평선이 가까우므로(눈높이에서 45m쯤) 멀리까지 그릴 까닭이 없다. 그림자는 눈에 보이는 것보다 삼각형을 두 배 넘게 쓴다.
## splits: 가까운 곳과 먼 곳의 그림자를 따로 그리는가. 거리가 짧으면 한 번에 그려도 곱기가 같고 그리는 일은 절반이다.
const HAND := [
	{"dots": 2.2e6, "msaa": Viewport.MSAA_4X, "atlas": 2048, "soft": RenderingServer.SHADOW_QUALITY_SOFT_LOW, "lod": 1.0, "glow": true, "shade": 0.6, "splits": true},
	{"dots": 1.4e6, "msaa": Viewport.MSAA_4X, "atlas": 2048, "soft": RenderingServer.SHADOW_QUALITY_HARD, "lod": 1.6, "glow": true, "shade": 0.36, "splits": false},
	{"dots": 0.9e6, "msaa": Viewport.MSAA_2X, "atlas": 1024, "soft": RenderingServer.SHADOW_QUALITY_HARD, "lod": 2.4, "glow": false, "shade": 0.28, "splits": false},
	{"dots": 0.55e6, "msaa": Viewport.MSAA_2X, "atlas": 1024, "soft": RenderingServer.SHADOW_QUALITY_HARD, "lod": 3.2, "glow": false, "shade": 0.22, "splits": false},
]
const START := 1                   ## 처음 켠 휴대폰이 시작하는 단계
const LIGHT := 2                   ## '가볍게 그리기'를 켜면 적어도 이 단계

static var step := 0
static var _hand := -1             ## 1: 휴대폰·태블릿, 0: 컴퓨터
static var _look: Dictionary = DESK[0]


## 휴대폰과 태블릿인가. 컴퓨터에서는 --step=<단계> 로 그 단계를 흉내 낸다. --step=-1 이면 스스로 찾게 둔다.
static func handheld() -> bool:
	if _hand < 0:
		_hand = 1 if OS.has_feature("mobile") else 0
		for word: String in Args.list():
			if word.begins_with("--step="):
				_hand = 1
	return _hand == 1


## 검사할 때 못 박아 둔 단계. 없으면 -1
static func pinned() -> int:
	for word: String in Args.list():
		if word.begins_with("--step="):
			return int(word.trim_prefix("--step="))
	return -1


static func use(light: bool, found: int) -> void:
	if handheld():
		step = pinned() if pinned() >= 0 else clampi(maxi(found, LIGHT) if light else found, 0, HAND.size() - 1)
		_look = HAND[step]
	else:
		step = 1 if light else 0
		_look = DESK[step]
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return
	var root := tree.root
	# 또렷하게 늘리는 방식(FSR)은 큰 그리기 방식에서만 된다. 휴대폰 방식에서는 부드럽게 늘린다
	var sharp: bool = sharpness() < 1.0 and RenderingServer.get_current_rendering_method() == "forward_plus"
	root.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if sharp else Viewport.SCALING_3D_MODE_BILINEAR
	root.scaling_3d_scale = sharpness()
	root.msaa_3d = _look["msaa"]
	root.mesh_lod_threshold = _look["lod"]
	RenderingServer.directional_shadow_atlas_set_size(_look["atlas"], true)
	RenderingServer.directional_soft_shadow_filter_set_quality(_look["soft"])
	for sun: DirectionalLight3D in tree.get_nodes_in_group("suns"):
		shade(sun, sun.get_meta("far"))
	var air := root.world_3d.environment if root.world_3d != null else null
	if air != null and air.has_meta("glows"):
		air.glow_enabled = _look["glow"]


## 3D 화면의 배율. 화면마다 배율을 만질 때는 이 값에서 시작한다.
static func sharpness() -> float:
	if _look.has("scale"):
		return _look["scale"]
	var root := (Engine.get_main_loop() as SceneTree).root
	return clampf(sqrt(float(_look["dots"]) / maxf(float(root.size.x) * root.size.y, 1.0)), 0.35, 1.0)


## 빛 번짐이 있는 하늘에 붙인다. 가벼운 단계에서는 번지지 않는다.
static func glow(air: Environment) -> void:
	air.glow_enabled = _look["glow"]
	air.set_meta("glows", true)


## 해 그림자. far: 컴퓨터에서 곱게 그릴 때 그림자가 드리우는 거리(m)
static func shade(sun: DirectionalLight3D, far: float) -> void:
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if _look["splits"] else DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = far * float(_look["shade"])
	sun.set_meta("far", far)
	sun.add_to_group("suns")
