extends RefCounted
## 물이 가로막을 때 돌아갈 길을 찾는다(A*). 땅을 3 m 칸으로 나누어, 물속과 집·바위를 피해 가장 짧은 길목들을 고른다.
## 칸이 물인지는 그 칸에 처음 닿을 때만 셈하고 기억해 둔다.

const PlanetMap := preload("res://scenes/surface/planet_projection.gd")

const CELL := 3.0
const MOST := 7000                ## 이만큼 살펴도 없으면 길이 없는 것으로 본다
const EAGER := 1.25               ## 1보다 크면 목적지 쪽을 먼저 살핀다
const ROOM := 0.9                 ## 집과 바위에서 떨어질 틈(m)
const TIGHT := 4                  ## 떠나는 자리에서 이만큼(칸)은 그 틈이 없어도 지나간다. 좁은 물가에 들어섰으면 나올 수도 있어야 한다
const HOT: Array = ["lava", "methane"]      ## 밟지 않고 뛰어넘는 강
const AROUND: Array = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]

var _world: Object
var looked := 0                   ## 마지막으로 길을 찾으며 살핀 칸의 수. 얼마 안 되면 좁은 곳에 갇혀서 찾은 것이다
var _wet := {}
var _hot := {}


func setup(world: Object) -> RefCounted:
	_world = world
	return self


## from 에서 to 까지의 길목(단위 벡터) 목록. 마지막은 to. 길이 없으면 빈 배열.
## careful 이면 용암과 메탄도 뛰어넘지 않고 다리나 끝을 돌아서 간다.
func find(from: Vector3, to: Vector3, walls: Array, careful: bool = false) -> Array:
	var start := _cell(from)
	var end := _cell(to)
	var shut := _shut_cells(walls)
	var came := {start: start}
	var cost := {start: 0.0}
	var done := {}
	var buckets := {}                 ## 어림한 길이(m) → 칸들
	var low := int(_gap(start, to) * EAGER)
	buckets[low] = [start]
	var waiting := 1
	while waiting > 0 and done.size() < MOST:
		while not buckets.has(low) or (buckets[low] as Array).is_empty():
			low += 1
		var here: Vector2i = (buckets[low] as Array).pop_back()
		waiting -= 1
		if done.has(here):
			continue
		done[here] = true
		looked = done.size()
		if here == end or _gap(here, to) < CELL * 1.2:
			return _line(came, here, to)
		var at := _way(here)
		for step: Vector2i in AROUND:
			var next := here + step
			if done.has(next) or _is_wet(next) or careful and _is_hot(next):
				continue
			if shut.has(next) and (shut[next] or maxi(absi(next.x - start.x), absi(next.y - start.y)) > TIGHT):
				continue
			if step.x != 0 and step.y != 0 and (_is_wet(here + Vector2i(step.x, 0)) or _is_wet(here + Vector2i(0, step.y))):
				continue
			var far: float = cost[here] + PlanetMap.RADIUS * at.angle_to(_way(next))
			if cost.has(next) and cost[next] <= far:
				continue
			cost[next] = far
			came[next] = here
			var guess := maxi(int(far + _gap(next, to) * EAGER), low)
			if not buckets.has(guess):
				buckets[guess] = []
			(buckets[guess] as Array).append(next)
			waiting += 1
	return []


## 칸 한가운데는 말라 있어도 가 보니 못 지나가는 자리. 다음부터는 물로 친다.
func close(way: Vector3) -> void:
	_wet[_cell(way)] = true


## 두 곳 사이가 곧장 트여 있는가. walls 를 주면 집과 바위까지 본다.
func is_open(from: Vector3, to: Vector3, walls: Array = [], careful: bool = false) -> bool:
	var length := PlanetMap.RADIUS * from.angle_to(to)
	var count := int(ceil(length / 1.5))
	var near: Array = []
	for wall: Dictionary in walls:
		if from.angle_to(wall["normal"]) < (length + 1.0) / PlanetMap.RADIUS + float(wall["angle"]):
			near.append([wall["normal"], cos(float(wall["angle"]) + ROOM * 0.8 / PlanetMap.RADIUS)])
	for index: int in range(1, count):
		var spot := from.slerp(to, float(index) / count)
		for wall: Array in near:
			if spot.dot(wall[0]) > wall[1]:
				return false
		var flat := PlanetMap.from_sphere(spot)
		if _world.is_deep(flat) or careful and _world.stream_at(flat) in HOT:
			return false
	return true


func _line(came: Dictionary, last: Vector2i, to: Vector3) -> Array:
	var line: Array = [to]
	var here := last
	while came[here] != here:
		line.push_front(_way(here))
		here = came[here]
	return line


## 집과 바위가 막은 칸. 값이 true 면 그 속이고, false 면 바로 곁이라 틈이 모자랄 뿐이다.
func _shut_cells(walls: Array) -> Dictionary:
	var shut := {}
	for wall: Dictionary in walls:
		var center := PlanetMap.from_sphere(wall["normal"])
		var most: float = float(wall["angle"]) + ROOM / PlanetMap.RADIUS
		# 착륙장에서 먼 곳은 평면으로 펴면서 옆으로 늘어나므로 그만큼 넓게 훑는다
		var turn := maxf(center.length() / PlanetMap.RADIUS, 0.01)
		var reach := int(ceil(most * PlanetMap.RADIUS * maxf(turn / maxf(sin(turn), 0.12), 1.0) / CELL))
		var middle := Vector2i((center / CELL).round())
		for row: int in range(-reach, reach + 1):
			for column: int in range(-reach, reach + 1):
				var cell := middle + Vector2i(column, row)
				var gap := _way(cell).angle_to(wall["normal"])
				if gap < most:
					shut[cell] = shut.get(cell, false) or gap < float(wall["angle"])
	return shut


func _is_wet(cell: Vector2i) -> bool:
	if not _wet.has(cell):
		_wet[cell] = _world.is_deep(Vector2(cell) * CELL)
	return _wet[cell]


func _is_hot(cell: Vector2i) -> bool:
	if not _hot.has(cell):
		_hot[cell] = _world.stream_at(Vector2(cell) * CELL) in HOT
	return _hot[cell]


static func _gap(cell: Vector2i, to: Vector3) -> float:
	return PlanetMap.RADIUS * _way(cell).angle_to(to)


static func _cell(way: Vector3) -> Vector2i:
	return Vector2i((PlanetMap.from_sphere(way) / CELL).round())


static func _way(cell: Vector2i) -> Vector3:
	return PlanetMap.normal_at(cell.x * CELL, cell.y * CELL)
