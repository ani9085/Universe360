extends RefCounted
## 천체의 화면 표현(색·무늬·기울기). 관측 자료가 아니라 자체 제작한 그림 설정이다.

const PlanetShader := preload("res://scenes/space/shaders/planet.gdshader")
const SunShader := preload("res://scenes/space/shaders/sun.gdshader")
const GlowShader := preload("res://scenes/space/shaders/glow.gdshader")
const RingShader := preload("res://scenes/space/shaders/ring.gdshader")
const StarBallShader := preload("res://scenes/surface/shaders/starball.gdshader")

const STYLES := {
	"sol.mercury": {"style": 0, "a": "#8d857d", "b": "#b8ab9b", "c": "#55524f", "seed": 1.3, "craters": 1.0},
	"sol.venus": {"style": 4, "a": "#dcb878", "b": "#f3dfae", "c": "#bb8c50", "seed": 2.1, "tilt": 3.0, "air": 0.6, "air_color": "#ffdc94"},
	"sol.earth": {"style": 1, "a": "#2f78a8", "b": "#6d9a55", "c": "#c9ab74", "seed": 4.6, "tilt": 23.4, "air": 0.8, "air_color": "#8cc4ee"},
	"sol.earth.moon": {"style": 0, "a": "#a9abaf", "b": "#cfcfcd", "c": "#74777e", "seed": 7.7, "craters": 1.0},
	"sol.mars": {"style": 0, "a": "#b5613c", "b": "#dc9464", "c": "#7c3e29", "seed": 3.9, "ice": 0.035, "tilt": 25.2, "air": 0.3, "air_color": "#ffb58a"},
	"sol.mars.phobos": {"style": 0, "a": "#8a7a6c", "b": "#a8978a", "c": "#5b5048", "seed": 2.2, "craters": 1.0},
	"sol.mars.deimos": {"style": 0, "a": "#a08f7e", "b": "#b9a999", "c": "#776a5e", "seed": 5.2, "craters": 0.6},
	"sol.jupiter": {"style": 2, "a": "#dcb98e", "b": "#a8704a", "c": "#f3e6cd", "seed": 5.5, "tilt": 3.1, "bands": 11.0,
			"air": 0.3, "air_color": "#ffe2b8", "spot": Vector3(0.55, -0.38, 0.78), "spot_color": "#c4573a"},
	"sol.jupiter.io": {"style": 6, "a": "#e2c64e", "b": "#f3e6a2", "c": "#c26a2a", "seed": 1.9},
	"sol.jupiter.europa": {"style": 5, "a": "#d9e4ea", "b": "#f2f3ef", "c": "#a7603f", "seed": 0.4},
	"sol.jupiter.ganymede": {"style": 0, "a": "#8f8577", "b": "#c4b9a6", "c": "#5f574e", "seed": 6.6, "craters": 0.8},
	"sol.jupiter.callisto": {"style": 0, "a": "#5f574d", "b": "#7d7364", "c": "#3d3833", "seed": 8.8, "craters": 1.0},
	"sol.saturn": {"style": 2, "a": "#e4cd97", "b": "#c4a66c", "c": "#f5e8c4", "seed": 8.2, "tilt": 26.7, "bands": 8.0,
			"air": 0.25, "air_color": "#ffeec2", "ring": "#dcc79c"},
	"sol.saturn.mimas": {"style": 0, "a": "#b9bcbf", "b": "#d4d6d6", "c": "#83878c", "seed": 3.3, "craters": 1.0},
	"sol.saturn.enceladus": {"style": 5, "a": "#eef4f7", "b": "#ffffff", "c": "#7db4cf", "seed": 4.1},
	"sol.saturn.tethys": {"style": 0, "a": "#cfd3d4", "b": "#e6e8e6", "c": "#9aa1a6", "seed": 5.9, "craters": 0.9},
	"sol.saturn.dione": {"style": 0, "a": "#bcc3c8", "b": "#dfe4e6", "c": "#8a939b", "seed": 6.3, "craters": 0.8},
	"sol.saturn.rhea": {"style": 0, "a": "#b3b2ae", "b": "#d2d1cb", "c": "#85847f", "seed": 7.1, "craters": 1.0},
	"sol.saturn.titan": {"style": 4, "a": "#d08f3e", "b": "#e9b464", "c": "#b0702c", "seed": 3.0, "air": 0.9, "air_color": "#f7bf6c"},
	"sol.saturn.iapetus": {"style": 9, "a": "#e4dfd2", "b": "#e4dfd2", "c": "#43352a", "seed": 2.7},
	"sol.uranus": {"style": 3, "a": "#a5dbdd", "b": "#8accd3", "c": "#d2f0ee", "seed": 6.1, "tilt": 97.8, "bands": 4.0, "air": 0.4, "air_color": "#c9f4f4"},
	"sol.uranus.miranda": {"style": 0, "a": "#a7abb0", "b": "#cfd2d4", "c": "#6e747b", "seed": 9.9, "craters": 0.7},
	"sol.uranus.ariel": {"style": 0, "a": "#bab7b1", "b": "#dbd9d2", "c": "#8b8a86", "seed": 1.1, "craters": 0.7},
	"sol.uranus.umbriel": {"style": 0, "a": "#6b6c70", "b": "#808186", "c": "#4a4b4f", "seed": 2.9, "craters": 0.9},
	"sol.uranus.titania": {"style": 0, "a": "#aaa19a", "b": "#c8c0b8", "c": "#7a736d", "seed": 4.4, "craters": 0.8},
	"sol.uranus.oberon": {"style": 0, "a": "#9d918a", "b": "#b9aea6", "c": "#6c625c", "seed": 5.4, "craters": 0.9},
	"sol.neptune": {"style": 3, "a": "#5c8fd0", "b": "#4577bd", "c": "#a6caee", "seed": 9.4, "tilt": 28.3, "bands": 5.0, "air": 0.45, "air_color": "#a9cdfb"},
	"sol.neptune.triton": {"style": 0, "a": "#dcc6bd", "b": "#f1e6de", "c": "#a88f8c", "seed": 7.5},
	"sol.ceres": {"style": 0, "a": "#76746f", "b": "#8f8d86", "c": "#4f4e4b", "seed": 8.1, "craters": 1.0},
	"sol.pluto": {"style": 7, "a": "#d6bd9c", "b": "#f4eee2", "c": "#8f4f38", "seed": 6.9, "air": 0.25, "air_color": "#9cc6ea"},
	"sol.pluto.charon": {"style": 0, "a": "#a29f9b", "b": "#bfbbb5", "c": "#7a5a50", "seed": 3.6, "craters": 0.6},
	"sol.haumea": {"style": 0, "a": "#dfe3e4", "b": "#f5f7f6", "c": "#a77a68", "seed": 4.9},
	"sol.makemake": {"style": 0, "a": "#c28a6b", "b": "#dfb294", "c": "#8d5a42", "seed": 1.7},
	"sol.eris": {"style": 0, "a": "#dfe0dd", "b": "#f8f8f4", "c": "#b8bab9", "seed": 2.4, "craters": 0.4},
	"proxima.d": {"style": 0, "a": "#9c5c43", "b": "#c0805d", "c": "#643a2e", "seed": 5.1, "craters": 0.5},
	"proxima.b": {"style": 8, "a": "#c0714f", "b": "#37503f", "c": "#cfdee3", "seed": 3.7, "air": 0.35, "air_color": "#f0ab8c"},
	"trappist1.b": {"style": 0, "a": "#4b4442", "b": "#6b5d57", "c": "#c2512e", "seed": 1.5, "craters": 0.4},
	"trappist1.c": {"style": 0, "a": "#8b5f49", "b": "#ad7d61", "c": "#5a3c30", "seed": 2.6, "craters": 0.8},
	"trappist1.d": {"style": 8, "a": "#cf9d63", "b": "#8a6f49", "c": "#d9d4c6", "seed": 6.4},
	"trappist1.e": {"style": 8, "a": "#a5bd97", "b": "#4f8579", "c": "#dbe7e6", "seed": 7.2, "air": 0.5, "air_color": "#ffc9a3"},
	"trappist1.f": {"style": 5, "a": "#9fc0cf", "b": "#c6dbe2", "c": "#4f7f96", "seed": 1.0, "air": 0.3, "air_color": "#c8e4f0"},
	"trappist1.g": {"style": 5, "a": "#cfdfe6", "b": "#eef4f6", "c": "#6f9ab4", "seed": 2.0, "air": 0.3, "air_color": "#dff0f7"},
	"trappist1.h": {"style": 0, "a": "#aebcc6", "b": "#d6dfe4", "c": "#7b8b98", "seed": 8.6, "craters": 0.7},
	"kepler16.b": {"style": 2, "a": "#c8c3a4", "b": "#8fa59d", "c": "#ece4c6", "seed": 4.3, "tilt": 9.0, "bands": 7.0, "air": 0.3, "air_color": "#ffd9b0"},
	"kepler16.moon": {"style": 0, "a": "#c7ad86", "b": "#dfcaa4", "c": "#8f7350", "seed": 3.8, "air": 0.4, "air_color": "#ffd8ae"},
	"sirius.isle": {"style": 2, "a": "#8dbfae", "b": "#b4dac9", "c": "#6fa79b", "seed": 3.1, "bands": 13.0, "air": 0.45, "air_color": "#dcecf8"},
	"tauceti.isle": {"style": 0, "a": "#dfcca2", "b": "#efe2c4", "c": "#8ba069", "seed": 2.9, "air": 0.4, "air_color": "#fdf0d2"},
	"altair.isle": {"style": 0, "a": "#dcaa45", "b": "#eec868", "c": "#8aa551", "seed": 4.8, "air": 0.45, "air_color": "#cfe6f4"},
	"vega.isle": {"style": 2, "a": "#f0e4ce", "b": "#e3a79d", "c": "#97c2ac", "seed": 6.0, "tilt": 20.0, "bands": 15.0, "air": 0.4, "air_color": "#fff0e2"},
	"pleiades.isle": {"style": 3, "a": "#2f6c88", "b": "#478fa2", "c": "#a9dde2", "seed": 7.4, "bands": 6.0, "air": 0.6, "air_color": "#8fd0e8"},
	"polaris.isle": {"style": 5, "a": "#d6e2ec", "b": "#f6f8f8", "c": "#d9a24c", "seed": 1.8, "air": 0.4, "air_color": "#ffe0b8"},
	"betelgeuse.isle": {"style": 6, "a": "#efab85", "b": "#f8cea6", "c": "#c25f43", "seed": 5.3, "air": 0.5, "air_color": "#ffc09a"},
	"psr1257.b": {"style": 0, "a": "#4c4f58", "b": "#696d77", "c": "#30333a", "seed": 6.2, "craters": 1.0},
	"psr1257.c": {"style": 0, "a": "#3b4f58", "b": "#587079", "c": "#223038", "seed": 5.7, "air": 0.9, "air_color": "#7fe0b4"},
	"psr1257.d": {"style": 0, "a": "#51475a", "b": "#6f637a", "c": "#342d3b", "seed": 7.9, "air": 0.8, "air_color": "#8fd8d0"},
	"maker.desk": {"style": 0, "a": "#3f7f6b", "b": "#5a9a84", "c": "#e6ecd6", "seed": 1.4, "air": 0.5, "air_color": "#cfe8dc"},
	"andromeda.library": {"style": 0, "a": "#dccaa0", "b": "#efe3c3", "c": "#a78b58", "seed": 2.5, "air": 0.5, "air_color": "#ffdfae"},
}
const DEFAULT_STYLE := {"style": 0, "a": "#8b8b8b", "b": "#b5b5b5", "c": "#565656", "seed": 0.5}
const KIND_COLORS := {"star": Color("#ffd98a"), "planet": Color("#e6f2f9"), "moon": Color("#c3d3e0"), "dwarf": Color("#d6c8bb"),
		"pulsar": Color("#c5e6ff"), "blackhole": Color("#ffb27a"), "galaxy": Color("#d9c7ff"), "imagined": Color("#ffe0b0")}


