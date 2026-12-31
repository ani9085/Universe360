extends RefCounted
## 방에 놓는 가구와 오브제의 종류. 모양은 부분마다 고르고, 부분마다 칠(잉크)과 포장지를 따로 입힌다. 빚는 법은 scenes/inside/goods_maker.gd.
## 만든 것(도안) 하나:
##   가구  {"id", "kind", "size": 0~2, "parts": [모양의 번호 셋], "skins": [[잉크, 포장지] 셋]}
##   조각  {"id", "kind": "own", "size", "parts": [벽에 거는가], "skins": [], "bits": [[모양, x, y, z, 돌림, 눕힘, 크기, 잉크, 포장지], …]}
## 목록의 차례가 곧 번호다(엽서에 번호로 담긴다). 차례를 바꾸거나 빼지 않고, 더할 때는 맨 뒤에 붙인다.

const Say := preload("res://src/core/say.gd")

const PAINTS: Array = ["#f3e8d3", "#fbf7ec", "#e6d2a8", "#f3d98b", "#e0ac3f", "#e8913c", "#ee8a72", "#c8402f",
		"#f2b6bf", "#d9718f", "#7a4f86", "#b9a5dc", "#9cc8e6", "#3a6ea8", "#2c3a55", "#3f8f93",
		"#a5d6c1", "#b9cc6a", "#6f9f57", "#3f6b4f", "#d9ab78", "#b57f4e", "#5b3b2c", "#9aa6b2"]
## 땅에서 판 재료로 하는 특별한 칠. 잉크 번호는 PAINTS 다음부터. 도안 하나에 쓴 가짓수만큼 재료가 든다
const STUFF: Array = ["clay", "sand", "ice", "quartz", "iron", "obsidian", "olivine"]
const STUFF_INKS: Array = ["#b9643f", "#d8b98a", "#cfeaf6", "#f4dff0", "#8a929c", "#26232d", "#8fae4a"]
const STUFF_LOOKS: Array = ["", "", "ice", "ice", "gloss", "gloss", "gloss"]

const SIZES: Array = [0.8, 1.0, 1.25]
const SIZE_NAMES: Array = ["조그맣게", "중간으로", "커다랗게"]
const TURNS := 8                      ## 한 바퀴를 나눈 걸음(45도씩)
const STEP := 0.25                    ## 방의 자리 한 칸

