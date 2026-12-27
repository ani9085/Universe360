extends RefCounted
## 온 세상 순위표. 에픽 온라인 서비스의 통계와 순위표를 쓴다. 들어가는 표와 부탁하는 길은 epic_rooms.gd 의 것을 함께 쓴다.
## 순위표를 펼치기 전에는 아무것도 묻지 않고, 기록은 사람이 올리기를 눌렀을 때만 나간다.
##
## 나가는 것은 셋뿐이다: 기록의 수, 나라 글자 둘, 이름표의 낱말 번호. 나라와 번호는 에픽이 순위에 붙여 주는 이름 칸에 담는다("KR01204").
## 에픽에는 나라별 순위가 없어서, 한 순위표를 받아 와 나라로 걸러 다시 매긴다. 에픽은 앞쪽 순위만 준다(1,000등쯤까지).

const Nicknames := preload("res://src/content/nicknames.gd")
const Countries := preload("res://src/content/countries.gd")
const IDS := {"jump": "jump_cm", "boxes": "mailboxes"}        ## 에픽 포털에 만들어 둔 통계와 순위표의 이름(둘을 같게 짓는다)
const LONG := 100                          ## 이보다 긴 순위표는 에픽이 끝까지 주지 않았을 수 있다
const GOOD := 0
const NOT_FOUND := 18                      ## 아직 아무도 올리지 않은 순위표

var _rooms: Node


func setup(rooms: Node) -> RefCounted:
	_rooms = rooms
	return self


func awake() -> bool:
	return _rooms.awake()


# ───────────────────────── 이름 칸 ─────────────────────────

static func seal(land: String, badge: int) -> String:
	return "%s%05d" % [land if Countries.has(land) else Countries.EARTH, badge + 1 if Nicknames.known(badge) else 0]


## 남이 보낸 이름 칸은 믿지 않는다: 아는 나라와 아는 낱말만 읽는다.
static func open_seal(words: String) -> Dictionary:
	var digits := words.substr(2)
	var land := words.left(2)
	if words.length() != 7 or not digits.is_valid_int() or digits.contains("-") or digits.contains("+"):
		return {"land": Countries.EARTH, "badge": Nicknames.NONE}
	var badge := int(digits) - 1
	return {"land": land if Countries.has(land) else Countries.EARTH, "badge": badge if Nicknames.known(badge) else Nicknames.NONE}


# ───────────────────────── 올리고 보기 ─────────────────────────

## 기록을 올린다. 에픽의 대답을 돌려준다(0 이면 잘 올라갔다).
func post(board: String, value: int, land: String, badge: int) -> int:
	var code: int = await _rooms.come_in(seal(land, badge))
	if code != GOOD:
		return code
	return _rooms.code_of(await _rooms.ask("stats_interface_ingest_stat", {
		"local_user_id": _rooms.me(), "target_user_id": _rooms.me(), "stats": [{"stat_name": IDS[board], "ingest_amount": value}],
	}))


## 순위표를 받아 온다: {code, rows: [{value, land, badge, mine}, …]} 기록이 좋은 차례
func top(board: String) -> Dictionary:
	var code: int = await _rooms.come_in()
	if code == GOOD:
		code = _rooms.code_of(await _rooms.ask("leaderboards_interface_query_leaderboard_ranks", {"local_user_id": _rooms.me(), "leaderboard_id": IDS[board]}))
	var rows: Array = []
	if code == GOOD:
		for one: Dictionary in _rooms.tell("leaderboards_interface_copy_all_leaderboard_records", {}):
			var row := open_seal(str(one.get("user_display_name", "")))
			row["value"] = int(one.get("score", 0))
			row["mine"] = str(one.get("user_id", "")) == _rooms.me()
			rows.append(row)
	return {"code": GOOD if code == NOT_FOUND else code, "rows": rows}


# ───────────────────────── 매기기 ─────────────────────────

## 방금 올린 내 기록을 끼워 넣는다. 에픽이 순위를 다시 매기는 데 시간이 걸려서, 올리자마자 받아 오면 빠져 있거나 옛 기록일 수 있다.
## 긴 순위표의 맨 끝보다 낮은 기록은 넣지 않는다. 에픽이 끝까지 주지 않은 것이라 몇 등인지 알 수 없다.
static func with_mine(rows: Array, value: int, land: String, badge: int) -> Array:
	var out := rows.duplicate(true)
	if value <= 0:
		return out
	var mine: Dictionary = {}
	var last := value
	for row: Dictionary in out:
		last = mini(last, row["value"])
		if row["mine"]:
			mine = row
	if mine.is_empty():
		if rows.size() >= LONG and last >= value:
			return out
		mine = {"mine": true, "value": 0}
		out.append(mine)
	mine["value"] = maxi(mine["value"], value)
	mine["land"] = land
	mine["badge"] = badge
	return out


## 순위를 매긴다. land 를 주면 그 나라 사람끼리만 견준다. 기록이 같으면 같은 순위다.
static func placed(rows: Array, land: String = "") -> Array:
	var out: Array = rows.filter(func(row: Dictionary) -> bool: return land.is_empty() or row["land"] == land).map(func(row: Dictionary) -> Dictionary: return row.duplicate())
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["value"] > b["value"])
	for number: int in range(out.size()):
		out[number]["rank"] = out[number - 1]["rank"] if number > 0 and out[number - 1]["value"] == out[number]["value"] else number + 1
	return out