static func style(body_id: String) -> Dictionary:
	if body_id.begins_with("exo:") or body_id.begins_with("own."):
		return load("res://scenes/surface/exo_looks.gd").body(body_id)      # 서로 부르는 사이라 여기서 연다
	return STYLES.get(body_id, DEFAULT_STYLE)


static func planet_material(body_id: String) -> ShaderMaterial:
	return material_of(style(body_id))


static func material_of(look: Dictionary) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = PlanetShader
	material.set_shader_parameter("style", int(look["style"]))
	material.set_shader_parameter("color_a", Color(str(look["a"])))
	material.set_shader_parameter("color_b", Color(str(look["b"])))
	material.set_shader_parameter("color_c", Color(str(look["c"])))
	material.set_shader_parameter("craters_amount", float(look.get("craters", 0.0)))
	material.set_shader_parameter("polar_ice", float(look.get("ice", 0.0)))
	if look.has("spot"):
		material.set_shader_parameter("spot_way", look["spot"])
		material.set_shader_parameter("spot_color", Color(str(look["spot_color"])))
	material.set_shader_parameter("seed", float(look["seed"]))
	material.set_shader_parameter("band_count", float(look.get("bands", 9.0)))
	material.set_shader_parameter("atmosphere", float(look.get("air", 0.0)))
	material.set_shader_parameter("atmosphere_color", Color(str(look.get("air_color", "#8cc4ee"))))
	return material


