extends RefCounted
## 진짜 외계행성의 모습. 날씨(온도와 크기), 별빛의 색, 형제 행성은 자료에서 오고, 땅의 무늬와 빛깔과 풀과 돌은 상상해서 그린다.
## 같은 행성은 언제 가도 같은 모습이다. 돌려주는 꼴은 world_looks.gd 의 한 칸과 같다.

const Exo := preload("res://src/catalog/exo_catalog.gd")
const ExoWorlds := preload("res://src/content/exo_worlds.gd")
const Own := preload("res://src/content/own_world.gd")
const BodyStyle := preload("res://scenes/space/body_style.gd")

const SUN_KM := 695700.0
const AU_KM := 149597870.7

const FOLK := {"ember": "ember", "gecko": "gecko", "pebble": "pebblefolk", "moss": "moss", "owl": "owl", "jelly": "jelly", "hedgehog": "hedgehog", "ray": "ray"}
const FOLK_TINTS := {
	"ember": ["#9a8682", "#a8705f", "#7d7886", "#b08a62"], "gecko": ["#f2b57e", "#e79272", "#cfc583", "#a5c7a4"], "pebble": ["#d2ccc3", "#ddbea3", "#aebcc6"],
	"moss": ["#a9cc78", "#86c0a4", "#dfa3a6", "#e0c672"], "owl": ["#d0a481", "#aeb0c9", "#dfc198"], "jelly": ["#f6c0b6", "#b1dae2", "#f6e3ab", "#d9c3dc"],
	"hedgehog": ["#efddcb", "#d5e5ee", "#f4d3c9"], "ray": ["#f3b08e", "#a4cae8", "#f5dca2", "#dfbfcd"],
}
const HOUSES := {"ember": "embernest", "gecko": "tent", "pebble": "embernest", "moss": "mossburrow", "owl": "mossburrow", "jelly": "bubblehouse", "hedgehog": "snowdome", "ray": "cloudnest"}
const HOUSE_TINTS := {"ember": 0.62, "gecko": 0.22, "pebble": 0.45, "moss": 0.62, "owl": 0.55, "jelly": 0.34, "hedgehog": 0.10, "ray": 0.26}
const GEAR := ["flower", "ribbon", "band", "beanie", "star", "goggles", "leafcrown", "straw", "tophat", ""]

