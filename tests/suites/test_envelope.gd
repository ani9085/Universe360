extends RefCounted
## 첫 편지의 봉투: 국장님과의 인사와 따로 적히는지, 어느 길로 가도 봉투를 받고 떠나는지, 막다른 길이 없는지.

const Schema := preload("res://src/contracts/schema.gd")
const Wire := preload("res://src/link/wire.gd")
const Shared := preload("res://src/link/shared_trip.gd")

const EARTH := "sol.earth"
const MOON := "sol.earth.moon"


static func run(t: RefCounted) -> void:
	_greeted_only(t)
	_map_first(t)
	_away(t)
	_with_friends(t)
	_old_save(t)


static func _fresh(t: RefCounted) -> RefCounted:
	var game: RefCounted = t.Session.new(t.TEST_SAVE)
	game.autosave_enabled = false
	game.begin(2027, "haru")
	return game


## 길 A: 국장님과 인사하고, 편지를 받기 전에 종이를 덮었다.
static func _greeted_only(t: RefCounted) -> void:
	t.suite("envelope — 인사만 하고 돌아섰을 때")
	var game := _fresh(t)
	t.ok(game.dispatch({"type": "GREET", "place_id": EARTH, "neighbour_id": 0})["ok"], "국장님과 인사한다")
	t.eq(game.state()["first_letter"], false, "인사했다고 봉투를 받은 것은 아니다")
	t.eq(game.missions.current(game.state())["id"], "greet_chief", "할 일도 아직 '첫 편지를 받아요' 다")
	t.ok(game.dispatch({"type": "TAKE_LETTER"})["ok"] and game.state()["first_letter"], "다시 찾아가 가방에 넣는다")
	t.eq(game.missions.current(game.state())["id"], "go:d01", "그러면 달로 떠난다")
	var before: Dictionary = game.router.snapshot()
	t.ok(game.dispatch({"type": "TAKE_LETTER"})["ok"], "이미 받았어도 탈이 없다")
	t.eq(game.router.snapshot(), before, "두 번 받아도 그대로다")


## 길 B: 국장님을 만나지 않고 지도부터 폈다.
static func _map_first(t: RefCounted) -> void:
	t.suite("envelope — 지도부터 폈을 때")
	var game := _fresh(t)
	t.ok(game.navigation.quote(game.state(), MOON)["ok"], "지도의 달로 떠나기 단추는 켜져 있다")
	var before: Dictionary = game.router.snapshot()
	var refused: Dictionary = game.dispatch({"type": "TRAVEL", "body_id": MOON})
	t.code(refused, "NO_LETTER", "봉투 없이는 지구를 떠날 수 없다")
	t.ok(str(refused["message"]).contains("국장님"), "누가 가지고 있는지 알려 준다")
	t.eq(game.router.snapshot(), before, "거부 후 상태 불변")
	t.code(game.dispatch({"type": "TRAVEL", "body_id": "sol.mercury", "short": true}), "NO_LETTER", "모자란 채로 떠나는 길도 마찬가지다")
	t.ok(game.dispatch({"type": "TAKE_LETTER"})["ok"], "국장님과 인사하지 않았어도 떠나기 앞에 받을 수 있다")
	t.eq(Schema.bond_of(game.state(), EARTH)["greeted"], [], "인사한 것으로 적히지는 않는다")
	t.ok(game.dispatch({"type": "TRAVEL", "body_id": MOON})["ok"], "그리고 떠난다")
	game.router.step_ticks(int(game.state()["ship"]["travel_ticks_remaining"]))
	game.dispatch({"type": "LAND", "body_id": MOON})
	t.ok(game.dispatch({"type": "DELIVER", "place_id": MOON})["ok"], "절구에게 전한다")
	# 이륙해서 지구 둘레에 떠 있을 때도 받을 수 있다
	var up := _fresh(t)
	up.dispatch({"type": "TAKEOFF"})
	t.ok(up.dispatch({"type": "TAKE_LETTER"})["ok"] and up.dispatch({"type": "TRAVEL", "body_id": MOON})["ok"], "지구 둘레에 떠 있어도 받고 떠난다")