## 별 표면. 온도(K)에 맞춘 색. 온도를 모르면 태양 색.
static func sun_material(temperature: float = 5772.0) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = SunShader
	var color := star_color(temperature)
	# 차가운 별일수록 덜 눈부시게 해서 붉은 빛깔이 남게 한다
	var white := clampf(inverse_lerp(2600.0, 5600.0, temperature), 0.0, 1.0)
	material.set_shader_parameter("color_hot", color.lerp(Color.WHITE, lerpf(0.12, 0.55, white)))
	material.set_shader_parameter("color_cool", color.lerp(Color("#ff7a2e"), 0.42 if temperature < 7000.0 else 0.0))
	material.set_shader_parameter("energy", lerpf(1.35, 2.6, white))
	return material


## 가까이에서 본 별의 얼굴(world_looks 의 sun). 빨리 도는 별의 어두운 허리, 늙은 큰 별의 거품, 얼룩.
static func face_material(setting: Dictionary) -> ShaderMaterial:
	var face: Dictionary = setting["face"]
	var material := ShaderMaterial.new()
	material.shader = StarBallShader
	material.set_shader_parameter("color", Color(str(setting.get("disc", setting["color"]))))
	material.set_shader_parameter("cool", Color(str(face.get("cool", setting["color"]))))
	for key: String in ["waist", "boil", "spots", "energy"]:
		if face.has(key):
			material.set_shader_parameter(key, float(face[key]))
	return material


