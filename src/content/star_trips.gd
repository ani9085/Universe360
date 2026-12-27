extends RefCounted
## 별자리 편지 길의 자료: 별자리마다 들르는 차례, 별 하나를 소개하는 말, 우표 그림.
## 별의 자리와 빛깔은 관측값(data/cosmos/cosmos.json)이고, 들르는 차례는 여기서 정한다. 화면은 모른다.

const Say := preload("res://src/core/say.gd")
const Cosmos := preload("res://src/catalog/cosmos.gd")
const Shapes := preload("res://src/content/sky_shapes.gd")
const SUN_ABSOLUTE := 4.83
const LY_PER_10PC := 32.6156
const INKS: Array = [["#22406e", "#e9ad35"], ["#8c3b2e", "#e9ad35"], ["#2c5f5a", "#e3b04a"], ["#4d4a3f", "#d98a3d"], ["#2f66a8", "#e8c15a"]]


static func all() -> Array:
	return Cosmos.constellations()


static func ids() -> Array:
	return all().map(func(made: Dictionary) -> String: return made["id"])


static func of(id: String) -> Dictionary:
	for made: Dictionary in all():
		if made["id"] == id:
			return made
	return {}


static func called(made: Dictionary) -> String:
	return Cosmos.called(made)


## 별 하나하나. at 은 태양에서 본 자리(광년, 은하 좌표). 연주시차보다 나은 거리가 있으면 그 거리에 둔다.
static func stars(made: Dictionary) -> Array:
	var out: Array = []
	for row: Array in made["stars"]:
		var at := Cosmos.vector(row)
		var far: float = float(row[8]) if row.size() > 8 else at.length()
		var heat := heat_of(float(row[4]))
		var absolute := float(row[3]) - 5.0 * log(far / LY_PER_10PC) / log(10.0)
		var power := pow(10.0, (SUN_ABSOLUTE - absolute) * 0.4)
		out.append({"at": at.normalized() * far, "far": far, "magnitude": float(row[3]), "tint": float(row[4]), "hip": int(row[5]),
				"name": str(row[6]), "note": str(row[7]), "heat": heat, "wide": sqrt(power) * pow(5772.0 / heat, 2.0)})
	return out


## 빛깔 지수(B−V) → 겉면 온도(K). Ballesteros(2012)의 어림식.
static func heat_of(tint: float) -> float:
	return 4600.0 * (1.0 / (0.92 * tint + 1.7) + 1.0 / (0.92 * tint + 0.62))


## 들르는 차례. 이어진 선을 따라가며 모든 별을 한 번씩 들른다. 이어지지 않은 별로 건너뛰는 거리가 가장 짧은 길을 고른다.
static func route(made: Dictionary) -> Array:
	var spots := stars(made).map(func(star: Dictionary) -> Vector3: return star["at"])
	var links: Array = []
	for _star: Vector3 in spots:
		links.append([])
	for line: Array in made["lines"]:
		links[int(line[0])].append(int(line[1]))
		links[int(line[1])].append(int(line[0]))
	var best: Array = []
	var least := INF
	for start: int in range(spots.size()):
		var order: Array = []
		_walk(start, links, spots, order)
		# 선으로 이어지지 않은 별이 남으면 가까운 것부터
		while order.size() < spots.size():
			var next := -1
			for index: int in range(spots.size()):
				if index not in order and (next < 0 or spots[index].distance_to(spots[order[-1]]) < spots[next].distance_to(spots[order[-1]])):
					next = index
			_walk(next, links, spots, order)
		var cost := 0.0
		for step: int in range(1, order.size()):
			var gap: float = spots[order[step]].distance_to(spots[order[step - 1]])
			cost += gap * (1.0 if order[step - 1] in links[order[step]] else 4.0)
		if cost < least:
			least = cost
			best = order
	return best


static func _walk(here: int, links: Array, spots: Array, order: Array) -> void:
	order.append(here)
	var next: Array = links[here].duplicate()
	next.sort_custom(func(a: int, b: int) -> bool: return spots[a].distance_to(spots[here]) < spots[b].distance_to(spots[here]))
	for there: int in next:
		if there not in order:
			_walk(there, links, spots, order)


# ── 말 ──

static func title(star: Dictionary) -> String:
	return star["name"] if not star["name"].is_empty() else Say.t("이름 없는 별")


## 큰 수일수록 성글게 어림한다.
static func rounded(far: float) -> float:
	if far < 20.0:
		return snappedf(far, 0.1)
	if far < 100.0:
		return roundf(far)
	return snappedf(far, 10.0) if far < 1000.0 else snappedf(far, 100.0)


static func far_words(far: float) -> String:
	var value := rounded(far)
	if far < 20.0:
		return Say.fit(Say.t("약 %s광년") % (str(int(value)) if is_equal_approx(value, roundf(value)) else "%.1f" % value))
	if value < 1000.0:
		return Say.t("약 %d광년") % int(value)
	return Say.t("약 %d,%03d광년") % [int(value) / 1000, int(value) % 1000]