## 날씨마다: styles 땅 무늬, trail 길 모양, air 공기, scatter [모형, 수, 작게, 크게, 물들이는 정도], cover [모양, 수, 작게, 크게], motes, tune, papers [잉크 둘, 종이]
const CLIMATES := {
	"lava": {
		"styles": [10, 3], "trail": 2, "air": 0.42, "high": 0.7, "energy": 1.0, "water": {"kind": 2, "level": -3.0, "drop": 8.0, "start": 172.0, "ponds": 3}, "lamps": true,
		"scatter": [["lavaspout", 30, 1.8, 3.6, 0.8], ["crackrock", 74, 1.6, 4.2, 0.9], ["stonearch", 7, 2.6, 4.0, 0.9]], "cover": [["pebble", 460, 0.5, 1.4]],
		"motes": {"color": "#ffb060", "size": 0.32, "count": 90, "rise": 2.4, "drift": 0.8, "kind": "ember"}, "tune": [50, [0, 1, 4, 5, 8], 92], "papers": ["#a23a1f", "#5b4636", "#f8e9da"],
	},
	"scorched": {
		"styles": [3, 1], "trail": 4, "air": 0.2, "high": 0.6, "energy": 1.2,
		"scatter": [["crackrock", 78, 1.6, 4.6, 0.9], ["stonearch", 16, 2.4, 4.4, 0.95], ["lavaspout", 8, 1.6, 2.6, 0.8]], "cover": [["pebble", 540, 0.5, 1.5]],
		"motes": {"color": "#ffd2a0", "size": 0.24, "count": 50, "rise": 0.8, "drift": 1.0, "kind": "glint"}, "tune": [52, [0, 1, 4, 5, 7], 80], "papers": ["#8a3f1d", "#33566b", "#f6ebdf"],
	},
	"desert": {
		"styles": [2, 21], "trail": 1, "air": 0.72, "high": 0.9, "energy": 1.12,
		"scatter": [["stonearch", 26, 2.4, 5.0, 0.95], ["redrock", 44, 1.8, 4.2, 0.0], ["stonecairn", 14, 1.8, 2.6, 0.7]], "cover": [["pebble", 300, 0.5, 1.2], ["grass", 120, 0.8, 1.4]],
		"motes": {"color": "#ffe6bd", "size": 0.34, "count": 90, "rise": 0.2, "drift": 6.0, "kind": "dust"}, "tune": [57, [0, 1, 4, 5, 8], 96], "papers": ["#9c4322", "#2f6470", "#fbf0dd"],
	},
	"dry": {
		"styles": [8, 2], "trail": 0, "air": 0.88, "high": 1.0, "energy": 1.05,
		"scatter": [["reed", 60, 1.8, 3.2, 0.5], ["stonearch", 10, 2.2, 3.8, 0.9], ["giantcap", 18, 1.8, 3.0, 0.8], ["crackrock", 26, 1.4, 3.0, 0.8]], "cover": [["grass", 560, 0.9, 1.7], ["pebble", 160, 0.5, 1.1]],
		"motes": {"color": "#fff0cc", "size": 0.34, "count": 60, "rise": 0.4, "drift": 2.6, "kind": "petal"}, "tune": [55, [0, 2, 5, 7, 9], 90], "papers": ["#7d5a17", "#2f6470", "#f8f1de"],
	},
	"meadow": {
		"styles": [0, 8], "trail": 0, "air": 1.0, "high": 1.0, "energy": 1.02, "water": {"kind": 0, "level": -3.2, "drop": 9.0, "start": 196.0, "ponds": 2}, "clouds": 14,
		"scatter": [["giantcap", 48, 1.8, 4.2, 0.0], ["tree", 34, 2.2, 4.2, 0.0], ["dewstone", 18, 1.6, 2.4, 0.4]], "cover": [["grass", 860, 0.9, 1.7], ["daisy", 150, 0.8, 1.3]],
		"motes": {"color": "#fff6e2", "size": 0.46, "count": 60, "rise": 0.5, "drift": 1.8, "kind": "petal"}, "tune": [60, [0, 2, 4, 7, 9], 88], "papers": ["#3c6b3a", "#a8452a", "#f3f5e4"],
	},
	"eyeball": {
		"styles": [7], "trail": 0, "air": 0.9, "high": 0.8, "energy": 1.05, "lamps": true,
		"scatter": [["blackplant", 84, 1.8, 3.6, 0.0], ["giantcap", 30, 1.8, 3.6, 0.7]], "cover": [["grass", 640, 0.9, 1.7], ["pebble", 160, 0.5, 1.2]],
		"motes": {"color": "#ffd2b0", "size": 0.26, "count": 60, "rise": 0.5, "drift": 1.0, "kind": "glint"}, "tune": [58, [0, 3, 5, 7, 10], 76], "papers": ["#a23a2a", "#2d4f43", "#f6eae2"],
	},
	"frost": {
		"styles": [16, 5], "trail": 5, "air": 0.62, "high": 0.9, "energy": 1.0, "lamps": true,
		"scatter": [["snowfir", 54, 2.0, 4.2, 0.0], ["icespire", 30, 1.6, 3.4, 0.35], ["snowman", 6, 2.0, 2.6, 0.0]], "cover": [["shard", 240, 0.5, 1.2], ["dot", 260, 0.7, 1.4]],
		"motes": {"color": "#ffffff", "size": 0.34, "count": 130, "rise": -1.2, "drift": 1.4, "kind": "dust"}, "tune": [62, [0, 2, 4, 7, 11], 70], "papers": ["#235f86", "#a8452a", "#eef5f8"],
	},
	"ice": {
		"styles": [5], "trail": 5, "air": 0.0, "high": 0.7, "energy": 1.0,
		"scatter": [["icespire", 50, 1.8, 4.4, 0.4], ["iceshard", 60, 1.6, 4.0, 0.0]], "cover": [["shard", 480, 0.6, 1.4]],
		"motes": {"color": "#e6f6ff", "size": 0.26, "count": 80, "rise": -0.4, "drift": 0.5, "kind": "glint"}, "tune": [64, [0, 2, 4, 7, 11], 60], "papers": ["#235f86", "#b1552f", "#eaf4f8"],
	},
	"sea_ice": {
		"styles": [5, 16], "trail": 6, "air": 1.1, "high": 0.9, "energy": 0.95, "water": {"kind": 0, "level": -3.0, "drop": 9.0, "start": 158.0, "ponds": 5}, "lamps": true, "clouds": 10,
		"scatter": [["icespire", 40, 1.6, 3.8, 0.35], ["bigcoral", 26, 1.8, 3.2, 0.6]], "cover": [["shard", 260, 0.5, 1.2], ["dot", 220, 0.7, 1.4]],
		"motes": {"color": "#f4fbff", "size": 0.5, "count": 70, "rise": 0.1, "drift": 1.6, "kind": "dust"}, "tune": [57, [0, 3, 5, 7, 10], 64], "papers": ["#1f5672", "#a8452a", "#ebf3f5"],
	},
	"sea_steam": {
		"styles": [17, 2], "trail": 6, "air": 1.22, "high": 1.0, "energy": 0.95, "water": {"kind": 0, "level": -3.0, "drop": 9.0, "start": 156.0, "ponds": 5}, "clouds": 18,
		"scatter": [["bigcoral", 62, 1.8, 4.0, 0.95], ["bubblestone", 30, 1.6, 2.8, 0.0]], "cover": [["puff", 320, 0.7, 1.8], ["pebble", 160, 0.5, 1.2]],
		"motes": {"color": "#fffaf2", "size": 1.1, "count": 60, "rise": 1.8, "drift": 0.8, "kind": "dust"}, "tune": [55, [0, 2, 5, 7, 9], 66], "papers": ["#1f6b6a", "#a8452a", "#f7f0e6"],
	},
	"sea_mist": {
		"styles": [0, 17], "trail": 6, "air": 1.24, "high": 1.0, "energy": 0.95, "water": {"kind": 0, "level": -3.0, "drop": 9.0, "start": 154.0, "ponds": 5}, "clouds": 14,
		"scatter": [["bigcoral", 52, 1.8, 3.8, 0.9], ["giantcap", 26, 1.8, 3.4, 0.8], ["glowgrass", 26, 1.6, 2.6, 0.0]], "cover": [["grass", 420, 0.8, 1.5], ["dot", 240, 0.7, 1.4]],
		"motes": {"color": "#f2fbfa", "size": 0.8, "count": 60, "rise": 0.4, "drift": 1.2, "kind": "dust"}, "tune": [53, [0, 2, 4, 7, 9], 62], "papers": ["#1f6b6a", "#8a4a2a", "#eef4ee"],
	},
	"cloud_fire": {
		"styles": [12, 20], "trail": 2, "air": 0.9, "high": 1.0, "energy": 1.1, "clouds": 20,
		"scatter": [["cloudtower", 66, 1.8, 4.4, 0.9], ["pinwheel", 14, 2.2, 3.0, 0.0]], "cover": [["puff", 640, 0.8, 2.1], ["curl", 160, 1.0, 1.8]],
		"motes": {"color": "#ffcf8a", "size": 0.36, "count": 120, "rise": 0.8, "drift": 7.0, "kind": "ember"}, "tune": [55, [0, 1, 4, 7, 8], 104], "papers": ["#a23a1f", "#6b3d17", "#fbeedc"],
	},
	"cloud_ember": {
		"styles": [12, 20], "trail": 2, "air": 1.0, "high": 1.0, "energy": 1.08, "clouds": 20,
		"scatter": [["cloudtower", 66, 1.8, 4.4, 0.8], ["pinwheel", 14, 2.2, 3.0, 0.0]], "cover": [["puff", 640, 0.8, 2.1], ["curl", 160, 1.0, 1.8]],
		"motes": {"color": "#ffe6c0", "size": 0.4, "count": 110, "rise": 0.2, "drift": 6.0, "kind": "dust"}, "tune": [60, [0, 2, 4, 7, 9], 100], "papers": ["#a8452a", "#2f6a80", "#fbf0dd"],
	},
	"cloud_dusk": {
		"styles": [20, 12], "trail": 2, "air": 1.0, "high": 1.0, "energy": 1.04, "clouds": 18,
		"scatter": [["cloudtower", 64, 1.8, 4.2, 0.7], ["pinwheel", 14, 2.2, 3.0, 0.0]], "cover": [["puff", 600, 0.8, 2.0], ["curl", 160, 1.0, 1.8]],
		"motes": {"color": "#fff4dc", "size": 0.4, "count": 90, "rise": 0.1, "drift": 4.0, "kind": "dust"}, "tune": [58, [0, 2, 5, 7, 10], 84], "papers": ["#8a4a2a", "#2f6a80", "#f8f1e2"],
	},
	"cloud_white": {
		"styles": [17, 20], "trail": 2, "air": 1.05, "high": 1.0, "energy": 1.05, "clouds": 24,
		"scatter": [["cloudtower", 70, 1.8, 4.4, 0.3], ["pinwheel", 16, 2.2, 3.2, 0.0]], "cover": [["puff", 700, 0.8, 2.2], ["daisy", 80, 0.8, 1.2]],
		"motes": {"color": "#ffffff", "size": 0.5, "count": 70, "rise": 0.2, "drift": 2.6, "kind": "petal"}, "tune": [62, [0, 2, 4, 7, 9], 92], "papers": ["#2a5ea8", "#a8452a", "#eff5f8"],
	},
	"cloud_cream": {
		"styles": [12, 20], "trail": 2, "air": 1.02, "high": 1.0, "energy": 1.05, "clouds": 20,
		"scatter": [["cloudtower", 66, 1.8, 4.2, 0.6], ["pinwheel", 14, 2.2, 3.0, 0.0]], "cover": [["puff", 640, 0.8, 2.0], ["curl", 180, 1.0, 1.8]],
		"motes": {"color": "#fff2d8", "size": 0.42, "count": 90, "rise": 0.2, "drift": 5.0, "kind": "dust"}, "tune": [62, [0, 2, 4, 7, 9], 96], "papers": ["#a8452a", "#2f6a80", "#fbf0dd"],
	},
	"cloud_blue": {
		"styles": [20, 17], "trail": 2, "air": 1.1, "high": 1.0, "energy": 1.0, "clouds": 22,
		"scatter": [["cloudtower", 64, 1.8, 4.2, 0.6], ["pinwheel", 16, 2.2, 3.2, 0.0]], "cover": [["puff", 560, 0.8, 2.0], ["shard", 120, 0.6, 1.2]],
		"motes": {"color": "#f0f8ff", "size": 0.36, "count": 130, "rise": 0.0, "drift": 10.0, "kind": "dust"}, "tune": [64, [0, 2, 5, 7, 9], 84], "papers": ["#2a5ea8", "#b1552f", "#eef3fa"],
	},
	"pebble": {
		"styles": [1], "trail": 1, "air": 0.0, "high": 0.5, "energy": 1.2, "lamps": true,
		"scatter": [["moonrock", 80, 1.6, 4.0, 0.0], ["stonecairn", 22, 1.8, 3.0, 0.5], ["stonearch", 8, 2.0, 3.2, 0.9]], "cover": [["pebble", 620, 0.5, 1.5]],
		"motes": {"color": "#fff4e0", "size": 0.2, "count": 30, "rise": 0.1, "drift": 0.4, "kind": "glint"}, "tune": [57, [0, 2, 4, 7, 9], 82], "papers": ["#6b4a2a", "#33566b", "#f4efe6"],
	},
	"ash": {
		"styles": [10], "trail": 2, "air": 0.3, "high": 0.7, "energy": 0.72, "lamps": true, "curtain": 1.0,
		"scatter": [["searock", 78, 1.6, 4.2, 0.0], ["glowgrass", 56, 1.8, 3.0, 0.0]], "cover": [["dot", 420, 0.8, 1.6], ["pebble", 300, 0.6, 1.5]],
		"motes": {"color": "#9ff0d4", "size": 0.3, "count": 70, "rise": 0.6, "drift": 0.6, "kind": "glint"}, "tune": [50, [0, 3, 5, 7, 10], 66], "papers": ["#1f5f5a", "#5b4636", "#e9f1ee"],
	},
}
## 날씨마다 빛깔 몇 벌: [땅 a b c d], 길, [하늘 위, 하늘 아래], 노을, [물 깊은 데, 얕은 데], [풀 어두운, 풀 밝은]
const PALETTES := {
	"lava": [
		[["#4a3b3c", "#6a4f4a", "#2c2326", "#8d5c4b"], "#9a7a6c", ["#3a1f24", "#c8694a"], "#ff8a4a", ["#8f1f08", "#ffb040"], ["#3a2c2c", "#8d6a5e"]],
		[["#463f4c", "#665a68", "#2a2530", "#8a6f74"], "#a08c94", ["#2b2030", "#cf8a5e"], "#ff9a5a", ["#96260c", "#ffbe50"], ["#332c38", "#8d7f8c"]],
		[["#5b4636", "#7b5e43", "#33271f", "#a3774d"], "#b49874", ["#46281c", "#e3a052"], "#ffa850", ["#8a2606", "#ffc860"], ["#44332a", "#a98a66"]],
	],
	"scorched": [
		[["#7d5a4b", "#a3755b", "#4c3a38", "#c59a76"], "#5a4440", ["#4a2c28", "#c98a66"], "#f09a62", [], ["#54403c", "#c49a7c"]],
		[["#6b6468", "#8f8486", "#413d44", "#b4a49c"], "#4a464e", ["#33303a", "#b89a90"], "#f0b088", [], ["#46424a", "#b5a8a4"]],
		[["#8a5236", "#b8764a", "#53352b", "#d8a271"], "#5f3c30", ["#55281c", "#d99258"], "#ff9c54", [], ["#5e3a2c", "#d09a6c"]],
	],
	"desert": [
		[["#d99a5e", "#eebf85", "#b06f42", "#f7dcae"], "#b97a48", ["#c98a58", "#f6dcb0"], "#f09058", [], ["#a56a3c", "#f2cf98"]],
		[["#c8674a", "#e28f66", "#95432f", "#f2b98e"], "#9a4a34", ["#a85c4a", "#f0bf9a"], "#f07a4c", [], ["#8e4430", "#ecae88"]],
		[["#e0cfa5", "#f1e5c6", "#bda276", "#fbf4df"], "#c0a476", ["#6f9fa8", "#ece3c8"], "#f0b880", [], ["#b09a68", "#f4ead0"]],
		[["#d79a8d", "#ecc0ae", "#a96a62", "#f7ddcf"], "#b0736a", ["#a97880", "#f5dacb"], "#f09a80", [], ["#a0645e", "#f2cdbf"]],
	],
	"dry": [
		[["#b9a05f", "#d5bd7f", "#8c7644", "#eadcab"], "#a58850", ["#5f9ab0", "#e6dfc4"], "#f0b078", [], ["#8a7a3c", "#dccb84"]],
		[["#a88a63", "#c9ab80", "#7c6246", "#e2cda6"], "#8c6c4a", ["#7d95a6", "#ecd8bb"], "#eaa478", [], ["#7c6a42", "#cdb884"]],
		[["#9ca06a", "#bcbd86", "#70744a", "#dcd9ab"], "#8a8458", ["#6fa39c", "#e4e6c8"], "#edb884", [], ["#6c7440", "#c0c680"]],
	],
	"meadow": [
		[["#7ea75a", "#a3c474", "#587f45", "#cfe09a"], "#c9a877", ["#4f9ac0", "#d3ebe4"], "#f3b183", ["#2f7596", "#7dbccb"], ["#5f8a43", "#b2cf74"]],
		[["#5f9f8e", "#86bfa8", "#3f7469", "#bfe0c8"], "#c2b08c", ["#5fa0b8", "#dcecdf"], "#f0b48c", ["#2f6f86", "#86c0c4"], ["#3f7f6c", "#9fd0b0"]],
		[["#8e5a6d", "#b07e87", "#65405a", "#d9b0a8"], "#c9a48c", ["#8a5f74", "#f0c4b0"], "#f08a68", ["#4a4668", "#a893ac"], ["#5a3450", "#b87f8c"]],
		[["#c09a45", "#dab968", "#93702f", "#efdc9d"], "#b08a5a", ["#7f9fa4", "#f2e2bc"], "#f0a868", ["#3f6f7c", "#9cc0b4"], ["#96742c", "#e2c670"]],
	],
	"eyeball": [
		[["#c4745a", "#4a655c", "#c6d8df", "#dc9b74"], "#b98a6c", ["#8f5350", "#f0a889"], "#e6714a", [], ["#2c2433", "#7f4a5f"]],
		[["#c99a5f", "#4f6b70", "#d5e2ea", "#e2bd85"], "#b8986e", ["#8a6a5a", "#f2c896"], "#ec8a50", [], ["#2f3440", "#7c6a58"]],
		[["#a9687a", "#4d5a72", "#cfd6e8", "#cf98a0"], "#a98a8c", ["#74506a", "#eba898"], "#ea7a62", [], ["#2a2438", "#7a5678"]],
	],
	"frost": [
		[["#e6eef4", "#f4f8fb", "#b9cedd", "#ffffff"], "#b4c8d6", ["#7ea8c6", "#e4eef4"], "#f3c4a8", [], ["#9fc0d6", "#ffffff"]],
		[["#ecdfe0", "#f8efee", "#cdb4bb", "#ffffff"], "#cbb2b4", ["#a08a9c", "#f3dfd8"], "#f2b09a", [], ["#c0a2ac", "#ffffff"]],
		[["#dbe9e2", "#eef6f1", "#a9c7bb", "#ffffff"], "#a8c2b6", ["#7fb0ac", "#e6f0e8"], "#f0c4a0", [], ["#8fb8a8", "#ffffff"]],
	],
	"ice": [
		[["#cfe0ea", "#e9f2f7", "#8fb3c8", "#f8fcfe"], "#9fc0d0", ["#0a1424", "#1c3044"], "#4a6f8c", [], ["#8fc0da", "#f2fbff"]],
		[["#d8d2c8", "#ece7dd", "#a58f80", "#fbf8f2"], "#b8aa9c", ["#12101a", "#2c2830"], "#8a6a5c", [], ["#b8a898", "#fbf6ec"]],
		[["#b9d3d8", "#dcecee", "#6f9aa5", "#f3fbfb"], "#8fb4bc", ["#081a22", "#183640"], "#4a8088", [], ["#7fb4bc", "#ecfafa"]],
	],
	"sea_ice": [
		[["#d7e5ea", "#ecf4f6", "#9dbcc8", "#ffffff"], "#a98f74", ["#7fa8bc", "#e2ecef"], "#f0c0a4", ["#1f4a5f", "#6fa9b8"], ["#8fb8c8", "#ffffff"]],
		[["#dcdfe6", "#eef0f4", "#a8b0c0", "#ffffff"], "#a08a78", ["#8494b0", "#e6e8ee"], "#ecb8a4", ["#2c3e5c", "#8098b8"], ["#98a4bc", "#ffffff"]],
		[["#d2e4dc", "#eaf4ee", "#94b8aa", "#ffffff"], "#a4906c", ["#78a8a4", "#e2eee6"], "#eec09c", ["#214f4b", "#79b3a4"], ["#84b0a0", "#ffffff"]],
	],
	"sea_steam": [
		[["#c9a98e", "#e2cbb2", "#98765f", "#f4e6d4"], "#8f6f58", ["#b89a8a", "#f5ebdf"], "#f0a888", ["#3f7472", "#b0d4c8"], ["#a88468", "#f8ecdc"]],
		[["#b7b0a2", "#d5cfc2", "#857d70", "#efebe0"], "#857058", ["#94a8ac", "#f0efe6"], "#ecb898", ["#4a7284", "#c2dcde"], ["#948c7c", "#f6f2e8"]],
		[["#cf9f7f", "#e8c2a4", "#9c6a50", "#f8e0c8"], "#94644a", ["#c08a6e", "#f8dfc6"], "#f09468", ["#7a5a4c", "#dcbca0"], ["#a87456", "#f8e2cc"]],
		[["#a8b29a", "#c8d0ba", "#7a866c", "#e8ecda"], "#8a7454", ["#8fb0a4", "#eef3e6"], "#eebc94", ["#3a6c64", "#a8d0bc"], ["#7c8c6c", "#eef2de"]],
	],
	"sea_mist": [
		[["#9fb39a", "#c0cfb4", "#71876f", "#e0e8d2"], "#a08a68", ["#7fabb6", "#e7f0ea"], "#f0c09c", ["#2f6673", "#8fc1c0"], ["#5f8468", "#b8cfa4"]],
		[["#c2b59a", "#dcd2bc", "#92866c", "#f0eada"], "#a08460", ["#86a8bc", "#eef0e8"], "#f0b894", ["#345f7a", "#a0c6d6"], ["#8c8258", "#d8cc9c"]],
		[["#a7a3b5", "#c8c4d0", "#7a758c", "#e6e3ea"], "#a08c84", ["#8c98b6", "#e9e6ea"], "#ecb0a0", ["#3c5274", "#a0b2ce"], ["#746c90", "#c4bcd0"]],
	],
	"cloud_fire": [
		[["#e0703c", "#f7a95c", "#9c3420", "#ffdfa0"], "#7c2f24", ["#6c2420", "#f2904f"], "#ffb050", [], ["#c85a30", "#ffd08a"]],
		[["#c94f3f", "#ef8a5f", "#7d2630", "#ffc99a"], "#6c242c", ["#5a2030", "#ee7c54"], "#ff9a58", [], ["#a83c38", "#ffb088"]],
		[["#f0b070", "#fbd9a0", "#c8683c", "#fff3d4"], "#a4583c", ["#984432", "#ffd59a"], "#ffc070", [], ["#d88a50", "#fff0cc"]],
	],
	"cloud_ember": [
		[["#d99a5f", "#efc68c", "#a86240", "#fbe8c4"], "#8c5038", ["#985a48", "#f4cf9c"], "#f59a5c", [], ["#c08152", "#fbe4bc"]],
		[["#c98578", "#e6b29f", "#94524f", "#f8dccb"], "#7c4648", ["#885060", "#f4c4ae"], "#f28c70", [], ["#b06c64", "#f8d8c8"]],
		[["#b9925f", "#dcbc86", "#86603f", "#f5e3ba"], "#745038", ["#7c6c60", "#f0d6a8"], "#eea060", [], ["#9c7848", "#f4e0b4"]],
	],
	"cloud_dusk": [
		[["#d9c49a", "#eee0bf", "#a88b62", "#fdf6e2"], "#8c7454", ["#6f98ac", "#f0e4cb"], "#f0b484", [], ["#b89c70", "#fdf4dc"]],
		[["#c9b0a2", "#e6d3c6", "#97796c", "#fbf0e6"], "#80645c", ["#8a90a4", "#f2dfd2"], "#eea890", [], ["#a88a7c", "#faece0"]],
		[["#b8bfa2", "#d8dcc2", "#858d70", "#f4f5e4"], "#747a5c", ["#74a09c", "#eaeed8"], "#eebc8c", [], ["#949c78", "#f2f4dc"]],
	],
	"cloud_white": [
		[["#dfe9ee", "#f6fafb", "#aac3cf", "#ffffff"], "#8fb0c0", ["#4f96c2", "#d8ebf2"], "#f4bc98", [], ["#b4ccd8", "#ffffff"]],
		[["#ece2d6", "#fbf6ee", "#c9b39c", "#ffffff"], "#b49a80", ["#6fa0b4", "#f2e9da"], "#f4b48c", [], ["#d4bea4", "#ffffff"]],
		[["#d5e6dc", "#eff7f1", "#9dbfad", "#ffffff"], "#88ae9c", ["#5fa8a8", "#e2f0e6"], "#f2c094", [], ["#a8c8b8", "#ffffff"]],
	],
	"cloud_cream": [
		[["#dcae7a", "#f6e7c9", "#a95c39", "#fffaf0"], "#4f98a0", ["#3f93ad", "#cfe9e2"], "#ef9a5e", [], ["#c08152", "#f7e4c4"]],
		[["#e6d09a", "#f8edcc", "#bf9a5c", "#fffaf0"], "#8c7444", ["#6fa4b0", "#f2ecd2"], "#f0b470", [], ["#cca868", "#fbf0d0"]],
		[["#d8b7a6", "#f3e1d4", "#a87562", "#fffaf4"], "#8c6054", ["#7c94ac", "#f2dfd4"], "#f0a084", [], ["#bc8c7c", "#f8e8dc"]],
	],
	"cloud_blue": [
		[["#6fa3cf", "#a9cbe6", "#3f6fa4", "#eef6fc"], "#eef6fc", ["#2f64ac", "#bcd8f0"], "#e8b8a4", [], ["#4a80b4", "#d4e8f8"]],
		[["#7fc0c4", "#b4dedd", "#4b8c95", "#f0fafa"], "#f0fafa", ["#3a8898", "#cce8e6"], "#ecc09c", [], ["#58a0a6", "#dcf2f0"]],
		[["#8a9fc8", "#bac8e2", "#596c9c", "#f0f3fb"], "#f0f3fb", ["#45609c", "#cfd8ee"], "#e8b0a8", [], ["#6478ac", "#dce4f4"]],
	],
	"pebble": [
		[["#9a948c", "#bab1a5", "#65615f", "#d6ccbe"], "#6d655f", ["#0a0c14", "#1a1c26"], "#6a5a50", [], ["#5e5a58", "#c4b7a6"]],
		[["#a58a74", "#c7ab92", "#6d5a4e", "#e0cbb4"], "#6c5646", ["#0e0a10", "#221a1e"], "#7a5a48", [], ["#6a5648", "#d0b498"]],
		[["#858d94", "#a9b0b5", "#575e66", "#cdd2d4"], "#565e68", ["#080c14", "#161e28"], "#50606c", [], ["#4e565e", "#b4bcc2"]],
	],
	"ash": [
		[["#454a50", "#5f656b", "#2b2f35", "#7f868a"], "#8fa0a4", ["#07121b", "#1d4650"], "#2d6b66", [], ["#2c5a56", "#9dffdc"]],
		[["#4a4650", "#66606c", "#2e2a34", "#88808c"], "#a094a4", ["#0c0c1a", "#2c3a5c"], "#3c5a84", [], ["#34507c", "#a8d4ff"]],
	],
}
## 널리 알려진 빛깔이 따로 있는 행성: 날씨의 빛깔 대신 쓴다
const OWN := {
	"HD 189733 b": [["#2f5fa8", "#5d8fd0", "#1d3b74", "#cfe0f6"], "#dce8f8", ["#16306c", "#7fb0e8"], "#e8a88c", [], ["#2a529a", "#a8c8f0"]],
	"TrES-2 b": [["#2b2526", "#3b3032", "#191516", "#6a3a30"], "#7c5a50", ["#140e12", "#5a2c28"], "#c8553a", [], ["#241e20", "#7c4a40"]],
	"WASP-12 b": [["#3a2628", "#5a3634", "#1f1518", "#c86a3c"], "#8c5a4c", ["#241418", "#a8482e"], "#ff8a48", [], ["#301e20", "#a85c44"]],
	"KELT-9 b": [["#f6dcae", "#fff1d2", "#e0a460", "#ffffff"], "#c88a58", ["#b86a44", "#fff0cc"], "#ffd890", [], ["#f0c080", "#ffffff"]],
	"GJ 1214 b": [["#b9b6a4", "#d8d5c4", "#8b8874", "#f2f0e2"], "#8c7858", ["#a4ae9c", "#f4f0de"], "#eec08c", ["#4c6c68", "#c0d4c4"], ["#9a967c", "#f4f2e2"]],
	"Kepler-51 d": [["#f0c4cc", "#fbe4e6", "#d48c9c", "#ffffff"], "#c87c8c", ["#7cb0d0", "#fbe6e6"], "#f6a89c", [], ["#e8aab8", "#ffffff"]],
	"51 Peg b": [["#d4683c", "#f0a060", "#96382a", "#fbdca4"], "#7c3228", ["#74322c", "#f4a868"], "#ff9c50", [], ["#b85834", "#fbcc94"]],
}
## 내 행성의 빛깔. 물과 숲이 있는 행성은 철마다 옷을 갈아입는다(봄, 여름, 가을, 겨울)
const MINE := {
	"lava": [[["#5a4440", "#7c5b4e", "#33282a", "#b0714f"], "#a58474", ["#4a2824", "#d9835a"], "#ff944e", ["#9a2a0a", "#ffc058"], ["#45332f", "#a07a66"]]],
	"desert": [[["#dba765", "#f0c98f", "#b47a48", "#f9e3b8"], "#bd8450", ["#7fa6b4", "#f4e2c2"], "#f2a068", [], ["#a3703f", "#f3d49e"]]],
	"meadow": [
		[["#8fb968", "#b5d385", "#6a924e", "#f0d6d8"], "#d8b98a", ["#6fb3d2", "#e6f1ec"], "#f6bfa0", ["#3a86a6", "#94cfd8"], ["#6f9c50", "#c7df8e"]],
		[["#6ba14f", "#90bf64", "#4a7a3c", "#c2dc86"], "#cba674", ["#3f95c8", "#cfeaf0"], "#f4a878", ["#23708f", "#6ebccb"], ["#4c7f38", "#a2cc66"]],
		[["#c39a4c", "#ddb868", "#8f7038", "#e79c5c"], "#a98455", ["#6f9fba", "#f0e4cf"], "#f09a5c", ["#3a6f84", "#93bcc0"], ["#a4672e", "#ecb058"]],
		[["#dbe6ea", "#f1f6f8", "#a9bcc2", "#ffffff"], "#b6a48e", ["#86aac4", "#ecf2f4"], "#f0bfa4", ["#3d6c86", "#a4c8d4"], ["#9fb6a0", "#f4f8f8"]]],
	"frost": [[["#e6eef4", "#f6fafc", "#b4cbdc", "#ffffff"], "#b4c8d6", ["#7ea8c6", "#e8f0f4"], "#f3c4a8", [], ["#9fc0d6", "#ffffff"]]],
	"ice": [[["#cfe0ea", "#e9f2f7", "#8fb3c8", "#f8fcfe"], "#9fc0d0", ["#0c182c", "#22384e"], "#5a7f98", [], ["#8fc0da", "#f2fbff"]]],
}
const SWING := {23: 9.0, 50: 17.0, 90: 24.0}      ## 여름과 겨울에 해의 높이가 달라지는 폭(도). 그림이라 진짜 기울기보다 좁다
const MOON_LOOKS: Array = [{"style": 0, "a": "#c4beb2", "b": "#dfd9cc", "c": "#8c867d", "seed": 3.1, "craters": 1.0}, {"style": 0, "a": "#d8ac8c", "b": "#ecccb0", "c": "#a87a60", "seed": 5.6, "craters": 0.7},
		{"style": 5, "a": "#b8d0dc", "b": "#e2eef3", "c": "#7f9fb2", "seed": 1.9}]

