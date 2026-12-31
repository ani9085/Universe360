extends RefCounted
## 세계·이웃·주인공·배달 편지의 글(data/worlds, data/heroes.json, data/post).
## 글만 담는다. 점수·우표값 같은 규칙 수치는 balance.json 에 있다.

## 진짜 외계행성의 마을은 자료에서 그때그때 짓는다(exo_worlds.gd). world_ids() 에는 들어 있지 않다.

const Say := preload("res://src/core/say.gd")
const JsonUtil := preload("res://src/core/json_util.gd")
const Own := preload("res://src/content/own_world.gd")
const Exo := preload("res://src/catalog/exo_catalog.gd")
const ExoWorlds := preload("res://src/content/exo_worlds.gd")
const Demo := preload("res://src/core/demo.gd")
const WORLDS_PATH := "res://data/worlds/worlds.json"
const STARGAZING_PATH := "res://data/worlds/stargazing.json"
const HEROES_PATH := "res://data/heroes.json"
const HEROES_ABROAD := {"ja": {"haru": "ハル", "bori": "ボリ", "nabi": "ナビ", "dalgrak": "ダルグラク", "kkomul": "コムル", "moa": "モア"},
		"zh": {"haru": "哈鲁", "bori": "波莉", "nabi": "娜比", "dalgrak": "当啷", "kkomul": "咕咕", "moa": "茉雅"},
		"tw": {"haru": "哈魯", "bori": "波莉", "nabi": "娜比", "dalgrak": "噹啷", "kkomul": "咕咕", "moa": "茉雅"},
		"ru": {"haru": "Хару", "bori": "Бори", "nabi": "Наби", "dalgrak": "Дальграк", "kkomul": "Комуль", "moa": "Моа"}}      ## 로마자를 쓰지 않는 말
const POST_PATH := "res://data/post/deliveries.json"
const EARTH := "sol.earth"

var errors: Array = []
var _worlds: Dictionary = {}
var _order: Array = []
var _waypoints: Dictionary = {}
var _skies: Dictionary = {}
var _heroes: Dictionary = {}
var _hero_order: Array = []
var _deliveries: Array = []


static func load_default() -> RefCounted:
	var content: RefCounted = new()
	var data: Dictionary = content._read(WORLDS_PATH)
	var raw: Variant = JsonUtil.read_raw(WORLDS_PATH)["data"]
	for shelf: String in ["worlds", "hidden"]:
		for at: int in range((data.get(shelf, []) as Array).size()):
			# 이웃의 말은 다른 말로 볼 때도 우리말로 적은 소리와 뜻에서 글자와 음을 찾는다
			for index: int in range((data[shelf][at]["neighbours"] as Array).size()):
				data[shelf][at]["neighbours"][index]["song"] = raw[shelf][at]["neighbours"][index]["word"]
				data[shelf][at]["neighbours"][index]["means"] = raw[shelf][at]["neighbours"][index]["meaning"]
	for world: Dictionary in data.get("worlds", []):
		content._worlds[world["id"]] = world
		content._order.append(world["id"])
	for world: Dictionary in data.get("hidden", []):
		content._worlds[world["id"]] = world          # 숨은 행성은 다니는 곳의 차례(world_ids)에 들지 않는다
	for place: Dictionary in data.get("waypoints", []):
		content._waypoints[place["id"]] = place
	content._skies = content._read(STARGAZING_PATH).get("skies", {})
	for hero: Dictionary in content._read(HEROES_PATH).get("heroes", []):
		if Say.tongue != "ko":
			hero["name"] = HEROES_ABROAD.get(Say.tongue, {}).get(hero["id"], str(hero["id"]).capitalize())      # 집배원의 이름은 소리대로 적는다
		content._heroes[hero["id"]] = hero
		content._hero_order.append(hero["id"])
	content._deliveries = content._read(POST_PATH).get("deliveries", [])
	return content


func _read(path: String) -> Dictionary:
	var loaded: Dictionary = JsonUtil.read(path)
	if loaded["ok"] and loaded["data"] is Dictionary:
		return loaded["data"]
	errors.append("%s: %s" % [path, loaded["error"]])
	push_error("worlds: %s" % errors[-1])
	return {}


# ── 세계 ──

## 내려서 이웃을 만날 수 있는 곳(이야기 순서).
func world_ids() -> Array:
	return _order.duplicate()


func has_world(id: String) -> bool:
	return _worlds.has(id) or Exo.has(id)


func world(id: String) -> Dictionary:
	if _worlds.has(id):
		return _worlds[id]
	return ExoWorlds.world(id) if Exo.has(id) else {}


## 진짜 외계행성에 지은 마을인지
func is_exo(id: String) -> bool:
	return Exo.has(id)


func waypoint_ids() -> Array:
	return _waypoints.keys()


func waypoint(id: String) -> Dictionary:
	return _waypoints.get(id, {})


