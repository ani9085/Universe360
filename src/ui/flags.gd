extends RefCounted
## 나라와 지역의 깃발. countries.gd 에 적은 짧은 그림말을 SVG 로 바꿔 그린다(그림 파일을 싣지 않는다).
## 작은 우표만 하게 보이므로 문장이 복잡한 깃발은 큰 모양만 남겼다.

const Countries := preload("res://src/content/countries.gd")
const INKS := {"R": "#c8102e", "C": "#de2910", "W": "#ffffff", "B": "#0b4ea2", "N": "#0a1f5c", "A": "#2aa8dc", "L": "#74acdf", "G": "#128a43", "D": "#00693a",
		"Y": "#fcd116", "O": "#f58220", "K": "#161616", "M": "#9e1b32", "S": "#9a9a9a", "U": "#7a4a20"}
## 우리 게임의 지구: 바다, 땅, 구름
const EARTH := '<rect width="3" height="2" fill="#0e1626"/><circle cx="1.5" cy="1" r="0.74" fill="#3f8fcf"/><path d="M1.05 0.55c0.25-0.2 0.6-0.16 0.66 0.02 0.05 0.16-0.2 0.2-0.18 0.36 0.02 0.14-0.2 0.24-0.34 0.12-0.1-0.1-0.3-0.3-0.14-0.5zM1.62 1.12c0.2-0.12 0.46-0.02 0.44 0.16-0.02 0.16-0.24 0.3-0.38 0.24-0.14-0.06-0.2-0.32-0.06-0.4z" fill="#6fb36a"/><g fill="#f7fbfd"><circle cx="0.32" cy="0.4" r="0.05"/><circle cx="2.66" cy="1.5" r="0.05"/><circle cx="2.5" cy="0.34" r="0.035"/><circle cx="0.46" cy="1.62" r="0.035"/></g>'

static var _made: Dictionary = {}


static func texture(code: String, high: float = 32.0) -> Texture2D:
	var id := "%s|%d" % [code, int(high)]
	if not _made.has(id):
		var image := Image.new()
		image.load_svg_from_string(svg(code), high * 2.0 / 2.0)          # 화면보다 두 배 촘촘하게 그려 둔다
		_made[id] = ImageTexture.create_from_image(image)
	return _made[id]


static func svg(code: String) -> String:
	var inside := EARTH
	if Countries.FLAGS.has(code):
		inside = ""
		for piece: String in str(Countries.FLAGS[code]).split(" "):
			inside += _piece(piece.get_slice(":", 0), piece.get_slice(":", 1))
	return '<svg xmlns="http://www.w3.org/2000/svg" width="3" height="2" viewBox="0 0 3 2">%s</svg>' % inside


static func _piece(kind: String, words: String) -> String:
	var v := words.split(",")
	match kind:
		"h", "v": return _bands(words, kind == "v")
		"r": return _box(float(v[0]), float(v[1]), float(v[2]), float(v[3]), v[4])
		"c": return '<circle cx="%s" cy="%s" r="%s" fill="%s"/>' % [v[0], v[1], v[2], INKS[v[3]]]
		"o": return '<circle cx="%s" cy="%s" r="%s" fill="none" stroke-width="%s" stroke="%s"/>' % [v[0], v[1], v[2], v[3], INKS[v[4]]]
		"s": return _star(float(v[0]), float(v[1]), float(v[2]), 5, v[3], float(v[2]) * 0.382, float(v[4]) if v.size() > 4 else 0.0)
		"n": return _star(float(v[0]), float(v[1]), float(v[2]), int(v[3]), v[4], float(v[5]) if v.size() > 5 else float(v[2]) * 0.5, 0.0)
		"p": return '<polygon points="%s" fill="%s"/>' % [",".join(v.slice(1)), INKS[v[0]]]
		"t": return '<polygon points="0,0,%s,1,0,2" fill="%s"/>' % [v[0], INKS[v[1]]]
		"x": return _box(float(v[0]) - float(v[1]) * 0.5, 0, float(v[1]), 2, v[2]) + _box(0, 1.0 - float(v[1]) * 0.5, 3, float(v[1]), v[2])
		"m": return '<circle cx="%s" cy="%s" r="%s" fill="%s"/><circle cx="%s" cy="%s" r="%s" fill="%s"/>' % [v[0], v[1], v[2], INKS[v[5]],
				float(v[0]) + maxf(float(v[3]), 0.0), float(v[1]) - (0.06 if float(v[3]) < 0.0 else 0.0), v[4], INKS[v[6]]]
		"l": return '<line x1="%s" y1="%s" x2="%s" y2="%s" stroke-width="%s" stroke="%s"/>' % [v[0], v[1], v[2], v[3], v[4], INKS[v[5]]]
		"f":
			var out := ""
			for leaf: int in range(int(v[3])):
				out += '<ellipse cx="%s" cy="%s" rx="%s" ry="%s" fill="%s" transform="rotate(%s %s %s)"/>' % [v[0], float(v[1]) - float(v[2]) * 0.55, float(v[2]) * 0.24, float(v[2]) * 0.45, INKS[v[4]], leaf * 360.0 / float(v[3]) + 8.0, v[0], v[1]]
			return out
		"u": return _union(float(v[0]))
		"us":
			var out := _box(0, 0, 1.2, 1.077, "N")
			for row: int in range(9):
				for one: int in range(6 if row % 2 == 0 else 5):
					out += '<circle cx="%s" cy="%s" r="0.034" fill="#ffffff"/>' % [0.1 + one * 0.2 + (0.1 if row % 2 == 1 else 0.0), 0.108 + row * 0.1077]
			return out
		"br":
			return '<path d="M1.075 0.93a1.3 1.3 0 0 1 0.84 0.27" fill="none" stroke="#ffffff" stroke-width="0.09"/>'
		"hr":
			var out := ""
			for row: int in range(5):
				for one: int in range(5):
					out += _box(1.15 + one * 0.14, 0.62 + row * 0.15, 0.14, 0.15, "R" if (row + one) % 2 == 0 else "W")
			return out + '<path d="M1.13 0.6l0.1-0.22 0.13 0.07 0.14-0.1 0.14 0.1 0.13-0.07 0.1 0.22z" fill="#0b4ea2"/>'
		"kr": return _korea()
	return ""