const BODIES := {
	"lava": {"style": 5, "ground": true, "c": "#ff8a3c", "air": 0.35}, "scorched": {"style": 0, "ground": true, "craters": 0.7, "air": 0.1}, "desert": {"style": 0, "ground": true, "air": 0.4},
	"dry": {"style": 9, "ground": true, "air": 0.5}, "meadow": {"style": 1, "sea": true, "air": 0.8}, "eyeball": {"style": 8, "ground": true, "air": 0.5}, "frost": {"style": 5, "ground": true, "air": 0.4},
	"ice": {"style": 5, "ground": true}, "sea_ice": {"style": 5, "ground": true, "air": 0.6}, "sea_steam": {"style": 4, "ground": true, "air": 0.8}, "sea_mist": {"style": 4, "ground": true, "air": 0.8},
	"cloud_fire": {"style": 2, "ground": true, "bands": 7.0, "air": 0.6}, "cloud_ember": {"style": 2, "ground": true, "bands": 9.0, "air": 0.5}, "cloud_dusk": {"style": 3, "ground": true, "bands": 8.0, "air": 0.4},
	"cloud_white": {"style": 4, "ground": true, "air": 0.5}, "cloud_cream": {"style": 2, "ground": true, "bands": 11.0, "air": 0.3}, "cloud_blue": {"style": 3, "ground": true, "bands": 7.0, "air": 0.5},
	"pebble": {"style": 0, "ground": true, "craters": 1.0}, "ash": {"style": 0, "ground": true, "craters": 0.5},
}

