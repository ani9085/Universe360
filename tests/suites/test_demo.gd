extends RefCounted
## 체험판: 갈 수 있는 네 곳, 편지 세 통 다음의 할 일, 정식 게임으로 이어지는 저장.

const Schema := preload("res://src/contracts/schema.gd")
const Demo := preload("res://src/core/demo.gd")
const LostMail := preload("res://src/content/lost_mail.gd")
const VENUS := "sol.venus"
const MERCURY := "sol.mercury"


static func run(t: RefCounted) -> void:
	var was := Demo.on
	Demo.on = true
	Demo.over = false
	_places(t)
	_errand(t)
	_postage(t)
	_carries_on(t)
	Demo.on = was
	Demo.over = false


static func _places(t: RefCounted) -> void:
	t.suite("demo — 네 곳만 다닌다")
	var game: RefCounted = t.session()
	for place: String in game.worlds.world_ids():
		var quote: Dictionary = game.navigation.quote(game.state(), place)
		if place == Schema.EARTH:
			continue
		t.eq(quote["code"] == "DEMO", place not in Demo.PLACES, "%s: %s" % [place, "떠날 수 있다" if place in Demo.PLACES else "정식 게임에서 간다고 알린다"])
	t.code(game.dispatch({"type": "TRAVEL", "body_id": MERCURY}), "DEMO", "명령으로도 떠나지 못한다")
	t.code(game.dispatch({"type": "TRAVEL", "body_id": MERCURY, "drift": true}), "DEMO", "연료가 모자란 채로 떠나는 길도 막힌다")
	t.ok(game.dispatch({"type": "TRAVEL", "body_id": Schema.MARS})["ok"], "화성으로는 떠난다")


## 지구에서 떠나 세 통을 전한 여행
static func _delivered(t: RefCounted) -> RefCounted:
	var game: RefCounted = t.session()
	for index: int in range(Demo.LETTERS):
		var post: Dictionary = game.worlds.letter(index)
		t.teleport(game, post["to"])
		t.ok(game.dispatch({"type": "DELIVER", "place_id": post["to"]})["ok"], "%d번째 편지: %s" % [index + 1, post["to_name"]])
	return game


static func _errand(t: RefCounted) -> void:
	t.suite("demo — 세 통 다음에는 달로 돌아가 봉투를 보여 준다")
	var game := _delivered(t)
	var post: Dictionary = game.bond.delivery(game.state())
	t.eq([post["to"], post["shows"]], [Schema.MOON, true], "다음 할 일은 절구에게 봉투를 보이는 것")
	t.eq(game.missions.current(game.state())["id"], "go:demo", "먼저 달로 떠나라고 한다")
	t.teleport(game, Schema.MOON)
	t.eq(game.missions.current(game.state())["id"], "show:demo", "달에 내리면 봉투를 보이라고 한다")
	t.ok(not game.dispatch({"type": "DELIVER", "place_id": Schema.MOON})["ok"], "봉투 보이기는 편지로 세지 않는다")
	t.eq(int(game.state()["mail"]), Demo.LETTERS, "전한 편지는 세 통 그대로")
	t.ok(not LostMail.open(game.state(), game.worlds.world_ids()), "주소가 지워진 편지는 맡지 않는다. 주인들이 체험판 밖에 산다")
	Demo.over = true
	t.eq([game.worlds.delivery_count(), game.bond.delivery(game.state()), game.missions.current(game.state())], [Demo.LETTERS, {}, {}], "끝 장면을 본 다음에는 남은 할 일이 없다")
	Demo.over = false


static func _postage(t: RefCounted) -> void:
	t.suite("demo — 연료가 모자라도 달로 돌아올 수 있다")
	var game := _delivered(t)
	t.teleport(game, VENUS)
	t.patch(game, func(state: Dictionary) -> void:
		state["bonds"][VENUS]["plays"] = 0
		state["bonds"][VENUS]["greeted"] = [0])
	t.fuel(game, 0)
	t.ok(not game.navigation.quote(game.state(), Schema.MOON)["ok"], "연료 0 으로는 떠나지 못한다")
	t.patch(game, func(state: Dictionary) -> void: state["bonds"][VENUS]["plays"] = 1)
	game.dispatch({"type": "GREET", "place_id": VENUS, "neighbour_id": 1})
	t.fuel(game, 0)
	var quote: Dictionary = game.navigation.quote(game.state(), Schema.MOON)
	t.ok(quote["ok"] and quote["help"] > 0, "놀이 한 판과 인사 한 번이면 우체국이 우표값을 낸다")


static func _carries_on(t: RefCounted) -> void:
	t.suite("demo — 저장은 정식 게임에서 네 번째 편지로 이어진다")
	var game := _delivered(t)
	game.save_store.delete_all()
	t.ok(game.save_game()["ok"], "체험판에서 저장한다")
	Demo.on = false
	var full: RefCounted = t.session(5)
	t.ok(full.load_game()["ok"], "정식 게임에서 불러온다")
	t.eq(full.bond.delivery(full.state())["id"], "d04", "네 번째 편지부터다")
	t.eq(full.missions.current(full.state())["id"], "go:d04", "할 일도 수성으로 떠나기다")
	t.ok(full.navigation.quote(full.state(), MERCURY)["code"] != "DEMO", "이제 다른 별로도 떠난다")
	t.eq(full.worlds.delivery_count(), 25, "편지는 모두 스물다섯 통")
	Demo.on = true
	t.ok(not Demo.beyond(full.state()), "체험판에서 하던 여행은 체험판에서도 이어 한다")
	t.patch(full, func(state: Dictionary) -> void: state["mail"] = 4)
	t.ok(Demo.beyond(full.state()), "네 통을 전한 여행은 정식 게임의 것이다")
	t.patch(full, func(state: Dictionary) -> void:
		state["mail"] = 2
		state["ship"]["body_id"] = MERCURY)
	t.ok(Demo.beyond(full.state()), "체험판이 다니지 않는 곳에 가 있는 여행도 그렇다")
