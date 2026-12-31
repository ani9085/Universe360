extends RefCounted
## 산과 강의 빛깔. 자리와 꼴은 src/colony/scenery.gd 가 정하고, 여기에는 색만 적는다.
## hill: [바위 색, 꼭대기 색, 꼭대기가 시작되는 높이(0~1)]   bank: 강둑 자갈 색 둘   bridge: 다리 빛깔
## 강의 꼴마다 [깊은 색, 밝은 색]

const LOOKS := {
	"sol.earth": {"hill": ["#8b8a7a", "#fbfdfb", 0.60], "bank": ["#cfc3a4", "#a89c82"], "bridge": "#c98a54", "water": ["#2f7596", "#8fcbd6"]},
	"sol.earth.moon": {"hill": ["#9ea2a9", "#eeeeea", 0.62], "bank": ["#8d929b", "#6f747e"], "bridge": "#d8d4c8", "dry": ["#6d727c", "#8f949c"]},
	"sol.mars": {"hill": ["#a9583a", "#7b3b2a", 0.70], "bank": ["#b8694a", "#8a472f"], "bridge": "#c98a54", "dry": ["#8a4a34", "#c98262"], "ice": ["#9ccbe0", "#f6fbfd"]},
	"sol.venus": {"hill": ["#a8662f", "#5f3823", 0.68], "bank": ["#8a5428", "#613a22"], "bridge": "#f0cf87", "lava": ["#a02c0a", "#ffb03c"]},
	"sol.mercury": {"hill": ["#837c78", "#dccfbb", 0.66], "bank": ["#77716e", "#57555a"], "bridge": "#c4b7a6", "ice": ["#a8cfe0", "#f4fafc"]},
	"sol.jupiter": {"hill": ["#f1ddb9", "#fffaf0", 0.58], "bank": ["#fff6e6", "#eacfa6"], "bridge": "#b5623e", "cream": ["#d98a5a", "#fff3df"]},
	"sol.saturn": {"hill": ["#a9bccb", "#ffffff", 0.52], "bank": ["#b7c8d4", "#8fa7b8"], "bridge": "#d9b877", "ice": ["#a5cfe4", "#ffffff"]},
	"sol.uranus": {"hill": ["#c4e4de", "#ffffff", 0.60], "bank": ["#ffffff", "#cde6e1"], "bridge": "#e8967e", "cream": ["#6fb3ba", "#eefaf6"]},
	"sol.neptune": {"hill": ["#dfeaf6", "#ffffff", 0.64], "bank": ["#e6f1fc", "#a9c6e6"], "bridge": "#e7b04a", "cream": ["#2b5fae", "#9cc6f2"]},
	"sol.jupiter.io": {"hill": ["#c98b2c", "#55382c", 0.66], "bank": ["#8a5a30", "#4f382e"], "bridge": "#f6edc4", "lava": ["#a82c06", "#ffb23e"]},
	"sol.jupiter.europa": {"hill": ["#b9d3e0", "#ffffff", 0.56], "bank": ["#dbe8ee", "#b98a72"], "bridge": "#d99a6c", "frozen": ["#7fb6d4", "#eaf6fb"], "ice": ["#9ccde4", "#ffffff"]},
	"sol.saturn.titan": {"hill": ["#b98a4f", "#e2c190", 0.66], "bank": ["#a57a48", "#75552f"], "bridge": "#e0b068", "methane": ["#2b2019", "#8a653a"]},
	"sol.pluto": {"hill": ["#8f5b4a", "#ffffff", 0.54], "bank": ["#c9a58f", "#94634f"], "bridge": "#e2b48a", "ice": ["#b9d8e8", "#fffdf8"]},
	"proxima.b": {"hill": ["#7a4a44", "#f3f8fb", 0.62], "bank": ["#a5766a", "#6c443f"], "bridge": "#d09a6a", "water": ["#274a63", "#7fb3c4"]},
	"trappist1.e": {"hill": ["#7f8a78", "#dfe3cf", 0.64], "bank": ["#c9bfa4", "#98907a"], "bridge": "#c98a54", "water": ["#2c6a7c", "#8fcbc8"]},
	"kepler16.moon": {"hill": ["#9c8a80", "#f3e7d2", 0.62], "bank": ["#c3ae97", "#8f7b6c"], "bridge": "#a5583c", "frozen": ["#86a9c4", "#eef3f6"]},
	"sirius.isle": {"hill": ["#a9b8c6", "#ffffff", 0.52], "bank": ["#dfe7ed", "#a8b6c3"], "bridge": "#8f9fae", "water": ["#3d6f9e", "#b7dbee"]},
	"tauceti.isle": {"hill": ["#c9a26a", "#f0d9a6", 0.62], "bank": ["#e0c493", "#b28d58"], "bridge": "#a5683c", "water": ["#2f7f88", "#a4dcd4"]},
	"altair.isle": {"hill": ["#8d8a52", "#d8c56e", 0.66], "bank": ["#cbb27a", "#97804c"], "bridge": "#8a4b32", "stars": ["#182350", "#a9c0f2"]},
	"vega.isle": {"hill": ["#b9c9d6", "#f7f2ec", 0.60], "bank": ["#efe4d6", "#c8b49f"], "bridge": "#b9805a", "cream": ["#c98aa4", "#f8e6ea"]},
	"pleiades.isle": {"hill": ["#5d8f86", "#bfe6cf", 0.62], "bank": ["#a9cfb9", "#6f9d8b"], "bridge": "#d9c48a", "stars": ["#1d4a78", "#b9ecf6"]},
	"polaris.isle": {"hill": ["#8796a8", "#ffffff", 0.44], "bank": ["#dfe8f0", "#a5b4c3"], "bridge": "#a5683c", "frozen": ["#79a9cc", "#eef7fc"], "ice": ["#8fc3e0", "#ffffff"]},
	"betelgeuse.isle": {"hill": ["#d98a5e", "#ffe2b8", 0.60], "bank": ["#f6d3a4", "#cf9264"], "bridge": "#a34a32", "cream": ["#d8532f", "#ffd7a0"]},
	"psr1257.c": {"hill": ["#56666e", "#a9c2bd", 0.64], "bank": ["#7c8c8f", "#4c5a60"], "bridge": "#c9a06a", "water": ["#122a38", "#4f9a94"]},
	"maker.desk": {"hill": ["#cfd6cf", "#ffffff", 0.60], "bank": ["#f2ead6", "#b9ad92"], "bridge": "#d6a23c", "ink": ["#1b2a55", "#5f7fc8"], "stars": ["#182350", "#a9c0f2"]},
	"andromeda.library": {"hill": ["#cdb892", "#fdf6e4", 0.60], "bank": ["#efe2c4", "#bfa77c"], "bridge": "#7c4a30", "ink": ["#141a30", "#5a6fa8"]},
}


