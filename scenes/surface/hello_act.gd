extends RefCounted
## 첫인사의 몸짓을 두 사람이 실제로 해 보인다. 대답하는 모습은 행성마다 다르다(greetings.gd 의 글과 짝이다).

const Greetings := preload("res://src/content/greetings.gd")
const Dances := preload("res://src/content/dances.gd")
const GroundDrawing := preload("res://scenes/surface/ground_drawing.gd")
const LightCloth := preload("res://scenes/surface/light_cloth.gd")
const PlanetMap := preload("res://scenes/surface/planet_projection.gd")

## 곳마다 인사에 곁들이는 몸짓: [언제(초), 무엇을, 얼마나]. 글은 greetings.gd 의 THEIRS 와 짝이다
##   bob 폴짝 · look [좌우, 위아래] · dance 그곳의 춤 · mark 머리 위 표시 · feel 표정 · talk 말하기 · all 온 식구가 흔들기 · north 북쪽 가리키기 · rest 흔들던 손 멈추기 · cloth 무지개 천을 펴고 실 네 가닥 당기기
const ACTS := {
	"sol.mercury": {"wave": [[0.1, "bob", 0.2], [0.8, "bob", 0.2], [1.5, "bob", 0.2], [2.2, "bob", 0.2]], "echo": [[0.7, "bob", 0.3], [1.4, "bob", 0.3]]},
	"sol.jupiter": {"wave": [[0.9, "dance", 1.8]], "echo": [[0.5, "dance", 1.5]]},
	"sol.jupiter.io": {"wave": [[0.7, "dance", 2.4]], "echo": [[0.5, "bob", 0.25], [1.1, "bob", 0.4], [1.8, "bob", 0.6]]},
	"sol.jupiter.europa": {"wave": [[0.0, "talk", 2.0], [0.2, "mark", "note"], [0.8, "mark", "note"], [1.4, "mark", "note"]], "echo": [[0.3, "talk", 1.6], [0.4, "mark", "note"], [1.0, "mark", "note"]]},
	"sol.saturn": {"wave": [[0.9, "dance", 2.2]], "echo": [[0.4, "talk", 1.2], [1.3, "bob", 0.4]]},
	"sol.saturn.titan": {"wave": [[0.0, "dance", 3.0]], "echo": [[0.4, "look", [0.0, 0.35]], [0.9, "look", [0.0, -0.3]], [1.4, "look", [0.0, 0.35]], [1.9, "look", [0.0, 0.0]]]},
	"sol.uranus": {"wave": [[0.5, "mark", "zzz"], [1.3, "mark", "zzz"]], "echo": [[0.3, "talk", 1.8], [0.9, "mark", "zzz"]]},
	"sol.neptune": {"wave": [[0.2, "look", [0.6, 0.0]], [0.8, "look", [-0.6, 0.0]], [1.4, "look", [0.6, 0.0]], [2.0, "look", [0.0, 0.0]]], "echo": [[0.0, "mark", "note"], [0.6, "talk", 1.2]]},
	"sol.pluto": {"wave": [[0.0, "look", [0.0, 0.5]], [0.5, "look", [0.0, 0.0]], [2.0, "look", [0.0, 0.5]], [2.5, "look", [0.0, 0.0]]], "echo": [[0.1, "look", [0.0, 0.5]], [0.6, "look", [0.0, 0.0]], [0.6, "talk", 0.9], [1.6, "look", [0.0, 0.5]], [2.1, "look", [0.0, 0.0]]]},
	"proxima.b": {"wave": [[1.0, "look", [0.4, -0.5]], [1.1, "feel", "surprise"], [2.2, "look", [0.0, 0.0]]], "echo": [[0.3, "talk", 0.8], [0.4, "look", [0.3, 0.2]], [1.4, "look", [0.0, 0.0]]]},
	"sirius.isle": {"wave": [[0.0, "bob", 0.8], [1.0, "bob", 0.8]], "echo": [[0.3, "talk", 0.8], [1.4, "talk", 0.8], [1.4, "bob", 0.5]]},
	"tauceti.isle": {"wave": [[0.9, "rest", 0.0], [0.9, "look", [0.8, -0.1]], [2.4, "look", [0.0, 0.0]]], "echo": [[0.9, "look", [0.0, 0.4]], [1.3, "look", [0.0, 0.0]], [1.5, "talk", 1.0]]},
	"altair.isle": {"wave": [[0.0, "talk", 1.0], [0.2, "look", [0.0, 0.5]], [1.0, "look", [0.0, -0.2]], [1.6, "look", [0.0, 0.0]]], "echo": [[0.3, "look", [0.6, 0.0]], [0.8, "talk", 0.9], [1.0, "look", [-0.6, 0.0]], [1.7, "look", [0.0, 0.0]]]},
	"vega.isle": {"wave": [[0.1, "cloth", 0], [0.5, "look", [-0.1, -0.35]], [2.2, "look", [-0.5, -0.35]], [3.2, "look", [0.0, 0.0]]], "echo": [[0.3, "talk", 1.4], [0.3, "cloth", 0]]},
	"trappist1.e": {"wave": [[0.1, "mark", "note"], [0.7, "mark", "note"], [1.3, "mark", "note"], [1.9, "mark", "note"]], "echo": [[0.3, "talk", 1.6], [0.4, "mark", "note"], [1.2, "mark", "note"]]},
	"kepler16.moon": {"wave": [[0.5, "look", [0.7, 0.35]], [1.2, "look", [-0.7, 0.35]], [2.0, "look", [0.0, 0.0]]], "echo": [[0.3, "talk", 0.7], [1.3, "talk", 0.7]]},
	"pleiades.isle": {"wave": [[0.4, "all", "wave"]], "echo": [[0.3, "talk", 0.9], [1.0, "all", "wave"]], "dance": [[0.5, "all", "dance"]]},
	"polaris.isle": {"wave": [[1.1, "north", 2.0]], "echo": [[0.3, "talk", 0.8], [1.2, "north", 1.6]]},
	"betelgeuse.isle": {"wave": [[0.6, "dance", 2.6]], "echo": [[0.3, "bob", 0.15], [0.9, "bob", 0.35], [1.7, "bob", 0.8], [2.0, "feel", "surprise"]]},
	"psr1257.c": {"wave": [[0.0, "mark", "spark"], [0.7, "mark", "spark"], [1.4, "mark", "spark"]], "echo": [[0.4, "bob", 0.2], [0.8, "bob", 0.2], [1.5, "bob", 0.5]]},
	"andromeda.library": {"late": 1.3, "echo": [[0.4, "look", [0.6, 0.3]], [1.1, "look", [0.0, 0.0]], [1.2, "talk", 1.2]]},
}


