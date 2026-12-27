extends RefCounted
## 손가락으로 노는 기기(휴대폰, 태블릿)인지, 화면이 손바닥만 한지 알려 준다. 게임이 켜질 때 한 번 정한다.
## 컴퓨터에서도 --touch=phone, --touch=pad 로 켜 볼 수 있다.

const Say := preload("res://src/core/say.gd")
const FingerWords := preload("res://src/content/finger_words.gd")
const Args := preload("res://src/dev/args.gd")

const BASE := Vector2(1920, 1080)
const ZOOM := 1.25             ## 옆으로 긴 화면에서 전체를 키우는 한도
const PRETEND := {"phone": 12.8, "pad": 8.1}      ## 컴퓨터에서 흉내 낼 때의 화면 점 수(1mm에)
const PAPER := 9.0             ## 종이에 적힌 작은 글은 이름표보다 조금 더 키운다
const COMFY := 9.5             ## 1mm에 화면 점이 이보다 많으면(화면이 작으면) 이름표와 종이를 그만큼 키운다

static var on := false         ## 손가락으로 노는 기기인가
static var pad := false        ## 지금 게임패드를 쓰고 있는가. 그동안 화면의 단추를 치운다
static var bells := false      ## 지금 놀이가 화면에 종 단추를 놓았는가. 아니면 화면 아무 데나 누른다
static var dots := 8.1         ## 1mm에 들어가는 화면 점(캔버스 좌표)
static var grow := 1.0         ## 이름표를 키우는 곱. 태블릿 1.0, 휴대폰 1.3
static var side := 0.0         ## 카메라 구멍과 둥근 모서리가 가리는 양옆의 폭. 돌려 쥐어도 되게 두 쪽을 같게 비운다

## 화면 크기가 바뀌면(돌려 쥐기, 접는 휴대폰 펴기, 창 나누기) 크기를 다시 맞출 것들의 무리. 저마다 refit() 이 있다.
const FITS := "fits_the_hand"

static var _pretend := ""


static func setup(window: Window) -> void:
	for word: String in Args.list():
		if word.begins_with("--touch="):
			_pretend = word.get_slice("=", 1)
	on = OS.has_feature("mobile") or not _pretend.is_empty()
	if on:
		Say.swaps = FingerWords.SWAP
		fit(window)
		window.size_changed.connect(fit.bind(window))


## 휴대폰은 화면이 옆으로 길다. 남는 폭만큼 전체를 키우면 컴퓨터와 같은 폭에 글자가 더 커진다.
static func fit(window: Window) -> void:
	var real := Vector2(window.size)
	if real.x < 1.0 or real.y < 1.0:
		return
	var before := [dots, grow, side]
	window.content_scale_factor = clampf(real.x / real.y * BASE.y / BASE.x, 1.0, ZOOM)
	var each := minf(real.x / BASE.x, real.y / BASE.y) * window.content_scale_factor
	dots = PRETEND.get(_pretend, DisplayServer.screen_get_dpi() / 25.4 / each)
	dots = clampf(dots, 7.0, 14.0)
	grow = clampf(dots / COMFY, 1.0, 1.3)
	window.oversampling_override = each * grow          # 키운 글자가 뿌옇지 않게 그만큼 촘촘히 찍는다
	var safe := DisplayServer.get_display_safe_area()
	if OS.has_feature("mobile") and safe.has_area():
		side = maxf(safe.position.x, real.x - safe.end.x) / each
	if before != [dots, grow, side] and window.is_inside_tree():
		window.get_tree().call_group_flags(SceneTree.GROUP_CALL_DEFERRED, FITS, "refit")


## 컴퓨터에서 흉내 내는 동안 접거나 편다. kind: phone | pad
static func fold(window: Window, kind: String) -> void:
	_pretend = kind
	fit(window)


## 사진을 찍을 때 글자판이 올라온 척하는 키(화면 높이의 몇 배). 놀이에서는 늘 0
static var played_keys := 0.0


## 화면 글자판이 있는 기기인가
static func types() -> bool:
	return played_keys > 0.0 or DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD)


## 올라와 있는 화면 글자판의 키(캔버스 좌표)
static func keyboard() -> float:
	var tall := DisplayServer.window_get_size().y
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	if played_keys > 0.0:
		return played_keys * root.get_visible_rect().size.y
	return DisplayServer.virtual_keyboard_get_height() * root.get_visible_rect().size.y / maxf(tall, 1.0)


## 화면의 단추를 보일 때인가
static func fingers() -> bool:
	return on and not pad


## 손끝에 맞춘 길이. mm 를 화면 점으로
static func mm(length: float) -> float:
	return length * dots


