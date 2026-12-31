extends RefCounted
## 그림 글자. SVG 선 그림을 코드에 적어 두고 필요한 크기와 색으로 찍어 쓴다(직접 그린 것, 외부 자산 없음).
## 24×24 칸, 선 굵기 2.8, 끝과 모서리는 둥글게. 닫기·앞뒤 같은 조작과 소인에만 쓴다.
## 물건을 뜻하는 자리에는 선 그림 대신 이 세계의 모형을 찍은 물건 그림을 쓴다(thing, tools/models/things.gd).

const LINE := '<g fill="none" stroke="#INK#" stroke-width="2.8" stroke-linecap="round" stroke-linejoin="round">%s</g>'
const FILL := '<g fill="#INK#">%s</g>'
const SHAPES := {
	"close": [LINE, '<path d="M6 6 18 18M18 6 6 18"/>'],
	"back": [LINE, '<path d="M10 5 3.5 12 10 19M4 12h16"/>'],
	"forward": [LINE, '<path d="M14 5l6.5 7L14 19M20 12H4"/>'],
	"up": [LINE, '<path d="M5 10l7-6.500 7 6.500M12 4v16"/>'],
	"down": [LINE, '<path d="M5 14l7 6.500 7-6.500M12 20V4"/>'],
	"menu": [LINE, '<path d="M4 7h16M4 12h16M4 17h10"/>'],
	"map": [LINE, '<circle cx="12" cy="12" r="3.2"/><ellipse cx="12" cy="12" rx="10" ry="4.6" transform="rotate(-24 12 12)"/><circle cx="20.2" cy="7.2" r="1.3" fill="#INK#"/>'],
	"constellation": [LINE, '<path d="M5 6.5 11 10l6-4.500M11 10l2.500 8"/><circle cx="4.500" cy="6.200" r="1.900" fill="#INK#"/><circle cx="11" cy="10" r="1.500" fill="#INK#"/><circle cx="18" cy="5" r="2.100" fill="#INK#"/><circle cx="13.800" cy="18.700" r="1.900" fill="#INK#"/>'],
	"planet": [LINE, '<circle cx="12" cy="12" r="6"/><path d="M6.6 14.8C3.900 16.600 2.500 18.200 3.100 19c.9 1.200 5.600-.9 10.400-4.700S21.600 6.300 20.900 5.200c-.6-.8-2.700-.2-5.500 1.200"/>'],
	"album": [LINE, '<path d="M4 4.5h13a3 3 0 0 1 3 3v12H7a3 3 0 0 1-3-3z"/><path d="M4 16.5a3 3 0 0 1 3-3h13"/><path d="M9.5 7.5h5v3h-5z"/>'],
	"base": [LINE, '<path d="M4 20V11l8-6 8 6v9z"/><path d="M10 20v-5h4v5"/>'],
	"door": [LINE, '<path d="M5.5 20.5v-17h9v17M3.5 20.500h17M14.500 6l4 1.500v13"/><circle cx="11.700" cy="12.300" r=".6"/>'],
	"hammer": [LINE, '<path d="M13.5 9.5 5 18a1.8 1.8 0 0 0 2.6 2.6L16 12"/><path d="M11 5.5h6l3.5 3.5-3.5 4-7-7z"/>'],
	"box": [LINE, '<path d="M4 8l8-4 8 4v9l-8 4-8-4z"/><path d="M4 8l8 4 8-4M12 12v9"/>'],
	"letter": [LINE, '<path d="M3.5 6h17v12.5h-17z"/><path d="M3.5 6.5 12 13l8.5-6.5"/>'],
	"stamp": [LINE, '<path d="M5 5h14v14H5z" stroke-dasharray="0.1 3.45"/><circle cx="12" cy="12" r="3.4"/>'],
	"fuel": [FILL, '<path d="M12.6 2.2c.6 3.2-1 4.7-2.7 6.7C8.100 11 6.500 12.900 6.500 15.600A5.600 5.600 0 0 0 12.100 21.500a5.500 5.500 0 0 0 5.600-5.700c0-2.400-1.100-4.300-2.300-5.700-.2 1.500-.8 2.400-1.900 2.900.5-3.600.6-7.900-.9-10.800z"/>'],
	"star": [FILL, '<path d="M12 2.300l2.950 6.100 6.700.900-4.900 4.650 1.220 6.650L12 17.350 6.030 20.600l1.220-6.650-4.900-4.650 6.700-.900z"/>'],
	"star_line": [LINE, '<path d="M12 3.200l2.650 5.500 6.050.820-4.420 4.200 1.100 6-5.380-2.930-5.380 2.930 1.100-6-4.420-4.200 6.050-.820z"/>'],
	"check": [LINE, '<path d="M5 12.500 10 17.500 19.500 7"/>'],
	"lock": [LINE, '<path d="M6 11h12v9H6z"/><path d="M8.500 11V8a3.500 3.500 0 0 1 7 0v3"/>'],
	"speaker": [LINE, '<path d="M4 9.500h3.500L12 5.500v13l-4.500-4H4z"/><path d="M15.500 9a4.500 4.500 0 0 1 0 6M18 6.500a8 8 0 0 1 0 11"/>'],
	"talk": [LINE, '<path d="M4 5h16v11h-8.500L7 20v-4H4z"/>'],
	"clock": [LINE, '<circle cx="12" cy="12" r="8.500"/><path d="M12 7.200V12l3.200 2.200"/>'],
	"gift": [LINE, '<path d="M4.500 10h15v10h-15z"/><path d="M12 10v10M3.500 10h17M12 10c-2-5-6.500-5-6-2 .200 1.500 3 2 6 2zM12 10c2-5 6.500-5 6-2-.200 1.500-3 2-6 2z"/>'],
	"game": [LINE, '<path d="M5 5h14v14H5z"/><path d="M12 8.500v7M8.500 12h7"/>'],
	"link": [LINE, '<path d="M9 5H5v14h14v-4"/><path d="M13 4.500h6.500V11M19 5l-8.500 8.500"/>'],
	"bond": [LINE, '<path d="M12 19.500C6 15.500 3.500 12.300 3.500 9A4.200 4.200 0 0 1 12 7.600 4.200 4.200 0 0 1 20.500 9c0 3.300-2.500 6.500-8.500 10.500z"/>'],
	"bond_full": [FILL, '<path d="M12 20.500C5.700 16.300 2.700 12.800 2.700 9A5 5 0 0 1 12 6.300 5 5 0 0 1 21.300 9c0 3.800-3 7.300-9.300 11.500z"/>'],
	"wheel": [LINE, '<circle cx="12" cy="13" r="8"/><path d="M12 5v16M4 13h16M6.300 7.300l11.400 11.400M17.700 7.300 6.300 18.700"/><path d="M12 4.500 10.200 1.800h3.600z" fill="#INK#"/>'],
	"book": [LINE, '<path d="M6 3.500h12.500v17H6z"/><path d="M3.500 7H6M3.500 12H6M3.500 17H6"/><circle cx="12.300" cy="10" r="3.200"/><path d="M9.300 16.500h6"/>'],
	"note": [LINE, '<path d="M9 17.500V5.500l10-2v12"/><path d="M9 9l10-2"/><ellipse cx="6.500" cy="17.500" rx="2.700" ry="2.200" fill="#INK#"/><ellipse cx="16.500" cy="15.500" rx="2.700" ry="2.200" fill="#INK#"/>'],
	"land": [LINE, '<path d="M12 3.500v11M7 10l5 5 5-5"/><path d="M4 20h16"/>'],
	"launch": [LINE, '<path d="M12 16V4.500M7 9l5-5 5 5"/><path d="M4 20h16"/>'],
	"search": [LINE, '<circle cx="10.500" cy="10.500" r="6"/><path d="M15 15l5.500 5.500"/>'],
	"pause": [LINE, '<path d="M8.500 5.500v13M15.500 5.500v13"/>'],
	"play": [FILL, '<path d="M7.500 4.500v15l12-7.500z"/>'],
	"hole": [LINE, '<circle cx="12" cy="12" r="4" fill="#INK#"/><path d="M2.500 13.500c3.500 3 15.500 3 19-1.500"/><path d="M6 7.500a8 8 0 0 1 12 0"/>'],
	"tap": [LINE, '<path d="M9.200 14V7.600a1.700 1.700 0 0 1 3.400 0v5.200l4.800 1.100a2.300 2.300 0 0 1 1.700 2.700l-.700 3.600a2 2 0 0 1-2 1.600h-4.700a2 2 0 0 1-1.500-.700L6 16.200a1.500 1.500 0 0 1 2.200-2z" fill="#f7fbfd" stroke-width="2.200"/><path d="M5.800 7.600a5.100 5.100 0 0 1 10.200 0" stroke-width="2.200"/>'],
	"arrow": ['<g fill="#INK#" stroke="#INK#" stroke-width="2.600" stroke-linejoin="round">%s</g>', '<path d="M12 4.500 19 12.200h-3.900V19H8.900v-6.800H5z"/>'],
	"pointer": ['<g fill="#INK#" stroke="#INK#" stroke-width="1.600" stroke-linejoin="round">%s</g>', '<path d="M12 2.500 20 20.500 12 16.200 4 20.500z"/>'],
	"drag": [LINE, '<path d="M9.700 15.200V9.400a1.500 1.500 0 0 1 3 0v4.600l4.200 1a2.100 2.100 0 0 1 1.500 2.400l-.600 2.900a1.800 1.800 0 0 1-1.800 1.500h-4a1.800 1.800 0 0 1-1.300-.600l-3.900-4.200a1.300 1.300 0 0 1 1.900-1.800z" fill="#f7fbfd" stroke-width="2.200"/><path d="M6.500 2.800 3.500 5.300l3 2.500M17.500 2.800l3 2.500-3 2.500M4 5.300h16" stroke-width="2.200"/>'],
	"pinch": [LINE, '<path d="M14 10 20 4M15.500 4H20v4.500M10 14l-6 6M8.500 20H4v-4.500"/>'],
	"pad": [LINE, '<path d="M7.600 7h8.800a5 5 0 0 1 4.900 4l.900 4.300a2.400 2.400 0 0 1-4.100 2.200L15.700 15H8.300l-2.400 2.500a2.400 2.400 0 0 1-4.100-2.200l.900-4.300A5 5 0 0 1 7.600 7z" stroke-width="2.200"/><path d="M8 9.300v3.600M6.200 11.100h3.600" stroke-width="2"/><circle cx="16" cy="11.100" r="1.500" fill="#INK#" stroke="none"/>'],
	"pad_act": [LINE, '<g stroke-width="1.900"><circle cx="12" cy="5" r="2.700"/><circle cx="5" cy="12" r="2.700"/><circle cx="19" cy="12" r="2.700"/><circle cx="12" cy="18.600" r="3.900" fill="#INK#"/></g>'],
	"undo": [LINE, '<path d="M8.500 5 4 9.500l4.500 4.500"/><path d="M4.500 9.500h9a5.200 5.200 0 0 1 0 10.400H9"/>'],
	"knob": [FILL, '<circle cx="12" cy="12" r="10"/>'],
	"notch": [FILL, '<rect x="10.500" y="6" width="3" height="12"/>'],
	"switch_on": ["", '<rect x="1" y="1" width="54" height="28" rx="14" fill="#285b9a"/><circle cx="41" cy="15" r="10" fill="#f7fbfd"/><path d="M36.500 15.200l3 3 5.500-6" fill="none" stroke="#285b9a" stroke-width="2.400" stroke-linecap="round" stroke-linejoin="round"/>'],
	"switch_off": ["", '<rect x="2" y="2" width="52" height="26" rx="13" fill="none" stroke="#495c77" stroke-width="2.500"/><circle cx="15" cy="15" r="8.500" fill="#495c77"/>'],
}

