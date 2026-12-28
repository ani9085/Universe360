extends "res://src/bond/outing.gd"
## 주소가 지워진 편지의 규칙(글과 단서는 src/content/lost_mail.gd).
##   LOST_TAKE{letter}      가방에 넣는다. 다른 편지를 들고 있으면 바꾸어 든다. 보여 준 곳은 편지마다 따로 남는다
##   LOST_SHOW{place_id}    그곳 이웃에게 보여 준다. 받는 이가 아니면 여기까지 온 연료를 채워 주고 얼룩을 조금 닦아 준다
##   LOST_SHELVE{}          주인을 찾은 봉투를 지구의 분류대에 꽂는다

const LostMail := preload("res://src/content/lost_mail.gd")


func apply(state: Dictionary, command: Dictionary) -> Dictionary:
	match command.get("type"):
		"LOST_TAKE":
			return _lost_take(state, command)
		"LOST_SHOW":
			return _lost_show(state, command)
		"LOST_SHELVE":
			return _lost_shelve(state)
	return super.apply(state, command)


func _lost_take(state: Dictionary, command: Dictionary) -> Dictionary:
	var letter := LostMail.of(command.get("letter"))
	if letter.is_empty() or letter["id"] in state["lost"]["done"]:
		return _error(state, "INVALID_TARGET", Say.t("그런 편지는 없어요."))
	if not LostMail.open(state, _worlds.world_ids()) or not LostMail.can_find(state, letter):
		return _error(state, "LOCKED", Say.t("아직 단서가 모자라요. 이웃을 더 만나면 읽을 수 있어요."))
	var next := state.duplicate(true)
	next["lost"]["held"] = letter["id"]
	next["lost"]["spent"] = 0
	return Schema.result(true, "OK", "", next)


func _lost_show(state: Dictionary, command: Dictionary) -> Dictionary:
	var place_id: String = command["place_id"]
	var letter := LostMail.held(state)
	if letter.is_empty():
		return _error(state, "INVALID_TARGET", Say.t("지금은 들고 있는 지워진 편지가 없어요."))
	if place_id == Schema.EARTH or Schema.bond_of(state, place_id)["greeted"].is_empty():
		return _error(state, "LOCKED", Say.t("먼저 인사를 나누면 편지를 보여 줄 수 있어요."))
	if place_id in LostMail.asked(state, letter["id"]):
		return _error(state, "INVALID_TARGET", Say.t("이곳에는 벌써 보여 줬어요."))
	var next := state.duplicate(true)
	var lost: Dictionary = next["lost"]
	var spent: int = int(lost["spent"])
	lost["spent"] = 0
	if letter["to"] != place_id:
		if not lost["asked"].has(letter["id"]):
			lost["asked"][letter["id"]] = []
		lost["asked"][letter["id"]].append(place_id)
		var filled := _add_fuel(next, spent)
		return Schema.result(true, "OTHER", Say.t("여기까지 온 연료 %s 이웃이 채워 줬어요.") % Korean.josa(str(filled), "을") if filled > 0 else "", next)
	lost["held"] = ""
	lost["asked"].erase(letter["id"])
	lost["done"].append(letter["id"])
	var points: int = _balance.bond_points("lost") + (int(letter["stars"]) - 1) * _balance.bond_points("lost_star")
	var message := Say.t("지워진 편지의 주인을 찾았어요. %s") % _gain_text(_add_points(next, place_id, points))
	Schema.add_log(next, "LOST", message, place_id)
	return Schema.result(true, "FOUND", message, next)


func _lost_shelve(state: Dictionary) -> Dictionary:
	if state["ship"]["body_id"] != Schema.EARTH or state["ship"]["mode"] != Schema.SURFACE:
		return _error(state, "INVALID_MODE", Say.t("분류대는 지구 우체국에 있어요."))
	var next := state.duplicate(true)
	next["lost"]["shelf"] = next["lost"]["done"].size()
	return Schema.result(true, "OK", "", next)
