extends RefCounted
## 다음 할 일 안내. 두 갈래로 나눈다.
##   post — 배달 길(집배원의 본업): 첫 편지 받기 → 편지마다 '떠나기 · 전하기'. 첫 배달 뒤에는 이웃과 한 판 놀기도 권한다
##   base — 기지 짓기(하고 싶을 때): 짐 내리기 → 발전기 → … → 자율 운영
## 끝냈는지는 저장하지 않고 상태에서 바로 셈한다(되돌아가지 않는 조건만 쓴다).

const Say := preload("res://src/core/say.gd")
const Schema := preload("res://src/contracts/schema.gd")
const Korean := preload("res://src/core/korean.gd")

const POST := "post"
const BASE := "base"

var _balance: RefCounted
var _worlds: RefCounted
var _catalog: RefCounted
var _navigation: RefCounted


func _init(balance: RefCounted, worlds: RefCounted, catalog: RefCounted, navigation: RefCounted) -> void:
	_balance = balance
	_worlds = worlds
	_catalog = catalog
	_navigation = navigation


## 한 갈래의 할 일 [{id, title, hint, done, place_id}] (순서대로).
func list(state: Dictionary, track: String = POST) -> Array:
	return _base(state) if track == BASE else _post(state)


## 지금 할 일(아직 못 한 첫 일). 모두 끝냈으면 빈 사전.
func current(state: Dictionary, track: String = POST) -> Dictionary:
	for mission: Dictionary in list(state, track):
		if not mission["done"]:
			return mission
	return {}


## {done, total}
func progress(state: Dictionary, track: String = POST) -> Dictionary:
	var missions := list(state, track)
	return {"done": missions.filter(func(mission: Dictionary) -> bool: return mission["done"]).size(), "total": missions.size()}


func _post(state: Dictionary) -> Array:
	var missions: Array = []
	var mail: int = int(state["mail"])
	missions.append(_mission("hero", Say.t("집배원을 골라요"), Say.t("우체국 문 앞에서 누구와 떠날지 골라요."), not str(state["hero"]).is_empty()))
	missions.append(_mission("greet_chief", Say.t("첫 편지를 받아요"), Say.t("우체국 앞에 서 있는 국장님에게 걸어가요. 첫 편지가 기다려요."), state["first_letter"], Schema.EARTH))
	for index: int in range(_worlds.delivery_count()):
		var post: Dictionary = _worlds.delivery(index)
		var place: String = post["to"]
		var name: String = _catalog.short_name(place)
		var here: bool = state["ship"]["body_id"] == place and state["ship"]["mode"] != Schema.FLIGHT
		if index > 0 or place != Schema.EARTH:
			var reached: bool = mail > index or (mail == index and here)
			var stop: String = _navigation.stopover(state) if mail == index and not reached else ""
			if mail == index and state["ship"]["mode"] == Schema.FLIGHT and state["ship"]["destination_id"] != place:
				# 가는 길에 다른 마을로 들러도 큰 글은 지금 향하는 곳, 작은 글은 맡은 편지다.
				missions.append(_mission("go:%s" % post["id"], _travel_hint(state, place), Say.t("맡은 편지는 %s에 전해요.") % Say.named(name), false, place))
			elif stop.is_empty():
				missions.append(_mission("go:%s" % post["id"], Say.t("%s 떠나요") % Korean.josa(name, "으로"), _travel_hint(state, place), reached, place))
			else:
				missions.append(_mission("go:%s" % post["id"], Say.t("%s에 들러요") % Say.named(_catalog.short_name(stop)), _stop_hint(state, name), false, place))
		var landed: bool = here and state["ship"]["mode"] == Schema.SURFACE
		if post.get("shows", false):
			missions.append(_mission("show:%s" % post["id"], Say.t("%s에게 봉투를 보여 줘요") % post["to_name"],
					Say.t("이웃들의 그림이 모인 서윤의 봉투를 꺼내요. %s 기다리고 있어요.") % Korean.josa(post["to_name"], "이"), false, place))
			continue
		var hint := Say.t("%s에 내려서 %s 찾아요.") % [name, Korean.josa(post["to_name"], "을")]
		if landed:
			hint = Say.t("%s에게 걸어가서 '%s' 편지를 건네요.") % [post["to_name"], post["title"]]
		missions.append(_mission("deliver:%s" % post["id"], Say.t("%s에게 편지를 전해요") % post["to_name"], hint, mail > index, place))
		if index == 0:
			# 첫 배달을 마친 다음에는 답장의 여운을 두고 놀이를 권한다. 놀지 않고 떠나도 된다
			var free: bool = mail > 1 or (mail == 1 and (int(Schema.bond_of(state, place)["plays"]) > 0 or state["ship"]["body_id"] != place or state["ship"]["mode"] == Schema.FLIGHT))
			missions.append(_mission("play:%s" % post["id"], Say.t("%s 한 판 놀아요") % Korean.josa(post["to_name"], "과"),
					Say.t("마음에 드는 놀이를 골라요. 친해진 만큼 연료가 차요. 놀고 나면 다음 편지를 볼 수 있어요."), free, place))
	return missions


