extends RefCounted
## 엽서에 짜 넣는 무늬 띠. 바이트 줄을 항공우편의 네 색 칸으로 짜고, 그림에서 띠를 찾아 도로 읽는다.
## 한 칸이 두 비트다. 양 끝의 동그란 소인 둘이 띠의 자리와 크기를 알려 주므로, 그림이 줄거나 다른 그림(화면을 찍은 것) 속에 있어도 읽는다.
## 메신저가 줄이고 눌러 담아 번진 칸은 덧댄 바이트(mend.gd)로 되살린다. 찍은 사진처럼 기울어진 그림은 읽지 못한다.
##   [소인] 맞춤 칸 8 · 길이 12바이트 · 글(덩이마다 덧댄 것 40바이트, 바이트를 번갈아 놓는다) · 남는 칸은 무늬 [소인]

const Mend := preload("res://src/home/mend.gd")

const WIDE := 130                     ## 한 줄의 칸
const EYE := 7                        ## 소인의 지름(칸). 가운데를 지나는 폭이 1:1:3:1:1
const GAP := 1                        ## 소인과 칸 사이
const LEAST := 7                      ## 가장 적은 줄
const SPAN := WIDE + GAP * 2 + EYE    ## 두 소인의 가운데 사이(칸)
const ACROSS := WIDE + GAP * 2 + EYE * 2
const TUNE: Array = [0, 3, 1, 2, 2, 1, 3, 0]
const BLOCK := 200                    ## 한 덩이에 담는 바이트
const EXTRA := 40
const HEAD_EXTRA := 9
const HEAD_CELLS := 48
const LONGEST := 1400


## {"rows": 줄 수, "cells": 칸마다 0~3}
static func make(words: PackedByteArray) -> Dictionary:
	var body := words.duplicate()
	body.append_array(_seal(words))
	var parts := _parts(body.size())
	var lines: Array = []
	for index: int in range(parts):
		var part := PackedByteArray()
		for at: int in range(index, body.size(), parts):
			part.append(body[at])
		part.append_array(Mend.patch(part, EXTRA))
		lines.append(part)
	var line := PackedByteArray()
	for at: int in range(lines[0].size()):
		for part: PackedByteArray in lines:
			if at < part.size():
				line.append(part[at])
	# 길이가 하나 모자란 덩이는 덧댄 것도 한 칸 일찍 시작한다. 읽는 쪽도 같은 차례로 나눈다
	var head := PackedByteArray([words.size() >> 8, words.size() & 255, (words.size() * 7 + 91) & 255])
	head.append_array(Mend.patch(head, HEAD_EXTRA))
	head.append_array(line)
	var cells := PackedByteArray(TUNE)
	var noise := 0xACE1
	for word: int in head:
		noise = _next(noise)
		var hidden := word ^ (noise & 255)
		for shift: int in [6, 4, 2, 0]:
			cells.append((hidden >> shift) & 3)
	var rows := maxi(LEAST, ceili(float(cells.size()) / WIDE))
	while cells.size() < rows * WIDE:
		noise = _next(noise)
		cells.append(noise & 3)
	return {"rows": rows, "cells": cells}


## 그림에서 띠를 찾아 읽는다. 없거나 읽지 못하면 빈 것
static func read(image: Image) -> PackedByteArray:
	return look(image)["words"]


## 읽은 것과 함께 띠가 놓인 자리도 돌려준다 {"words", "eye": 왼쪽 소인의 가운데(그림의 점), "step": 한 칸의 크기(점)}
static func look(image: Image) -> Dictionary:
	var none := {"words": PackedByteArray(), "eye": Vector2.ZERO, "step": 0.0}
	if image == null or image.is_empty():
		return none
	var plain := image.duplicate() as Image
	if plain.is_compressed():
		plain.decompress()
	plain.convert(Image.FORMAT_RGB8)
	var most := maxi(plain.get_width(), plain.get_height())
	var wide := plain.get_width()
	if most > 4200:                          # 아주 큰 그림은 줄여서 본다
		plain.resize(plain.get_width() * 4200 / most, plain.get_height() * 4200 / most, Image.INTERPOLATE_BILINEAR)
	for pair: Array in _pairs(_eyes(plain)):
		var words := _unpick(plain, pair[0], pair[1])
		if not words.is_empty():
			var grown := float(wide) / plain.get_width()
			return {"words": words, "eye": Vector2(pair[0][0], pair[0][1]) * grown, "step": (float(pair[1][0]) - float(pair[0][0])) / SPAN * grown}
	return none