## on 놓는 곳(floor 바닥, rug 바닥에 깔기, wall 벽, hang 천장), base [폭, 깊이, 높이](보통 크기), top 위에 물건을 올릴 수 있는 높이(0 이면 못 올린다),
## small 다른 가구 위에도 올릴 수 있는가, seat 앉는 높이, bed 누울 수 있는가, light 불빛의 높이, parts [[부분의 이름, 모양들], …], skins 처음의 칠
const GOODS := {
	"chair": {"name": "의자", "on": "floor", "base": [1.3, 1.3, 2.0], "seat": 0.80, "parts": [["등받이", ["none", "round", "square", "slats", "heart", "star", "ears", "shell"]], ["앉는 자리", ["square", "round", "cushion", "flower"]], ["다리", ["four", "post", "rocker", "box"]]], "skins": [[7, 0], [3, 0], [20, 0]], "first": [1, 2, 0]},
	"sofa": {"name": "소파", "on": "floor", "base": [2.9, 1.5, 1.7], "seat": 0.80, "parts": [["등받이", ["low", "high", "shell", "cloud", "ears"]], ["팔걸이", ["round", "square", "none", "roll"]], ["받침", ["feet", "box", "sled"]]], "skins": [[13, 0], [13, 0], [20, 0]], "first": [1, 0, 0]},
	"table": {"name": "탁자", "on": "floor", "base": [2.4, 1.7, 1.12], "top": 1.12, "parts": [["상판", ["square", "round", "flower", "cloud", "star"]], ["다리", ["four", "post", "panels", "stump"]], ["덧댄 것", ["none", "cloth", "drawer", "shelf"]]], "skins": [[20, 0], [20, 0], [0, 0]], "first": [0, 0, 0]},
	"bed": {"name": "침대", "on": "floor", "base": [2.2, 3.45, 2.05], "seat": 0.90, "bed": true, "parts": [["머리판", ["none", "round", "square", "heart", "star", "ears", "moon"]], ["이불", ["flat", "fold", "puffy"]], ["받침", ["legs", "box", "boat", "cloud"]]], "skins": [[20, 0], [12, 0], [20, 0]], "first": [1, 1, 0]},
	"shelf": {"name": "책장", "on": "floor", "base": [2.2, 0.85, 3.1], "top": 0.0, "parts": [["틀", ["square", "arch", "stairs", "house"]], ["꽂아 둔 것", ["books", "jars", "toys", "none"]], ["다리", ["legs", "box", "wheels"]]], "skins": [[20, 0], [7, 0], [21, 0]], "first": [0, 0, 1]},
	"drawers": {"name": "서랍장", "on": "floor", "base": [1.9, 1.25, 1.6], "top": 1.6, "parts": [["몸통", ["two", "three", "chest", "post"]], ["손잡이", ["ball", "star", "heart", "ring"]], ["다리", ["legs", "box", "feet"]]], "skins": [[16, 0], [4, 0], [20, 0]], "first": [1, 0, 0]},
	"lamp": {"name": "등", "on": "floor", "base": [0.95, 0.95, 2.9], "small": true, "light": 2.4, "parts": [["갓", ["cone", "ball", "tulip", "star", "moon", "paper"]], ["기둥", ["straight", "bent", "beads", "short"]], ["받침", ["disc", "three", "box"]]], "skins": [[3, 0], [20, 0], [20, 0]], "first": [0, 0, 0]},
	"rug": {"name": "깔개", "on": "rug", "base": [3.6, 2.6, 0.06], "parts": [["모양", ["square", "round", "star", "flower", "heart", "cloud"]], ["테두리", ["none", "border", "fringe"]], ["가운데", ["none", "dot", "ring", "star"]]], "skins": [[6, 0], [0, 0], [0, 0]], "first": [1, 1, 2]},
	"plant": {"name": "화분", "on": "floor", "base": [1.0, 1.0, 1.9], "small": true, "parts": [["식물", ["cactus", "round", "long", "flower", "tree", "mushroom"]], ["화분", ["round", "square", "wavy", "feet"]], ["덧댄 것", ["none", "stones", "ribbon"]]], "skins": [[18, 0], [6, 0], [0, 0]], "first": [2, 0, 0]},
	"stove": {"name": "난로", "on": "floor", "base": [1.6, 1.3, 1.8], "top": 0.0, "light": 0.9, "parts": [["몸통", ["round", "square", "pot"]], ["굴뚝", ["straight", "bent", "none"]], ["다리", ["legs", "box"]]], "skins": [[14, 0], [23, 0], [23, 0]], "first": [0, 0, 0]},
	"cushion": {"name": "방석", "on": "floor", "base": [1.0, 1.0, 0.34], "small": true, "seat": 0.30, "parts": [["모양", ["round", "square", "heart", "star", "flower"]], ["꾸밈", ["none", "button", "tassel"]]], "skins": [[8, 0], [3, 0]], "first": [0, 1]},
	"tank": {"name": "어항", "on": "floor", "base": [1.3, 1.0, 1.9], "small": true, "parts": [["그릇", ["round", "square", "dome"]], ["담긴 것", ["fish", "jelly", "house", "planet"]], ["받침", ["none", "stand", "box"]]], "skins": [[12, 0], [5, 0], [20, 0]], "first": [0, 0, 0]},
	"small": {"name": "작은 물건", "on": "floor", "base": [0.7, 0.7, 0.7], "small": true, "parts": [["무엇", ["cup", "teapot", "books", "cake", "candle", "basket", "globe", "clock"]], ["밑에 깔 것", ["none", "saucer", "cloth"]]], "skins": [[7, 0], [1, 0]], "first": [0, 1]},
	"frame": {"name": "액자", "on": "wall", "base": [1.5, 0.16, 1.3], "parts": [["틀", ["square", "round", "heart", "star", "cloud", "stamp"]], ["그림", ["saturn", "hills", "letter", "rocket", "flower", "moon"]]], "skins": [[20, 0], [12, 0]], "first": [0, 0]},
	"ledge": {"name": "벽 선반", "on": "wall", "base": [2.0, 0.6, 1.0], "parts": [["판", ["flat", "cloud", "round"]], ["올려 둔 것", ["books", "plants", "jars", "none"]], ["받침대", ["triangle", "round", "rope"]]], "skins": [[20, 0], [16, 0], [21, 0]], "first": [0, 1, 0]},
	"clock": {"name": "벽시계", "on": "wall", "base": [1.1, 0.24, 1.2], "parts": [["얼굴", ["round", "square", "star", "house", "flower"]], ["바늘", ["plain", "arrow", "rocket"]], ["밑에 단 것", ["none", "swing", "bells"]]], "skins": [[13, 0], [1, 0], [4, 0]], "first": [0, 0, 1]},
	"window": {"name": "창문", "on": "wall", "base": [2.3, 0.2, 2.1], "parts": [["모양", ["square", "round", "arch", "heart", "star"]], ["창살", ["cross", "none", "slats"]], ["꾸밈", ["none", "flowers", "curtain"]]], "skins": [[1, 0], [1, 0], [7, 0]], "first": [0, 0, 2]},
	"mobile": {"name": "모빌", "on": "hang", "base": [1.8, 1.8, 1.6], "parts": [["매단 것", ["stars", "planets", "letters", "clouds", "hearts"]], ["테", ["ring", "cross", "cloud"]]], "skins": [[4, 0], [20, 0]], "first": [1, 0]},
}
const OWN := "own"

