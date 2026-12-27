extends RefCounted
## 규칙 기반 기지 운영 조언자(LLM·난수 없음).
## 기지 현황을 보고 "다음에 무엇을 어디에 지으면 좋은지"를 우선순위대로 추천한다.
## 플레이어에게는 추천으로, 자율 운영(Governor)에게는 건설 계획으로 쓰인다.

const Say := preload("res://src/core/say.gd")
const Schema := preload("res://src/contracts/schema.gd")
const Terrain := preload("res://src/colony/terrain_generator.gd")
const Scenery := preload("res://src/colony/scenery.gd")
const Korean := preload("res://src/core/korean.gd")

static var _cell_order: Array = []

var _balance: RefCounted
var _colony: RefCounted


func _init(balance: RefCounted, colony_module: RefCounted) -> void:
	_balance = balance
	_colony = colony_module


## 추천 목록(우선순위 순).
## 항목: {building_type, name, grid_x, grid_y, deposit_id, reason, affordable, shortage, command}
func recommend(state: Dictionary, colony_id: String) -> Array:
	var recommendations: Array = []
	var colonies: Dictionary = state.get("colonies", {})
	if not colonies.has(colony_id):
		return recommendations
	var colony: Dictionary = colonies[colony_id]
	var report: Dictionary = _colony.evaluate(state, colony_id)
	var unlocked: Array = _balance.unlocked(int(state["research"]))
	var config: Dictionary = _balance.autonomy()
	var counts: Dictionary = report["counts"]
	var stopped: Dictionary = report["stopped"]
	var mined := _mined_resources(colony)
	var free := _free_deposits(colony)
	var plan: Array = []

	if int(stopped.get("NO_POWER", 0)) > 0:
		plan.append(["solar", Say.t("전기가 모자라 시설 %d곳이 쉬고 있어요.") % int(stopped["NO_POWER"]), {}])
	if int(mined.get("ore", 0)) == 0 and not free["ore"].is_empty():
		plan.append(["miner", Say.t("광석 더미에서 캐기 시작해요."), free["ore"][0]])
	var threshold: int = int(config.get("storage_threshold_percent", 85))
	if int(counts.get("storage", 0)) < int(config.get("max_storages", 6)):
		if int(stopped.get("STORAGE_FULL", 0)) > 0:
			plan.append(["storage", Say.t("창고가 가득 차서 일이 멈췄어요."), {}])
		elif int(report["used"]) * 100 >= int(report["capacity"]) * threshold and not colony["buildings"].is_empty():
			plan.append(["storage", Say.t("창고가 거의 찼어요(%d / %d).") % [report["used"], report["capacity"]], {}])
	var refiners: int = int(counts.get("refiner", 0))
	var labs: int = int(counts.get("lab", 0))
	var ore_miners: int = int(mined.get("ore", 0))
	if refiners == 0 and ore_miners > 0:
		plan.append(["refiner", Say.t("광석을 금속으로 바꿔야 더 지을 수 있어요."), {}])
	if labs == 0 and refiners > 0:
		plan.append(["lab", Say.t("금속으로 연구를 쌓으면 새 기술이 열려요."), {}])

	if _allowed("assembler", unlocked):
		if int(mined.get("silicon", 0)) == 0 and not free["silicon"].is_empty():
			plan.append(["miner", Say.t("부품 공장에 쓸 실리콘이 필요해요."), free["silicon"][0]])
		if int(counts.get("assembler", 0)) == 0 and int(mined.get("silicon", 0)) > 0:
			plan.append(["assembler", Say.t("부품을 직접 만들면 기지가 혼자서도 잘 자라요."), {}])
	if _allowed("fuel_plant", unlocked):
		if int(mined.get("ice", 0)) == 0 and not free["ice"].is_empty():
			plan.append(["miner", Say.t("연료를 만들 얼음이 필요해요."), free["ice"][0]])
		if int(counts.get("fuel_plant", 0)) < int(config.get("max_fuel_plants", 1)) and int(mined.get("ice", 0)) > 0:
			plan.append(["fuel_plant", Say.t("얼음으로 연료를 만들면 여기서도 탱크를 채울 수 있어요."), {}])

	# 확장: 채굴기 ↔ 정제기 ↔ 연구소 ↔ 부품 공장을 균형 있게 늘린다.
	if refiners > 0 and labs > 0:
		if ore_miners < refiners + 1 and not free["ore"].is_empty():
			plan.append(["miner", Say.t("광석을 더 빨리 캘 수 있어요."), free["ore"][0]])
		var ore_rate: int = ore_miners * (int(_balance.building("miner").get("mine", 2)) + _balance.mining_bonus(unlocked))
		var ore_per_refiner: int = maxi(1, int(_balance.building("refiner").get("inputs", {}).get("ore", 2)))
		if refiners * ore_per_refiner < ore_rate:
			plan.append(["refiner", Say.t("캐낸 광석을 남기지 않고 바꿀 수 있어요."), {}])
		if labs < mini(int(config.get("max_labs", 3)), refiners):
			plan.append(["lab", Say.t("연구가 더 빨라져요."), {}])
		if _allowed("assembler", unlocked) and int(mined.get("silicon", 0)) > 0 \
				and int(counts.get("assembler", 0)) < mini(int(config.get("max_assemblers", 2)), int((refiners + 1) / 2)):
			plan.append(["assembler", Say.t("부품이 많으면 더 빨리 지을 수 있어요."), {}])

	var spare: int = int(report["power_supply"]) - int(report["power_demand"])
	var seen := {}
	for entry: Array in plan:
		var type: String = entry[0]
		var reason: String = entry[1]
		var deposit: Dictionary = entry[2]
		var need: int = -int(_balance.building(type).get("power", 0))
		if need > 0 and spare < need:
			reason = Say.t("%s 돌릴 전기가 %d 모자라요.") % [Korean.josa(_balance.building_name(type), "을"), need - spare]
			type = "solar"
			deposit = {}
		var key := "%s:%s" % [type, deposit.get("id", "")]
		if seen.has(key):
			continue
		seen[key] = true
		var recommendation := _make(state, colony, type, reason, deposit)
		if not recommendation.is_empty():
			recommendations.append(recommendation)
	return recommendations


