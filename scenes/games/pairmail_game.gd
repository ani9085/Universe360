extends "res://scenes/games/game_sheet.gd"
## 둘이서 한 통. 반으로 찢어진 봉투를 한 쪽씩 나눠 쥔다. 분류 담당은 단서를 읽어 그림 우표를 붙이고,
## 배달 담당은 그 우표를 보고 마당에서 받는 이를 찾는다. 셋째 칸은 잉크가 번져서 받는 이를 만나야 알 수 있다.
## 둘이 도장을 반쪽씩 누르면 하나의 소인이 된다. 통마다 역할을 바꾸고, 세 통이면 함께 기념 엽서를 찍는다.
## 규칙은 src/content/pairmail.gd 에 있다. '같이 놀기'에서만 하는 놀이라 서른여덟 가지에는 세지 않는다.

const Mail := preload("res://src/content/pairmail.gd")
const Half := preload("res://scenes/games/pairmail_half.gd")
const Art := preload("res://scenes/games/pairmail_art.gd")
const Neighbours := preload("res://scenes/surface/neighbours.gd")
const PlanetCard := preload("res://src/content/planet_card.gd")
const Fingers := preload("res://scenes/ui/fingers.gd")

const SPOTS := [-19.0, -11.4, -3.8, 3.8, 11.4, 19.0]      ## 이웃 여섯이 서는 x
const DESK := Vector2(23.0, 1.5)                            ## 분류 담당이 서는 자리(오른쪽 자리는 그대로, 왼쪽은 뒤집어서)
const START := Vector2(0, 5.0)
const PACE := 15.0
const NEAR := 6.4                      ## 이만큼 다가가면 무엇이 필요한지 보인다
const ROOM := 5.8                      ## 양쪽이 기뻐서 팔을 벌려도 겹치지 않는 거리
const ASIDE := 4.7                     ## 마당 가장자리에서 앞에 선 집배원의 모자가 이웃의 표정을 가리지 않게
const TOLD := 0.1                      ## 친구 기기에 자리를 알리는 틈(초)
const HIGH := 316.0                    ## 봉투 반쪽의 키
const TOP_EDGE := 96.0                 ## 가운데 별과 몇 번째 편지인지 알려 주는 종이 아래
const OPEN_SECONDS := 7.5              ## 받는 이가 편지를 여는 장면
const CARD_SECONDS := 5.2
const TURNED := 3.6                    ## 역할이 바뀐 쪽의 테두리를 밝혀 두는 시간(초)

const WRONG := {"face": "제 표정이랑 우표가 달라요!", "home": "제 고향은 거기가 아니에요!", "thing": "저는 그 물건이 필요 없어요!"}
const TOLD_GAP := {"home": "제 편지예요! 제 고향은 바로 여기예요.", "thing": "제 편지예요! 저는 이게 필요했어요.", "face": "제 편지예요! 지금 제 마음은 이래요."}

var mail: RefCounted
var _folk: Array = []                  ## 이웃 여섯의 인형
var _names: Array = []
var _halves: Array = []
var _homes: Dictionary = {}            ## 고향의 이름
var _photos: Array = []                ## 그리는 동안 사라지지 않게 쥐고 있는 사진
var _at: Array = [START, START]        ## 두 집배원의 자리
var _goals: Array = [Vector2.INF, Vector2.INF]
var _pace: Array = [0.0, 0.0]
var _face_to: Array = [Vector2(0, 20), Vector2(0, 20)]
var _aim := -1                         ## 배달 담당이 골라서 찾아간 이웃. 두 이웃 사이에 서도 이쪽을 본다
var _step := "work"                    ## work → open(받는 이가 편지를 연다) → card(기념 엽서)
var _clock := 0.0
var _speech := {}                      ## {who, words, left}
var _bubbles: Dictionary = {}          ## 이웃마다 지금 떠 있는 쪽지의 자리
var _prompt_box := Rect2()           ## 봉투 보여 주기 표지와 그 아래 이웃
var _prompt_for := -1
var _seen: Dictionary = {}             ## 가까이 가 본 이웃
var _since := 0.0
var _sent := Vector2.INF
var _flash := 0.0
var _met_list: Array = []              ## 오늘 편지를 받은 이웃들
var _places: Array = []                ## 편지가 닿은 곳의 이름
var _fact: Control
var _taps: Control
var _think: Array = [0.0, 0.0]
var _asked: Dictionary = {}            ## 스스로 놀 때, 이번 우표로 이미 물어본 이웃


func info() -> Dictionary:
	return {
		"style": "stage",
		"goal": Say.t("반으로 나뉜 봉투를 둘이서 완성해요."),
		"how": [],
		"keys": [],
		"why_title": Say.t("오늘 편지가 닿은 곳"),
		"why": "",
		"lines": {},
		"duo": {
			"only_team": true,
			"goal": Say.t("반으로 나뉜 봉투를 둘이서 완성해요."),
			"how": [
				Say.t("분류 담당은 단서를 읽고 그림 우표 두 장을 붙여요."),
				Say.t("배달 담당은 그 우표와 똑같은 이웃을 찾아가 봉투를 보여 줘요."),
				Say.t("번진 칸은 받는 이가 알려 줘요. 다 붙으면 도장을 반쪽씩 눌러요."),
				Say.t("시간은 넉넉해요. 한 통마다 역할을 바꿔요."),
			],
			"moves": [[["left", "right", "up", "down"], Say.t("고르기, 걷기")], [["act"], Say.t("붙이기, 보여 주기")]],
			"lines": {
				3: Say.t("말이 척척 통했어요. 세 통 모두 제 주인을 찾아갔어요!"),
				2: Say.t("서로 물어 가며 세 통을 모두 전했어요."),
				1: Say.t("헤매기도 했지만, 끝까지 함께라서 모두 전했어요."),
			},
		},
	}


# ───────────────────────── 차리기 ─────────────────────────