static var _made: Dictionary = {}


static func of(id: String) -> Dictionary:
	var key := _key(id)
	if not _made.has(key):
		_made[key] = _build(_traits(id))
	return _made[key]


static func _traits(id: String) -> Dictionary:
	return Own.traits() if id == Own.PLANET else Exo.traits(id)


## 내 행성은 다시 빚거나 철이 바뀌면 모습도 달라진다
static func _key(id: String) -> String:
	return "%s#%s|%d" % [id, Own.shape(), Own.season()] if id == Own.PLANET else id


static func forget() -> void:
	_made = {}


## 0..1 로 고르게 흩은 수. salt 마다 다르다.
static func _roll(made: Dictionary, salt: int) -> float:
	return float((int(made["seed"]) / (salt * 7 + 1) + salt * 131) % 1009) / 1008.0


## 그 행성의 빛깔 한 벌. 같은 날씨라도 행성마다 조금씩 다르게 옮긴다.
static func palette(made: Dictionary) -> Array:
	if made.has("own"):
		var years: Array = MINE[made["climate"]]
		return years[maxi(int(made["season"]), 0) % years.size()]
	if OWN.has(made["official"]):
		return OWN[made["official"]]
	var sets: Array = PALETTES[made["climate"]]
	var pick: int = int(_roll(made, 3) * 0.999 * sets.size())
	if made["climate"] == "meadow":
		# 붉은 별 아래서는 풀도 짙은 빛으로, 노란 별 아래서는 풀빛으로 그린다(상상).
		var kelvin := float(made["kelvin"]) if made["kelvin"] != null else 5500.0
		pick = [2, 1][pick % 2] if kelvin < 4000.0 else ([3, 0][pick % 2] if kelvin < 5300.0 else [0, 1][pick % 2])
	var from: Array = sets[pick]
	var turn := lerpf(-0.032, 0.032, _roll(made, 5))
	var bright := lerpf(-0.045, 0.045, _roll(made, 8))
	return [(from[0] as Array).map(func(hex: String) -> String: return _shift(hex, turn, bright)), _shift(from[1], turn, bright), (from[2] as Array).map(func(hex: String) -> String: return _shift(hex, turn * 0.7, 0.0)),
			from[3], (from[4] as Array).map(func(hex: String) -> String: return _shift(hex, turn, 0.0)), (from[5] as Array).map(func(hex: String) -> String: return _shift(hex, turn, bright))]


