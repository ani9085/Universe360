extends RefCounted
## 뭉개진 글을 되살리는 셈(리드-솔로몬 부호). 바이트 줄 뒤에 덧댄 바이트를 붙여 두면, 덧댄 수의 절반까지 틀려도 제자리로 돌려놓는다.
## 메신저가 그림을 줄이고 눌러 담아도 엽서의 무늬(weave.gd)를 읽을 수 있게 하는 데 쓴다. 한 줄은 덧댄 것까지 255바이트를 넘지 않는다.

const FIELD := 0x11D

static var _power := PackedByteArray()          ## 2의 거듭제곱(GF(256)). 두 번 이어 적어 나머지를 셈하지 않는다
static var _log := PackedByteArray()
static var _makers := {}


static func _ensure() -> void:
	if not _power.is_empty():
		return
	_power.resize(512)
	_log.resize(256)
	var value := 1
	for index: int in range(255):
		_power[index] = value
		_power[index + 255] = value
		_log[value] = index
		value <<= 1
		if value & 0x100:
			value ^= FIELD
	_power[510] = _power[0]


static func _times(one: int, two: int) -> int:
	return 0 if one == 0 or two == 0 else _power[_log[one] + _log[two]]


static func _maker(extra: int) -> PackedByteArray:
	if not _makers.has(extra):
		var made := PackedByteArray([1])
		for index: int in range(extra):
			var next := PackedByteArray()
			next.resize(made.size() + 1)
			for at: int in range(made.size()):
				next[at] ^= made[at]
				next[at + 1] ^= _times(made[at], _power[index])
			made = next
		_makers[extra] = made
	return _makers[extra]


## words 뒤에 붙일 덧댄 바이트
static func patch(words: PackedByteArray, extra: int) -> PackedByteArray:
	_ensure()
	var maker := _maker(extra)
	var left := PackedByteArray()
	left.resize(extra)
	for word: int in words:
		var lead := word ^ left[0]
		for index: int in range(extra - 1):
			left[index] = left[index + 1] ^ _times(maker[index + 1], lead)
		left[extra - 1] = _times(maker[extra], lead)
	return left


## 덧댄 것까지 이어진 줄을 바로잡아 앞의 글만 돌려준다. 너무 많이 틀렸으면 빈 것
static func mend(line: PackedByteArray, extra: int) -> PackedByteArray:
	_ensure()
	var count := line.size()
	var signs := _signs(line, extra)
	if not signs.any(func(one: int) -> bool: return one != 0):
		return line.slice(0, count - extra)
	# 틀린 자리를 근으로 가지는 식(벌리캠프-매시)
	var places: Array = [1]
	var before: Array = [1]
	var known := 0
	var gap := 1
	var last := 1
	for step: int in range(extra):
		var off: int = signs[step]
		for index: int in range(1, known + 1):
			if index < places.size():
				off ^= _times(places[index], signs[step - index])
		if off == 0:
			gap += 1
			continue
		var shift := _times(off, _power[255 - _log[last]])
		var fresh := places.duplicate()
		while fresh.size() < before.size() + gap:
			fresh.append(0)
		for index: int in range(before.size()):
			fresh[index + gap] ^= _times(shift, before[index])
		if 2 * known <= step:
			before = places
			known = step + 1 - known
			last = off
			gap = 1
		else:
			gap += 1
		places = fresh
	if known * 2 > extra:
		return PackedByteArray()
	# 어느 자리가 얼마나 틀렸는가(치엔 찾기, 포니의 식)
	var worth: Array = []
	for index: int in range(extra):
		var sum := 0
		for other: int in range(mini(index + 1, places.size())):
			sum ^= _times(places[other], signs[index - other])
		worth.append(sum)
	var whole := line.duplicate()
	var found := 0
	for at: int in range(count):
		var turn := (count - 1 - at) % 255
		var back := (255 - turn) % 255
		var value := 0
		for index: int in range(places.size()):
			value ^= _times(places[index], _power[(back * index) % 255])
		if value != 0:
			continue
		found += 1
		var top := 0
		for index: int in range(extra):
			top ^= _times(worth[index], _power[(back * index) % 255])
		var low := 0
		for index: int in range(1, places.size(), 2):
			low ^= _times(places[index], _power[(back * (index - 1)) % 255])
		if low == 0:
			return PackedByteArray()
		whole[at] ^= _times(_times(top, _power[255 - _log[low]]), _power[turn])
	if found != known or _signs(whole, extra).any(func(one: int) -> bool: return one != 0):
		return PackedByteArray()
	return whole.slice(0, count - extra)


static func _signs(line: PackedByteArray, extra: int) -> Array:
	var signs: Array = []
	for index: int in range(extra):
		var sum := 0
		for word: int in line:
			sum = _times(sum, _power[index]) ^ word
		signs.append(sum)
	return signs