func prepare() -> void:
	mail = Mail.new().setup(_seed + _bout * 7919, first if duo else 0)
	_since = 0.0
	_sent = Vector2.INF
	_step = "work"
	_clock = 0.0
	_flash = 0.0
	_speech = {}
	_seen = {}
	_asked = {}
	_met_list = []
	_places = []
	_think = [1.0, 1.4]
	_drop_fact()
	stage.world.clear_band(stage.to_flat(-30.0, -4.0), stage.to_flat(30.0, -4.0), 15.0)
	_gather_folk()
	for side: int in range(2):
		var box := Clay.prop("postbox")
		stage.props.add_child(box)
		stage.put(box, (DESK.x + 2.6) * (-1.0 if side == 0 else 1.0), DESK.y - 4.6, 0.0, 14.0)
	_photos = []
	for home: String in Mail.HOMES:
		_homes[home] = Say.t(_main.session.catalog.short_name(home)) if _main != null else home
		_photos.append(Art.photo(home))
	for made: Control in _halves:
		made.queue_free()
	_halves = []
	for who: int in range(2):
		var made: Control = Half.new().setup(who)
		made.names = _homes
		_papers.add_child(made)
		_papers.move_child(made, 0)
		made.visible = false
		_halves.append(made)
	if Touch.on and _taps == null:
		_taps = Taps.new()
		_taps.game = self
		add_child(_taps)
	_seat_all(true)
	_lay_halves()
	_look_on(0.0)


func _gather_folk() -> void:
	_folk = []
	_names = []
	for slot: int in range(mail.cast.size()):
		var one: Dictionary = mail.cast[slot]
		var person_: Dictionary = _main.session.worlds.neighbour(one["home"], one["index"])
		var made: Array = Neighbours.figure_of(one["home"], one["index"], person_)
		var node: Node3D = stage._figure(made)
		stage.remove_child(node)
		stage.props.add_child(node)             # 판을 새로 차릴 때 함께 치워진다
		_folk.append(node)
		_names.append(Say.t(str(person_["name"])))
	_stand_folk()
	_dress_folk()


static func _spot(slot: int) -> Vector2:
	return Vector2(SPOTS[slot], -9.0 + absf(SPOTS[slot]) * 0.24)


func _stand_folk() -> void:
	for slot: int in range(_folk.size()):
		var spot := _spot(slot)
		stage.put(_folk[slot], spot.x, spot.y, spot.x * 0.35, 22.0)


## 통마다 이웃들의 마음이 바뀐다. 얼굴이 번진 통에서는 받는 이를 만나기 전까지 평소 얼굴이다
func _dress_folk() -> void:
	for slot: int in range(_folk.size()):
		if mail.over() or mail.plan()["gap"] == "face":
			_folk[slot].relax()
		else:
			_folk[slot].feel(mail.has(slot, "face"), 1.0e6)


## 이웃을 가리지 않게 가운데 쪽으로 비켜서 말을 거는 자리. 맨 가운데 둘은 사이가 좁아서 그 앞에 선다
static func _beside(slot: int) -> Vector2:
	var side := signf(SPOTS[slot])
	return _spot(slot) + (Vector2(-ASIDE * side, 3.52) if absf(SPOTS[slot]) > 4.0 else Vector2(-3.45 * side, 4.92))


static func _desk(who: int) -> Vector2:
	return Vector2(DESK.x * (-1.0 if who == 0 else 1.0), DESK.y)


## 분류 담당은 제 우체통 옆에, 배달 담당은 마당 앞에 선다
func _seat_all(now: bool) -> void:
	for who: int in range(2):
		var home: Vector2 = _desk(who) if who == mail.sorter() else START
		if now:
			_at[who] = home
			_goals[who] = Vector2.INF
			_pace[who] = 0.0
			_face_to[who] = Vector2(0, 20)
			_stand(who)
		else:
			_goals[who] = home


func _stand(who: int) -> void:
	var look: Vector2 = _face_to[who]
	stage.put(seat_figure(who), _at[who].x, _at[who].y, look.x, look.y)


func begin() -> void:
	_drop_fact()
	_tag_goal.visible = true
	for made: Control in _halves:
		made.visible = true
		Ui.enter(made)
	_new_letter()


func _new_letter() -> void:
	_step = "work"
	_clear_papers()
	_clock = 0.0
	_aim = -1
	_speech = {}
	_seen = {}
	_asked = {}
	_think = [0.9, 1.2]
	_dress_folk()
	_lay_halves()
	for who: int in range(2):
		var made: Control = _halves[who]
		made.mail = mail
		made.easy = easy
		made.joined = false
		made.stamped = false
		made.asks_seal = false
		made.flying = {}
		made.shaking = {}
		var sorts: bool = mail.sorter() == who
		made.closed = sorts and duo and not is_mine(who)
		made.title = "%s · %s" % [seat_name(who), Say.t("분류 담당") if sorts else Say.t("배달 담당")]
		made.cursor = Vector2i(0, 0) if sorts and not made.closed and not by_finger(who) else Vector2i(-1, -1)
		made.turned = TURNED if sorts and mail.round > 0 else 0.0
	var marks: Array = []
	for number: int in range(Mail.LETTERS):
		marks.append(2 if number < mail.round else 0)
	pips(Mail.LETTERS, marks, Say.t("%d번째 편지") % (mail.round + 1))
	_tell_all()


func refit() -> void:
	super()
	_lay_halves()


func _layout() -> void:
	super()
	if not _halves.is_empty():
		_lay_halves()


## 두 쪽을 화면 아래에 나란히 놓는다. 붙은 다음에는 가운데에서 맞닿는다
func _lay_halves() -> void:
	if _halves.is_empty() or size.x < 10.0:
		return
	var edge := Touch.side + 14.0
	var wide := minf((size.x - edge * 2.0 - 44.0) * 0.5, 960.0)
	var high := minf(HIGH + (40.0 if Touch.on else 0.0), size.y * 0.4)      # 손가락으로 누르는 우표는 조금 더 크게
	for who: int in range(2):
		var made: Control = _halves[who]
		made.size = Vector2(wide, high)
		made.words = int(clampf(18.0 * Touch.grow, 18.0, 22.0))
		made.position = _half_home(who, _step == "open")
		made.queue_redraw()


