extends Node3D
## 놀이 푯말의 놀이를 만들고 하는 동안 땅 위에서 벌어지는 일. 거는 규칙은 src/home/stand.gd 에 있다.
##   lay  배달 길 정하기: 물건 곁이나 산꼭대기를 편지 놓을 곳으로 고른다
##   run  배달 길 달리기: 차례로 다가서면 편지가 놓이고, 다 놓고 푯말로 돌아오면 끝난다. 첫걸음부터 시간을 잰다
##   hide 별 숨기기: 서 있는 자리에 숨긴다
##   seek 숨긴 별 찾기: 가까워질수록 온도계가 오르고 똑딱 소리가 빨라진다

const Say := preload("res://src/core/say.gd")
const Stand := preload("res://src/home/stand.gd")
const Home := preload("res://src/home/home.gd")
const Things := preload("res://src/content/home_things.gd")
const Scenery := preload("res://src/colony/scenery.gd")
const PlanetMap := preload("res://scenes/surface/planet_projection.gd")
const BodyStyle := preload("res://scenes/space/body_style.gd")
const Clay := preload("res://scenes/common/clay.gd")
const Settings := preload("res://src/ui/settings.gd")
const Sfx := preload("res://src/ui/sfx.gd")
const Ui := preload("res://src/ui/ui_kit.gd")

const NOWHERE := 1 << 20
const CLOSE := 4.0                     ## 물건의 가장자리에서 이만큼 다가서면 편지가 놓인다(m)
const TOP := 0.8                       ## 산꼭대기로 치는 높이(scenery.climb)
const PICK := 5.5                      ## 숨긴 별을 줍는 거리(m)
const SHOWS := 15.0                    ## 이만큼 다가서면 숨긴 별이 어렴풋이 보인다(m)
const WARMTH: Array = [120.0, 60.0, 30.0, PICK]
const SCALE := [0, 2, 4, 5, 7, 9]      ## 들를 때마다 한 음씩 올라간다

signal told                            ## 종이에 적을 것이 바뀌었다
signal over(mark: int)                 ## 다 했다. mark 는 걸린 시간(0.1초)이나 찾은 별의 수

var mode := ""                         ## 비어 있으면 쉬는 중
var stand := -1                        ## 푯말의 번호
var spots: Array = []                  ## 들를 곳이나 숨긴 자리
var at := 0                            ## 다음에 들를 차례. 숨긴 별은 찾은 수
var time := 0.0
var moving := false                    ## 첫걸음을 떼었는가
var near_ := NOWHERE                   ## lay 에서 지금 고를 수 있는 곳
var warm := -1

var _garden: Node3D
var _world: Node3D
var _walker: Node3D
var _marks: Dictionary = {}            ## 자리 → 그 위에 뜬 편지나 별
var _found: Array = []
var _clock := 0.0
var _beep := 0.0
var _heard := 0.0
var _from := 0.0


func setup(garden: Node3D, world: Node3D, walker: Node3D) -> Node3D:
	_garden = garden
	_world = world
	_walker = walker
	return self


func begin(what: String, id: int, places: Array = []) -> void:
	clear()
	mode = what
	stand = id
	spots = places.duplicate(true)
	_from = _walker.walked
	match mode:
		"lay", "run":
			for index: int in range(spots.size()):
				_mark(spots[index], "skyletter", 1.5)
		"hide", "seek":
			for spot: Array in spots:
				_mark(spot, "star", 1.0)
	told.emit()


func clear() -> void:
	mode = ""
	stand = -1
	spots = []
	at = 0
	time = 0.0
	moving = false
	near_ = NOWHERE
	warm = -1
	_found = []
	for mark: Node3D in _marks.values():
		mark.queue_free()
	_marks = {}


## 길에 있던 물건을 누가 치웠다
func broken() -> bool:
	return not mode.is_empty() and (not _garden.things.has(stand) or (mode in ["lay", "run"] and spots.any(func(spot: int) -> bool: return spot >= 0 and not _garden.things.has(spot))))


# ── 자리 ──

## 들를 곳의 땅(단위 벡터)
func way_of(spot: Variant) -> Vector3:
	if spot is Array:
		var flat := Home.spot(spot)
		return PlanetMap.normal_at(flat.x, flat.y)
	if spot < 0:
		return _world.scenery.hills[-1 - spot]["way"]
	var stands: Vector2 = _garden.things[spot]["flat"]
	return PlanetMap.normal_at(stands.x, stands.y)


func name_of(spot: int) -> String:
	return Say.t("산꼭대기") if spot < 0 else _garden.name_of(_garden.things[spot]["kind"])


## 그 물건이 내는 소리
func _voice(spot: int) -> String:
	return Things.of(_garden.things[spot]["kind"])["voice"] if spot >= 0 else "bell"


## 이만큼 놓으면 돌아온다
func _need() -> int:
	return spots.size()


## 지금 갈 수 있는 곳들. 배달 길은 정한 차례대로 하나씩이다
func _goals() -> Array:
	return [stand] if at >= _need() else [spots[at]]