## 진짜 외계행성은 땅 빛깔에서 이끌어 낸다
static func of(place: String, look: Dictionary) -> Dictionary:
	if LOOKS.has(place):
		return LOOKS[place]
	var ground: Array = look["ground"]
	var base := Color(str(ground[1]))
	var dark := Color(str(ground[3]))
	var pale := Color(str(ground[4]))
	var climate := str(look.get("climate", ""))
	var snowy := climate in ["frost", "ice", "sea_ice", "eyeball", "meadow"]
	var cloudy := climate.begins_with("cloud")
	var sea: Dictionary = look.get("water", {})
	var deep := Color(str(sea["deep"])) if sea.has("deep") else Color("#2f7596")
	var light := Color(str(sea["light"])) if sea.has("light") else Color("#8fcbd6")
	return {
		"hill": [_hex(base.lerp(dark, 0.0 if cloudy else 0.55)), "#ffffff" if snowy or cloudy else _hex(pale.lightened(0.12)), 0.56 if snowy else 0.64],
		"bank": [_hex(base.lerp(pale, 0.6)), _hex(base.lerp(dark, 0.6))], "bridge": "#c98a54",
		"water": [_hex(deep), _hex(light)] if sea.get("kind", 0) == 0 else ["#2f7596", "#8fcbd6"],
		"lava": [_hex(deep), _hex(light)] if sea.get("kind", 0) == 2 else ["#a02c0a", "#ffb03c"],
		"dry": [_hex(dark), _hex(base.lerp(pale, 0.4))], "ice": ["#9ccde4", "#ffffff"], "frozen": ["#7fb6d4", "#eaf6fb"],
		"cream": [_hex(dark.lerp(base, 0.25)), _hex(pale.lightened(0.2))], "stars": ["#143a44", "#a4f0dc"],
	}


static func _hex(color: Color) -> String:
	return "#" + color.to_html(false)