## 조각 쌓기에 쓰는 조각. 한 칸은 0.25. 크기는 [폭, 높이, 깊이](보통 크기, 칸)
const BITS: Array = ["block", "board", "stick", "ball", "bowl", "drum", "cone", "ring", "star", "heart", "flower", "roof", "arch", "leaf", "moon", "cloud"]
const BIT_SIZES := {"block": [4, 4, 4], "board": [6, 1, 4], "stick": [1, 6, 1], "ball": [4, 4, 4], "bowl": [4, 2, 4], "drum": [4, 3, 4], "cone": [4, 5, 4], "ring": [4, 1, 4],
		"star": [4, 4, 1], "heart": [4, 4, 1], "flower": [4, 4, 1], "roof": [6, 3, 4], "arch": [6, 4, 2], "leaf": [2, 4, 1], "moon": [4, 4, 1], "cloud": [6, 3, 2]}
const GROWS: Array = [0.5, 1.0, 1.5]
const PLOT := 7                      ## 조각을 놓는 판의 반 폭(칸). 가운데가 0
const PLOT_HIGH := 14
const BITS_MOST := 24
const KIND_LIST: Array = ["own", "chair", "sofa", "table", "bed", "shelf", "drawers", "lamp", "rug", "plant", "stove", "cushion", "tank", "small", "frame", "ledge", "clock", "window", "mobile"]


static func has(kind: Variant) -> bool:
	return kind is String and (GOODS.has(kind) or kind == OWN)


static func of(kind: String) -> Dictionary:
	return GOODS[kind]


static func name_of(kind: String) -> String:
	return Say.t("조각 작품") if kind == OWN else Say.t(GOODS[kind]["name"])


static func inks() -> int:
	return PAINTS.size() + STUFF.size()


static func is_stuff(ink_: Variant) -> bool:
	return int(ink_) >= PAINTS.size()


static func stuff_of(ink_: int) -> String:
	return STUFF[ink_ - PAINTS.size()] if is_stuff(ink_) else ""


static func ink(number: int) -> Color:
	return Color(str(PAINTS[number] if number < PAINTS.size() else STUFF_INKS[number - PAINTS.size()]))


## 칠의 재질(clay.gd 의 이름)
static func surface_of(number: int) -> String:
	return "" if not is_stuff(number) else str(STUFF_LOOKS[number - PAINTS.size()])


# ── 도안 ──

## 고르기 시작할 때의 모양
static func fresh(kind: String) -> Dictionary:
	if kind == OWN:
		return {"kind": OWN, "size": 1, "parts": [0], "skins": [], "bits": []}
	return {"kind": kind, "size": 1, "parts": GOODS[kind]["first"].duplicate(), "skins": GOODS[kind]["skins"].duplicate(true)}


