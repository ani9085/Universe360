extends RefCounted
## 가구에 입히는 칠. [잉크, 포장지]. 셋째 칸이 있으면 스스로 빛난다. 잉크만 있으면 점토 재질에 꼭짓점 색으로, 포장지가 있으면 무늬 그림을 세 쪽에서 비춰 입힌다.

const Goods := preload("res://src/content/goods.gd")
const Papers := preload("res://src/content/papers.gd")
const Clay := preload("res://scenes/common/clay.gd")

const GLOW := [-1, 0]               ## 불빛
const GLASS := [-2, 0]              ## 유리
const REPEAT := 1.6                 ## 포장지 한 장의 크기

static var _made: Dictionary = {}
static var _prints: Dictionary = {}
static var _masks: Dictionary = {}


## 함께 묶어 그릴 수 있는 칠끼리 같은 글쇠를 쓴다
static func key_of(skin: Array) -> String:
	if skin == GLASS:
		return "glass"
	if int(skin[0]) < 0 or skin.size() > 2:
		return "glow"
	if int(skin[1]) > 0 and not Goods.is_stuff(skin[0]):
		return "paper|%d|%d" % [skin[0], skin[1]]
	return Goods.surface_of(skin[0])


static func vertex_ink(skin: Array) -> Color:
	if skin == GLASS:
		return Color("#dff1fa")
	if int(skin[0]) < 0:
		return Color("#ffdf9a")
	if skin.size() > 2:                       # 속에서 불이 비치는 것
		return Goods.ink(skin[0]).lerp(Color("#fff3cf"), 0.45)
	return Color.WHITE if int(skin[1]) > 0 and not Goods.is_stuff(skin[0]) else Goods.ink(skin[0])


static func material(key: String) -> Material:
	if not key.begins_with("paper"):
		return Clay.material(key)
	if not _made.has(key):
		var parts := key.split("|")
		_made[key] = papered(int(parts[1]), int(parts[2]), REPEAT)
	return _made[key]


## 포장지를 바른 재질. repeat 은 무늬 한 장이 차지하는 크기
static func papered(ink: int, paper: int, repeat: float) -> StandardMaterial3D:
	var made := StandardMaterial3D.new()
	made.albedo_texture = picture(ink, paper)
	made.uv1_triplanar = true
	made.uv1_triplanar_sharpness = 6.0
	made.uv1_scale = Vector3.ONE / repeat
	made.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	made.roughness = 0.82
	made.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	made.rim_enabled = true
	made.rim = 0.18
	made.rim_tint = 0.6
	return made


## 무늬 틀(빨강 = 둘째 색, 초록 = 셋째 색)에 잉크를 부은 그림
static func picture(ink: int, paper: int) -> ImageTexture:
	var key := "%d|%d" % [ink, paper]
	if _prints.has(key):
		return _prints[key]
	var mask: Image = (load(Papers.path(paper)) as Texture2D).get_image()
	if mask.is_compressed():
		mask.decompress()
	mask.convert(Image.FORMAT_RGB8)
	var base := Goods.ink(ink)
	var inks: Array = Papers.inks(paper, base)
	var words := mask.get_data()
	var r0 := base.r * 255.0
	var g0 := base.g * 255.0
	var b0 := base.b * 255.0
	var one: Color = inks[0]
	var two: Color = inks[1]
	var known: Dictionary = {}               # 같은 칸이 많아 한 번 섞은 색은 외워 둔다
	for at: int in range(0, words.size(), 3):
		var mix := words[at] << 8 | words[at + 1]
		if mix == 0:
			words[at] = int(r0)
			words[at + 1] = int(g0)
			words[at + 2] = int(b0)
			continue
		if not known.has(mix):
			var a := (mix >> 8) / 255.0
			var b := (mix & 255) / 255.0
			var here := base.lerp(one, a).lerp(two, b)
			known[mix] = [int(here.r * 255.0), int(here.g * 255.0), int(here.b * 255.0)]
		var here: Array = known[mix]
		words[at] = here[0]
		words[at + 1] = here[1]
		words[at + 2] = here[2]
	var image := Image.create_from_data(mask.get_width(), mask.get_height(), false, Image.FORMAT_RGB8, words)
	image.generate_mipmaps()
	_prints[key] = ImageTexture.create_from_image(image)
	return _prints[key]


## 고르는 칸에 얹는 작은 그림. 큰 그림을 다 붓지 않고 줄여서 붓는다
static func swatch(ink: int, paper: int) -> ImageTexture:
	const SIDE := 72
	var key := "s%d|%d" % [ink, paper]
	if _prints.has(key):
		return _prints[key]
	if not _masks.has(paper):
		var mask: Image = (load(Papers.path(paper)) as Texture2D).get_image()
		if mask.is_compressed():
			mask.decompress()
		mask.convert(Image.FORMAT_RGB8)
		mask.resize(SIDE, SIDE, Image.INTERPOLATE_LANCZOS)
		_masks[paper] = mask
	var small: Image = _masks[paper]
	var base := Goods.ink(ink)
	var inks: Array = Papers.inks(paper, base)
	var image := Image.create_empty(SIDE, SIDE, false, Image.FORMAT_RGB8)
	for y: int in range(SIDE):
		for x: int in range(SIDE):
			var here := small.get_pixel(x, y)
			image.set_pixel(x, y, base.lerp(inks[0], here.r).lerp(inks[1], here.g))
	_prints[key] = ImageTexture.create_from_image(image)
	return _prints[key]
