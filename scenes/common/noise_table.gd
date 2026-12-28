extends RefCounted
## 셰이더의 잡음(noise.gdshaderinc 의 TABLE)이 꺼내 쓰는 수의 표 두 장. 늘 같은 씨앗으로 만들어 어느 기기에서나 같은 무늬가 된다.
## 첫 장은 한 점에 이웃한 네 칸의 수를 함께 담아서, 그림을 두 번만 읽으면 잡음 하나가 나온다. 둘째 장은 네 수가 서로 상관없다.

const SIDE := 256
static var _pages: Array = []


static func pages() -> Array:
	if not _pages.is_empty():
		return _pages
	var dice := RandomNumberGenerator.new()
	dice.seed = 360
	var loose := PackedByteArray()
	loose.resize(SIDE * SIDE * 4)
	for index: int in range(SIDE * SIDE):
		loose.encode_u32(index * 4, dice.randi())
	var woven := PackedByteArray()
	woven.resize(SIDE * SIDE * 4)
	for y: int in range(SIDE):
		var row := y * SIDE
		var under := ((y + 1) % SIDE) * SIDE
		for x: int in range(SIDE):
			var side := (x + 1) % SIDE
			var at := (row + x) * 4
			woven[at] = loose[at]
			woven[at + 1] = loose[(row + side) * 4]
			woven[at + 2] = loose[(under + x) * 4]
			woven[at + 3] = loose[(under + side) * 4]
	for bytes: PackedByteArray in [woven, loose]:
		_pages.append(ImageTexture.create_from_image(Image.create_from_data(SIDE, SIDE, false, Image.FORMAT_RGBA8, bytes)))
	return _pages


static func fill(paint: ShaderMaterial) -> void:
	paint.set_shader_parameter("noise_grid", pages()[0])
	paint.set_shader_parameter("noise_dust", pages()[1])
