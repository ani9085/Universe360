extends "res://scenes/surface/stand_play.gd"
## 만든이의 행성에서 걸어 다니며 하는 할 일 둘.
##   run  마르기 전에!: 덜 마른 그림엽서를 정거장 넷 가운데 세 곳에 놓고 마을 정거장으로 돌아온다. 어디부터 갈지는 스스로 정한다. 기송관은 타지 않는다
##   seek 별 떼어 붙이기: 책상에서 떨어진 별을 온도계를 보며 찾는다

const Maker := preload("res://src/content/maker.gd")

const PACE := 30.0                     ## 집배원의 걸음(m/초). walker.gd 와 같다
const PAR: Array = [1.95, 1.60, 1.30]  ## 곧장 갈 때 드는 시간의 몇 배까지 별 하나, 둘, 셋인가
const DROPS := 3                       ## 그림엽서의 수. 넷을 차례대로 다 돌면 한 바퀴가 늘어진다(2027-01-01, 일곱 번째 심사)
const HIGH := 15.0                     ## 정거장 꼭대기(m)

var stops: Array = []                  ## 정거장의 자리(평면)


## 가장 짧은 길로 세 곳을 돌아올 때 드는 시간(초)
func par() -> float:
	return PlanetMap.radius * _shortest(0, [1, 2, 3, 4], DROPS) / PACE


func _shortest(from: int, left: Array, many: int) -> float:
	if many == 0:
		return way_of(from).angle_to(way_of(0))
	return left.map(func(next: int) -> float: return way_of(from).angle_to(way_of(next)) + _shortest(next, left.filter(func(one: int) -> bool: return one != next), many - 1)).min()


func _need() -> int:
	return mini(DROPS, spots.size())


## 아직 들르지 않은 정거장 가운데 어디든. 가까운 곳부터
func _goals() -> Array:
	if at >= _need():
		return [stand]
	var left: Array = spots.filter(func(spot: int) -> bool: return _marks.has(str(spot)))
	left.sort_custom(func(one: int, other: int) -> bool: return _walker.distance_to(way_of(one)) < _walker.distance_to(way_of(other)))
	return left


## 걸린 시간(0.1초)에 받는 별. 느려도 다 돌면 하나는 받는다
func stars_for(mark: int) -> int:
	return maxi(PAR.filter(func(times: float) -> bool: return mark * 0.1 <= par() * times).size(), 1)


## 별 셋을 받는 시간(초). 못 받았을 때 다음 목표로 알려 준다
func best() -> int:
	return floori(par() * PAR[-1])


func way_of(spot: Variant) -> Vector3:
	if spot is Array:
		return super(spot)
	var flat: Vector2 = stops[spot]
	return PlanetMap.normal_at(flat.x, flat.y)


func name_of(spot: int) -> String:
	return Maker.stop_name(spot)


func _voice(_spot: int) -> String:
	return "bell"


func _end_name() -> String:
	return Maker.stop_name(0)


func _above(spot: Variant, up: float) -> Vector3:
	var flat := PlanetMap.from_sphere(way_of(spot))
	return PlanetMap.to_sphere(flat.x, flat.y, _world.height_at(flat.x, flat.y) + (0.0 if spot is Array else HIGH) + up)


func _far(spot: int) -> float:
	return maxf(_walker.distance_to(way_of(spot)) - 5.0, 0.0)


func slip_words() -> String:
	if mode == "run":
		return Say.t("그림엽서 %d장이 남았어요. 어느 정거장부터 가도 돼요.") % (_need() - at) if at < _need() else Say.t("다 놓았어요! 마을 정거장으로 돌아가요.")
	return Say.t("떨어진 별을 찾아요. 세 개부터 점수가 되고, 언제든 그만해도 돼요.")


## 남은 정거장을 모두 보인다. 가장 가까운 곳만 빨갛다
func pins() -> Array:
	if mode != "run" or at >= _need():
		return super()
	var out: Array = []
	for spot: int in _goals():
		var first := out.is_empty()
		out.append({"key": "stop%d" % spot, "at": _above(spot, 6.0), "up": way_of(spot), "icon": "letter", "ink": Ui.POSTBOX if first else Ui.AIRBLUE, "filled": first, "edge": true,
				"words": "%s %s" % [name_of(spot), Say.metres(str(int(_walker.distance_to(way_of(spot)))))]})
	return out


func walk(key: String) -> bool:
	if not key.begins_with("stop"):
		return false
	var goal: int = _goals()[0] if key == "stop" else int(key.substr(4))
	_walker.walk_to(way_of(goal))
	return true