## 도안이 제대로 생겼는가. papers 는 포장지의 가짓수
static func sound(design: Variant, papers: int) -> bool:
	if not design is Dictionary or not has(design.get("kind")) or not _in(design.get("size"), SIZES.size()) or not design.get("parts") is Array or not design.get("skins") is Array:
		return false
	if design["kind"] == OWN:
		return design["parts"].size() == 1 and _in(design["parts"][0], 2) and design["skins"].is_empty() and design.get("bits") is Array and design["bits"].size() >= 1 \
				and design["bits"].size() <= BITS_MOST and design["bits"].all(func(bit: Variant) -> bool: return bit_sound(bit, papers))
	var parts: Array = GOODS[design["kind"]]["parts"]
	if design["parts"].size() != parts.size() or design["skins"].size() != parts.size():
		return false
	for index: int in range(parts.size()):
		if not _in(design["parts"][index], parts[index][1].size()) or not skin_sound(design["skins"][index], papers):
			return false
	return true


static func skin_sound(skin: Variant, papers: int) -> bool:
	return skin is Array and skin.size() == 2 and _in(skin[0], inks()) and _in(skin[1], papers)


static func bit_sound(bit: Variant, papers: int) -> bool:
	if not bit is Array or bit.size() != 9 or not bit.all(func(value: Variant) -> bool: return typeof(value) == TYPE_INT):
		return false
	return _in(bit[0], BITS.size()) and absi(bit[1]) <= PLOT and _in(bit[2], PLOT_HIGH + 1) and absi(bit[3]) <= PLOT and _in(bit[4], TURNS) and _in(bit[5], 3) and _in(bit[6], GROWS.size()) \
			and _in(bit[7], inks()) and _in(bit[8], papers)


static func _in(value: Variant, count: int) -> bool:
	return typeof(value) == TYPE_INT and value >= 0 and value < count


## 번호(id)를 뺀, 모양만의 이름. 같은 모양은 한 번만 빚는다
static func key_of(design: Dictionary) -> String:
	return "%s|%s|%s|%s|%s" % [design["kind"], design["size"], design["parts"], design["skins"], design.get("bits", [])]


## 이 도안에 드는 재료 {재료: 수}. 특별한 칠을 쓴 가짓수마다 하나씩
static func cost(design: Dictionary) -> Dictionary:
	var out := {}
	var used: Array = design["skins"].map(func(skin: Array) -> int: return skin[0]) + design.get("bits", []).map(func(bit: Array) -> int: return bit[7])
	for number: int in used:
		if is_stuff(number):
			out[stuff_of(number)] = 1
	return out


# ── 크기 ──

static func scale_of(design: Dictionary) -> float:
	return SIZES[int(design["size"])]


## 놓는 곳: floor, rug, wall, hang
static func place_of(design: Dictionary) -> String:
	if design["kind"] == OWN:
		return "wall" if design["parts"][0] == 1 else "floor"
	return GOODS[design["kind"]]["on"]


## 차지하는 크기 [폭, 깊이, 높이]
static func room_of(design: Dictionary) -> Vector3:
	var grow := scale_of(design)
	if design["kind"] == OWN:
		var frame := bounds(design["bits"])
		return Vector3(frame.size.x, frame.size.z, frame.end.y) * grow
	var base: Array = GOODS[design["kind"]]["base"]
	var size := Vector3(base[0], base[1], base[2])
	match str(design["kind"]) + ":" + str(option(design, 0)):
		"table:round", "table:flower", "table:star":
			size.x = size.y
		"rug:round", "rug:star", "rug:flower", "rug:heart":
			size.x = size.y
		"lamp:cone", "lamp:ball", "lamp:tulip", "lamp:star", "lamp:moon", "lamp:paper":
			if option(design, 1) == "short":
				size.z = 1.5
		"plant:cactus", "plant:round", "plant:flower", "plant:mushroom":
			size.z = 1.5
		"tank:round", "tank:dome", "tank:square":
			if option(design, 2) == "none":
				size.z = 1.0
	return size * grow