func _half_home(who: int, joined: bool) -> Vector2:
	var wide: float = _halves[who].size.x
	var y: float = size.y - _halves[who].size.y - 16.0
	var gap := 0.0 if joined else maxf(size.x * 0.5 - wide - Touch.side - 14.0, 12.0)
	return Vector2(size.x * 0.5 - wide - gap, y) if who == 0 else Vector2(size.x * 0.5 + gap, y)


## 두 사람에게 지금 할 일을 적어 준다
func _tell_all() -> void:
	for who: int in range(2):
		var made: Control = _halves[who]
		var sorts: bool = mail.sorter() == who
		if _step == "open":
			made.told = Say.t(Mail.NOTES[mail.answer("face")])
		elif mail.ready_to_seal():
			made.told = Say.t("다 붙었어요! 도장의 반쪽을 눌러요.") if not mail.halves[who] else Say.t("%s 누르기를 기다려요.") % Korean.josa(seat_name(1 - who), "이")
		elif sorts:
			made.told = Say.t("단서는 %s 읽고 있어요.") % Korean.josa(seat_name(who), "이")
		elif mail.met:
			made.told = Say.t("받는 이를 찾았어요! 마지막 우표를 기다려요.")
		elif mail.set_out():
			made.told = Say.t("우표와 똑같은 이웃을 찾아 봉투를 보여 줘요.")
		else:
			made.told = Say.t("우표 두 장이 붙으면 떠나요. 먼저 이웃들을 둘러봐도 좋아요.")
		made.asks_seal = _step == "work" and mail.ready_to_seal()
		made.stamped = mail.halves[who]
		made.queue_redraw()


# ───────────────────────── 누르기 ─────────────────────────

func press_by(who: int, name_: String) -> void:
	if _step != "work":
		if name_ == "act":
			_skip()
		return
	if mail.ready_to_seal():
		if name_ == "act":
			_press_seal(who)
	elif who == mail.sorter():
		_choose(who, name_)
	elif name_ == "act":
		_show_letter(_nearest())
	else:
		_goals[who] = Vector2.INF


## 글쇠로 우표를 고른다
func _choose(who: int, name_: String) -> void:
	var made: Control = _halves[who]
	var lines: Array = made.lines()
	if made.cursor.x < 0:                 # 화면을 누르며 하다가 게임패드를 잡으면, 첫 번째는 고르는 자리만 보여 준다
		made.cursor = Vector2i(0, 0)
		Sfx.play("tick", 0.5)
		made.queue_redraw()
		return
	var row: int = clampi(made.cursor.y, 0, lines.size() - 1)
	var slot: int = made.cursor.x
	match name_:
		"left": slot -= 1
		"right": slot += 1
		"up": row = maxi(row - 1, 0)
		"down": row = mini(row + 1, lines.size() - 1)
		"act":
			var key: String = lines[row]["key"]
			_paste(who, key, mail.drawer(key)[clampi(slot, 0, lines[row]["many"] - 1)])
			return
	made.cursor = Vector2i(posmod(slot, lines[row]["many"]) if name_ in ["left", "right"] else mini(slot, lines[row]["many"] - 1), row)
	Sfx.play("tick", 0.5)
	made.queue_redraw()


## 게임패드를 잡은 사람에게는 고르는 자리를 보이고, 화면을 누르는 사람에게서는 치운다.
func hands_changed() -> void:
	for who: int in range(_halves.size()):
		var made: Control = _halves[who]
		if mail == null or mail.sorter() != who or made.closed:
			continue
		if by_finger(who):
			made.cursor = Vector2i(-1, -1)
		elif made.cursor.x < 0:
			made.cursor = Vector2i(0, 0)
		made.queue_redraw()


func touch(at: Vector2, kind: String) -> void:
	if kind != "down":
		return
	if _step != "work":
		_skip()
		return
	for who: int in range(2):
		var made: Control = _halves[who]
		if not Rect2(made.position, made.size).has_point(at):
			continue
		if not is_mine(who):
			return
		if mail.ready_to_seal():
			_press_seal(who)
		elif who == mail.sorter():
			var pick: Array = made.pick_at(at - made.position)
			if not pick.is_empty():
				_paste(who, pick[0], pick[1])
		return
	var carrier: int = mail.carrier()
	if not is_mine(carrier) or mail.met:
		return
	# 이웃을 누르면 그 앞으로 가고, 앞에서 한 번 더 누르면 봉투를 보여 준다
	var slot := _target_at(at)
	if slot >= 0:
		if _nearest() == slot:
			_show_letter(slot)
		else:
			_aim = slot
			_goals[carrier] = _beside(slot)
		return
	_aim = -1
	_goals[carrier] = _inside_yard(_ground_at(at))


func _target_at(at: Vector2) -> int:
	# 가까이에서 세 칸으로 넓어지거나 안내지 아래로 내려온 종이도 그린 자리 그대로 누른다.
	# 이웃 둘의 여백이 겹치면 맨 위에 그린 쪽지가 먼저다.
	if _prompt_for >= 0 and _prompt_box.has_point(at):
		return _prompt_for
	for slot: int in range(_folk.size() - 1, -1, -1):
		if _bubbles.has(slot) and _bubbles[slot].has_point(at):
			return slot
	for slot: int in range(_folk.size()):
		var body: Rect2 = stage.shape_of(_folk[slot])
		if _bubble_rect(slot).merge(body).has_point(at):
			return slot
	return -1


## 화면의 한 점이 가리키는 마당의 자리
func _ground_at(at: Vector2) -> Vector2:
	var from: Vector3 = stage.to_local(stage.camera.project_ray_origin(at))
	var way: Vector3 = stage.global_transform.basis.inverse() * stage.camera.project_ray_normal(at)
	if way.y > -0.01:
		return START
	var hit := from + way * (from.y / -way.y)
	return Vector2(hit.x, hit.z)


static func _inside_yard(at: Vector2) -> Vector2:
	var edge := minf(DESK.x - ROOM, SPOTS[-1] - ASIDE)
	return Vector2(clampf(at.x, -edge, edge), clampf(at.y, -4.0, 7.0))


# ───────────────────────── 하는 일 ─────────────────────────

func _paste(who: int, key: String, pick: String) -> void:
	if mail.pasted.get(key, "") == pick or (mail.met and mail.pasted.has(mail.plan()["gap"])):
		return
	deed(who, {"paste": [key, pick], "n": mail.round})


