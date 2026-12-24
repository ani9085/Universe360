extends RefCounted
## 단계별 임무 안내(어린이도 따라 할 수 있는 길잡이).
## 임무 달성 여부는 저장하지 않고 게임 상태에서 바로 계산한다(되돌아가지 않는 조건만 쓴다).

const Schema := preload("res://src/contracts/schema.gd")

const MOON := "sol.earth.moon"
const MARS := "sol.mars"
const PLANETS: Array = ["sol.mercury", "sol.venus", "sol.earth", "sol.mars", "sol.jupiter", "sol.saturn",
		"sol.uranus", "sol.neptune"]

var _balance: RefCounted


func _init(balance: RefCounted) -> void:
	_balance = balance


## 모든 임무 [{id, title, hint, done}] (진행 순서대로).
func list(state: Dictionary) -> Array:
	var colonies: Dictionary = state.get("colonies", {})
	var discovered: Array = state.get("discovered", [])
	var research: int = int(state.get("research", 0))
	var best_friends := 0
	var friends_total := 0
	var autopilot := false
	var unloaded := false
	for colony: Dictionary in colonies.values():
		best_friends = maxi(best_friends, colony["friends"].size())
		friends_total += colony["friends"].size()
		autopilot = autopilot or colony.get("autopilot", false)
		unloaded = unloaded or not colony["buildings"].is_empty() or Schema.total(colony["inventory"]) > 0
	var visited_planets := 0
	for planet: String in PLANETS:
		if planet in discovered:
			visited_planets += 1
	var need_mining: int = _balance.upgrade_research("mining_efficiency_1")
	var need_industry: int = _balance.upgrade_research("advanced_industry")
	var need_autonomy: int = _balance.upgrade_research("autonomous_construction")
	var need_fuel: int = _balance.upgrade_research("fuel_synthesis")
	var entries: Array = [
		["fly_moon", "달로 날아가요", "왼쪽 목록에서 '달'을 누르고 '출발!' 버튼을 눌러요.", MOON in discovered],
		["land_moon", "달에 착륙해요", "달에 도착하면 '착륙하기' 버튼을 눌러요.", colonies.has(MOON)],
		["unload", "짐을 내려요", "오른쪽의 '전부 내리기'를 눌러 금속과 부품을 기지로 옮겨요.", unloaded],
		["solar", "태양광 발전기를 지어요", "'태양광 발전기'를 고르고 땅을 눌러요. 전기가 있어야 기계가 움직여요.", _built(colonies, "solar")],
		["miner", "채굴기를 지어요", "주황색 광석 더미 위에 '채굴기'를 지어요.", _built(colonies, "miner")],
		["friend", "원주민 친구를 사귀어요", "행성에 사는 친구에게 걸어가면 인사를 해요.", friends_total >= 1],
		["refiner", "정제기를 지어요", "광석을 금속으로 바꿔 주는 '정제기'를 지어요.", _built(colonies, "refiner")],
		["storage", "창고를 지어요", "짐이 가득 차면 기계가 멈춰요. '창고'를 지어 자리를 늘려요.", _built(colonies, "storage")],
		["lab", "연구소를 지어요", "'연구소'가 금속으로 새 기술을 연구해요.", _built(colonies, "lab")],
		["research_mining", "연구 %d을 모아요" % need_mining, "연구소가 일하면 연구가 쌓여요. 채굴이 더 빨라져요!", research >= need_mining],
		["fly_mars", "화성으로 떠나요", "'이륙하기'를 누르고 지도에서 '화성'으로 출발해요. 달 기지는 혼자서도 일해요.", MARS in discovered],
		["land_mars", "화성에 착륙해요", "화성에 도착하면 '착륙하기'를 눌러요.", colonies.has(MARS)],
		["all_friends", "한 행성의 친구를 모두 사귀어요", "원주민 %d명을 모두 찾아 인사해요." % _balance.native_count(),
				best_friends >= _balance.native_count()],
		["research_industry", "연구 %d을 모아요" % need_industry, "얼음·실리콘 채굴과 부품 공장이 열려요.", research >= need_industry],
		["assembler", "부품 공장을 지어요", "실리콘 채굴기와 '부품 공장'을 지으면 기지가 스스로 부품을 만들어요.", _built(colonies, "assembler")],
		["research_autonomy", "연구 %d을 모아요" % need_autonomy, "기지가 스스로 자라는 '자율 건설'이 열려요.", research >= need_autonomy],
		["autopilot", "자율 운영을 켜요", "기지 화면에서 '자율 운영'을 켜면 기지가 알아서 커져요.", autopilot],
		["fuel", "연료 합성기를 지어요", "연구 %d이 되면 얼음으로 연료를 만들 수 있어요." % need_fuel, _built(colonies, "fuel_plant")],
		["grand_tour", "행성 8개를 모두 방문해요", "수성부터 해왕성까지 모든 행성의 궤도에 가 봐요.", visited_planets >= PLANETS.size()],
	]
	var missions: Array = []
	for entry: Array in entries:
		missions.append({"id": entry[0], "title": entry[1], "hint": entry[2], "done": entry[3]})
	return missions


## 지금 할 임무(아직 못 한 첫 임무). 모두 끝냈으면 빈 사전.
func current(state: Dictionary) -> Dictionary:
	for mission: Dictionary in list(state):
		if not mission["done"]:
			return mission
	return {}


## {done, total}
func progress(state: Dictionary) -> Dictionary:
	var done := 0
	var missions := list(state)
	for mission: Dictionary in missions:
		if mission["done"]:
			done += 1
	return {"done": done, "total": missions.size()}


static func _built(colonies: Dictionary, type: String) -> bool:
	for colony: Dictionary in colonies.values():
		for building: Dictionary in colony["buildings"]:
			if building["type"] == type:
				return true
	return false