# ── 찾기 ──

## 소인처럼 보이는 자리들 [x, y, 지름]
static func _eyes(image: Image) -> Array:
	var grey := image.duplicate() as Image
	grey.convert(Image.FORMAT_L8)
	var bytes := grey.get_data()
	var wide := grey.get_width()
	var high := grey.get_height()
	var found: Array = []
	var step := maxi(2, high / 700)
	for y: int in range(1, high, step):
		var row := y * wide
		var runs: Array = [0, 0, 0, 0, 0]          # 끝난 다섯 토막의 길이. 마지막이 어두운 토막일 때 견준다
		var dark := false
		var length := 0
		for x: int in range(wide + 1):
			var now := x < wide and bytes[row + x] < 128
			if now == dark and x < wide:
				length += 1
				continue
			runs = [runs[1], runs[2], runs[3], runs[4], length]
			if dark and _looks(runs):
				var size: float = runs[0] + runs[1] + runs[2] + runs[3] + runs[4]
				var middle := x - size * 0.5
				var eye := _stand(bytes, wide, high, middle, y, size)
				if not eye.is_empty() and not found.any(func(one: Array) -> bool: return absf(one[0] - eye[0]) < one[2] * 0.4 and absf(one[1] - eye[1]) < one[2] * 0.4):
					found.append(eye)
			dark = now
			length = 1
	return found


## 1:1:3:1:1 인가
static func _looks(runs: Array) -> bool:
	var sum: float = runs[0] + runs[1] + runs[2] + runs[3] + runs[4]
	if sum < 18.0 or runs.has(0):
		return false
	var one := sum / EYE
	return absf(runs[0] - one) < one * 0.62 and absf(runs[1] - one) < one * 0.62 and absf(runs[2] - one * 3.0) < one * 1.0 and absf(runs[3] - one) < one * 0.62 and absf(runs[4] - one) < one * 0.62


## 가로로 그럴듯한 자리를 세로로도 재고, 가로를 다시 재어 가운데를 정한다
static func _stand(bytes: PackedByteArray, wide: int, high: int, x: float, y: float, size: float) -> Array:
	var down := _cut(bytes, wide, high, int(x), int(y), false, size)
	if down.is_empty():
		return []
	var across := _cut(bytes, wide, high, int(x), int(round(down[0])), true, size)
	if across.is_empty() or absf(across[1] - down[1]) > down[1] * 0.25:
		return []
	return [across[0], down[0], (across[1] + down[1]) * 0.5]


## 한 줄로 갈라 본 [가운데, 지름]. 소인이 아니면 빈 것
static func _cut(bytes: PackedByteArray, wide: int, high: int, x: int, y: int, level: bool, size: float) -> Array:
	if x < 0 or y < 0 or x >= wide or y >= high or bytes[y * wide + x] >= 128:
		return []
	var start := x if level else y
	var end := wide if level else high
	var ends: Array = []
	for way: int in [-1, 1]:
		var at := start
		var turns := 0
		var dark := true
		var marks: Array = []
		while at >= 0 and at < end and absi(at - start) < size:
			var now := bytes[(y * wide + at) if level else (at * wide + x)] < 128
			if now != dark:
				marks.append(absi(at - start))
				dark = now
				turns += 1
				if turns == 3:
					break
			at += way
		if marks.size() == 2 and (at < 0 or at >= end):
			marks.append(absi(at - start))
		if marks.size() != 3:
			return []
		ends.append(marks)
	var runs: Array = [ends[0][2] - ends[0][1], ends[0][1] - ends[0][0], ends[0][0] + ends[1][0] - 1, ends[1][1] - ends[1][0], ends[1][2] - ends[1][1]]
	if not _looks(runs):
		return []
	return [start + (ends[1][2] - ends[0][2]) * 0.5 + 0.5, float(ends[0][2] + ends[1][2] - 1)]


## 서로 짝이 되는 소인 둘. 사이가 띠의 폭과 맞아야 한다. 위에 있는 것부터
static func _pairs(eyes: Array) -> Array:
	var out: Array = []
	for left: Array in eyes:
		for right: Array in eyes:
			var size: float = (left[2] + right[2]) * 0.5
			var far: float = right[0] - left[0]
			if far > 0.0 and absf(right[1] - left[1]) < size * 0.3 and absf(left[2] - right[2]) < size * 0.3 and absf(far / size - float(SPAN) / EYE) < float(SPAN) / EYE * 0.14:
				out.append([left, right])
	out.sort_custom(func(one: Array, two: Array) -> bool: return one[0][1] < two[0][1])
	return out


