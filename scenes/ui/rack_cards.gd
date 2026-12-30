extends RefCounted
## 회전대에 꽂는 엽서를 고르고 그림을 붙인다(card_rack.gd 의 dealer).
## 층 0: 이야기가 있는 곳. 손으로 지은 마을과 길목이다. 끝과 처음이 이어진다.
## 층 1: 사람이 지금까지 찾은 행성. 가까운 별부터이고, 마지막 장 다음에는 아직 아무도 못 본 별이 이어진다.
## 층 2: 아직 아무도 못 본 별. 0번은 내 별의 자리, 그다음은 1번부터 천억 번까지다.

const Say := preload("res://src/core/say.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const Exo := preload("res://src/catalog/exo_catalog.gd")
const ExoWorlds := preload("res://src/content/exo_worlds.gd")
const ExoLooks := preload("res://scenes/surface/exo_looks.gd")
const PlanetCard := preload("res://src/content/planet_card.gd")
const BodyStyle := preload("res://scenes/space/body_style.gd")
const Own := preload("res://src/content/own_world.gd")
const Far := preload("res://src/content/far_stars.gd")
const Goal := preload("res://src/navigation/goal.gd")

const STORY := 0
const FOUND := 1
const UNSEEN := 2
const MINE := "mine"                 ## 내 별의 자리

var order := "all"                   ## 찾은 행성의 차례
var _session: RefCounted
var _stories: Array = []
var _found: Array = []
var _prints: Dictionary = {}         ## 진짜 사진이 없는 곳의 그림


func _init(session: RefCounted) -> void:
	_session = session
	_stories = session.balance.route_bodies()
	sort_by("all")


# ── 차례 ──

## 찾은 행성을 다른 차례로 꽂는다. 꽂을 것이 없으면(아직 다녀온 곳이 없을 때) 거짓
func sort_by(key: String) -> bool:
	var list: Array = _been() if key == "been" else (ExoWorlds.famous().keys() if key == "famous" else Exo.sorted(key))
	if list.is_empty():
		return false
	order = key
	_found = list
	return true


func _been() -> Array:
	var out: Array = (_session.state()["discovered"] as Array).filter(func(id: String) -> bool: return Exo.is_real(id))
	out.reverse()
	return out


func size_of(tier: int) -> int:
	match tier:
		STORY:
			return _stories.size()
		FOUND:
			return _found.size() + (Far.MOST if order == "all" else 0)
	return Far.MOST + 1


## 이 층에 진짜로 꽂힌 장수. 상상의 별은 세지 않는다
func real_size(tier: int) -> int:
	return _stories.size() if tier == STORY else (_found.size() if tier == FOUND else 0)


func loops(tier: int) -> bool:
	return tier == STORY or (tier == FOUND and order != "all" and _found.size() > 9)


func id_at(tier: int, index: int) -> String:
	match tier:
		STORY:
			return _stories[posmod(index, _stories.size())]
		FOUND:
			return _found[index] if index < _found.size() else Far.id_of(index - _found.size() + 1)
	return MINE if index == 0 else Far.id_of(index)


## 그곳의 엽서가 꽂힌 자리 [층, 번호]. 없으면 빈 배열
func place_of(id: String) -> Array:
	if id == Own.PLANET or id == MINE:
		return [UNSEEN, 0]
	if Far.is_far(id):
		return [UNSEEN, Far.number_of(id)]
	var at := _stories.find(id)
	if at >= 0:
		return [STORY, at]
	at = _found.find(id)
	if at < 0 and Exo.is_real(id):
		sort_by("all")
		at = _found.find(id)
	return [FOUND, at] if at >= 0 else []


# ── 엽서 ──

func card(tier: int, index: int) -> Dictionary:
	var id := id_at(tier, index)
	var state: Dictionary = _session.state()
	if id == MINE:
		if state["home"].is_empty():
			return {"name": Say.t("내 별의 자리"), "picture": null, "blank": true}
		return {"name": Own.name_of(state["home"]), "small": Say.t("내 별"), "picture": ExoLooks.picture_of(Own.traits())[1], "marks": _marks(state, Own.PLANET)}
	if Far.is_far(id):
		var number := Far.number_of(id)
		return {"name": Far.name_of(number), "small": Say.t("상상 %s번") % Ui.thousands(number), "picture": ExoLooks.picture_of(Far.traits(number))[1], "blank": true}
	return {"name": _session.catalog.short_name(id), "small": far_text(_session, id), "picture": picture(id), "marks": _marks(state, id)}


func _marks(state: Dictionary, id: String) -> Array:
	var out: Array = []
	if state["reached"].has(id) or (id in state["discovered"] and state["bonds"].has(id)):
		out.append("been")
	if Goal.of(state) == id:
		out.append("goal")
	return out


## 진짜 사진이 있으면 사진, 자료에서 온 행성이면 자료대로 찍은 그림, 별과 블랙홀은 온도대로 찍은 그림
func picture(id: String) -> Texture2D:
	var photo: Dictionary = PlanetCard.told(id).get("photo", {})
	if not photo.is_empty():
		var path := "res://assets/photos/small/%s" % photo["file"]      # 큰 사진은 한 장 읽는 데 6~11 ms 라, 엽서 크기로 줄여 구워 둔 것을 쓴다
		if ResourceLoader.exists(path):
			return load(path)
	var about := PlanetCard.subject(_session, id)
	if Exo.is_real(about):
		return ExoLooks.picture_of(Exo.traits(about))[1]
	if not _prints.has(id):
		_prints[id] = _light_of(_session.catalog.get_body(about), id)
	return _prints[id]


## 별은 제 온도의 빛깔로, 블랙홀은 빛을 두른 그림자로 찍는다.
static func _light_of(body: Dictionary, id: String) -> Texture2D:
	var random := RandomNumberGenerator.new()
	random.seed = hash(id)
	var shapes := PackedStringArray(['<rect width="116" height="116" fill="#0d1630"/>'])
	for _index: int in range(26):
		shapes.append('<circle cx="%.1f" cy="%.1f" r="%.1f" fill="#fff8e8" opacity="0.75"/>' % [random.randf() * 116.0, random.randf() * 116.0, random.randf_range(0.4, 1.3)])
	if body["kind"] == "blackhole":
		shapes.append('<g transform="rotate(-14 58 58)"><ellipse cx="58" cy="58" rx="50" ry="13" fill="#d9772a"/><ellipse cx="58" cy="58" rx="43" ry="9.500" fill="#ffd27a"/>'
				+ '<circle cx="58" cy="56" r="25" fill="#f0a040"/><circle cx="58" cy="56" r="22" fill="#05070d"/><path d="M8 58a50 13 0 0 0 100 0a50 8 0 0 1-100 0z" fill="#ffd27a"/></g>')
	else:
		var color := BodyStyle.star_color(float(body.get("temperature_k", 5772.0)))
		var ink := "#" + color.to_html(false)
		var pale := "#" + color.lerp(Color.WHITE, 0.6).to_html(false)
		for ring: Array in [[50, 0.14], [42, 0.22], [35, 0.34]]:
			shapes.append('<circle cx="58" cy="58" r="%d" fill="%s" opacity="%.2f"/>' % [ring[0], ink, ring[1]])
		shapes.append('<circle cx="58" cy="58" r="28" fill="%s"/><circle cx="52" cy="51" r="17" fill="%s" opacity="0.55"/>' % [ink, pale])
	var image := Image.new()
	image.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="116" height="116" viewBox="0 0 116 116">%s</svg>' % "".join(shapes), 1.8)
	return ImageTexture.create_from_image(image)


## 엽서 귀퉁이에 적는 거리. 태양계 안은 어디를 도는지만 적는다(거리는 날마다 바뀐다)
static func far_text(session: RefCounted, id: String) -> String:
	if session.catalog.system_of(id) == "sol":
		return Say.t("태양계")
	var ly := float(Exo.traits(id)["ly"]) if Exo.is_real(id) else float(session.catalog.distance_ly(id))
	return "" if ly <= 0.0 else Say.fit(Say.t("%s광년") % ("%.1f" % ly if ly < 100.0 else Ui.korean_number(ly)))
