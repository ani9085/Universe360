extends RefCounted
## 내 행성의 땅에 긋는 선 네 가지와 그 셈. 선은 0.1 m 로 적은 점들의 줄이고, 화면(scenes/surface/laid.gd)이 그 위에 돌과 울타리와 물을 놓는다.
## 어떤 선도 틀리지 않는다. 놓을 수 없는 자리의 조각만 비켜 간다.

const Say := preload("res://src/core/say.gd")
const Scenery := preload("res://src/colony/scenery.gd")

const LINES := {
	"stones": {"name": "징검돌"},
	"fence": {"name": "울타리"},
	"lights": {"name": "등불 줄"},
	"brook": {"name": "시내"},
}
const STEP := 5.0                 ## 그을 때 점을 남기는 사이(m)
const FARTHEST := 12.0            ## 이웃한 두 점은 이보다 멀지 않다(m)
const SHORTEST := 6.0             ## 이보다 짧은 선은 남기지 않는다(m)
const MOST := 64                  ## 한 선의 점
const RADIUS := Scenery.RADIUS


static func has(kind: Variant) -> bool:
	return kind is String and LINES.has(kind)


static func order() -> Array:
	return LINES.keys()


static func name_of(kind: String) -> String:
	return Say.t(LINES[kind]["name"])


## 시내에 흐르는 것. 그 행성의 강을 따른다: 별에 가까우면 말라 있고, 멀면 얼어 있다
static func brook_of(stream: String) -> String:
	return "frozen" if stream == "ice" else ("water" if stream.is_empty() else stream)


static func brook_name(stream: String) -> String:
	match brook_of(stream):
		"dry":
			return Say.t("마른 시내")
		"frozen":
			return Say.t("언 시내")
		"lava":
			return Say.t("용암 시내")
	return Say.t("시내")


static func spot(at: Array) -> Vector2:
	return Vector2(float(at[0]), float(at[1])) * 0.1


static func way(at: Array) -> Vector3:
	return Scenery.normal(spot(at))


static func length(points: Array) -> float:
	var sum := 0.0
	for index: int in range(1, points.size()):
		sum += RADIUS * way(points[index - 1]).angle_to(way(points[index]))
	return sum


static func total(lines: Array) -> float:
	var sum := 0.0
	for line: Dictionary in lines:
		sum += length(line["pts"])
	return sum


## 점들이 올바른 모양인가: 정수 두 개씩, 행성의 반대쪽 끝을 넘지 않고, 이웃끼리 가깝다
static func well_formed(points: Variant, edge: int) -> bool:
	if not points is Array or points.size() < 2 or points.size() > MOST:
		return false
	for index: int in range(points.size()):
		var at: Variant = points[index]
		if not at is Array or at.size() != 2 or typeof(at[0]) != TYPE_INT or typeof(at[1]) != TYPE_INT:
			return false
		if spot(at).length() * 10.0 > edge or index > 0 and RADIUS * way(points[index - 1]).angle_to(way(at)) > FARTHEST:
			return false
	return true


## 점들을 부드럽게 잇고 step m 마다 하나씩 고르게 다시 찍은 방향들. 처음과 끝은 늘 들어 있다.
static func smooth(points: Array, step: float) -> PackedVector3Array:
	const PARTS := 8
	var knots := PackedVector3Array()
	for at: Array in points:
		var here := way(at)
		if knots.is_empty() or knots[-1].distance_to(here) * RADIUS > 0.05:
			knots.append(here)
	if knots.size() < 2:
		return knots
	var ring := knots.size() > 3 and knots[0].distance_to(knots[-1]) * RADIUS < 0.3
	var fine := PackedVector3Array([knots[0]])
	for index: int in range(knots.size() - 1):
		var a := knots[index]
		var b := knots[index + 1]
		var before := knots[index - 1] if index > 0 else (knots[-2] if ring else a * 2.0 - b)
		var after := knots[index + 2] if index + 2 < knots.size() else (knots[1] if ring else b * 2.0 - a)
		for part: int in range(1, PARTS + 1):
			fine.append(a.cubic_interpolate(b, before, after, float(part) / PARTS).normalized())
	var out := PackedVector3Array([fine[0]])
	var left := step
	for index: int in range(1, fine.size()):
		var from := fine[index - 1]
		var long := from.distance_to(fine[index]) * RADIUS
		var gone := 0.0
		while long - gone >= left:
			gone += left
			left = step
			out.append(from.lerp(fine[index], gone / long).normalized())
		left -= long - gone
	if out[-1].distance_to(fine[-1]) * RADIUS > step * 0.35 or out.size() < 2:
		out.append(fine[-1])
	else:
		out[-1] = fine[-1]
	return out


## 두 짧은 선분(구면)이 만나는 자리. 만나지 않으면 [], 만나면 [첫 선분에서의 몫, 둘째 선분에서의 몫]
static func cross(a0: Vector3, a1: Vector3, b0: Vector3, b1: Vector3) -> Array:
	var over := a0.cross(a1)
	var under := b0.cross(b1)
	var s0 := over.dot(b0)
	var s1 := over.dot(b1)
	var t0 := under.dot(a0)
	var t1 := under.dot(a1)
	if s0 * s1 > 0.0 or t0 * t1 > 0.0 or s0 == s1 or t0 == t1 or a0.dot(b0) < 0.0:
		return []
	return [t0 / (t0 - t1), s0 / (s0 - s1)]