func _show_letter(slot: int) -> void:
	if slot < 0 or mail.met:
		return
	if not mail.set_out():
		_say_as(slot, Say.t("봉투에 우표가 아직 모자라요."))
		return
	deed(mail.carrier(), {"ask": slot, "with": mail.plan()["known"].map(func(key: String) -> String: return mail.pasted[key]), "n": mail.round})


func _press_seal(who: int) -> void:
	if not mail.halves[who]:
		deed(who, {"seal": true, "n": mail.round})


func can_take(_who: int, what: Dictionary) -> bool:
	var number: Variant = what.get("n")
	if not number is int or number < mail.round:
		return true                     # 모르는 모양이나 지난 통의 말은 받아서 버린다
	if number > mail.round or _step != "work":
		return false
	return mail.ready_to_seal() if what.has("seal") else true


func do_deed(who: int, what: Dictionary) -> void:
	if what.get("n", -1) is not int or what.get("n", -1) != mail.round or _step != "work":
		return
	if what.get("walk") is Vector2:
		if who == mail.carrier() and not is_mine(who):
			_goals[who] = _inside_yard(what["walk"])
	elif what.get("paste") is Array and who == mail.sorter():
		_take_paste(who, what["paste"])
	elif what.get("ask") is int and what.get("with") is Array and what["with"].size() == Mail.PASTED and who == mail.carrier():
		_take_ask(what["ask"], what["with"])
	elif what.has("seal") and mail.ready_to_seal():
		Sfx.play("stamp")
		if mail.press(who):
			_open_letter()
		_tell_all()


func _take_paste(who: int, given: Array) -> void:
	if given.size() != 2 or not given[0] is String or not given[1] is String or given[0] not in mail.rows():
		return
	var key: String = given[0]
	var pick: String = given[1]
	if pick not in mail.drawer(key) or (mail.met and mail.pasted.has(key)):
		return
	var wrong: String = mail.paste(key, pick)
	if not wrong.is_empty():
		_halves[who].shaking[key] = 0.5
		_halves[1 - who].shaking[key] = 0.5
		_say_as(mail.letter()["who"], Say.t("음, 그건 아니에요. 다시 골라 봐요!"))
		_folk[mail.letter()["who"]].feel("curious" if mail.plan()["gap"] != "face" else mail.answer("face"), 1.0e6 if mail.plan()["gap"] == "face" else 1.6)
		Sfx.play("miss", 0.7)
		_tell_all()
		return
	_asked = {}
	_speech = {}
	_fly(who, key, pick)
	if mail.met:
		_say_as(mail.letter()["who"], Say.t("맞아요, 고마워요!"))
	elif not by_finger(who) and _halves[who].cursor.x >= 0 and mail.pasted.size() < Mail.PASTED:
		_halves[who].cursor = Vector2i(0, 1 - _halves[who].cursor.y)       # 다음 줄로 넘어간다
	_tell_all()


## 우표가 한 쪽에서 다른 쪽으로 날아가 붙는다
func _fly(who: int, key: String, pick: String) -> void:
	var from: Control = _halves[who]
	var to: Control = _halves[1 - who]
	var area: Rect2 = to.slot_rect(key)
	var start: Rect2 = Rect2(from.size * 0.5, Vector2.ONE * 60.0)
	if not from.closed:
		for line: Dictionary in from.lines():
			if line["key"] == key:
				start = from.pick_rect(line, mail.drawer(key).find(pick))
	var note := FlyingStamp.new()
	note.key = key
	note.pick = pick
	note.size = area.size
	note.pivot_offset = area.size * 0.5
	note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_papers.add_child(note)
	note.position = from.position + start.get_center() - area.size * 0.5
	note.scale = Vector2.ONE * (start.size.x / area.size.x)
	to.flying[key] = true
	Sfx.play("whoosh", 0.4, 1.3)
	var long := 0.12 if Settings.value("calm") else 0.42
	var tween := note.create_tween().set_parallel()
	tween.tween_property(note, "position", to.position + area.position, long).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(note, "scale", Vector2.ONE, long)
	tween.chain().tween_callback(func() -> void:
		note.queue_free()
		if is_instance_valid(to):
			to.flying.erase(key)
			to.queue_redraw()
			Sfx.play("stamp", 0.7)
	)


func _take_ask(slot: int, with: Array) -> void:
	var known: Array = mail.plan()["known"]
	var stamps := {known[0]: with[0], known[1]: with[1]}
	var told: Dictionary = mail.ask(slot, stamps)
	if told.is_empty() or told["kind"] == "empty":
		return
	_asked[slot] = true
	_aim = slot
	var node: Node3D = _folk[slot]
	match told["kind"]:
		"wrong":
			_say_as(slot, Say.t(WRONG[told["key"]]))
			_shake_head(node)
			_shake_slots([told["key"]])
			Sfx.play("miss", 0.7)
		"other":
			_say_as(slot, Say.t("우표는 저랑 똑같은데, 제 편지가 아니에요. 단서를 다시 읽어 봐요."), 4.2)
			_shake_head(node)
			_shake_slots(told["keys"])
			Sfx.play("miss", 0.7)
		"met":
			_goals[mail.carrier()] = Vector2.INF
			var gap: String = mail.plan()["gap"]
			_say_as(slot, Say.t(TOLD_GAP[gap]), 1.0e6)
			node.hop(0.8)
			node.feel(mail.answer("face"), 1.0e6)
			if mail.answer("face") in ["love", "hum", "surprise"]:
				node.wave(1.8)
			for who: int in range(2):
				if _halves[who].cursor.x >= 0:
					_halves[who].cursor = Vector2i(0, 0)
			Sfx.play("friend")
			pop(Say.t("찾았다!"), Vector2(size.x * 0.5, _half_home(0, true).y - 24.0))        # 이웃의 머리 위에는 말과 그림이 떠 있다
	_tell_all()


func _shake_head(node: Node3D) -> void:
	var tween := node.create_tween()
	for turn: float in [0.5, -0.5, 0.4, 0.0]:
		tween.tween_callback(node.look.bind(turn))
		tween.tween_interval(0.17)