## 가장 가까운 빈 건설 칸. 없으면 (-1, -1).
func free_cell(colony: Dictionary) -> Vector2i:
	var occupied := {}
	for building: Dictionary in colony["buildings"]:
		occupied[int(building["grid_y"]) * Terrain.GRID + int(building["grid_x"])] = true
	for deposit: Dictionary in colony["deposits"]:
		occupied[int(deposit["grid_y"]) * Terrain.GRID + int(deposit["grid_x"])] = true
	for home: int in Terrain.native_cells(colony["body_id"], colony["seed"], colony["generator_version"],
			_balance.native_count(colony["body_id"]), colony["deposits"]):
		occupied[home] = true
	for wild: int in Scenery.cells(colony["body_id"], colony["seed"], colony["generator_version"],
			_balance.native_count(colony["body_id"]), colony["deposits"]):
		occupied[wild] = true
	for stand: int in Scenery.stand_cells(colony["body_id"], colony["seed"], colony["generator_version"],
			_balance.native_count(colony["body_id"]), colony["deposits"]):
		occupied[stand] = true
	var landmark: Vector2i = Terrain.landmark_spot(colony["body_id"], colony["seed"], colony["generator_version"],
			_balance.native_count(colony["body_id"]), colony["deposits"])
	if landmark.x >= 0:
		for step: int in [0, 1, Terrain.GRID, Terrain.GRID + 1]:
			occupied[landmark.y * Terrain.GRID + landmark.x + step] = true
	var mask: PackedByteArray = Terrain.buildable_mask(colony["body_id"], colony["seed"], colony["generator_version"])
	for cell: int in _ordered_cells():
		if mask[cell] == 1 and not occupied.has(cell):
			return Vector2i(cell % Terrain.GRID, int(cell / Terrain.GRID))
	return Vector2i(-1, -1)