static func _box(x: float, y: float, wide: float, high: float, ink: String) -> String:
	return '<rect x="%s" y="%s" width="%s" height="%s" fill="%s"/>' % [x, y, wide, high, INKS[ink]]


## "R1W2R1" → 굵기가 1, 2, 1 인 세 줄. 수가 없으면 1
static func _bands(words: String, tall: bool) -> String:
	var inks: Array = []
	var sizes: Array = []
	var all := 0.0
	var index := 0
	while index < words.length():
		var ink := words[index]
		index += 1
		var count := ""
		while index < words.length() and words[index].is_valid_int():
			count += words[index]
			index += 1
		inks.append(ink)
		sizes.append(float(count) if not count.is_empty() else 1.0)
		all += sizes[-1]
	var out := ""
	var at := 0.0
	for number: int in range(inks.size()):
		var part: float = sizes[number] / all
		if inks[number] != "_":
			out += _box(at * 3.0, 0, part * 3.0 + 0.004, 2, inks[number]) if tall else _box(0, at * 2.0, 3, part * 2.0 + 0.004, inks[number])
		at += part
	return out


static func _star(x: float, y: float, r: float, arms: int, ink: String, inner: float, turn: float) -> String:
	var points: PackedStringArray = []
	for step: int in range(arms * 2):
		var far := r if step % 2 == 0 else inner
		var angle := -PI * 0.5 + turn + step * PI / arms
		points.append("%.4f,%.4f" % [x + cos(angle) * far, y + sin(angle) * far])
	return '<polygon points="%s" fill="%s"/>' % [" ".join(points), INKS[ink]]


static func _union(times: float) -> String:
	return '<g transform="scale(%s)"><rect width="3" height="2" fill="#0a1f5c"/><path d="M0 0l3 2M3 0L0 2" stroke="#ffffff" stroke-width="0.4"/><path d="M0 0l1.5 1M3 2l-1.5-1" stroke="#c8102e" stroke-width="0.14" transform="translate(-0.035 0.05)"/><path d="M3 0L1.5 1M0 2l1.500-1" stroke="#c8102e" stroke-width="0.14" transform="translate(0.035 0.05)"/><path d="M1.5 0v2M0 1h3" stroke="#ffffff" stroke-width="0.66"/><path d="M1.5 0v2M0 1h3" stroke="#c8102e" stroke-width="0.4"/><path d="M3 2h0.6v0.6H0V2z" fill="none"/></g>%s' % [times, ""]


## 태극과 네 괘. 깃발의 대각선에 맞춰 기울인다.
static func _korea() -> String:
	var out := '<g transform="rotate(33.69 1.5 1)"><path d="M1 1a0.5 0.5 0 0 1 1 0z" fill="#cd2e3a"/><path d="M1 1a0.5 0.5 0 0 0 1 0z" fill="#0047a0"/><circle cx="1.25" cy="1" r="0.25" fill="#cd2e3a"/><circle cx="1.75" cy="1" r="0.25" fill="#0047a0"/></g>'
	# 괘마다 가운데가 끊긴 줄(1)과 이어진 줄(0). 안쪽부터
	for one: Array in [[-1, -1, "000"], [1, -1, "101"], [-1, 1, "010"], [1, 1, "111"]]:
		var angle: float = rad_to_deg(atan2(one[1] * 1.0, one[0] * 1.5))
		out += '<g transform="translate(1.5 1) rotate(%s)">' % angle
		for bar: int in range(3):
			var x := 0.76 + bar * 0.125
			if one[2][bar] == "0":
				out += '<rect x="%s" y="-0.25" width="0.083" height="0.5" fill="#161616"/>' % x
			else:
				out += '<rect x="%s" y="-0.25" width="0.083" height="0.23" fill="#161616"/><rect x="%s" y="0.02" width="0.083" height="0.23" fill="#161616"/>' % [x, x]
		out += "</g>"
	return out