func _shake_slots(keys: Array) -> void:
	for made: Control in _halves:
		for key: String in keys:
			made.shaking[key] = 0.6


func _say_as(slot: int, words: String, seconds: float = 2.8) -> void:
	_speech = {"who": slot, "words": words, "left": seconds}
	if seconds < 1000.0:
		_folk[slot].talk(minf(seconds, 1.4))
	else:
		_folk[slot].talk(1.4)
	Sfx.voice(0.9 + 0.12 * (slot % 4))


# ───────────────────────── 편지를 여는 장면 ─────────────────────────

func _open_letter() -> void:
	_step = "open"
	_clock = 0.0
	_speech = {}
	var slot: int = mail.letter()["who"]
	_met_list.append(slot)
	for who: int in range(2):
		var made: Control = _halves[who]
		made.joined = true
		made.address = Say.t("%s에게") % _names[slot]
		made.stamped = true
		made.cursor = Vector2i(-1, -1)
		var tween := made.create_tween()
		tween.tween_property(made, "position", _half_home(who, true), 0.12 if Settings.value("calm") else 0.36).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Sfx.play("mission")
	if not Settings.value("calm"):
		stage.shake(0.25)
	pop(Say.t("소인 하나 완성!"), Vector2(size.x * 0.5, _half_home(0, true).y - 24.0))
	for who: int in range(2):
		seat_figure(who).cheer(1.8)
		seat_figure(who).feel("happy", 3.0)
	_folk[slot].cheer(1.8)
	_folk[slot].feel("happy", 1.0e6)
	_tell_all()
	_show_fact(slot)


## 받는 이의 고향 이야기 한 줄. 행성 카드에 적힌 진짜 사실이다
func _show_fact(slot: int) -> void:
	_drop_fact()
	var home: String = mail.cast[slot]["home"]
	var words: Array = PlanetCard.words(_main.session, home)
	_fact = Ui.paper(22, 16)
	_fact.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var line := Ui.row(18)
	_fact.add_child(line)
	var photo := TextureRect.new()
	photo.texture = Art.photo(home)
	photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	photo.custom_minimum_size = Vector2(150, 108)
	line.add_child(photo)
	var told := Ui.column(4)
	told.add_child(Ui.text(Say.t("%s의 고향, %s") % [_names[slot], _homes[home]], Ui.HEAD, Ui.INK, true))
	told.add_child(Ui.para(str(words[0]) if not words.is_empty() else Say.t(Mail.HOME_WORDS[home]), 560.0))
	line.add_child(told)
	_papers.add_child(_fact)
	_fact.reset_size()
	if Touch.on:
		_fact.scale = Vector2.ONE * Touch.grow
	var wide := _fact.size.x * _fact.scale.x
	_fact.position = Vector2((size.x - wide) * 0.5, 104.0)
	if _fact.position.y + _fact.size.y * _fact.scale.y > _bubble_at(slot).y:      # 화면이 낮으면 받는 이가 없는 쪽으로 비킨다
		_fact.position.x = size.x - wide - Touch.side - 20.0 if SPOTS[slot] < 0.0 else Touch.side + 20.0
		_fact.position.y = _tag.position.y + _tag.size.y * _tag.scale.y + 10.0
	_places.append(_homes[home])
	_info["why"] = "%s\n%s" % [Say.listed(_places) if _places.size() > 1 else _places[0], "%s: %s" % [_homes[home], words[-1]] if not words.is_empty() else ""]
	Ui.enter(_fact, 0.5)


func _drop_fact() -> void:
	if is_instance_valid(_fact):
		Ui.leave(_fact)
	_fact = null


func _reading_time() -> float:
	return OPEN_SECONDS * (1.4 if easy else 1.0)


func _skip() -> void:
	if _step == "open" and _clock > 1.6:
		_clock = maxf(_clock, _reading_time())
	elif _step == "card" and _clock > 1.6:
		_clock = maxf(_clock, CARD_SECONDS)


## 세 통을 모두 전했다. 두 집배원과 받는 이 셋이 나란히 서서 사진을 찍는다
func _take_photo() -> void:
	_step = "card"
	_clock = 0.0
	_flash = 1.0
	_drop_fact()
	_tag.visible = false
	pips(0, [])
	for made: Control in _halves:
		made.visible = false
	for slot: int in range(_folk.size()):
		_folk[slot].visible = slot in _met_list
	var line := [_folk[_met_list[0]], stage.hero, _folk[_met_list[1]], stage.guest, _folk[_met_list[2]]] if _met_list.duplicate().all(func(slot: int) -> bool: return _met_list.count(slot) == 1) else [stage.hero, _folk[_met_list[1]], stage.guest]
	for number: int in range(line.size()):
		var x := (number - (line.size() - 1) * 0.5) * 6.0
		var node: Node3D = line[number]
		node.walk_speed = 0.0
		stage.put(node, x, -1.0 + (0.0 if node in [stage.hero, stage.guest] else -2.4), x * 0.3, 24.0)
		node.feel("happy" if number % 2 == 1 else "love", 1.0e6)
	stage.view(Vector3(0, 7.0, 29), Vector3(0, 3.6, -1.0))
	Sfx.play("click")
	Sfx.play("found", 0.8)


# ───────────────────────── 매 프레임 ─────────────────────────

func play(delta: float) -> void:
	_clock += delta
	if _tag_goal.visible and (_clock > 5.0 or not mail.pasted.is_empty() or mail.round > 0):      # 왼쪽 이웃의 얼굴을 가리지 않게, 첫 우표를 고르면 이름만 남긴다
		_tag_goal.visible = false
		_tag.reset_size()
	_flash = move_toward(_flash, 0.0, delta * 2.2)
	if not _speech.is_empty():
		_speech["left"] -= delta
		if _speech["left"] <= 0.0:
			_speech = {}
	match _step:
		"work":
			_steer(delta)
			_watch_near()
		"open":
			_walk_both(delta)
			if _clock >= _reading_time():
				_turn_page()
				return
		"card":
			if _clock >= CARD_SECONDS:
				finish_team(3 if mail.slips <= 1 else (2 if mail.slips <= 5 else 1))
				return
	if _step != "card":
		_look_on(delta)


