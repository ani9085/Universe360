extends RefCounted
## 세계 열네 곳의 색과 꾸밈(그림 설정). 실제 특징에서 착안했지만 그림은 상상이다.
## 하늘에 뜨는 천체의 크기는 catalog 의 반지름·거리로 셈한 각크기에 grow 를 곱한다(화면의 '이곳은' 쪽지에 배율을 적는다).
##
## ground: [무늬 번호, 색 a, b, c, d]  0 풀밭 1 구덩이 2 모래언덕 3 갈라진 판 4 유황 5 얼음 줄무늬 6 하트 7 낮밤 띠 8 물결 풀밭 9 무대 마루 10 검은 돌 11 책장
## trail:  [모양 번호, 색]  0 흙길 1 발자국 2 징검돌 3 오선 4 점선 5 썰매 자국 6 널빤지
## sun:    way = [방위, 높이] (착륙장에서 본 도), size = 화면 크기 배율, 색, 세기
## air:    0 이면 공기 없는 검은 하늘. day/dusk/night 는 [꼭대기, 지평선] 색
## scatter: [모형, 개수, 가장 작은 배율, 가장 큰 배율]
## cover:   발치의 작은 것 [모양, 개수, 작은 배율, 큰 배율, 아래 색, 위 색]

const LOOKS := {
	"sol.earth": {
		"inks": ["#c73429", "#285b9a"], "board": "#eef4ee",
		"ground": [0, "#88a95f", "#a3bd6e", "#6e8f55", "#e2cf9c"], "trail": [0, "#d9c598"],
		"water": {"kind": 0, "level": -3.2, "deep": "#2f7596", "light": "#7dbccb", "drop": 9.0, "start": 205.0},
		"sun": {"way": [118, 44], "grow": 4.0, "color": "#fff0d2", "energy": 1.05},
		"air": 1.0, "day": ["#4c93c4", "#cbe4ec"], "dusk": "#f3b183", "night": ["#0d1a33", "#24405f"],
		"ambient": ["#bcd3e4", 0.62], "ambient_night": ["#6f8cb8", 0.5],
		"landmark": "postoffice", "house": "mailhouse",
		"cover": [["grass", 900, 0.9, 1.7, "#5f8a43", "#a6c86a"], ["daisy", 170, 0.8, 1.2, "#5f8a43", "#fffaf0"]],
		"scatter": [["tree", 74, 2.2, 4.4], ["flowers", 96, 1.5, 2.4], ["postbox", 7, 2.6, 3.0], ["lamp", 12, 2.8, 3.2]],
		"motes": {"color": "#fff6e2", "size": 0.5, "count": 60, "rise": 0.5, "drift": 1.8, "kind": "petal"},
		"clouds": ["#f7fbfd", 16], "helmet": false, "sky": [["sol.earth.moon", [-32, 34], 7.0]],
		"tune": {"root": 60, "scale": [0, 2, 4, 7, 9], "tempo": 88, "voice": "bell"},
	},
	"sol.earth.moon": {
		"inks": ["#3f5a78", "#d99a2b"], "board": "#eef1f4",
		"ground": [1, "#b4b8bd", "#d0d1cf", "#868c96", "#e2e1dc"], "trail": [1, "#787f8a"],
		"sun": {"way": [130, 40], "grow": 4.0, "color": "#fff7ea", "energy": 1.2},
		"air": 0.0, "night": ["#04070f", "#070c17"], "ambient": ["#93a6c4", 0.55], "ambient_night": ["#6d86b4", 0.5],
		"landmark": "mortar", "house": "moonhouse",
		"cover": [["pebble", 560, 0.5, 1.4, "#8b919b", "#d9dadb"]],
		"scatter": [["moonrock", 110, 1.6, 4.2], ["laurel", 18, 2.6, 3.6], ["ricecakes", 26, 1.8, 2.4]],
		"motes": {"color": "#cfdcf0", "size": 0.22, "count": 40, "rise": 0.05, "drift": 0.2, "kind": "glint"},
		"sky": [["sol.earth", [-24, 32], 7.0]],
		"tune": {"root": 57, "scale": [0, 2, 5, 7, 9], "tempo": 66, "voice": "pluck"},
	},
	"sol.mars": {
		"inks": ["#a5431f", "#2f6f7e"], "board": "#f6ebe2",
		"ground": [2, "#bf6e47", "#d99263", "#8d4830", "#e7b48a"], "trail": [0, "#a85a3a"],
		"sun": {"way": [112, 38], "grow": 4.0, "color": "#ffe9cf", "energy": 1.0},
		"air": 0.85, "day": ["#b98663", "#ecc6a0"], "dusk": "#8fb7cf", "night": ["#17131b", "#38292c"],
		"ambient": ["#e2bfa5", 0.55], "ambient_night": ["#8a7f9c", 0.48],
		"landmark": "workshop", "house": "forgehut",
		"cover": [["pebble", 620, 0.5, 1.5, "#8a452d", "#d88f63"]],
		"scatter": [["redrock", 104, 1.7, 5.0], ["boltplant", 34, 2.0, 2.8], ["rover", 1, 2.4, 2.4]],
		"motes": {"color": "#f0c39c", "size": 0.3, "count": 90, "rise": 0.1, "drift": 4.5, "kind": "dust"},
		"sky": [["sol.mars.phobos", [-40, 50], 9.0]],
		"tune": {"root": 55, "scale": [0, 3, 5, 7, 10], "tempo": 96, "voice": "anvil"},
	},
	"sol.venus": {
		"inks": ["#b06a12", "#2d6d72"], "board": "#fbf1d9",
		"ground": [3, "#d3a052", "#e8c079", "#8f5a2b", "#f2d79b"], "trail": [4, "#a9702f"],
		"sun": {"way": [-96, 46], "grow": 7.0, "color": "#fff0c8", "energy": 0.85},
		"air": 1.4, "day": ["#d6a65b", "#f4d899"], "dusk": "#e9985a", "night": ["#5a3a22", "#8a5c33"],
		"ambient": ["#f0d3a0", 0.66], "ambient_night": ["#b98f66", 0.55],
		"landmark": "clocktower", "house": "uphouse",
		"cover": [["pebble", 300, 0.5, 1.2, "#a4702f", "#f0cf87"], ["curl", 260, 0.9, 1.6, "#b06a2e", "#f0b24d"]],
		"scatter": [["uptree", 62, 2.2, 3.8], ["upsign", 30, 2.4, 3.0], ["cloudpuff", 40, 2.0, 4.0]],
		"motes": {"color": "#fff1c7", "size": 0.35, "count": 50, "rise": 0.4, "drift": 2.2, "kind": "dust"},
		"clouds": ["#fbe7bb", 26], "sky": [],
		"tune": {"root": 62, "scale": [0, 2, 3, 7, 8], "tempo": 84, "voice": "reverse"},
	},
	"sol.mercury": {
		"inks": ["#8a3f1d", "#33566b"], "board": "#f4ede4",
		"ground": [1, "#9a9189", "#bdb2a4", "#5f6068", "#d8cdbb"], "trail": [4, "#6d655f"],
		"sun": {"way": [160, 14], "grow": 4.0, "color": "#ffd8a1", "energy": 1.35},
		"air": 0.0, "night": ["#04060d", "#0a0c14"], "ambient": ["#b3a79f", 0.5], "ambient_night": ["#7d93b8", 0.5],
		"landmark": "bigtop", "house": "wagon",
		"cover": [["pebble", 560, 0.5, 1.5, "#5e5a58", "#c4b7a6"]],
		"scatter": [["crackrock", 96, 1.7, 4.6], ["lanternpole", 26, 2.8, 3.2], ["sundial", 14, 2.2, 2.8]],
		"motes": {"color": "#ffdca8", "size": 0.22, "count": 40, "rise": 0.1, "drift": 0.6, "kind": "glint"},
		"sky": [], "lamps": true,
		"tune": {"root": 52, "scale": [0, 1, 4, 5, 7], "tempo": 72, "voice": "pluck"},
	},
	"sol.jupiter.io": {
		"inks": ["#a34a10", "#5b6a16"], "board": "#fbf3d3",
		"ground": [4, "#e3cb57", "#f1e49d", "#c5742a", "#4a3a31"], "trail": [2, "#f6edc4"],
		"water": {"kind": 2, "level": -4.6, "deep": "#8a2c0d", "light": "#ff9b3d", "drop": 8.0, "start": 285.0},
		"sun": {"way": [122, 36], "grow": 8.0, "color": "#fff4d6", "energy": 1.05},
		"air": 0.18, "air_height": 0.2, "day": ["#0a0d17", "#9a7f33"], "dusk": "#d59a3c", "night": ["#06080f", "#22201a"],
		"ambient": ["#cfc18d", 0.55], "ambient_night": ["#8d8a86", 0.5],
		"landmark": "volcano", "house": "caramelhouse",
		"cover": [["cube", 420, 0.6, 1.3, "#dccf9d", "#fffbe8"], ["pebble", 200, 0.5, 1.2, "#b06a26", "#edc046"]],
		"scatter": [["lollipop", 44, 2.2, 3.8], ["sugarstone", 70, 1.6, 3.6], ["sulfur", 40, 1.6, 3.0]],
		"motes": {"color": "#ffe27a", "size": 0.3, "count": 80, "rise": 2.6, "drift": 1.4, "kind": "ember"},
		"sky": [["sol.jupiter", [-20, 30], 1.7], ["sol.jupiter.europa", [34, 40], 6.0]],
		"tune": {"root": 59, "scale": [0, 2, 4, 6, 9], "tempo": 104, "voice": "bubble"},
	},
	"sol.jupiter.europa": {
		"inks": ["#235f86", "#b1552f"], "board": "#eaf4f8",
		"ground": [5, "#dbe8ee", "#c0d8e4", "#b07050", "#f4f9fb"], "trail": [5, "#9fc0d0"],
		"sun": {"way": [128, 38], "grow": 8.0, "color": "#fbfbff", "energy": 1.0},
		"air": 0.0, "night": ["#050a14", "#0a1826"], "ambient": ["#a9c6d8", 0.6], "ambient_night": ["#6f96bd", 0.55],
		"landmark": "iceorgan", "house": "igloo",
		"cover": [["shard", 520, 0.6, 1.5, "#8fc0da", "#f2fbff"]],
		"scatter": [["iceshard", 84, 1.6, 4.4], ["icebell", 24, 2.2, 3.0], ["coral", 44, 1.8, 3.0]],
		"motes": {"color": "#e6f6ff", "size": 0.26, "count": 80, "rise": -0.5, "drift": 0.5, "kind": "glint"},
		"sky": [["sol.jupiter", [-22, 31], 2.0], ["sol.jupiter.io", [30, 44], 6.0]],
		"tune": {"root": 64, "scale": [0, 2, 4, 7, 11], "tempo": 60, "voice": "glass"},
	},
	"sol.saturn.titan": {
		"inks": ["#9a5510", "#2b5b63"], "board": "#faecd2",
		"ground": [2, "#bd8740", "#d6a75c", "#76512a", "#e8c485"], "trail": [0, "#e3bd7d"],
		"water": {"kind": 1, "level": -4.4, "deep": "#2b2019", "light": "#8a653a", "drop": 8.0, "start": 262.0},
		"sun": {"way": [120, 42], "grow": 10.0, "color": "#ffdca0", "energy": 0.8},
		"air": 1.5, "day": ["#c8893a", "#edbd74"], "dusk": "#d06f35", "night": ["#4a2e18", "#7a4c25"],
		"ambient": ["#e5b87c", 0.66], "ambient_night": ["#a37b55", 0.55],
		"landmark": "wingschool", "house": "podhouse",
		"cover": [["grass", 560, 1.0, 2.0, "#7c4f22", "#d99a45"], ["pebble", 260, 0.6, 1.4, "#7a5330", "#c79458"]],
		"scatter": [["reed", 100, 1.8, 3.4], ["pebble", 70, 1.6, 3.2], ["windvane", 22, 2.4, 3.2]],
		"motes": {"color": "#f7d9a2", "size": 0.42, "count": 70, "rise": -1.6, "drift": 0.6, "kind": "drop"},
		"clouds": ["#f0c98c", 12], "sky": [["sol.saturn", [-26, 34], 3.4]],
		"tune": {"root": 53, "scale": [0, 2, 5, 7, 9], "tempo": 70, "voice": "flute"},
	},
	"sol.pluto": {
		"inks": ["#8c3a24", "#2f6488"], "board": "#f7f1ea",
		"ground": [6, "#d9c3a6", "#f3eee4", "#93543c", "#e6d6c2"], "trail": [5, "#c5d3da"],
		"sun": {"way": [126, 40], "grow": 1.0, "color": "#f6f8ff", "energy": 0.95},
		"air": 0.3, "air_height": 0.42, "day": ["#0b1526", "#7fb2da"], "dusk": "#a9d0ec", "night": ["#060c18", "#2a5072"],
		"ambient": ["#a9bdd0", 0.6], "ambient_night": ["#6d8cb0", 0.55],
		"landmark": "heartarch", "house": "snowhut",
		"cover": [["puff", 460, 0.7, 1.7, "#cfe0ea", "#ffffff"], ["pebble", 180, 0.5, 1.2, "#7d3f2e", "#b86c50"]],
		"scatter": [["snowman", 24, 1.8, 2.8], ["tholin", 74, 1.7, 4.2], ["ddakjipile", 18, 2.2, 2.8]],
		"motes": {"color": "#f4fbff", "size": 0.34, "count": 110, "rise": -0.7, "drift": 0.7, "kind": "snow"},
		"sky": [["sol.pluto.charon", [-24, 34], 4.5]],
		"tune": {"root": 60, "scale": [0, 2, 4, 5, 9], "tempo": 92, "voice": "bell"},
	},
	"proxima.b": {
		"inks": ["#a23a2a", "#2d4f43"], "board": "#f6eae2",
		"ground": [7, "#c4745a", "#4a655c", "#c6d8df", "#dc9b74"], "trail": [0, "#b98a6c"],
		"sun": {"way": [140, 24], "grow": 5.0, "color": "#ffb48a", "energy": 1.1, "disc": "#ff8a5c"},
		"air": 0.9, "air_height": 0.8, "day": ["#8f5350", "#f0a889"], "dusk": "#e6714a", "night": ["#121623", "#2b3a4c"],
		"ambient": ["#d9a592", 0.58], "ambient_night": ["#7d97b5", 0.52],
		"landmark": "greenhouse", "house": "pothouse",
		"cover": [["grass", 760, 0.9, 1.8, "#2c2433", "#7f4a5f"], ["pebble", 180, 0.5, 1.2, "#8f4b38", "#d08a68"]],
		"scatter": [["blackplant", 120, 1.8, 3.8], ["parasolstand", 20, 2.2, 2.8]],
		"motes": {"color": "#ffc9ab", "size": 0.26, "count": 60, "rise": 0.5, "drift": 1.0, "kind": "glint"},
		"sky": [], "tune": {"root": 58, "scale": [0, 3, 5, 6, 10], "tempo": 78, "voice": "pluck"},
	},
	"trappist1.e": {
		"inks": ["#1f6a68", "#c0562f"], "board": "#eef4ec",
		"ground": [8, "#5f9184", "#86b29b", "#3e6d66", "#c98d62"], "trail": [3, "#f1e7c9"],
		"sun": {"way": [-116, 27], "grow": 3.4, "color": "#ffbf94", "energy": 1.05, "disc": "#ff9a63"},
		"air": 0.95, "air_height": 0.62, "day": ["#4f7a90", "#f3c29d"], "dusk": "#ee8a5c", "night": ["#0f1b2a", "#30505f"],
		"ambient": ["#cdbfb0", 0.6], "ambient_night": ["#7ba0b4", 0.52],
		"landmark": "orrery", "house": "bellhouse",
		"cover": [["grass", 820, 0.9, 1.7, "#3f7568", "#a4cdb0"], ["daisy", 150, 0.8, 1.2, "#3f7568", "#ffd9a8"]],
		"scatter": [["chime", 34, 2.4, 3.2], ["drum", 24, 2.0, 2.8], ["flowers", 60, 1.5, 2.2]],
		"motes": {"color": "#ffe9c4", "size": 0.34, "count": 50, "rise": 0.8, "drift": 0.9, "kind": "glint"},
		"sky": [["trappist1.d", [-46, 26], 9.0], ["trappist1.f", [-20, 40], 9.0], ["trappist1.c", [8, 22], 9.0],
				["trappist1.g", [30, 44], 9.0], ["trappist1.b", [52, 28], 9.0], ["trappist1.h", [74, 46], 9.0]],
		"tune": {"root": 62, "scale": [0, 2, 4, 7, 9], "tempo": 90, "voice": "bell"},
	},
	"kepler16.moon": {
		"inks": ["#1e5569", "#c1502e"], "board": "#f5ecdd",
		"ground": [9, "#c4a981", "#d8c29c", "#8c6f4c", "#e8dabd"], "trail": [6, "#a98760"],
		"sun": {"way": [146, 30], "grow": 4.0, "color": "#ffdcae", "energy": 0.85, "disc": "#ffcf94"},
		"sun2": {"way": [84, 24], "grow": 6.0, "color": "#ff9d74", "energy": 0.62, "disc": "#ff7f52"},
		"air": 0.8, "air_height": 0.5, "day": ["#4b7488", "#f0cfa6"], "dusk": "#e58557", "night": ["#0f1a28", "#2f4a58"],
		"ambient": ["#c9bba6", 0.5], "ambient_night": ["#7d97ad", 0.52],
		"landmark": "theatre", "house": "lanternhouse",
		"cover": [["peg", 460, 0.8, 1.5, "#7a5a3a", "#f0dcb4"]],
		"scatter": [["papertree", 60, 2.0, 4.0], ["twopole", 26, 2.2, 3.0]],
		"motes": {"color": "#fff0cf", "size": 0.24, "count": 50, "rise": 0.2, "drift": 0.5, "kind": "glint"},
		"helmet": false, "sky": [["kepler16.b", [-34, 34], 2.2]],
		"tune": {"root": 57, "scale": [0, 2, 3, 7, 10], "tempo": 76, "voice": "musicbox"},
	},
	"psr1257.c": {
		"inks": ["#1d4a52", "#b5771a"], "board": "#e9f0ee",
		"ground": [10, "#3a4a52", "#52646a", "#222d34", "#7fd9bd"], "trail": [2, "#6f8286"],
		"water": {"kind": 0, "level": -3.4, "deep": "#122a38", "light": "#3f7f83", "drop": 9.0, "start": 215.0},
		"sun": {"way": [128, 46], "grow": 1.0, "color": "#c5e6ff", "energy": 0.72, "disc": "#dff3ff"},
		"air": 0.35, "air_height": 0.7, "day": ["#07121b", "#1d4650"], "dusk": "#2d6b66", "night": ["#060d15", "#12262f"],
		"ambient": ["#88a9b5", 0.6], "ambient_night": ["#6f97ab", 0.56],
		"landmark": "lighthouse", "house": "keephouse",
		"cover": [["dot", 420, 0.8, 1.6, "#2c5a56", "#9dffdc"], ["pebble", 300, 0.6, 1.5, "#2a3942", "#6c8792"]],
		"scatter": [["searock", 84, 1.6, 4.4], ["glowgrass", 64, 1.8, 3.0], ["buoy", 14, 2.2, 2.8]],
		"motes": {"color": "#9ff0d4", "size": 0.3, "count": 70, "rise": 0.6, "drift": 0.6, "kind": "glint"},
		"curtain": 1.0, "lamps": true, "sky": [["psr1257.d", [-40, 40], 40.0]],
		"tune": {"root": 50, "scale": [0, 3, 5, 7, 10], "tempo": 64, "voice": "glass"},
	},
	"andromeda.library": {
		"inks": ["#6b3d17", "#1f5672"], "board": "#f8f0dc",
		"ground": [11, "#d9c79c", "#ebdfbd", "#a58a57", "#f6eed6"], "trail": [2, "#f8f1dc"],
		"sun": {"way": [134, 32], "grow": 1.0, "size": 1.8, "color": "#ffe0b0", "energy": 0.8, "disc": "#ffd9a0"},
		"air": 0.42, "air_height": 0.6, "day": ["#14264a", "#8f9fae"], "dusk": "#e6ab78", "night": ["#081226", "#1b2f4c"],
		"ambient": ["#c2c4bf", 0.56], "ambient_night": ["#8096bb", 0.55],
		"landmark": "library", "house": "bookhouse",
		"cover": [["scrap", 460, 0.7, 1.3, "#d9c79c", "#fffaf0"], ["grass", 240, 0.8, 1.4, "#9a8450", "#d8c78c"]],
		"scatter": [["pagetree", 58, 2.0, 3.8], ["bookstack", 44, 1.8, 2.8], ["inkpot", 20, 2.0, 2.8], ["lamp", 12, 2.8, 3.2]],
		"motes": {"color": "#fff6df", "size": 0.62, "count": 34, "rise": 0.4, "drift": 0.8, "kind": "page"},
		"helmet": false, "lamps": true, "sky": [["milkyway", [-24, 30], 14.0]],
		"tune": {"root": 60, "scale": [0, 2, 4, 7, 9], "tempo": 58, "voice": "musicbox"},
	},
}


static func of(id: String) -> Dictionary:
	return LOOKS.get(id, LOOKS["sol.earth.moon"])


static func ink(id: String, index: int) -> Color:
	return Color(str(of(id)["inks"][index]))


static func board(id: String) -> Color:
	return Color(str(of(id)["board"]))


## 착륙장에서 본 방위(도)와 높이(도) → 화면 좌표 방향. 방위 0 은 -Z.
static func direction(pair: Array) -> Vector3:
	var turn := deg_to_rad(float(pair[0]))
	var high := deg_to_rad(float(pair[1]))
	return Vector3(sin(turn) * cos(high), sin(high), -cos(turn) * cos(high))
