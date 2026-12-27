extends SceneTree
## 휴대폰 바탕 화면의 아이콘과 게임이 켜지는 동안의 그림을 icon.svg 에서 만든다.
##   godot --headless --path . -s tools/android/icons.gd      결과: assets/icons/*.png

const OUT := "res://assets/icons/"


func _init() -> void:
	var svg := FileAccess.get_file_as_string("res://icon.svg")
	var from := svg.find("<g transform")
	var letter := svg.substr(from, svg.rfind("</g>") + 4 - from)
	var stars := svg.substr(svg.find("<circle"), from - svg.find("<circle"))
	_draw("phone_192", 192, 128.0, svg.substr(svg.find("<rect"), svg.rfind("</svg>") - svg.find("<rect")))
	# 안드로이드는 바탕과 그림을 따로 받아 둥글게도 네모나게도 자른다. 그림은 가운데 3분의 2 안에 둔다
	_draw("phone_back_432", 432, 128.0, "<rect width='128' height='128' fill='#1c2f52'/>" + "<g transform='translate(18 18) scale(0.72)'>%s</g>" % stars)
	_draw("phone_front_432", 432, 180.0, "<g transform='translate(26 24)'>%s</g>" % letter)
	_draw("phone_mono_432", 432, 180.0, "<g transform='translate(26 24)'><g transform='rotate(-7 64 66)'><path fill='#ffffff' fill-rule='evenodd' d='M22 35 H106 Q111 35 111 40 V94 Q111 99 106 99 H22 Q17 99 17 94 V40 Q17 35 22 35 Z M64 46 L71.6 62.4 L89.6 64.6 L76.4 77 L79.8 94.8 L64 86 L48.2 94.8 L51.6 77 L38.4 64.6 L56.4 62.4 Z'/></g></g>")
	_draw("boot", 420, 128.0, letter)
	quit()


func _draw(name_: String, size: int, box: float, inside: String) -> void:
	var made := Image.new()
	made.load_svg_from_string("<svg xmlns='http://www.w3.org/2000/svg' width='%d' height='%d' viewBox='0 0 %s %s'>%s</svg>" % [size, size, box, box, inside], 1.0)
	made.save_png(OUT + name_ + ".png")
	print(name_, " ", made.get_size())