func _turn_page() -> void:
	mail.next()
	_drop_fact()
	if mail.over():
		_take_photo()
		return
	Sfx.play("letter")
	_seat_all(false)
	_new_letter()


## 배달 담당이 걷는다. 다른 기기의 친구는 알려 온 자리로 따라 걷는다
func _steer(delta: float) -> void:
	var who: int = mail.carrier()
	if is_mine(who) and not mail.met and not mail.ready_to_seal():
		var keys: Dictionary = held_by[who] if duo else held
		var way := Vector2(float(keys.has("right")) - float(keys.has("left")), float(keys.has("down")) - float(keys.has("up")))
		if way != Vector2.ZERO and not demo:
			_aim = -1
			_goals[who] = _inside_yard(_at[who] + way.normalized() * PACE * 0.12)
	_walk_both(delta)
	_since += delta
	if is_mine(who) and duo and _since > TOLD and wire.is_valid() and _at[who].distance_to(_sent) > 0.05:
		_since = 0.0
		_sent = _at[who]
		wire.call(who, {"walk": Vector2(snappedf(_at[who].x, 0.01), snappedf(_at[who].y, 0.01)), "n": mail.round})


func _walk_both(delta: float) -> void:
	for who: int in range(2):
		var goal: Vector2 = _goals[who]
		var moved := Vector2.ZERO
		if goal != Vector2.INF:
			var way: Vector2 = goal - _at[who]
			moved = way.limit_length(PACE * delta)
			var was: Vector2 = _at[who]
			_at[who] = _off_folk(was + moved)
			if way.length() <= PACE * delta or _at[who].distance_to(goal) > was.distance_to(goal) - moved.length() * 0.05:
				_goals[who] = Vector2.INF            # 닿았거나, 이웃에게 막혀 더 가까이 갈 수 없다
		else:
			_at[who] = _off_folk(_at[who])
		_pace[who] = lerpf(_pace[who], moved.length() / maxf(delta, 0.001) / PACE, 1.0 - exp(-delta * 14.0))
		if moved.length() > 0.001:
			_face_to[who] = _at[who] + moved.normalized() * 20.0
		elif _pace[who] < 0.1:
			var near := _nearest() if who == mail.carrier() and _step == "work" else -1
			_face_to[who] = (_face_to[who] as Vector2).lerp(_spot(near) if near >= 0 else Vector2(_at[who].x * 0.6, 26.0), 1.0 - exp(-delta * 7.0))
		seat_figure(who).walk_speed = _pace[who]
		_stand(who)


## 이웃들은 마당 뒤에 한 줄로 서 있다. 옆으로 밀면 다른 이웃과 겹치니, 같은 가로 자리에서 모두에게서 떨어진다.
static func _off_folk(at: Vector2) -> Vector2:
	for slot: int in range(SPOTS.size()):
		var spot := _spot(slot)
		var gap := at.x - spot.x
		if absf(gap) < ROOM:
			at.y = maxf(at.y, spot.y + sqrt(ROOM * ROOM - gap * gap))
	return at


## 배달 담당 가까이에 있는 이웃. 없으면 -1
func _nearest() -> int:
	var best := -1
	var least := NEAR
	var at: Vector2 = _at[mail.carrier()]
	if _aim >= 0 and at.distance_to(_spot(_aim)) < NEAR:
		return _aim
	for slot: int in range(_folk.size()):
		var far := at.distance_to(_spot(slot))
		if far < least:
			least = far
			best = slot
	return best


func _watch_near() -> void:
	var near := _nearest()
	if near >= 0 and not _seen.has(near):
		_seen[near] = true
		Sfx.play("pop", 0.5, 1.0 + near * 0.06)
		if _speech.is_empty():
			_folk[near].wave(1.2)


## 종이에 가리지 않는 위쪽 자리에 마당이 오게 본다
func _look_on(_delta: float) -> void:
	var paper: float = (HIGH if _halves.is_empty() else _halves[0].size.y) + 30.0
	var tall := maxf(size.y, 200.0)
	# 낮은 가로 화면에서는 세 칸짜리 쪽지가 가운데 이웃의 모자까지 내려온다.
	# 빈 공간이 480보다 작을 때만 마당을 조금 내린다. 다가갈 때 화면은 움직이지 않는다.
	var room := tall - paper - TOP_EDGE
	var top := TOP_EDGE + clampf((480.0 - room) * 0.5, 0.0, 40.0)
	var middle := (top + (tall - paper)) * 0.5 / tall             # 빈 곳의 한가운데가 화면 위에서 몇째인가
	var narrow := maxf(1.0, 1.76 * size.y / maxf(size.x, 1.0))      # 태블릿처럼 옆이 좁은 화면에서는 더 물러난다
	var far := 49.0 * narrow
	var shift := (0.5 - middle) * 2.0 * far * tan(deg_to_rad(20.0))
	var slide: float = clampf(_at[mail.carrier()].x * 0.06, -1.4, 1.4) if _step == "work" and phase == "play" else 0.0
	if phase == "intro":
		stage.view(Vector3(0, 11.0, 40.0), Vector3(0, 2.6, -4.0))
	else:
		stage.view(Vector3(slide, 13.5 - shift * 0.4, 41.0 + 46.0 * (narrow - 1.0)), Vector3(slide, 3.6 - shift, -5.0), 0.7 if phase == "play" else 0.0)


# ───────────────────────── 그리기 ─────────────────────────

func _clear_papers() -> void:
	_bubbles.clear()
	_prompt_box = Rect2()
	_prompt_for = -1


func paint(c: Control) -> void:
	_clear_papers()
	if phase == "intro" or phase == "result":
		return
	if _step == "card":
		_draw_card(c)
		return
	if _step == "work":
		var near := _nearest()
		var sees: bool = is_mine(mail.carrier())
		for slot: int in range(_folk.size()):
			if mail.met and slot != mail.letter()["who"]:
				continue
			_draw_bubble(c, slot, sees and (near == slot or mail.met))
		if near >= 0 and sees and not mail.met and mail.set_out() and _speech.is_empty():
			_draw_prompt(c, near)
	if not _speech.is_empty():
		_draw_speech(c)


