extends "res://scenes/surface/stand_play.gd"
## 만든이의 행성에서 걸어 다니며 하는 할 일 둘.
##   run  마르기 전에!: 덜 마른 그림엽서를 정거장 넷에 놓고 마을 정거장으로 돌아온다. 기송관은 타지 않는다
##   seek 별 떼어 붙이기: 책상에서 떨어진 별을 온도계를 보며 찾는다

const Maker := preload("res://src/content/maker.gd")

const PACE := 30.0                     ## 집배원의 걸음(m/초). walker.gd 와 같다
const PAR: Array = [1.95, 1.60, 1.30]  ## 곧장 갈 때 드는 시간의 몇 배까지 별 하나, 둘, 셋인가
const HIGH := 15.0                     ## 정거장 꼭대기(m)

var stops: Array = []                  ## 정거장의 자리(평면)


## 정거장 넷을 도는 길을 곧장 갈 때 드는 시간(초)
func par() -> float:
	var ways: Array = range(5).map(func(index: int) -> Vector3: return way_of(index))
	var long := 0.0
	for index: int in range(5):
		long += PlanetMap.radius * (ways[index] as Vector3).angle_to(ways[(index + 1) % 5])
	return long / PACE


## 걸린 시간(0.1초)에 받는 별. 느려도 다 돌면 하나는 받는다
func stars_for(mark: int) -> int:
	return maxi(PAR.filter(func(times: float) -> bool: return mark * 0.1 <= par() * times).size(), 1)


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
		return Say.t("덜 마른 그림엽서를 정거장마다 놓아요. 첫걸음부터 시간을 재요.") if at < spots.size() else Say.t("다 놓았어요! 마을 정거장으로 돌아가요.")
	return Say.t("떨어진 별을 찾아요. 세 개부터 점수가 되고, 언제든 그만해도 돼요.")


func walk(key: String) -> bool:
	if key != "stop":
		return false
	_walker.walk_to(way_of(stand if at >= spots.size() else spots[at]))
	return true
