extends RefCounted
## 같이 놀 때 오가는 말. 묶고 푸는 일과 '받아도 되는 말인가'만 본다. 화면도 연결도 모른다.
## 다른 컴퓨터에서 온 것은 믿지 않는다: 모르는 말, 너무 큰 말, 모양이 다른 말은 버린다.

const NUMBER := 6                        ## 오가는 말의 판 번호. 말의 모양이 바뀌면 올린다
const PORT := 47360
const CROWD := 4                         ## 한 방에 모이는 사람 수(방을 연 사람까지)
const SMALL := 16384                     ## 손님이 보내는 말의 크기 한도(바이트)
const LARGE := 4194304                   ## 방에서 보내는 말(여행 상태)의 크기 한도
const UNPACKED := 16777216

## 말마다 들어가는 것의 모양
const SHAPES := {
	"hello": [TYPE_INT, TYPE_STRING, TYPE_STRING, TYPE_INT],    ## 말의 판 번호, 게임 판, 고른 집배원, 이름표 번호(없으면 -1)
	"no": [TYPE_STRING],                                        ## 들어올 수 없는 까닭(full, version)
	"crew": [TYPE_INT, TYPE_ARRAY],                             ## 받는 사람의 자리, [[자리, 집배원, 이름표 번호], …]
	"hero": [TYPE_STRING],                                      ## 집배원을 바꾸고 싶어요
	"badge": [TYPE_INT],                                        ## 이름표를 바꿔 달았어요
	"start": [TYPE_STRING, TYPE_DICTIONARY],                    ## trip | race | game | duel, 고른 것
	"stop": [],                                                 ## 방으로 돌아가요
	"state": [TYPE_INT, TYPE_PACKED_BYTE_ARRAY],                ## 펼친 크기, 줄인 여행 상태
	"ask": [TYPE_INT, TYPE_DICTIONARY],                         ## 번호, 명령
	"did": [TYPE_INT, TYPE_INT, TYPE_DICTIONARY],               ## 한 사람, 번호, 명령
	"deny": [TYPE_INT, TYPE_STRING],                            ## 번호, 까닭 코드
	"tick": [TYPE_INT],                                         ## 지금 시각
	"check": [TYPE_INT, TYPE_STRING],                           ## 시각, 상태의 지문
	"lost": [],                                                 ## 지문이 달라요. 상태를 다시 보내 주세요
	"pose": [TYPE_INT, TYPE_STRING, TYPE_PACKED_BYTE_ARRAY],    ## 자리, 있는 곳, 몸짓
	"card": [TYPE_INT, TYPE_INT],                               ## 자리, 외계어 카드 번호
	"move": [TYPE_INT, TYPE_INT, TYPE_INT],                     ## 자리, 춤 번호(-1 이면 안 춤), 표정 번호(-1 이면 평소 얼굴)
	"lift": [],                                                 ## 로켓이 곧 떠나요
	"call": [TYPE_INT, TYPE_INT, TYPE_DICTIONARY],              ## 부르는 자리, 부름받는 자리, 놀이
	"reply": [TYPE_INT, TYPE_INT, TYPE_BOOL],                   ## 답하는 자리, 부른 자리, 같이 하는지
	"play": [TYPE_INT, TYPE_INT, TYPE_INT, TYPE_DICTIONARY],    ## 보낸 자리, 받을 자리(-1 모두), 몇 번째 판, 한 일
	"bye": [],
}
const FROM_GUEST: Array = ["hello", "hero", "badge", "ask", "lost", "pose", "card", "move", "call", "reply", "play", "bye"]
const FROM_HOST: Array = ["no", "crew", "start", "stop", "state", "did", "deny", "tick", "check", "pose", "card", "move", "lift", "call", "reply", "play", "bye"]
const QUICK: Array = ["pose"]            ## 하나쯤 빠져도 되는 말
## 손님이 부탁할 수 있는 일. 떠나고 내리는 일은 방을 연 선장이 정한다. 첫 편지는 누가 받아도 함께 쓰는 가방에 든다.
const GUEST_COMMANDS: Array = ["GREET", "GIFT", "COLLECT", "PLAY", "DELIVER", "GAZE", "DANCE", "DIG", "SPIN", "YARD", "STAMP", "READ_LETTER", "READ_CARD", "TRIP", "SLINGSHOT", "TAKE_LETTER", "READ_SLIP", "MARK", "LOST_TAKE", "LOST_SHOW", "LOST_SHELVE",
		"BUILD", "TRANSFER", "SET_AUTOPILOT", "HOME_PLAY", "HEAR", "PAPER_GET", "MAKER_MARK", "MAKER_PICK"]


## 한 마디뿐인 작별도 담지 못할 만큼 짧으면 풀기 전에 돌려보낸다.
static var _shortest := var_to_bytes(["bye"]).size()


static func pack(kind: String, items: Array = []) -> PackedByteArray:
	return var_to_bytes([kind] + items)


## 받은 바이트를 푼다. 받아들일 수 없으면 빈 배열.
static func read(bytes: PackedByteArray, from_host: bool) -> Array:
	if bytes.size() < _shortest or bytes.size() > (LARGE if from_host else SMALL):
		return []
	var got: Variant = bytes_to_var(bytes)          # 스크립트나 물건은 풀지 않는다
	if not got is Array or got.is_empty() or not got[0] is String:
		return []
	var kind: String = got[0]
	if kind not in (FROM_HOST if from_host else FROM_GUEST):
		return []
	var shape: Array = SHAPES[kind]
	if got.size() != shape.size() + 1:
		return []
	for number: int in range(shape.size()):
		if typeof(got[number + 1]) != shape[number]:
			return []
		if got[number + 1] is String and got[number + 1].length() > 80:
			return []
		if got[number + 1] is Dictionary and not plain(got[number + 1]):
			return []
	return got