func _bubble_at(slot: int) -> Vector2:
	return stage.head_of(_folk[slot]) - Vector2(0, 12.0)


func _bubble_rect(slot: int) -> Rect2:
	var at := _bubble_at(slot)
	return Rect2(at - Vector2(90, 110), Vector2(180, 110))


static func _below_papers(area: Rect2, tag: Rect2) -> Rect2:
	area.position.y = maxf(area.position.y, TOP_EDGE)
	if area.intersects(tag):          # 안내지가 펼쳐져 있는 동안에는 그 밑으로 내려온다
		area.position.y = tag.end.y + 8.0
	return area


## 이웃의 머리 위에 뜨는 쪽지. 멀리서는 표정만, 가까이 가면 고향과 필요한 물건까지 보인다. 번진 칸은 물음표로 보인다
func _draw_bubble(c: Control, slot: int, close_: bool) -> void:
	var gap: String = mail.plan()["gap"]
	var list: Array = []
	for key: String in Half.KEYS:
		if key != "face" and not close_:
			continue
		if key == gap and not (mail.met and slot == mail.letter()["who"]):
			if close_:
				list.append([key, ""])
			continue
		list.append([key, mail.has(slot, key)])
	if list.is_empty():
		_bubbles.erase(slot)
		return
	var side := (62.0 if close_ else 44.0) * minf(Touch.grow, 1.15)
	var steps: Array = []                 # 칸마다의 너비
	var names: Array = []                 # 칸마다 그림 밑에 적을 이름의 줄들
	var rows := 1 if close_ else 0
	for one: Array in list:
		var key: String = one[0]
		var hides: bool = mail.met and key == gap and not (key == "home" or mail.misses > 0 or easy)
		one.append(hides)
		names.append([])
		steps.append(side + 10.0)
		if not close_ or one[1].is_empty() or (mail.met and key == gap):
			continue
		# 긴 이름은 줄이지 않는다. 칸보다 길면 두 줄로 나누고, 옆 이름과 붙지 않게 칸을 벌린다
		var told: String = _halves[0]._word(key, one[1])
		Say.drawn(told)
		names[-1] = [told] if _wide(told) <= side + 12.0 else Half.halves(told)
		rows = maxi(rows, names[-1].size())
		for line: String in names[-1]:
			steps[-1] = maxf(steps[-1], minf(_wide(line) + 14.0, side + 44.0))
	var words := 17.0 * rows
	var wide: float = steps.reduce(func(all: float, one: float) -> float: return all + one, 0.0)
	var area := Rect2(_bubble_at(slot) - Vector2(wide * 0.5 + 6.0, side + words + 26.0), Vector2(wide + 12.0, side + words + 16.0))
	var tip := _bubble_at(slot)
	area = _below_papers(area, Rect2(_tag.position, _tag.size * _tag.scale) if _tag.visible else Rect2())
	_bubbles[slot] = area
	c.draw_style_box(Ui.box(Ui.STAMP_PAPER, 0, 0, 10), area)
	if tip.y > area.end.y + 2.0:
		c.draw_colored_polygon(PackedVector2Array([Vector2(tip.x - 10, area.end.y - 1), Vector2(tip.x + 10, area.end.y - 1), tip]), Ui.STAMP_PAPER)
	var left := area.position.x + 6.0
	for number: int in range(list.size()):
		var step: float = steps[number]
		var spot := Vector2(left + (step - side) * 0.5, area.position.y + 8.0)
		left += step
		var key: String = list[number][0]
		var id: String = list[number][1]
		if id.is_empty() or list[number][2]:
			words_at(c, "?", spot + Vector2(side, side) * 0.5, int(side * 0.7), Ui.AIRBLUE, "title")
		else:
			Art.paint(c, key, id, spot, side)
		for row: int in range(names[number].size()):
			words_at(c, names[number][row], spot + Vector2(side * 0.5, side + 11.0 + 17.0 * row), 16, Ui.INK, "bold", Ui.CLEAR, 0, step - 4.0)


static func _wide(words: String) -> float:
	return Ui.font("bold").get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x


func _draw_prompt(c: Control, slot: int) -> void:
	var foot: Vector2 = stage.camera.unproject_position(_folk[slot].global_position)
	var told := Say.t("봉투 보여 주기")
	var wide := Ui.font("bold").get_string_size(told, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.BODY).x
	var name_ := cap(mail.carrier(), "act")
	var key_wide := 46.0 if Touch.on or name_ == "pad_act" else maxf(Ui.font("bold").get_string_size(name_, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.SMALL).x + 24.0, 38.0)
	var area := Rect2(foot + Vector2(-(wide + key_wide + 44.0) * 0.5, 22.0), Vector2(wide + key_wide + 44.0, 48.0))
	area.position.y = minf(area.position.y, _halves[0].position.y - 58.0)
	_prompt_box = area
	_prompt_for = slot
	c.draw_style_box(_pip_paper(), area)
	key_at(c, name_, Vector2(area.position.x + 16.0 + key_wide * 0.5, area.get_center().y))
	words_at(c, told, Vector2(area.end.x - 16.0 - wide * 0.5, area.get_center().y), Ui.BODY)


func _draw_speech(c: Control) -> void:
	var told: String = _speech["words"]
	Say.drawn(told)
	var font := Ui.font("bold")
	var high := int(Ui.BODY * minf(Touch.grow, 1.15))
	var most := 380.0
	var kept := Ui.keep(told)
	var room := font.get_multiline_string_size(kept, HORIZONTAL_ALIGNMENT_CENTER, most, high)
	var who: int = _speech["who"]
	var bubble: Rect2 = _bubbles.get(who, Rect2(_bubble_at(who), Vector2.ZERO))
	var area := Rect2(Vector2(_bubble_at(who).x - room.x * 0.5 - 20.0, bubble.position.y - room.y - 28.0), room + Vector2(40.0, 20.0))
	if area.position.y < TOP_EDGE:                     # 위가 좁으면 쪽지 옆에 적는다
		area.position.y = maxf(bubble.position.y, TOP_EDGE)
		area.position.x = bubble.end.x + 8.0 if bubble.get_center().x < size.x * 0.5 else bubble.position.x - area.size.x - 8.0
	area.position = area.position.clamp(Vector2(16.0, TOP_EDGE), size - area.size - Vector2(16.0, 200.0))
	c.draw_style_box(_pip_paper(), area)
	c.draw_multiline_string(font, area.position + Vector2(20.0 + (room.x - most) * 0.5, 10.0 + font.get_ascent(high)), kept, HORIZONTAL_ALIGNMENT_CENTER, most, high, -1, Ui.INK)