static func _shift(hex: String, turn: float, bright: float) -> String:
	var color := Color(hex)
	return "#" + Color.from_hsv(fposmod(color.h + turn, 1.0), color.s, clampf(color.v + bright * color.v, 0.0, 1.0)).to_html(false)


static func _mix(a: String, b: String, share: float) -> String:
	return "#" + Color(a).lerp(Color(b), share).to_html(false)


## 하늘에 뜬 별의 폭(도). 모르면 0
static func sun_degrees(made: Dictionary) -> float:
	if made["star_radius"] == null or made["away"] == null or float(made["away"]) <= 0.0:
		return 0.0
	return rad_to_deg(2.0 * asin(clampf(float(made["star_radius"]) * SUN_KM / (float(made["away"]) * AU_KM), 0.0, 1.0)))


static func _build(made: Dictionary) -> Dictionary:
	var climate: Dictionary = CLIMATES[made["climate"]]
	var colors := palette(made)
	var kind: String = ExoWorlds.KIND[made["climate"]]
	var kelvin := float(made["kelvin"]) if made["kelvin"] != null else 5500.0
	var star := BodyStyle.star_color(kelvin)
	var light := star.lerp(Color.WHITE, 0.45)
	var ground: Array = [int(climate["styles"][int(_roll(made, 2) * 0.999 * (climate["styles"] as Array).size())])]
	ground.append_array(colors[0])
	var airless: bool = float(climate["air"]) <= 0.0
	var papers: Array = climate["papers"]
	var look := {
		"inks": [papers[0], papers[1]], "board": papers[2], "ground": ground, "trail": [climate["trail"], colors[1]],
		"sun": _sun(made, kelvin, star, light, float(climate["energy"])), "air": climate["air"], "air_height": climate["high"],
		"dusk": colors[3], "landmark": "starbox" if made.has("own") else "plinth", "house": HOUSES[kind],
		"house_tint": _mix("#ffffff", colors[0][1], HOUSE_TINTS[kind]), "helmet": true,
		"cover": [], "scatter": [], "motes": climate["motes"], "lamps": climate.get("lamps", false), "sky": _siblings(made),
	}
	var above: Array = colors[2]
	if not airless:
		var tinge := 2.4 if made.has("own") else 1.0      # 내 별은 빛깔을 고른 보람이 있게 하늘에 더 짙게 비친다
		look["day"] = [_mix(above[0], "#" + star.to_html(false), 0.10 * tinge), _mix(above[1], "#" + star.to_html(false), 0.16 * tinge)]
	look["night"] = [_mix("#070c18", above[0], 0.10), _mix("#141c2e", above[0], 0.26)]
	look["ambient"] = [_mix(_mix("#c4ccd4", above[1], 0.55), "#" + star.to_html(false), 0.2), 0.62 if not airless else 0.54]
	look["ambient_night"] = [_mix("#7f97bd", above[0], 0.22), 0.54]
	if climate.has("curtain"):
		look["curtain"] = climate["curtain"]
	if climate.has("clouds"):
		look["clouds"] = [_mix("#ffffff", above[1], 0.45), climate["clouds"]]
	if climate.has("water") and not (colors[4] as Array).is_empty():
		look["water"] = (climate["water"] as Dictionary).duplicate()
		look["water"]["deep"] = colors[4][0]
		look["water"]["light"] = colors[4][1]
	for entry: Array in climate["cover"]:
		var pair: Array = colors[5]
		if entry[0] == "daisy":
			pair = ["#fff6e0", _mix("#f0b060", colors[3], 0.5)]
		look["cover"].append([entry[0], entry[1], entry[2], entry[3], pair[0], pair[1]])
	for index: int in range((climate["scatter"] as Array).size()):
		var entry: Array = (climate["scatter"][index] as Array).duplicate()
		if entry[0] == "tree" and kelvin < 4000.0:
			entry[0] = "blackplant"      # 붉은 별 아래에는 짙은 잎
		var count := int(float(entry[1]) * lerpf(0.72, 1.28, _roll(made, 20 + index)))
		look["scatter"].append([entry[0], maxi(count, 4), entry[2], entry[3], _prop_tint(made, str(entry[0]), colors, float(entry[4]))])
	if made["around_two"]:
		# 두 번째 별의 크기는 자료에 없어, 첫째보다 작은 붉은 별로 그린다.
		var way: Array = look["sun"]["way"]
		look["sun2"] = {"way": [float(way[0]) + 17.0, float(way[1]) + 9.0], "grow": 1.0, "size": clampf(sun_degrees(made) * float(look["sun"]["grow"]) * 0.5, 0.8, 5.0),
				"color": "#ffb48c", "disc": "#ff8f62", "energy": 0.42, "body": ""}
	elif int(made["stars"]) >= 2:
		var mates: Array = []
		for index: int in range(mini(int(made["stars"]) - 1, 2)):
			mates.append({"way": [lerpf(-70.0, 60.0, _roll(made, 31 + index)), lerpf(34.0, 58.0, _roll(made, 41 + index))], "size": 0.5 - 0.14 * index, "color": ["#ffd2a0", "#ffb08a"][index]})
		look["mates"] = mates
	var tune: Array = climate["tune"]
	# 같은 날씨의 행성은 같은 곡을 듣되, 행성마다 반음 몇 개쯤 높거나 낮다. 높이면 그만큼 빨라진다(music.gd).
	var lift := int(_roll(made, 14) * 4.99) - 2
	look["tune"] = {"song": "climate." + str(made["climate"]), "lift": lift, "root": int(tune[0]) + lift, "scale": tune[1], "tempo": float(tune[2]) * pow(2.0, lift / 12.0)}
	return look