## 규칙으로는 생기지 않는 상태. 그래도 봉투 없이 전할 수 없고, 지구로 돌아와 받으면 된다.
static func _away(t: RefCounted) -> void:
	t.suite("envelope — 봉투 없이 지구를 떠나 있을 때")
	var game := _fresh(t)
	t.teleport(game, MOON)
	t.eq(game.state()["first_letter"], false, "봉투가 없다")
	t.code(game.dispatch({"type": "DELIVER", "place_id": MOON}), "NO_LETTER", "받지 않은 편지는 전할 수 없다")
	t.eq(game.state()["mail"], 0, "전한 편지는 그대로 0통")
	t.code(game.dispatch({"type": "TAKE_LETTER"}), "NO_LETTER", "달에서는 받을 수 없다")
	t.eq(game.missions.current(game.state())["place_id"], EARTH, "할 일은 지구를 가리킨다")
	t.fuel(game, 0)
	t.ok(game.dispatch({"type": "TRAVEL", "body_id": EARTH})["ok"], "연료가 없어도 지구로는 돌아갈 수 있다")
	game.router.step_ticks(int(game.state()["ship"]["travel_ticks_remaining"]))
	t.ok(game.dispatch({"type": "TAKE_LETTER"})["ok"] and game.dispatch({"type": "LAND", "body_id": EARTH})["ok"], "돌아오면 받는다")
	t.ok(game.dispatch({"type": "TRAVEL", "body_id": MOON})["ok"], "그리고 다시 달로 간다")


static func _with_friends(t: RefCounted) -> void:
	t.suite("envelope — 함께 여행할 때")
	t.ok(Wire.may_ask({"type": "TAKE_LETTER"}) and Wire.may_ask({"type": "READ_SLIP", "slip": "neighbour"}), "손님도 편지와 쪽지를 받을 수 있다")
	var host := _fresh(t)
	var guest: RefCounted = t.session(1)
	host.shared = Shared.new().setup(host, 0)
	guest.shared = Shared.new().setup(guest, 1)
	var to_guest: Array = []
	var to_host: Array = []
	host.shared.send.connect(func(kind: String, items: Array) -> void: to_guest.append([kind, items]))
	guest.shared.send.connect(func(kind: String, items: Array) -> void: to_host.append([kind, items]))
	var packed: Array = Wire.pack_state(host.state())
	t.ok(guest.shared.take_state(Wire.open_state(packed[0], packed[1])) and not guest.state()["first_letter"], "손님이 받은 여행에도 봉투는 아직 없다")
	# 둘이 거의 함께 받았다. 늦은 쪽도 탈이 없어야 한다
	t.ok(guest.dispatch({"type": "TAKE_LETTER"})["ok"], "손님이 국장님에게 봉투를 받는다")
	t.ok(host.dispatch({"type": "TAKE_LETTER"})["ok"], "선장도 떠나려다 봉투를 받는다")
	for word: Array in to_host:
		t.ok(host.shared.asked(1, word[1][0], word[1][1])[0], "손님의 부탁도 받아들여진다")
	for word: Array in to_guest:
		if word[0] == "did":
			t.ok(guest.shared.did(word[1][0], word[1][1], word[1][2]), "선장이 알린 일을 따라 한다")
	t.ok(host.state()["first_letter"] and guest.state()["first_letter"], "가방에는 하나만 들어 있다")
	t.eq(Wire.digest(guest.state()), Wire.digest(host.state()), "둘의 여행이 똑같다")
	t.ok(host.dispatch({"type": "TRAVEL", "body_id": MOON})["ok"], "선장이 달로 떠난다")
	host.shared = null
	guest.shared = null


## 첫 편지 칸이 없던 저장 파일을 불러온다. 지구에 있었으면 국장님이 건네고, 떠나 있었으면 가방에 있다.
static func _old_save(t: RefCounted) -> void:
	t.suite("envelope — 예전 저장을 이어서 할 때")
	for away: bool in [false, true]:
		var game := _fresh(t)
		game.dispatch({"type": "GREET", "place_id": EARTH, "neighbour_id": 0})
		if away:
			game.dispatch({"type": "TAKE_LETTER"})
			game.dispatch({"type": "TRAVEL", "body_id": MOON})
			game.router.step_ticks(2)
		var old: Dictionary = game.router.snapshot()
		old.erase("first_letter")
		old.erase("slips")
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(t.TEST_SAVE.get_base_dir()))
		var file := FileAccess.open(t.TEST_SAVE, FileAccess.WRITE)
		file.store_string(JSON.stringify(old))
		file.close()
		var again: RefCounted = t.Session.new(t.TEST_SAVE)
		again.autosave_enabled = false
		t.ok(again.load_game()["ok"], "예전 저장을 불러온다")
		t.eq(again.state()["first_letter"], away, "날아가던 중이면 가방에 있다" if away else "지구에 있었으면 국장님이 아직 가지고 있다")
		if not away:
			t.eq(again.missions.current(again.state())["id"], "greet_chief", "국장님에게 다시 가라고 한다")
		again.save_store.delete_all()