## 편지를 맡긴 마을에 먼저 들를 때. 가던 곳은 작은 글씨로 남긴다
func _stop_hint(state: Dictionary, name: String) -> String:
	var words := Say.t("%s에 가기 전이에요. 새 이웃과 인사하면 모자란 우표값은 우체국이 내요.") if _navigation.postage.played(state) \
			else Say.t("%s에 가기 전이에요. 한 판 놀고 새 이웃과도 인사하면 모자란 우표값은 우체국이 내요.")
	return Say.tight(words % Say.named(name))


func _travel_hint(state: Dictionary, place: String) -> String:
	if state["ship"]["mode"] == Schema.FLIGHT:
		var to: String = str(state["ship"]["destination_id"])
		return Say.t("로켓이 날아가고 있어요.") if to == place else Say.t("지금은 %s 가는 길이에요.") % Korean.josa(_catalog.short_name(to), "으로")
	var quote: Dictionary = _navigation.quote(state, place)
	if quote["code"] == "INSUFFICIENT_FUEL":
		return quote["message"] if quote["tip"].is_empty() else quote["tip"]
	if quote["help"] > 0:
		return Say.t("지도를 펴고 %s 골라요. 모자란 우표값은 우체국이 내요.") % Korean.josa(_catalog.short_name(place), "을")
	return Say.t("지도를 펴고 %s 골라요. 연료가 %d 들어요.") % [Korean.josa(_catalog.short_name(place), "을"), int(quote["fuel"])]


func _base(state: Dictionary) -> Array:
	var colonies: Dictionary = state["colonies"]
	var research: int = int(state["research"])
	var unloaded := false
	var autopilot := false
	for colony: Dictionary in colonies.values():
		autopilot = autopilot or colony["autopilot"]
		unloaded = unloaded or not colony["buildings"].is_empty() or Schema.amount(colony["inventory"], "metal") > 0
	var need_mining: int = _balance.upgrade_research("mining_efficiency_1")
	var need_industry: int = _balance.upgrade_research("advanced_industry")
	var need_autonomy: int = _balance.upgrade_research("autonomous_construction")
	var need_fuel: int = _balance.upgrade_research("fuel_synthesis")
	return [
		_mission("unload", Say.t("짐을 내려요"), Say.t("가방에서 금속과 부품을 기지로 옮겨요."), unloaded),
		_mission("solar", Say.t("발전기를 지어요"), Say.t("짓기에서 발전기를 고르고 땅을 눌러요. 전기가 있어야 기계가 움직여요."), _built(colonies, "solar")),
		_mission("miner", Say.t("채굴기를 지어요"), Say.t("주황색 광석 더미 위에 채굴기를 지어요."), _built(colonies, "miner")),
		_mission("refiner", Say.t("정제기를 지어요"), Say.t("광석을 금속으로 바꿔 줘요."), _built(colonies, "refiner")),
		_mission("storage", Say.t("창고를 지어요"), Say.t("자리가 가득 차면 기계가 멈춰요. 창고로 자리를 늘려요."), _built(colonies, "storage")),
		_mission("lab", Say.t("연구소를 지어요"), Say.t("금속으로 새 기술을 연구해요."), _built(colonies, "lab")),
		_mission("research_mining", Say.t("연구를 %d만큼 쌓아요") % need_mining, Say.t("연구소가 일하면 쌓여요. 이웃과 인사해도 올라요."), research >= need_mining),
		_mission("research_industry", Say.t("연구를 %d만큼 쌓아요") % need_industry, Say.t("얼음과 실리콘을 캐고 부품을 만들 수 있게 돼요."), research >= need_industry),
		_mission("assembler", Say.t("부품 공장을 지어요"), Say.t("실리콘 채굴기와 함께 지으면 기지가 스스로 부품을 만들어요."), _built(colonies, "assembler")),
		_mission("research_autonomy", Say.t("연구를 %d만큼 쌓아요") % need_autonomy, Say.t("기지가 스스로 자라는 방법을 알아내요."), research >= need_autonomy),
		_mission("autopilot", Say.t("자율 운영을 켜요"), Say.t("켜 두면 기지가 알아서 커져요."), autopilot),
		_mission("fuel", Say.t("연료 합성기를 지어요"), Say.t("연구가 %d만큼 쌓이면 얼음으로 연료를 만들 수 있어요.") % need_fuel, _built(colonies, "fuel_plant")),
	]


static func _mission(id: String, title: String, hint: String, done: bool, place_id: String = "") -> Dictionary:
	return {"id": id, "title": title, "hint": hint, "done": done, "place_id": place_id}


## 기지 이야기를 꺼내도 될 때. 처음 세 통을 전하는 동안에는 배달만 익힌다. 먼저 지어 본 사람에게는 바로 보인다.
static func shows_base(state: Dictionary) -> bool:
	return int(state["mail"]) >= 3 or state["colonies"].values().any(func(colony: Dictionary) -> bool:
		return not colony["buildings"].is_empty() or not colony["inventory"].is_empty())


static func _built(colonies: Dictionary, type: String) -> bool:
	for colony: Dictionary in colonies.values():
		for building: Dictionary in colony["buildings"]:
			if building["type"] == type:
				return true
	return false
