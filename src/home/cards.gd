extends RefCounted
## 받은 그림 엽서를 이 기기에 모아 둔다. 여행의 저장과 따로 두어, 어느 여행에서든 다시 놀러 갈 수 있다.
##   한 장 {"id", "words"(접힌 바이트), "photo"(작은 사진, JPG), "when"(받은 날, 유닉스 초), "marks"{푯말: 가장 좋은 기록}, "won"[상을 받은 푯말], "reply"(답장의 번호), "last"(마지막으로 다녀온 때)}
## 친구의 답장은 그 엽서를 부친 여행을 이어 할 때까지 여기서 기다린다. 이 기기에서 부친 엽서의 번호도 적어 두어, 내 엽서로는 상을 받지 않는다.

const Postcard := preload("res://src/home/postcard.gd")
const Stand := preload("res://src/home/stand.gd")
const MOST := 24
const SENT := 128

static var path := "user://postcards.cfg"          ## 검사할 때는 다른 파일로 바꾼다
static var _cards: Array = []
static var _replies: Array = []        ## 아직 여행에 적지 않은 답장의 접힌 바이트
static var _sent: Array = []
static var _loaded := false


static func use(other: String) -> void:
	path = other
	_loaded = false


## 새로 받은 것부터
static func all() -> Array:
	_ensure()
	return _cards


static func of(id: int) -> Dictionary:
	for card: Dictionary in all():
		if card["id"] == id:
			return card
	return {}


## 읽은 엽서를 모은다. 벌써 있으면 앞으로 옮긴다. 가득 차면 가장 오래된 것이 나간다
static func add(id: int, words: PackedByteArray, when: int, photo: PackedByteArray = PackedByteArray()) -> Dictionary:
	var card := of(id)
	if card.is_empty():
		card = {"id": id, "words": words, "photo": photo, "when": when, "marks": {}, "won": [], "reply": randi() & Postcard.ID, "last": 0}
	elif not photo.is_empty():
		card["photo"] = photo
	_cards.erase(card)
	_cards.push_front(card)
	_cards = _cards.slice(0, MOST)
	_save()
	return card


## 이 기기에서 부친 엽서
static func mine(id: int) -> void:
	_ensure()
	_sent.erase(id)
	_sent.append(id)
	_sent = _sent.slice(-SENT)
	_save()


static func is_mine(id: int) -> bool:
	_ensure()
	return id in _sent


static func replies() -> Array:
	_ensure()
	return _replies


static func hold_reply(words: PackedByteArray) -> void:
	_ensure()
	if words not in _replies:
		_replies.append(words)
		_replies = _replies.slice(-MOST)
		_save()


static func drop_reply(words: PackedByteArray) -> void:
	_ensure()
	_replies.erase(words)
	_save()


static func drop(id: int) -> void:
	_ensure()
	_cards = _cards.filter(func(card: Dictionary) -> bool: return card["id"] != id)
	_save()


static func visited(id: int, when: int) -> void:
	var card := of(id)
	if not card.is_empty():
		card["last"] = when
		_save()


## 엽서의 행성에서 놀이를 했다. 이겨서 처음 받는 상이면 그 연료를 돌려준다
static func played(id: int, play: Dictionary, mark: int) -> int:
	var card := of(id)
	if card.is_empty():
		return 0
	var stand: int = play["id"]
	if not card["marks"].has(stand) or Stand.better(play, mark, card["marks"][stand]):
		card["marks"][stand] = mark
	var prize := 0
	if Stand.beats(play, mark) and stand not in card["won"]:
		card["won"].append(stand)
		prize = int(play["fuel"]) if not is_mine(id) else 0
	_save()
	return prize


static func _ensure() -> void:
	if _loaded:
		return
	_loaded = true
	_cards = []
	_replies = []
	_sent = []
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return
	var kept: Variant = file.get_value("cards", "all", [])
	for card: Variant in kept if kept is Array else []:
		if card is Dictionary and card.get("words") is PackedByteArray and card.get("marks") is Dictionary and card.get("won") is Array and ["id", "when", "reply", "last"].all(func(key: String) -> bool: return typeof(card.get(key)) == TYPE_INT) \
				and Postcard.unpack(card["words"]).get("id") == card["id"]:
			_cards.append(card)
	var waiting: Variant = file.get_value("cards", "replies", [])
	_replies = waiting.filter(func(words: Variant) -> bool: return words is PackedByteArray and Postcard.unpack(words).get("kind") == "reply") if waiting is Array else []
	var sent: Variant = file.get_value("cards", "sent", [])
	_sent = sent.filter(func(id: Variant) -> bool: return typeof(id) == TYPE_INT) if sent is Array else []


static func _save() -> void:
	var file := ConfigFile.new()
	file.set_value("cards", "all", _cards)
	file.set_value("cards", "replies", _replies)
	file.set_value("cards", "sent", _sent)
	file.save(path)