static func color_words(tint: float) -> String:
	if tint < 0.0:
		return Say.t("푸른빛이 도는 아주 뜨거운 별")
	if tint < 0.35:
		return Say.t("하얗게 빛나는 뜨거운 별")
	if tint < 0.65:
		return Say.t("연노란 별")
	if tint < 0.95:
		return Say.t("태양처럼 노란 별")
	if tint < 1.4:
		return Say.t("주황빛 별")
	return Say.t("붉은빛 별")


## 별빛이 떠난 때. year: 올해
static func light_words(far: float, year: int) -> String:
	if far < 20.0:
		return Say.t("지금 보이는 빛은 %d년쯤 전에 그 별을 떠났어요.") % roundi(far)
	var left := year - int(rounded(far))
	if left >= 1910:
		return Say.t("지금 보이는 빛은 %d년쯤 그 별을 떠났어요.") % left
	var old := int(snappedf(left, 10.0)) if far >= 100.0 else left
	if old >= 1392:
		return Say.t("지금 보이는 빛은 조선 시대인 %d년쯤 그 별을 떠났어요.") % old
	if old >= 918:
		return Say.t("지금 보이는 빛은 고려 시대인 %d년쯤 그 별을 떠났어요.") % old
	if old >= 676:
		return Say.t("지금 보이는 빛은 통일신라 시대인 %d년쯤 그 별을 떠났어요.") % old
	if old >= 100:
		return Say.t("지금 보이는 빛은 삼국 시대인 %d년쯤 그 별을 떠났어요.") % old
	return Say.t("지금 보이는 빛은 %d,%03d년쯤 전에 그 별을 떠났어요.") % [int(rounded(far)) / 1000, int(rounded(far)) % 1000]


static func lines_of(star: Dictionary, year: int) -> String:
	var words := Say.t("지구에서 %s 떨어진 %s이에요. %s") % [far_words(star["far"]), color_words(star["tint"]), light_words(star["far"], year)]
	if star["name"].is_empty():
		return words + Say.t(" 따로 이름은 없고, 별 목록의 번호로 HIP %d번이라고 불러요.") % star["hip"]
	return words if star["note"].is_empty() else star["note"] + " " + words


# ── 우표 ──

## 지구에서 본 모양을 가로세로 100 안에 담는다. 별마다 [자리, 밝기 무게 0~1]
static func sketch(made: Dictionary) -> Array:
	var ways := PackedVector3Array()
	var centre := Vector3.ZERO
	for row: Array in made["stars"]:
		ways.append(Cosmos.vector(row).normalized())
		centre += ways[-1]
	var flat := Shapes.flatten(ways, centre.normalized(), Shapes.from_equator(0.0, 90.0))
	var low := flat[0]
	var high := flat[0]
	for spot: Vector2 in flat:
		low = low.min(spot)
		high = high.max(spot)
	var scale := 66.0 / maxf(maxf(high.x - low.x, high.y - low.y), 0.01)
	var out: Array = []
	for index: int in range(flat.size()):
		var spot := (flat[index] - (low + high) * 0.5) * scale
		out.append([Vector2(50.0 + spot.x, 50.0 - spot.y), clampf((4.6 - float(made["stars"][index][3])) / 4.6, 0.0, 1.0)])
	return out


static var _pictures: Dictionary = {}


## stamp.gd 가 그리는 꼴로. 별이 많아 그림은 한 번만 만들어 두고 쓴다.
static func stamp(made: Dictionary) -> Dictionary:
	var inks: Array = INKS[ids().find(made["id"]) % INKS.size()]
	if not _pictures.has(made["id"]):
		_pictures[made["id"]] = _picture(made, inks)
	return {"title": made["name"], "label": made["name"], "stamp": {"inks": inks, "art": []}, "picture": _pictures[made["id"]]}


static func _picture(made: Dictionary, inks: Array) -> Texture2D:
	var spots := sketch(made)
	var random := RandomNumberGenerator.new()
	random.seed = made["id"].hash()
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="100" height="100" viewBox="0 0 100 100"><rect width="100" height="100" fill="%s"/>' % inks[0]
	for _dot: int in range(30):
		svg += '<circle cx="%.1f" cy="%.1f" r="%.2f" fill="#f2f5f2" fill-opacity="0.55"/>' % [random.randf_range(3, 97), random.randf_range(3, 97), random.randf_range(0.35, 0.8)]
	for line: Array in made["lines"]:
		var a: Vector2 = spots[int(line[0])][0]
		var b: Vector2 = spots[int(line[1])][0]
		svg += '<path d="M%.1f %.1f L%.1f %.1f" stroke="#f2f5f2" stroke-width="1.3" stroke-linecap="round"/>' % [a.x, a.y, b.x, b.y]
	for spot: Array in spots:
		var at: Vector2 = spot[0]
		var reach := 3.8 + 5.2 * float(spot[1])
		var points := ""
		for index: int in range(10):
			var tip := at + Vector2.from_angle(-PI / 2 + TAU * index / 10.0) * (reach if index % 2 == 0 else reach * 0.46)
			points += "%.2f,%.2f " % [tip.x, tip.y]
		svg += '<polygon points="%s" fill="%s"/>' % [points, inks[1]]
	var image := Image.new()
	if image.load_svg_from_string(svg + "</svg>", 3.4) != OK:
		return PlaceholderTexture2D.new()
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)