static func glow_material(color: Color, strength: float, falloff: float = 2.4) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = GlowShader
	material.set_shader_parameter("color", color)
	material.set_shader_parameter("strength", strength)
	material.set_shader_parameter("falloff", falloff)
	return material


static func ring_material(color: Color) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = RingShader
	material.set_shader_parameter("color", color)
	return material


## 빛 번짐 원판 하나.
static func glow_quad(size: float, color: Color, strength: float, falloff: float = 2.4) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	var instance := MeshInstance3D.new()
	instance.mesh = quad
	instance.material_override = glow_material(color, strength, falloff)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return instance


## 별 표면 온도(K) → 색. 차가우면 붉고 뜨거우면 푸르다(눈에 잘 띄게 조금 진하게).
static func star_color(temperature: float) -> Color:
	var steps: Array = [[2400.0, "#ff8152"], [3300.0, "#ff9f6b"], [4300.0, "#ffc489"], [5300.0, "#ffe3b0"], [6000.0, "#fff3da"],
			[7500.0, "#f1f4ff"], [10000.0, "#cfdcff"], [25000.0, "#a9c2ff"]]
	if temperature <= steps[0][0]:
		return Color(str(steps[0][1]))
	for index: int in range(1, steps.size()):
		if temperature <= steps[index][0]:
			var t := (temperature - float(steps[index - 1][0])) / (float(steps[index][0]) - float(steps[index - 1][0]))
			return Color(str(steps[index - 1][1])).lerp(Color(str(steps[index][1])), t)
	return Color(str(steps[-1][1]))


static func kind_color(kind: String) -> Color:
	return KIND_COLORS.get(kind, Color.WHITE)
