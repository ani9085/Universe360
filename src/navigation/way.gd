extends RefCounted
## 가는 길. 어떤 곳에 가려면 무엇이 얼마나 모자라고, 가장 가까운 방법이 무엇인지 지금의 여행 규칙에서 셈한다.
## 저장하는 값은 없다. 엽서의 뒷면과 땅 위의 목표 쪽지가 함께 쓴다.
##
## of(session, id) -> {step, need, have, short, tank, levels, help, free, tip}
##   step   here 지금 있는 곳 · flying 가는 중 · ready 지금 갈 수 있음 · gather 모으면 갈 수 있음 · far 탱크부터 키워야 함
##          hidden 블랙홀 너머의 숨은 행성에 있어서 먼저 나가야 함
##          unmade 아직 빚지 않은 내 별 · demo 체험판에서는 못 가는 곳
##   levels 탱크가 그만큼 커지려면 이웃과 더 친해져야 하는 단계의 수
##   tip    가장 가까운 방법 하나 {kind, place, words}

const Say := preload("res://src/core/say.gd")
const Schema := preload("res://src/contracts/schema.gd")
const Korean := preload("res://src/core/korean.gd")
const Demo := preload("res://src/core/demo.gd")
const Maker := preload("res://src/content/maker.gd")
const Own := preload("res://src/content/own_world.gd")

const CELLS := 10                ## 엽서에 그리는 우표 칸의 수


static func of(session: RefCounted, id: String) -> Dictionary:
	var state: Dictionary = session.state()
	var ship: Dictionary = state["ship"]
	var balance: RefCounted = session.balance
	var have := int(ship["fuel"])
	var out := {"step": "here", "need": 0, "have": have, "short": 0, "tank": balance.fuel_capacity_for(state), "levels": 0, "help": 0, "free": false, "tip": {}}
	if not Demo.allows(id):
		out["step"] = "demo"
		return out
	if Own.is_own(id) and state["home"].is_empty():
		out["step"] = "unmade"
		return out
	var flying: bool = ship["mode"] == Schema.FLIGHT
	if flying and id == ship["destination_id"]:
		out["step"] = "flying"
		return out
	if not flying and id == ship["body_id"]:
		return out
	if ship["body_id"] == Maker.PLACE:
		out["step"] = "hidden"
		return out
	# 가는 중에는 닿을 곳에서 떠나는 셈으로 본다
	out["need"] = int(balance.route(str(ship["destination_id"]) if flying else ship["body_id"], id, str(state["hero"])).get("fuel", 0))
	var quote: Dictionary = {} if flying else session.navigation.quote(state, id)
	out["help"] = int(quote.get("help", 0))
	out["free"] = bool(quote.get("emergency", false))
	out["short"] = maxi(out["need"] - have, 0)
	if out["short"] == 0 or out["help"] > 0 or out["free"]:
		out["step"] = "ready"
	elif out["need"] > out["tank"]:
		out["step"] = "far"
		out["levels"] = ceili(float(out["need"] - out["tank"]) / maxf(balance.fuel_capacity_step(), 1.0))
		out["tip"] = _friend(session, state)
	else:
		out["step"] = "gather"
		out["tip"] = _refuel(session, state, out["short"], str(quote.get("tip", "")))
	return out


## 채운 우표 칸의 수. 다 모으기 전에는 마지막 칸을 비워 둔다
static func cells(way: Dictionary) -> int:
	if way["step"] == "ready":
		return CELLS
	return clampi(int(float(way["have"]) * CELLS / maxf(way["need"], 1.0)), 0, CELLS - 1)


## 연료를 채우는 가장 가까운 방법. 새로운 일부터 권하고, 같은 놀이를 되풀이하는 것은 맨 나중에 권한다
static func _refuel(session: RefCounted, state: Dictionary, short: int, postage: String) -> Dictionary:
	if not postage.is_empty():
		return {"kind": "postage", "place": session.navigation.postage.giver(state), "words": postage}
	var ship: Dictionary = state["ship"]
	if ship["mode"] == Schema.FLIGHT:
		return {}
	var place: String = ship["body_id"]
	if place == Own.PLANET:
		var sun: int = session.home.gathered(state)
		if sun > 0:
			return {"kind": "sun", "place": place, "words": Say.t("햇빛 모으개에 연료가 %d 모여 있어요.") % sun}
	if not session.worlds.has_world(place):
		return {"kind": "land", "place": "", "words": Say.t("가까운 마을에 내려 이웃과 놀면 연료가 차요.")}
	var balance: RefCounted = session.balance
	var bond: Dictionary = Schema.bond_of(state, place)
	var percent: int = balance.level_fuel_percent(balance.bond_level(int(bond["points"])))
	var strangers: int = balance.folk_count(place) - bond["greeted"].size()
	if strangers > 0:
		return {"kind": "greet", "place": place, "words": Say.t("여기에 아직 인사하지 않은 이웃이 %d명 있어요. 인사하면 연료가 %d씩 차요.") % [strangers, int(balance.bond_points("greet") * percent / 100.0)]}
	var fresh: int = balance.max_stars() - int(bond["best"])
	var each := maxi(int(balance.bond_points("new_star" if fresh > 0 else "star_again") * percent / 100.0), 1)
	var stars := ceili(float(short) / each)
	if fresh > 0 and stars > fresh:
		stars = fresh + ceili(float(short - fresh * each) / maxf(balance.bond_points("star_again") * percent / 100.0, 1.0))
	return {"kind": "play", "place": place, "words": Say.t("여기서 놀이로 별을 %d개쯤 따면 다 모여요.") % stars}


## 다음 단계가 가장 가까운 이웃. 아직 아무하고도 친하지 않으면 지금 있는 곳
static func _friend(session: RefCounted, state: Dictionary) -> Dictionary:
	var balance: RefCounted = session.balance
	var best := ""
	var least := 1 << 30
	var here := str(state["ship"]["body_id"])
	var known: Array = state["bonds"].keys()
	if session.worlds.has_world(here) and here not in known:
		known.append(here)
	for place: String in known:
		if place == Maker.PLACE:
			continue
		var points := int(Schema.bond_of(state, place)["points"])
		var next: int = balance.next_level_points(points)
		if next < 0:
			continue
		var left := next - points
		if left < least or (left == least and place == here):
			best = place
			least = left
	if best.is_empty():
		return {"kind": "new", "place": "", "words": Say.t("새 마을의 이웃과 사귀면 탱크가 커져요.")}
	if best == here:
		return {"kind": "friend", "place": best, "words": Say.t("여기 이웃과 %d점만 더 친해지면 한 단계가 올라요.") % least}
	return {"kind": "friend", "place": best, "words": Say.t("%s 이웃과 %d점만 더 친해지면 한 단계가 올라요.") % [Say.named(session.catalog.short_name(best)), least]}