## 기념 엽서의 흰 테두리와 두 쪽이 만난 소인
func _draw_card(c: Control) -> void:
	var wide := minf(size.x * 0.74, (size.y - 150.0) * 1.62)
	var card := Rect2((size.x - wide) * 0.5, 58.0, wide, minf(wide / 1.55, size.y - 110.0))
	var view_ := Rect2(card.position + Vector2(26, 26), card.size - Vector2(52, 122))
	for part: Rect2 in [Rect2(0, 0, size.x, card.position.y), Rect2(0, card.end.y, size.x, size.y - card.end.y), Rect2(0, card.position.y, card.position.x, card.size.y), Rect2(card.end.x, card.position.y, size.x - card.end.x, card.size.y)]:
		c.draw_rect(part, Color(Ui.NIGHT, 0.55))
	for part: Rect2 in [Rect2(card.position, Vector2(card.size.x, 26)), Rect2(Vector2(card.position.x, view_.end.y), Vector2(card.size.x, card.end.y - view_.end.y)),
			Rect2(card.position, Vector2(26, card.size.y)), Rect2(Vector2(card.end.x - 26, card.position.y), Vector2(26, card.size.y))]:
		c.draw_rect(part, Ui.STAMP_PAPER)
	words_at(c, Say.t("%s %s, 함께 배달한 날") % [Korean.josa(seat_name(0), "와"), seat_name(1)], Vector2(card.get_center().x - 60.0, (view_.end.y + card.end.y) * 0.5), 42, Ui.INK, "letter", Ui.CLEAR, 0, card.size.x - 300.0)
	var at := Vector2(card.end.x - 120.0, view_.end.y + 6.0)
	var ink := Color(Ui.POSTBOX, 0.9)
	c.draw_arc(at, 60.0, 0, TAU, 72, ink, 5.0, true)
	c.draw_arc(at, 42.0, 0, TAU, 72, ink, 2.5, true)
	c.draw_colored_polygon(Stamp.star_points(at, 26.0), ink)
	if _flash > 0.0:
		c.draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, _flash if not Settings.value("calm") else _flash * 0.35))


# ───────────────────────── 스스로 놀기(검증용과 시범) ─────────────────────────

func auto_play(delta: float) -> void:
	if _step != "work":
		return
	for who: int in range(2):
		if duo and not is_mine(who):
			continue
		_think[who] -= delta
		if _think[who] > 0.0:
			continue
		if mail.ready_to_seal():
			if not mail.halves[who]:
				tap_by(who, "act")
			_think[who] = 0.5
		elif who == mail.sorter():
			_think[who] = _auto_sort(who)
		else:
			_think[who] = _auto_carry(who)


## 첫 통에서는 일부러 한 번 틀린 우표를 붙여 본다
func _auto_sort(who: int) -> float:
	var made: Control = _halves[who]
	var lines: Array = made.lines()
	for row: int in range(lines.size()):
		var key: String = lines[row]["key"]
		var list: Array = mail.drawer(key)
		var want: String = mail.answer(key)
		if mail.round == 0 and mail.misses == 0 and row == 1:
			want = list[(list.find(want) + 1) % list.size()]
		if mail.pasted.get(key, "") == want or (mail.met and mail.pasted.has(key)):
			continue
		if made.cursor.x < 0:                              # 손가락으로 노는 기기에서는 바로 붙인다
			_paste(who, key, want)
			return 0.8
		var goal := Vector2i(list.find(want), row)
		if made.cursor.y != goal.y:
			tap_by(who, "down" if made.cursor.y < goal.y else "up")
		elif made.cursor.x != goal.x:
			tap_by(who, "right" if made.cursor.x < goal.x else "left")
		else:
			tap_by(who, "act")
			return 0.8
		return 0.16
	return 0.3


func _auto_carry(who: int) -> float:
	if mail.met or not mail.set_out() or _goals[who] != Vector2.INF:
		if _goals[who] != Vector2.INF:
			show_way((_goals[who] - _at[who]).normalized(), who)
		return 0.1
	var known: Array = mail.plan()["known"]
	var best := -1
	var most := -1
	for slot: int in range(_folk.size()):
		if _asked.has(slot):
			continue
		var same := known.filter(func(key: String) -> bool: return mail.has(slot, key) == mail.pasted[key]).size()
		if same > most:
			most = same
			best = slot
	if best < 0 or (most < known.size() and not _asked.is_empty()):
		return 0.3                                        # 우표가 바뀌기를 기다린다
	if _nearest() == best:
		tap_by(who, "act")
		return 1.0
	_aim = best
	_goals[who] = _beside(best)
	return 0.1


# ───────────────────────── 작은 것들 ─────────────────────────

## 날아가는 우표 한 장
class FlyingStamp extends Control:
	var key := ""
	var pick := ""

	func _draw() -> void:
		Half.draw_stamp(self, Rect2(Vector2.ZERO, size), key, pick)


## 한 기기에 둘이 앉아 함께 누를 때, 손가락마다 따로 받는다
class Taps extends Control:
	var game: Control

	func _enter_tree() -> void:
		Ui.full(self)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		Fingers.join(self)

	func _exit_tree() -> void:
		Fingers.part(self)

	func finger_down(_finger: int, at: Vector2) -> bool:
		if game.phase != "play" or game.demo or (at.y < Touch.mm(13.0) and at.x > size.x - Touch.mm(18.0) - Touch.side):      # 닫기 단추는 남겨 둔다
			return false
		game.touch(at, "down")
		return true

	func finger_move(_finger: int, _at: Vector2) -> void:
		pass

	func finger_up(_finger: int) -> void:
		pass