## 수·글·참거짓·칸 자리만 담긴 작은 사전인가. 두 겹까지.
static func plain(given: Dictionary, deep: int = 2) -> bool:
	if given.size() > 16 or deep <= 0:
		return false
	for key: Variant in given:
		if not key is String or key.length() > 24 or not _simple(given[key], deep):
			return false
	return true


static func _simple(value: Variant, deep: int) -> bool:
	match typeof(value):
		TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_VECTOR2I:
			return true
		TYPE_FLOAT:
			return is_finite(value)
		TYPE_VECTOR2, TYPE_VECTOR3:
			return value.is_finite()
		TYPE_STRING:
			return value.length() <= 80
		TYPE_ARRAY:
			return value.size() <= 32 and value.all(func(one: Variant) -> bool: return _simple(one, deep - 1)) if deep > 0 else false
		TYPE_DICTIONARY:
			return plain(value, deep - 1)
	return false


## 손님의 부탁을 들어줘도 되는가(값이 맞는지는 규칙이 다시 본다)
static func may_ask(command: Dictionary) -> bool:
	return command.get("type") is String and command["type"] in GUEST_COMMANDS


# ───────────────────────── 여행 상태 ─────────────────────────

## 시간 우체통에 쓴 글은 선장이 저에게 보낸 편지라 남에게 보내지 않는다. 빛 편지도 진짜 날짜가 적혀 있어 보내지 않는다.
static func pack_state(state: Dictionary) -> Array:
	var bytes := var_to_bytes(_without_letter(state))
	return [bytes.size(), bytes.compress(FileAccess.COMPRESSION_ZSTD)]


static func open_state(big: int, packed: PackedByteArray) -> Dictionary:
	if big <= 0 or big > UNPACKED:
		return {}
	var bytes := packed.decompress(big, FileAccess.COMPRESSION_ZSTD)
	if bytes.size() != big:
		return {}
	var got: Variant = bytes_to_var(bytes)
	return got if got is Dictionary else {}


## 두 컴퓨터의 상태가 같은지 견주는 지문. 화면 말로 적힌 기록(log)은 말마다 다르므로 뺀다.
static func digest(state: Dictionary) -> String:
	var bare := _without_letter(state)
	for key: String in ["log", "paused", "speed"]:
		bare.erase(key)
	return _sorted(bare).md5_text().left(12)


static func _without_letter(state: Dictionary) -> Dictionary:
	var out := state.duplicate()
	if out.get("capsule") is Dictionary:
		out["capsule"] = (out["capsule"] as Dictionary).duplicate()
		out["capsule"]["text"] = "…"
	out["light"] = {}
	if not str(out.get("home", {}).get("name", "")).is_empty():      # 직접 적은 이름은 친구에게 보내지 않는다. 낱말로 지은 이름이 보인다
		out["home"] = (out["home"] as Dictionary).duplicate()
		out["home"]["name"] = ""
	return out


static func _sorted(value: Variant) -> String:
	if value is Dictionary:
		var keys: Array = value.keys()
		keys.sort_custom(func(a: Variant, b: Variant) -> bool: return str(a) < str(b))
		return "{%s}" % ",".join(keys.map(func(key: Variant) -> String: return "%s:%s" % [key, _sorted(value[key])]))
	if value is Array:
		return "[%s]" % ",".join(value.map(func(one: Variant) -> String: return _sorted(one)))
	return var_to_str(value)


# ───────────────────────── 걷는 모습 ─────────────────────────

const POSE_BYTES := 16

## way 서 있는 곳의 위쪽, heading 바라보는 쪽, speed 걸음, up 땅에서 뜬 높이(m), doing 하는 일
static func pack_pose(way: Vector3, heading: Vector3, speed: float, up: float, doing: int) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(POSE_BYTES)
	for axis: int in range(3):
		out.encode_s16(axis * 2, roundi(clampf(way[axis], -1.0, 1.0) * 32767.0))
		out.encode_s16(6 + axis * 2, roundi(clampf(heading[axis], -1.0, 1.0) * 32767.0))
	out.encode_u8(12, roundi(clampf(speed, 0.0, 2.0) * 100.0))
	out.encode_u8(13, roundi(clampf(up, 0.0, 25.0) * 10.0))
	out.encode_u8(14, clampi(doing, 0, 255))
	return out


static func read_pose(bytes: PackedByteArray) -> Dictionary:
	if bytes.size() != POSE_BYTES:
		return {}
	var way := Vector3(bytes.decode_s16(0), bytes.decode_s16(2), bytes.decode_s16(4)) / 32767.0
	var heading := Vector3(bytes.decode_s16(6), bytes.decode_s16(8), bytes.decode_s16(10)) / 32767.0
	if way.length() < 0.5 or heading.length() < 0.5:
		return {}
	return {"way": way.normalized(), "heading": heading.normalized(), "speed": bytes.decode_u8(12) / 100.0, "up": bytes.decode_u8(13) / 10.0, "doing": bytes.decode_u8(14)}