## 물건을 올려놓을 수 있는 판 [높이, 반 폭, 반 깊이]. 없으면 빈 배열
static func top_of(design: Dictionary) -> Array:
	var grow := scale_of(design)
	if design["kind"] == OWN:
		if place_of(design) != "floor":
			return []
		var best: Array = []
		for bit: Array in design["bits"]:
			var box := bit_box(bit)
			if BITS[bit[0]] in ["block", "board", "drum"] and bit[5] == 0 and (best.is_empty() or box.end.y > best[0]):
				best = [box.end.y, box.size.x * 0.5, box.size.z * 0.5, box.get_center()]
		if best.is_empty() or best[0] < bounds(design["bits"]).end.y - 0.01 or minf(best[1], best[2]) < 0.45:
			return []
		var middle: Vector3 = best[3] - bounds(design["bits"]).get_center()
		return [best[0] * grow, (best[1] - absf(middle.x)) * grow, (best[2] - absf(middle.z)) * grow] if absf(middle.x) < 0.3 and absf(middle.z) < 0.3 else []
	var high := float(GOODS[design["kind"]].get("top", 0.0))
	if high <= 0.0 or (design["kind"] == "drawers" and option(design, 0) == "chest"):
		return []
	var size := room_of(design)
	var inset := 0.72 if design["kind"] == "table" and option(design, 0) in ["round", "flower", "star"] else 0.94
	return [high * grow, size.x * 0.5 * inset, size.y * 0.5 * inset]


static func is_small(design: Dictionary) -> bool:
	if design["kind"] == OWN:
		var size := room_of(design)
		return place_of(design) == "floor" and maxf(size.x, size.y) <= 1.55
	return GOODS[design["kind"]].get("small", false)


## 앉는 높이. 못 앉으면 0
static func seat_of(design: Dictionary) -> float:
	return 0.0 if design["kind"] == OWN else float(GOODS[design["kind"]].get("seat", 0.0)) * scale_of(design)


## 둘이 나란히 앉을 만큼 넓은 의자인가
static func for_two(design: Dictionary) -> bool:
	return seat_of(design) > 0.0 and not is_bed(design) and room_of(design).x >= 2.1


static func is_bed(design: Dictionary) -> bool:
	return design["kind"] != OWN and GOODS[design["kind"]].get("bed", false)


## 불빛이 나는 높이. 없으면 0
static func light_of(design: Dictionary) -> float:
	if design["kind"] == OWN:
		return 0.0
	return float(GOODS[design["kind"]].get("light", 0.0)) * scale_of(design) * (0.5 if design["kind"] == "lamp" and option(design, 1) == "short" else 1.0)


## 고른 모양의 이름(그림에만 쓰는 영어 이름)
static func option(design: Dictionary, part: int) -> String:
	return GOODS[design["kind"]]["parts"][part][1][design["parts"][part]]


# ── 조각 ──

## 조각 하나가 차지하는 상자. 자리(x, z)는 가운데, y 는 밑면
static func bit_box(bit: Array) -> AABB:
	var base: Array = BIT_SIZES[BITS[bit[0]]]
	var size := Vector3(base[0], base[1], base[2]) * float(GROWS[bit[6]]) * STEP
	match int(bit[5]):
		1: size = Vector3(size.x, size.z, size.y)            # 앞으로 눕힘
		2: size = Vector3(size.y, size.x, size.z)            # 옆으로 눕힘
	var turn := PI * 0.25 * int(bit[4])
	var wide := Vector3(absf(cos(turn)) * size.x + absf(sin(turn)) * size.z, size.y, absf(sin(turn)) * size.x + absf(cos(turn)) * size.z)
	return AABB(Vector3(bit[1] * STEP - wide.x * 0.5, bit[2] * STEP, bit[3] * STEP - wide.z * 0.5), wide)


static func bounds(bits: Array) -> AABB:
	if bits.is_empty():
		return AABB(Vector3(-0.5, 0, -0.5), Vector3.ONE)
	var out := bit_box(bits[0])
	for bit: Array in bits:
		out = out.merge(bit_box(bit))
	return out