## 다 돌고 돌아오는 곳의 이름
func _end_name() -> String:
	return Say.t("놀이 푯말")


## 쪽지에 적는 한 줄
func slip_words() -> String:
	match mode:
		"lay":
			return Say.t("물건 곁이나 산꼭대기로 가서 차례로 골라요.")
		"hide":
			return Say.t("별을 숨길 곳으로 걸어가요. 집 뒤나 산 너머가 좋아요.")
		"run":
			return Say.t("차례대로 편지를 놓아요. 첫걸음부터 시간을 재요.") if at < _need() else Say.t("다 놓았어요! 놀이 푯말로 돌아가요.")
		"seek":
			return Say.t("숨은 별을 찾아요. 가까워지면 온도계가 올라가요.")
	return ""


## 그곳의 위쪽 up 미터
func _above(spot: Variant, up: float) -> Vector3:
	var way := way_of(spot)
	var flat := PlanetMap.from_sphere(way)
	var tall: float = 0.0 if spot is Array or spot < 0 else float(_garden.things[spot]["tall"])
	return PlanetMap.to_sphere(flat.x, flat.y, _world.height_at(flat.x, flat.y) + tall + up)


func _far(spot: int) -> float:
	if spot < 0:
		return 0.0 if _world.scenery.climb(_walker.normal) >= TOP and _hill_here() == spot else INF
	return _garden.rim(_garden.things[spot], _walker.flat())


## 올라와 있는 산(-1-번호). 아니면 NOWHERE
func _hill_here() -> int:
	if _world.scenery.climb(_walker.normal) < TOP:
		return NOWHERE
	var best := NOWHERE
	var least := INF
	for index: int in range(_world.scenery.hills.size()):
		var gap: float = _walker.distance_to(_world.scenery.hills[index]["way"])
		if gap < least:
			least = gap
			best = -1 - index
	return best


func _mark(spot: Variant, model: String, size_: float) -> void:
	var node := Node3D.new()
	var body := Clay.prop("starface" if model == "star" else model)
	body.scale = Vector3.ONE * size_
	node.add_child(body)
	var glint := BodyStyle.glow_quad(7.0 if model == "star" else 5.0, Color("#ffe6a0"), 0.5, 2.6)
	node.add_child(glint)
	add_child(node)
	_marks[str(spot)] = node
	_float(spot, node, 0)


func _float(spot: Variant, node: Node3D, index: int) -> void:
	var way := way_of(spot)
	var bob := 0.0 if Settings.value("calm") else sin(_clock * 2.0 + index) * 0.35
	var up := 2.4 if spot is Array else 3.4
	var side: Vector3 = _walker.tangent(_walker.camera.global_position - _above(spot, up), way) if _walker.camera != null else Vector3.FORWARD
	node.transform = Transform3D(Basis.looking_at(side, way), _above(spot, up + bob))


# ── 때마다 ──

func update(delta: float) -> void:
	if mode.is_empty():
		return
	_clock += delta
	for index: int in range(spots.size()):
		if _marks.has(str(spots[index])):
			_float(spots[index], _marks[str(spots[index])], index)
	match mode:
		"lay":
			_look_near()
		"run":
			_run(delta)
		"hide":
			pass
		"seek":
			_seek(delta)


func _look_near() -> void:
	var here: Vector2 = _walker.flat()
	var best := _hill_here()
	var least := INF
	for id: int in _garden.things:
		if id == stand:
			continue
		var gap: float = _garden.rim(_garden.things[id], here)
		if gap < minf(least, _garden.REACH):
			least = gap
			best = id
	if best in spots:
		best = NOWHERE
	if best != near_:
		near_ = best
		told.emit()


func _run(delta: float) -> void:
	if not moving and _walker.walked - _from > 0.3:
		moving = true
	if moving:
		time += delta
	var here: Array = _goals().filter(func(spot: int) -> bool: return _far(spot) <= CLOSE)
	if here.is_empty():
		return
	if at >= _need():
		var mark := maxi(roundi(time * 10.0), 1)
		mode = ""
		over.emit(mark)
		return
	_deliver(here[0])
	at += 1
	if at >= _need():                      # 들르지 않아도 되는 곳의 편지는 걷는다
		for mark_: Node3D in _marks.values():
			mark_.queue_free()
		_marks = {}
	told.emit()


## 편지가 그 물건 위로 내려앉고, 물건이 제 소리를 낸다
func _deliver(spot: int) -> void:
	Sfx.pluck(_voice(spot), SCALE[at % SCALE.size()], 0.8)
	_walker.hero.feel("happy", 1.2)
	var node: Node3D = _marks[str(spot)]
	_marks.erase(str(spot))
	if Settings.value("calm"):
		node.queue_free()
		return
	var tween := node.create_tween()
	tween.tween_property(node, "position", _above(spot, 0.2), 0.35).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(node, "scale", Vector3.ONE * 0.05, 0.4).set_ease(Tween.EASE_IN)
	tween.tween_callback(node.queue_free)