## 모형을 찍은 물건 그림이 있는 이름. 뜻이 같은 이름은 같은 물건을 쓴다.
const THINGS := {"map": "map", "constellation": "constellation", "planet": "planet", "album": "album", "book": "book", "base": "base", "menu": "menu",
		"letter": "letter", "bond": "bond", "bond_full": "bond", "star": "star", "fuel": "fuel", "clock": "clock", "lock": "lock", "gift": "gift", "rocket": "rocket", "box": "box", "wheel": "wheel", "dance": "dance",
		"jegi": "jegi", "tops": "tops", "gonggi": "gonggi", "ddakji": "ddakji", "bisa": "bisa", "tuho": "tuho", "neol": "neol", "geune": "geune", "bundle": "bundle",
		"bell": "bell", "knob_wood": "knob", "inkpad": "inkpad", "puck": "puck"}

static var _cache: Dictionary = {}


static func has_thing(name: String) -> bool:
	return THINGS.has(name)


## 모형을 찍은 물건 그림(흰 테를 두른 스티커)
static func thing(name: String, empty: bool = false) -> Texture2D:
	var file: String = THINGS.get(name, name)         # home_ 로 시작하는 것은 내 행성에 놓는 물건(home_things.gd)
	var id := "thing|%s%s" % [file, "_empty" if empty else ""]
	if not _cache.has(id):
		_cache[id] = load("res://assets/things/%s%s.png" % [file, "_empty" if empty else ""])      # 그리는 동안 사라지지 않게 쥐고 있는다
	return _cache[id]


## 이름난 그림을 size 픽셀 높이로. 또렷하게 보이도록 두 배로 찍어 줄인다.
static func texture(name: String, size: float = 24.0, color: Color = Color("#1a2b49")) -> Texture2D:
	var id := "%s|%d|%s" % [name, int(size), color.to_html()]
	if _cache.has(id):
		return _cache[id]
	var shape: Array = SHAPES.get(name, SHAPES["star_line"])
	var wide := name.begins_with("switch")
	var view := Vector2(56, 30) if wide else Vector2(24, 24)
	var frame: String = shape[0]
	var inner: String = (frame % shape[1] if not frame.is_empty() else shape[1]).replace("#INK#", "#" + color.to_html(false))
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">%s</svg>' % [view.x, view.y, view.x, view.y, inner]
	var image := Image.new()
	if image.load_svg_from_string(svg, size / view.x * 2.0) != OK:
		push_error("그림을 찍지 못했습니다: %s" % name)
		image = Image.create_empty(8, 8, false, Image.FORMAT_RGBA8)
	image.generate_mipmaps()
	var made := ImageTexture.create_from_image(image)
	_cache[id] = made
	return made
