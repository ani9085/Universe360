extends RefCounted
## 첫인사의 몸짓을 두 사람이 실제로 해 보인다. 대답하는 모습은 행성마다 다르다(greetings.gd 의 글과 짝이다).

const Greetings := preload("res://src/content/greetings.gd")
const Dances := preload("res://src/content/dances.gd")
const GroundDrawing := preload("res://scenes/surface/ground_drawing.gd")
const PlanetMap := preload("res://scenes/surface/planet_projection.gd")


## who: {place, hero, node, hero_id, world, lens(카메라 쪽), hero_way, node_way, ink}. again: 다시 만나 이웃이 먼저 하는 인사인지. 땅에 그림을 그렸으면 그 그림을 돌려준다.
static func play(kind: String, who: Dictionary, again: bool) -> Node3D:
	var hero: Node3D = who["hero"]
	var node: Node3D = who["node"]
	var place: String = who["place"]
	var wait := 0.0 if again else 0.9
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
				# 다시 만났을 때와 달·화성·금성에서는 내 춤을 저희 식으로 따라 춘다
				node.dance(who["hero_id"] if again or place == Greetings.VENUS else Dances.of_place(place), 5.0)
				node.feel("wow", 5.0)
			)
		"draw":
			var middle := PlanetMap.from_sphere((who["hero_way"] + who["node_way"]) * 0.5)
			var lens := PlanetMap.from_sphere(who["lens"])
			var made: Node3D = GroundDrawing.new().setup(who["world"], middle + (lens - middle).normalized() * 3.4 - (lens - middle).normalized().orthogonal() * 1.2, lens, place, who["ink"])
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
	return null


static func _later(node: Node3D, seconds: float, act: Callable) -> void:
	if seconds <= 0.0:
		act.call()
		return
	var tween := node.create_tween()
	tween.tween_interval(seconds)
	tween.tween_callback(act)