func _seek(delta: float) -> void:
	var least := INF
	var best: Variant = null
	for spot: Array in spots:
		var gap: float = _walker.distance_to(way_of(spot))
		if spot in _found:
			continue
		_marks[str(spot)].visible = gap < SHOWS
		if gap < least:
			least = gap
			best = spot
	if best != null and least <= PICK:
		_found.append(best)
		at = _found.size()
		Sfx.pluck("glass", SCALE[(at - 1) % SCALE.size()], 0.9)
		Sfx.play("found", 0.6)
		_walker.hero.feel("wow", 1.6)
		_walker.hero.cheer(1.0)
		_marks[str(best)].queue_free()
		_marks.erase(str(best))
		if at >= spots.size():
			mode = ""
			over.emit(at)
			return
		told.emit()
		return
	warm = WARMTH.filter(func(near: float) -> bool: return least <= near).size()
	_beep -= delta
	if warm >= 2 and _beep <= 0.0 and _walker.walked - _heard > 1.5:
		_heard = _walker.walked
		_beep = lerpf(0.2, 1.0, clampf((least - PICK) / WARMTH[1], 0.0, 1.0))
		Sfx.play("tick", 0.55, lerpf(1.5, 0.8, clampf(least / WARMTH[1], 0.0, 1.0)))


# ── 만들기 ──

## 고르거나 숨긴다. 했으면 빈 글, 아니면 까닭
func act() -> String:
	if mode == "lay":
		if near_ == NOWHERE:
			return Say.t("물건 곁이나 산꼭대기로 가요.")
		if spots.size() >= Stand.STOPS[1]:
			return Say.t("%d곳까지 고를 수 있어요.") % Stand.STOPS[1]
		spots.append(near_)
		_mark(near_, "skyletter", 1.5)
		Sfx.pluck(_voice(near_), SCALE[(spots.size() - 1) % SCALE.size()], 0.8)
		near_ = NOWHERE
		told.emit()
	elif mode == "hide":
		var why := why_not_here()
		if not why.is_empty():
			return why
		var spot := Home.pack(_walker.flat())
		spots.append(spot)
		_mark(spot, "star", 1.0)
		Sfx.play("pop", 0.6)
		_walker.hero.feel("hum", 1.4)
		told.emit()
	return ""


## 여기에 별을 숨길 수 없는 까닭
func why_not_here() -> String:
	if spots.size() >= Stand.STARS[1]:
		return Say.t("별은 %d개까지 숨길 수 있어요.") % Stand.STARS[1]
	var here: Vector2 = Home.spot(Home.pack(_walker.flat()))
	if here.length() < 21.0:
		return Say.t("착륙장에서 조금 떨어진 곳에 숨겨요.")
	if here.length() * 10.0 > Home.EDGE:
		return Say.t("행성의 반대쪽 끝이에요. 조금 덜 먼 곳에 숨겨요.")
	if Scenery.gap(here, _garden.things[stand]["flat"]) < Stand.APART + 0.5 or spots.any(func(spot: Array) -> bool: return Scenery.gap(here, Home.spot(spot)) < Stand.APART + 0.5):
		return Say.t("조금 더 떨어진 곳에 숨겨요.")
	return ""


func undo() -> void:
	if spots.is_empty() or mode not in ["lay", "hide"]:
		return
	var last: Variant = spots.pop_back()
	_marks[str(last)].queue_free()
	_marks.erase(str(last))
	Sfx.play("tick", 0.6)
	told.emit()


func enough() -> bool:
	return spots.size() >= (Stand.STOPS[0] if mode == "lay" else Stand.STARS[0])


# ── 이름표와 누르기 ──

func pins() -> Array:
	var out: Array = []
	match mode:
		"lay":
			for index: int in range(spots.size()):
				out.append({"key": "s%d" % index, "at": _above(spots[index], 6.0), "up": way_of(spots[index]), "words": "%d" % (index + 1)})
			if near_ != NOWHERE:
				out.append({"key": "s_near", "at": _above(near_, 4.0), "up": way_of(near_), "words": name_of(near_)})
		"run":
			var goal: int = _goals()[0]
			var gap: float = _walker.distance_to(way_of(goal))
			var words := _end_name() if at >= _need() else "%d  %s" % [at + 1, name_of(goal)]
			out.append({"key": "stop", "at": _above(goal, 6.0), "up": way_of(goal), "icon": "box" if at >= _need() else "letter", "ink": Ui.POSTBOX, "filled": true, "edge": true,
					"words": words if gap < 20.0 else "%s %s" % [words, Say.metres(str(int(gap)))]})
		"hide":
			for index: int in range(spots.size()):
				out.append({"key": "s%d" % index, "at": _above(spots[index], 5.0), "up": way_of(spots[index]), "icon": "star", "ink": Ui.STAR_DEEP, "words": "%d" % (index + 1)})
	return out


## 이름표나 물건을 누르면 그리로 걷기만 한다. 놀이하는 동안에는 물건을 쓰지 않는다
func walk(key: String) -> bool:
	if key == "stop":
		_walker.walk_to(way_of(_goals()[0]))
	elif key.begins_with("g") and _garden.things.has(int(key.substr(1))):
		_walker.walk_to(way_of(int(key.substr(1))))
	else:
		return false
	return true