## 편지 새총이 있는 블랙홀 중계소인지.
func is_relay(id: String) -> bool:
	return bool(_waypoints.get(id, {}).get("relay", false))


## 그곳에 붙인 이름(발자국 마을, 가이아 BH1 중계소…).
func title(id: String) -> String:
	if id == Own.PLANET:
		return Own.under_name()
	if has_world(id):
		return str(world(id)["title"])
	return str(_waypoints.get(id, {}).get("title", ""))


func arrive_text(id: String) -> String:
	if id == Own.PLANET:
		return Own.arrive_text()
	return str(world(id).get("arrive", _waypoints.get(id, {}).get("arrive", "")))


func species(id: String) -> String:
	return str(world(id).get("species", Say.t("이웃")))


func game(id: String) -> String:
	return str(world(id).get("game", ""))


## 이곳에서 할 수 있는 놀이 모두. 처음 것이 이곳의 이름난 놀이이고, 몸으로 하는 놀이가 하나 더 있는 곳도 있다.
## 기록과 쉬는 시간은 이곳의 놀이가 함께 쓴다.
func games(id: String) -> Array:
	return [game(id), str(world(id).get("more", ""))].filter(func(one: String) -> bool: return not one.is_empty())


## 고리 위처럼 행성을 따라 함께 도는 곳이라 몸무게를 느끼지 못하는 까닭. 그렇지 않은 곳은 빈 문자열.
func afloat(id: String) -> String:
	return str(_worlds.get(id, {}).get("afloat", ""))


## 걸을 때 느끼는 무게(지구 = 1). gravity 는 카탈로그의 표면 중력(없으면 null).
## 함께 도는 곳도 걸어 다닐 수는 있게 아주 조금만 준다(게임 설정).
func weight(id: String, gravity: Variant) -> float:
	if not afloat(id).is_empty():
		return 0.12
	return float(gravity) / 9.80665 if gravity != null else 1.0


## 기지를 지을 수 있는 곳인지. 우체국·극장·도서관은 함께 쓰는 곳이라, 목성·천왕성·해왕성은 구름 위라서 짓지 않는다.
func allows_base(id: String) -> bool:
	return bool(_worlds.get(id, {}).get("base", false))


## 이웃과 나란히 앉아 별을 볼 때의 글 {open, own, known[{id, words, mark, spot}], veil, flip, alias, galaxy}
func sky(id: String) -> Dictionary:
	return ExoWorlds.sky(id) if Exo.has(id) else _skies.get(id, {})


func wish(id: String) -> Dictionary:
	return world(id).get("wish", {})


## 숨은 물건 {name, items[[이름, 이야기]…]}
func found(id: String) -> Dictionary:
	return world(id).get("found", {"name": Say.t("물건"), "items": []})


## 그곳의 이웃 다섯. 지구는 여섯으로, 국장님과, 고르지 않은 주인공 다섯이 있다(hero 칸에 id 가 있다).
func neighbours(id: String, hero_id: String = "") -> Array:
	var result: Array = world(id).get("neighbours", []).duplicate(true)
	if id == EARTH:
		for other: String in _hero_order:
			if other != hero_id:
				var hero_data: Dictionary = _heroes[other]
				result.append({"name": hero_data["name"], "word": hero_data["word"], "meaning": hero_data["meaning"],
						"hello": hero_data["hello"], "talk": hero_data["talk"], "mood": hero_data.get("mood", "happy"), "hero": other})
	return result


func neighbour(id: String, index: int, hero_id: String = "") -> Dictionary:
	var all := neighbours(id, hero_id)
	return all[index] if index >= 0 and index < all.size() else {}


# ── 주인공 ──

func hero_ids() -> Array:
	return _hero_order.duplicate()


func has_hero(id: Variant) -> bool:
	return id is String and _heroes.has(id)


func hero(id: String) -> Dictionary:
	return _heroes.get(id, {})


# ── 배달 편지 ──

## 할 일로 이어지는 편지의 수. 체험판에서는 세 통과, 절구에게 봉투를 보이러 가는 일 하나다.
func delivery_count() -> int:
	return Demo.LETTERS + (0 if Demo.over else 1) if Demo.on else letter_count()


## index 번째 배달 편지. 모두 전했으면 빈 사전.
func delivery(index: int) -> Dictionary:
	if Demo.on and index >= Demo.LETTERS:
		return {} if Demo.over else Demo.errand(_deliveries[0])
	return letter(index)


## 게임에 담긴 편지. 체험판에서도 스물다섯 통이다.
func letter_count() -> int:
	return _deliveries.size()


func letter(index: int) -> Dictionary:
	return _deliveries[index] if index >= 0 and index < _deliveries.size() else {}


## 서윤의 봉투에 그림을 보탤 이웃의 수. 마지막 편지를 받는 국장님은 그림을 보태지 않는다.
func picture_count() -> int:
	return _deliveries.filter(func(post: Dictionary) -> bool: return post["to"] != EARTH).size()
