extends RefCounted
## 천체의 화면 표현(색·무늬·기울기). 관측 자료가 아니라 자체 제작한 그림 설정이다.

const PlanetShader := preload("res://scenes/space/shaders/planet.gdshader")
const SunShader := preload("res://scenes/space/shaders/sun.gdshader")
const GlowShader := preload("res://scenes/space/shaders/glow.gdshader")
const RingShader := preload("res://scenes/space/shaders/ring.gdshader")

const STYLES := {
	"sol.mercury": {"style": 0, "a": Color(0.42, 0.4, 0.39), "b": Color(0.62, 0.59, 0.56), "c": Color(0.3, 0.28, 0.27), "seed": 1.3, "tilt": 0.0},
	"sol.venus": {"style": 4, "a": Color(0.85, 0.74, 0.5), "b": Color(0.96, 0.9, 0.72), "c": Color(0.75, 0.6, 0.38), "seed": 2.1, "tilt": 3.0,
			"atmosphere": 0.7, "atmosphere_color": Color(1.0, 0.86, 0.55)},
	"sol.earth": {"style": 1, "a": Color(0.08, 0.3, 0.62), "b": Color(0.2, 0.45, 0.2), "c": Color(0.55, 0.47, 0.3), "seed": 4.6, "tilt": 23.4,
			"atmosphere": 0.9, "atmosphere_color": Color(0.4, 0.65, 1.0)},
	"sol.earth.moon": {"style": 0, "a": Color(0.5, 0.5, 0.52), "b": Color(0.74, 0.74, 0.76), "c": Color(0.33, 0.33, 0.36), "seed": 7.7, "tilt": 0.0},
	"sol.mars": {"style": 0, "a": Color(0.62, 0.3, 0.18), "b": Color(0.82, 0.48, 0.28), "c": Color(0.4, 0.2, 0.14), "seed": 3.9, "tilt": 25.2,
			"atmosphere": 0.35, "atmosphere_color": Color(1.0, 0.62, 0.42)},
	"sol.jupiter": {"style": 2, "a": Color(0.82, 0.7, 0.55), "b": Color(0.6, 0.42, 0.3), "c": Color(0.93, 0.87, 0.78), "seed": 5.5, "tilt": 3.1,
			"bands": 11.0, "atmosphere": 0.35, "atmosphere_color": Color(1.0, 0.88, 0.7)},
	"sol.saturn": {"style": 2, "a": Color(0.88, 0.8, 0.6), "b": Color(0.72, 0.62, 0.44), "c": Color(0.95, 0.9, 0.76), "seed": 8.2, "tilt": 26.7,
			"bands": 8.0, "atmosphere": 0.3, "atmosphere_color": Color(1.0, 0.92, 0.72), "ring": Color(0.86, 0.78, 0.62)},
	"sol.uranus": {"style": 3, "a": Color(0.6, 0.85, 0.88), "b": Color(0.5, 0.76, 0.82), "c": Color(0.8, 0.94, 0.95), "seed": 6.1, "tilt": 82.0,
			"bands": 4.0, "atmosphere": 0.5, "atmosphere_color": Color(0.7, 0.95, 1.0)},
	"sol.neptune": {"style": 3, "a": Color(0.2, 0.36, 0.82), "b": Color(0.14, 0.26, 0.66), "c": Color(0.45, 0.6, 0.95), "seed": 9.4, "tilt": 28.3,
			"bands": 5.0, "atmosphere": 0.55, "atmosphere_color": Color(0.45, 0.6, 1.0)},
}
const DEFAULT_STYLE := {"style": 0, "a": Color(0.5, 0.5, 0.5), "b": Color(0.7, 0.7, 0.7), "c": Color(0.3, 0.3, 0.3), "seed": 0.5, "tilt": 0.0}
const STAR_COLORS := {
	"nearby.proxima-centauri": Color(1.0, 0.5, 0.32),
	"nearby.barnards-star": Color(1.0, 0.58, 0.36),
	"nearby.sirius": Color(0.75, 0.86, 1.0),
}
const KIND_COLORS := {"star": Color(1.0, 0.86, 0.5), "planet": Color(0.55, 0.8, 1.0), "moon": Color(0.8, 0.82, 0.88)}


static func style(body_id: String) -> Dictionary:
	return STYLES.get(body_id, DEFAULT_STYLE)


static func planet_material(body_id: String) -> ShaderMaterial:
	var look: Dictionary = style(body_id)
	var material := ShaderMaterial.new()
	material.shader = PlanetShader
	material.set_shader_parameter("style", int(look["style"]))
	material.set_shader_parameter("color_a", look["a"])
	material.set_shader_parameter("color_b", look["b"])
	material.set_shader_parameter("color_c", look["c"])
	material.set_shader_parameter("seed", float(look["seed"]))
	material.set_shader_parameter("band_count", float(look.get("bands", 9.0)))
	material.set_shader_parameter("atmosphere", float(look.get("atmosphere", 0.0)))
	material.set_shader_parameter("atmosphere_color", look.get("atmosphere_color", Color(0.4, 0.6, 1.0)))
	return material


static func sun_material() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = SunShader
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


static func star_color(body_id: String) -> Color:
	return STAR_COLORS.get(body_id, Color(1.0, 0.95, 0.85))


static func kind_color(kind: String) -> Color:
	return KIND_COLORS.get(kind, Color.WHITE)