static func _sun(made: Dictionary, kelvin: float, star: Color, light: Color, energy: float) -> Dictionary:
	var degrees := sun_degrees(made)
	# 진짜로 큰 별은 그대로, 작게 보이는 별은 네 배까지만 키워 그린다.
	var grow := 1.0 if degrees > 8.0 else (4.0 if degrees * 4.0 <= 8.0 else 8.0 / degrees)
	var low: bool = made["facing"] and made["climate"] in ["eyeball", "lava", "scorched", "desert", "dry"]
	var way: Array = [lerpf(112.0, 152.0, _roll(made, 11)), lerpf(15.0, 21.0, _roll(made, 12)) if low else lerpf(30.0, 48.0, _roll(made, 12))]
	if degrees > 26.0:
		way[1] = maxf(way[1], degrees * 0.55)      # 아주 큰 별이 땅에 반쯤 잠기지 않게
	var sun := {"way": way, "grow": grow, "color": "#" + light.to_html(false), "energy": energy, "disc": "#" + star.to_html(false)}
	if made.has("own") and int(made["season"]) >= 0:
		way[1] = clampf(38.0 + float(SWING[int(made["tilt"])]) * [0.0, 1.0, 0.0, -1.0][int(made["season"])], maxf(16.0, degrees * 0.55), 64.0)
	if made["pulsar"]:
		sun["disc"] = "#dff3ff"
		sun["color"] = "#c5e6ff"
	if degrees * grow > 5.0:
		var giant: bool = made["star_radius"] != null and float(made["star_radius"]) > 6.0
		sun["face"] = {"boil": 0.8 if giant else 0.35, "spots": 0.8 if kelvin < 4000.0 else 0.25, "energy": 1.12, "cool": "#" + star.lerp(Color("#d2401c"), 0.4 if kelvin < 7000.0 else 0.05).to_html(false)}
	return sun