# ── 읽기 ──

static func _unpick(image: Image, left: Array, right: Array) -> PackedByteArray:
	var pitch := (Vector2(right[0], right[1]) - Vector2(left[0], left[1])) / SPAN
	var down := Vector2(-pitch.y, pitch.x)
	var first := Vector2(left[0], left[1]) + pitch * (EYE * 0.5 + GAP + 0.5) - down * (EYE * 0.5 - 0.5)
	var bytes := image.get_data()
	var size := image.get_size()
	var tune: Array = [0.0, 0.0, 0.0, 0.0]
	for index: int in range(TUNE.size()):
		tune[TUNE[index]] += _light(bytes, size, first + pitch * index, pitch.x) * 0.5
	if not (tune[0] > tune[1] + 12.0 and tune[1] > tune[2] + 12.0 and tune[2] > tune[3] + 12.0):
		return PackedByteArray()
	var steps: Array = [(tune[0] + tune[1]) * 0.5, (tune[1] + tune[2]) * 0.5, (tune[2] + tune[3]) * 0.5]
	var noise := 0xACE1
	var spot := TUNE.size()
	var head := PackedByteArray()
	var line := PackedByteArray()
	var need := HEAD_CELLS / 4
	var count := -1
	var body := 0
	while need > 0:
		var word := 0
		for _index: int in range(4):
			var light := _light(bytes, size, first + pitch * (spot % WIDE) + down * (spot / WIDE), pitch.x)
			word = (word << 2) | (0 if light > steps[0] else (1 if light > steps[1] else (2 if light > steps[2] else 3)))
			spot += 1
		noise = _next(noise)
		word ^= noise & 255
		need -= 1
		if count >= 0:
			line.append(word)
			continue
		head.append(word)
		if need == 0:
			var plain := Mend.mend(head, HEAD_EXTRA)
			if plain.is_empty():
				return PackedByteArray()
			count = plain[0] << 8 | plain[1]
			if plain[2] != (count * 7 + 91) & 255 or count < 1 or count > LONGEST:
				return PackedByteArray()
			body = count + 4
			need = body + _parts(body) * EXTRA
	var parts := _parts(body)
	var lines: Array = []
	for index: int in range(parts):
		lines.append(PackedByteArray())
	var at := 0
	for index: int in range(ceili(float(body) / parts) + EXTRA):
		for part: int in range(parts):
			if index < _size(body, parts, part) + EXTRA:
				lines[part].append(line[at])
				at += 1
	var whole := PackedByteArray()
	whole.resize(body)
	for part: int in range(parts):
		var good := Mend.mend(lines[part], EXTRA)
		if good.is_empty():
			return PackedByteArray()
		for index: int in range(good.size()):
			whole[part + index * parts] = good[index]
	var words := whole.slice(0, count)
	return words if whole.slice(count) == _seal(words) else PackedByteArray()


## 칸 한가운데 둘레의 밝기(휘도)
static func _light(bytes: PackedByteArray, size: Vector2i, at: Vector2, pitch: float) -> float:
	var reach := maxi(0, int(pitch * 0.24))
	var sum := 0.0
	var many := 0
	for y: int in range(int(at.y) - reach, int(at.y) + reach + 1):
		for x: int in range(int(at.x) - reach, int(at.x) + reach + 1):
			if x < 0 or y < 0 or x >= size.x or y >= size.y:
				continue
			var spot := (y * size.x + x) * 3
			sum += bytes[spot] * 0.299 + bytes[spot + 1] * 0.587 + bytes[spot + 2] * 0.114
			many += 1
	return sum / many if many > 0 else 0.0


# ── 셈 ──

static func _parts(count: int) -> int:
	return ceili(float(count) / BLOCK)


static func _size(count: int, parts: int, part: int) -> int:
	return (count - part - 1) / parts + 1


static func _next(noise: int) -> int:
	for _index: int in range(8):
		noise = (noise >> 1) ^ (0xB400 if noise & 1 else 0)
	return noise


## 끝에 붙이는 네 바이트. 엉뚱한 무늬를 엽서로 읽지 않게 한다
static func _seal(words: PackedByteArray) -> PackedByteArray:
	var value := 0x811C9DC5
	for word: int in words:
		value = ((value ^ word) * 0x01000193) & 0xFFFFFFFF
	return PackedByteArray([value >> 24, value >> 16 & 255, value >> 8 & 255, value & 255])