func _make(state: Dictionary, colony: Dictionary, type: String, reason: String, deposit: Dictionary) -> Dictionary:
	var cell := Vector2i(-1, -1)
	if not deposit.is_empty():
		cell = Vector2i(int(deposit["grid_x"]), int(deposit["grid_y"]))
	else:
		cell = free_cell(colony)
	if cell.x < 0:
		return {}
	var problem: Dictionary = _colony.placement_problem(state, colony["id"], type, cell.x, cell.y)
	if problem["code"] != "OK":
		return {}
	var shortage: Dictionary = _colony.cost_shortage(colony, type)
	return {
		"building_type": type, "name": _balance.building_name(type),
		"grid_x": cell.x, "grid_y": cell.y, "deposit_id": problem["deposit_id"],
		"reason": reason, "affordable": shortage.is_empty(), "shortage": shortage,
		"command": {
			"type": "BUILD", "colony_id": colony["id"], "building_type": type,
			"grid_x": cell.x, "grid_y": cell.y, "deposit_id": problem["deposit_id"],
		},
	}


func _allowed(type: String, unlocked: Array) -> bool:
	if not _balance.has_building(type):
		return false
	var required: String = _balance.required_upgrade(type)
	return required.is_empty() or required in unlocked


## 자원별 채굴기 수.
func _mined_resources(colony: Dictionary) -> Dictionary:
	var mined := {}
	for building: Dictionary in colony["buildings"]:
		if building["deposit_id"] == null:
			continue
		for deposit: Dictionary in colony["deposits"]:
			if deposit["id"] == building["deposit_id"]:
				mined[deposit["resource"]] = int(mined.get(deposit["resource"], 0)) + 1
	return mined


## 채굴기가 없고 매장량이 남은 노드를 자원별로, 착륙장에서 가까운 순으로.
func _free_deposits(colony: Dictionary) -> Dictionary:
	var used := {}
	for building: Dictionary in colony["buildings"]:
		if building["deposit_id"] != null:
			used[building["deposit_id"]] = true
	var free := {"ore": [], "ice": [], "silicon": []}
	for deposit: Dictionary in colony["deposits"]:
		if used.has(deposit["id"]) or int(deposit["remaining"]) <= 0 or not free.has(deposit["resource"]):
			continue
		free[deposit["resource"]].append(deposit)
	for resource: String in free:
		free[resource].sort_custom(_closer_to_pad)
	return free


static func _closer_to_pad(a: Dictionary, b: Dictionary) -> bool:
	var da := _pad_distance(int(a["grid_x"]), int(a["grid_y"]))
	var db := _pad_distance(int(b["grid_x"]), int(b["grid_y"]))
	if da != db:
		return da < db
	return str(a["id"]) < str(b["id"])


static func _pad_distance(grid_x: int, grid_y: int) -> int:
	var dx := 2 * grid_x - (Terrain.PAD_MIN + Terrain.PAD_MAX)
	var dy := 2 * grid_y - (Terrain.PAD_MIN + Terrain.PAD_MAX)
	return dx * dx + dy * dy


## 착륙장에서 가까운 순으로 정렬한 칸 번호(착륙장 제외).
static func _ordered_cells() -> Array:
	if not _cell_order.is_empty():
		return _cell_order
	var keyed: Array = []
	for grid_y: int in range(Terrain.GRID):
		for grid_x: int in range(Terrain.GRID):
			if Terrain.is_pad(grid_x, grid_y):
				continue
			keyed.append(_pad_distance(grid_x, grid_y) * 4096 + grid_y * Terrain.GRID + grid_x)
	keyed.sort()
	for key: int in keyed:
		_cell_order.append(key % 4096)
	return _cell_order