## 같은 별을 도는 형제 가운데 가까운 둘을 하늘에 띄운다. 크기는 가장 가까워졌을 때의 진짜 폭에 grow 를 곱한다.
static func _siblings(made: Dictionary) -> Array:
	var near: Array = []
	if made.has("own"):
		return _moons(int(made["moons"]))
	if made["away"] == null:
		return near
	for id: String in Exo.planets_of(Exo.host_index(made["id"])):
		var other := Exo.traits(id)
		if id == made["id"] or other.is_empty() or other["away"] == null:
			continue
		var gap := absf(float(other["away"]) - float(made["away"])) * AU_KM
		if gap <= 0.0:
			continue
		var degrees := rad_to_deg(2.0 * asin(clampf(float(other["radius"]) * Exo.EARTH_KM / gap, 0.0, 1.0)))
		if degrees > 0.004:
			near.append([degrees, id])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var out: Array = []
	for index: int in range(mini(near.size(), 2)):
		var grow := clampf([6.0, 3.6][index] / float(near[index][0]), 1.0, 400.0)
		out.append([near[index][1], [lerpf([-52.0, -8.0][index], [-26.0, 24.0][index], _roll(made, 51 + index)), lerpf(24.0, 44.0, _roll(made, 61 + index))], grow])
	return out


## 내 행성의 하늘에 뜨는 달. 크기의 차례는 셈한 그대로 두고 잘 보이게 키운다.
static func _moons(count: int) -> Array:
	var out: Array = []
	for index: int in range(count):
		var body_ := Own.body(Own.MOONS[index])
		var degrees := rad_to_deg(2.0 * asin(clampf(float(body_["radius_km"]) / float(body_["orbit_radius_km"]), 0.0, 1.0)))
		out.append([Own.MOONS[index], [[-46.0, 14.0, 54.0][index], [30.0, 47.0, 24.0][index]], clampf([6.0, 4.2, 3.0][index] / degrees, 1.0, 40.0)])
	return out