## who: {place, hero, node, hero_id, world, lens(카메라 쪽), hero_way, node_way, ink}. folk 함께 있는 식구들. again: 다시 만나 이웃이 먼저 하는 인사인지. 땅에 그림을 그렸으면 그 그림을 돌려준다.
static func play(kind: String, who: Dictionary, again: bool) -> Node3D:
	var hero: Node3D = who["hero"]
	var node: Node3D = who["node"]
	var place: String = who["place"]
	var theirs: Dictionary = ACTS.get(place, {})
	var wait: float = 0.0 if again else 0.9 + float(theirs.get("late", 0.0))
	match kind:
		"wave":
			if again:
				_later(hero, 1.1, func() -> void: hero.wave(1.6))
			else:
				hero.wave(2.0)
			_later(node, wait, func() -> void:
				node.wave(2.6)
				if place == Greetings.MOON:
					node.skip()
				elif place == Greetings.VENUS:
					node.about_face(2.6)
			)
			if place == Greetings.MARS:
				for beat: int in range(3):
					_later(node, wait + 0.05 + beat * 0.62, func() -> void: node.bob(0.45))
		"echo":
			(node if again else hero).talk(1.0)
			_later(node, wait, func() -> void:
				node.feel("happy" if again else "surprise", 1.6)
				node.bob(0.6)
			)
			if place == Greetings.MOON:
				_later(node, wait + 0.75, func() -> void: node.bob(0.6))
			elif place == Greetings.MARS:
				for beat: int in range(4):
					_later(node, wait + 0.5 + beat * 0.26, func() -> void: node.look(0.0, 0.34 if beat % 2 == 0 else 0.0))
		"dance":
			if not again:
				hero.dance(who["hero_id"], 5.0)
				hero.feel("hum", 5.0)
			_later(node, wait, func() -> void:
				# 다시 만났을 때와 금성에서는 내 춤을 따라 추고, 다른 곳에서는 저희 춤으로 대답한다
				node.dance(who["hero_id"] if again or place == Greetings.VENUS else Dances.of_place(place), 5.0)
				node.feel("wow", 5.0)
			)
		"draw":
			var middle := PlanetMap.from_sphere((who["hero_way"] + who["node_way"]) * 0.5)
			var lens := PlanetMap.from_sphere(who["lens"])
			var spot := GroundDrawing.spot_for(who["world"], middle + (lens - middle).normalized() * 3.4 - (lens - middle).normalized().orthogonal() * 1.2, lens)
			var made: Node3D = GroundDrawing.new().setup(who["world"], spot, lens, place, who["ink"])
			(node if again else hero).bob(0.3)
			_later(node, made.reply_at(), func() -> void:
				node.bob(0.5)
				node.feel("happy", 2.4)
			)
			return made
		Greetings.WELCOME:
			# 어느 별에서나 똑같다. 알아보고 눈이 동그래졌다가, 두 번 폴짝이며 반긴다
			node.feel("surprise", 0.7)
			_later(node, 0.6, func() -> void:
				node.feel("love", 3.0)
				node.cheer(1.8)
			)
			_later(node, 0.75 + 0.62 / sqrt(maxf(node.gravity_scale, 0.12)), func() -> void: node.skip())
			_later(hero, 1.1, func() -> void:
				hero.wave(1.8)
				hero.feel("happy", 2.4)
			)
	if kind in ["wave", "echo"] or (kind == "dance" and not again):
		for act: Array in theirs.get(kind, []):
			_later(node, wait + float(act[0]), _do.bind(node, place, who.get("folk", []), act[1], act[2]))
	return null


static func _do(node: Node3D, place: String, folk: Array, what: String, how: Variant) -> void:
	match what:
		"bob":
			node.bob(how)
		"look":
			node.look(how[0], how[1])
		"dance":
			node.dance(Dances.of_place(place), how)
		"mark":
			node.pop_mark(how, 1.1)
		"feel":
			node.feel(how, 1.4)
		"talk":
			node.talk(how)
		"rest":
			node.wave(0.0)
		"cloth":
			var cloth: Node3D = LightCloth.new().setup(float(node.rig.get("height", 1.9)))
			node.add_child(cloth)
		"north":
			var up := node.global_position.normalized()
			node.point((Vector3.UP - up * up.y).normalized(), how)
		"all":
			for index: int in range(folk.size()):
				var one: Node3D = folk[index]
				if one == node:
					continue
				_later(one, 0.12 * index, func() -> void:
					if how == "dance":
						one.dance(Dances.of_place(place), 4.0)
					else:
						one.wave(2.0)
						one.bob(0.35)
				)


static func _later(node: Node3D, seconds: float, act: Callable) -> void:
	if seconds <= 0.0:
		act.call()
		return
	var tween := node.create_tween()
	tween.tween_interval(seconds)
	tween.tween_callback(act)