static func _prop_tint(made: Dictionary, model: String, colors: Array, share: float) -> String:
	if model == "giantcap":
		return ["#f2a48c", "#e8c070", "#c8a8d0", "#a8d0c0", "#f0b8c0"][int(_roll(made, 71) * 4.99)]
	if model == "bigcoral":
		return ["#f4a898", "#f0c878", "#a4d4d0", "#e8a8c0"][int(_roll(made, 72) * 3.99)]
	if model == "tree":
		return _mix("#ffffff", colors[5][1], 0.6)
	return _mix("#ffffff", colors[0][1], share)


# ───────────────────────── 이웃과 천체 ─────────────────────────

## 이웃 [모형 이름, 차림]
static func folk(id: String, index: int, size: float) -> Array:
	var made := Exo.traits(id)
	var kind: String = ExoWorlds.KIND[made["climate"]]
	var tints: Array = FOLK_TINTS[kind]
	var tint := Color(str(tints[int(_roll(made, 81) * 0.999 * tints.size())]))
	tint = tint.lerp(Color.WHITE, [0.0, 0.32, 0.12][index % 3])
	tint = Color.from_hsv(fposmod(tint.h + [0.0, 0.012, -0.035][index % 3], 1.0), tint.s, tint.v)
	var gear: String = GEAR[(int(made["seed"]) / 5 + index * 3) % GEAR.size()]
	var look := {"size": size * [1.0, 0.86, 1.08][index % 3], "seed": index * 1.7 + 0.4 + _roll(made, 82) * 5.0, "tint": tint}
	if not gear.is_empty():
		look["accessory"] = gear
	return [FOLK[kind], look]


## 우주에서 본 모습(body_style.gd 의 한 칸)
static func body(id: String) -> Dictionary:
	if id in Own.MOONS:
		return MOON_LOOKS[Own.MOONS.find(id)]
	return body_of(_traits(id))


static func body_of(made: Dictionary) -> Dictionary:
	var plan: Dictionary = BODIES[made["climate"]]
	var colors := palette(made)
	var ground: Array = colors[0]
	var out := {"style": plan["style"], "a": ground[0], "b": ground[1], "c": plan.get("c", ground[2]), "seed": _roll(made, 91) * 9.0, "tilt": 0.0 if made["facing"] else _roll(made, 92) * 28.0}
	if plan.has("sea"):
		out["a"] = colors[4][0]
		out["b"] = ground[0]
		out["c"] = ground[3]
	for key: String in ["craters", "bands", "air"]:
		if plan.has(key):
			out[key] = plan[key]
	if plan.has("air"):
		out["air_color"] = colors[2][1]
	return out


# ───────────────────────── 우표 ─────────────────────────

static var _stamps: Dictionary = {}


## 도감에 꽂는 행성 우표. 크기의 차례와 날씨의 빛깔을 담는다.
static func stamp(id: String, words: String) -> Dictionary:
	var key := _key(id)
	if not _stamps.has(key):
		_stamps[key] = _picture(id)
	return {"title": words, "label": words, "stamp": {"inks": _stamps[key][0], "art": []}, "picture": _stamps[key][1]}


static func _picture(id: String) -> Array:
	return picture_of(_traits(id))


## 성질만으로 그린 행성 그림. 아직 빚는 중인 행성도 그린다.
static func picture_of(made: Dictionary) -> Array:
	var colors := palette(made)
	var ground: Array = colors[0]
	var climate: String = made["climate"]
	var papers: Array = CLIMATES[climate]["papers"]
	var night := _mix("#101a30", papers[1], 0.34)
	var star := "#" + BodyStyle.star_color(float(made["kelvin"]) if made["kelvin"] != null else 5500.0).to_html(false)
	var wide := clampf(15.0 + 17.0 * pow(float(made["radius"]), 0.36), 20.0, 60.0)
	var at := Vector2(56, 60)
	var shapes := PackedStringArray(['<rect width="116" height="116" fill="%s"/>' % night])
	for index: int in range(16):
		shapes.append('<circle cx="%.1f" cy="%.1f" r="%.1f" fill="#fff8e8" opacity="0.7"/>' % [_roll(made, 101 + index) * 116.0, _roll(made, 131 + index) * 116.0, 0.5 + _roll(made, 161 + index)])
	var sun := clampf(5.0 + sun_degrees(made) * 0.5, 6.0, 22.0)
	shapes.append('<circle cx="98" cy="17" r="%.1f" fill="%s" opacity="0.32"/><circle cx="98" cy="17" r="%.1f" fill="%s"/>' % [sun * 1.5, star, sun, star])
	shapes.append('<clipPath id="ball"><circle cx="%.1f" cy="%.1f" r="%.1f"/></clipPath><g clip-path="url(#ball)"><rect width="116" height="116" fill="%s"/>' % [at.x, at.y, wide, ground[0]])
	if climate.begins_with("cloud"):
		for band: int in range(5):
			var high := at.y - wide + wide * 2.0 * (band + 0.3 + 0.4 * _roll(made, 201 + band)) / 5.0
			shapes.append('<path d="M-4 %.1fq20 %.1f 40 0t40 0t40 0t40 0v%.1fh-160z" fill="%s"/>' % [high, 4.0 - band, wide * (0.10 + 0.14 * _roll(made, 211 + band)), ground[1 + band % 3]])
	else:
		var sea: Array = colors[4]
		if climate.begins_with("sea") or climate == "meadow":
			shapes.append('<rect width="116" height="116" fill="%s"/>' % sea[1])
		for index: int in range(7):
			var spot := at + Vector2.from_angle(_roll(made, 221 + index) * TAU) * wide * 0.9 * _roll(made, 231 + index)
			var ink: String = ground[index % 3]
			if climate == "lava":
				ink = ["#ff8a3c", ground[2], ground[1]][index % 3]
			shapes.append('<ellipse cx="%.1f" cy="%.1f" rx="%.1f" ry="%.1f" fill="%s"/>' % [spot.x, spot.y, wide * (0.14 + 0.24 * _roll(made, 241 + index)), wide * (0.10 + 0.14 * _roll(made, 251 + index)), ink])
		if climate == "eyeball":
			shapes.append('<circle cx="%.1f" cy="%.1f" r="%.1f" fill="%s"/>' % [at.x - wide * 0.35, at.y + wide * 0.3, wide * 1.15, ground[2]])
			shapes.append('<circle cx="%.1f" cy="%.1f" r="%.1f" fill="%s"/>' % [at.x + wide * 0.34, at.y - wide * 0.3, wide * 0.72, ground[0]])
	# 별 반대쪽은 그늘
	shapes.append('<path fill-rule="evenodd" fill="#0b1226" opacity="0.42" d="M-90 -90h300v300h-300z M%.1f %.1fa%.1f %.1f 0 1 0 %.1f 0a%.1f %.1f 0 1 0 -%.1f 0z"/></g>' % [
			at.x + wide * 0.34 - wide * 1.12, at.y - wide * 0.36, wide * 1.12, wide * 1.12, wide * 2.24, wide * 1.12, wide * 1.12, wide * 2.24])
	var image := Image.new()
	image.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="116" height="116" viewBox="0 0 116 116">%s</svg>' % "".join(shapes), 1.6)
	return [[papers[0], papers[1]], ImageTexture.create_from_image(image)]
