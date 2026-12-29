extends Node
## 같은 와이파이에 열린 방 찾기. 방을 연 컴퓨터가 1초마다 "여기 방이 있어요"를 뿌리고, 찾는 컴퓨터가 듣는다.
## 뿌리는 것은 집배원과 사람 수, 이름표의 낱말 번호뿐이다. 컴퓨터 이름은 넣지 않는다.

signal changed

const Wire := preload("res://src/link/wire.gd")
const PORT := Wire.PORT + 1
const MARK := "DearUniverse"
const MADE_UP: Array = ["vethernet", "hyper-v", "wsl", "virtualbox", "vmware", "docker", "vpn", "tailscale", "zerotier", "hamachi", "radmin", "bluetooth", "loopback", "tap-", "wintun"]
const FORGET := 4.0                       ## 이만큼 소식이 없으면 닫힌 방으로 본다(초)

## 이름표와 집배원 이름이 비었을 때도 들어 있어야 하는 다섯 칸이다.
static var _shortest := var_to_bytes([MARK, Wire.NUMBER, "", 1, -1]).size()

var rooms: Dictionary = {}                ## 주소 → {hero, count, badge, seen}
var _out: PacketPeerUDP
var _in: PacketPeerUDP
var _wait := 0.0
var _hello: Callable                      ## () → [집배원, 사람 수, 이름표 번호]


## 내 방을 알린다.
func announce(hello: Callable) -> void:
	stop()
	_hello = hello
	_out = PacketPeerUDP.new()
	_out.set_broadcast_enabled(true)
	_wait = 0.0


## 남의 방을 찾는다. 다른 프로그램이 문을 쓰고 있으면 false(주소로 들어가면 된다).
func search() -> bool:
	stop()
	_in = PacketPeerUDP.new()
	_in.set_broadcast_enabled(true)          # 안드로이드는 이것을 켜야 와이파이로 두루 보낸 소식을 받는다
	if _in.bind(PORT) != OK:
		_in = null
		return false
	return true


func stop() -> void:
	for one: PacketPeerUDP in [_out, _in]:
		if one != null:
			one.close()
	_out = null
	_in = null
	rooms = {}


func _exit_tree() -> void:
	stop()


func _process(delta: float) -> void:
	if _out != null:
		_wait -= delta
		if _wait <= 0.0:
			_wait = 1.0
			var words := var_to_bytes([MARK, Wire.NUMBER] + _hello.call())
			for address: String in _everyone():
				_out.set_dest_address(address, PORT)
				_out.put_packet(words)
	if _in == null:
		return
	var fresh := false
	while _in.get_available_packet_count() > 0:
		var bytes := _in.get_packet()
		var from := _in.get_packet_ip()
		var got := read(bytes)
		if got.is_empty() or (rooms.size() >= 12 and not rooms.has(from)):
			continue
		fresh = fresh or not rooms.has(from) or rooms[from]["count"] != got["count"] or rooms[from]["hero"] != got["hero"] or rooms[from]["badge"] != got["badge"]
		got["seen"] = 0.0
		rooms[from] = got
	for address: String in rooms.keys():
		rooms[address]["seen"] += delta
		if rooms[address]["seen"] > FORGET:
			rooms.erase(address)
			fresh = true
	if fresh:
		changed.emit()


static func read(bytes: PackedByteArray) -> Dictionary:
	if bytes.size() < _shortest or bytes.size() > 256:
		return {}
	var got: Variant = bytes_to_var(bytes)
	if not got is Array or got.size() != 5 or not got[0] is String or got[0] != MARK or not got[1] is int or not got[2] is String or not got[3] is int or not got[4] is int:
		return {}
	return {"hero": (got[2] as String).left(20), "count": clampi(got[3], 1, Wire.CROWD), "badge": got[4], "same": got[1] == Wire.NUMBER}


## 이 컴퓨터의 와이파이·랜 주소들. 친구가 들어올 수 있을 만한 것이 앞에 온다.
static func my_addresses() -> Array:
	return order(IP.get_local_interfaces())


## 가상 컴퓨터나 VPN이 만든 가짜 랜(vEthernet, VirtualBox…)의 주소는 친구에게 닿지 않으므로 맨 뒤로 보낸다.
## 끝이 1인 주소는 대개 공유기나 가상 랜의 것이라 그 앞에 둔다.
static func order(faces: Array) -> Array:
	var found: Array = []                  # [[뒤로 미는 정도, 만난 순서, 주소], …]
	for face: Dictionary in faces:
		var called := ("%s %s" % [face.get("friendly", ""), face.get("name", "")]).to_lower()
		var made_up: bool = MADE_UP.any(func(word: String) -> bool: return word in called)
		for address: String in face.get("addresses", []):
			if is_home(address):
				var worth := (4 if made_up else 0) + (2 if address.ends_with(".1") else 0) + (0 if address.begins_with("192.168.") else 1)
				found.append([worth, found.size(), address])
	found.sort()
	return found.map(func(one: Array) -> String: return one[2])


## 친구에게 알려 줄 주소
static func my_address() -> String:
	var mine := my_addresses()
	return "" if mine.is_empty() else mine[0]


static func is_home(address: String) -> bool:
	var parts := address.split(".")
	if parts.size() != 4 or not Array(parts).all(func(part: String) -> bool: return part.is_valid_int() and int(part) >= 0 and int(part) <= 255):
		return false
	return parts[0] == "10" or (parts[0] == "192" and parts[1] == "168") or (parts[0] == "172" and int(parts[1]) >= 16 and int(parts[1]) <= 31)


static func _everyone() -> Array:
	var out: Array = ["255.255.255.255"]
	for address: String in my_addresses():
		out.append(address.get_basename() + ".255")
	return out


## 사람이 적은 주소를 다듬는다. 집 안 주소가 아니면 빈 글자.
static func tidy(words: String) -> String:
	var address := words.strip_edges().replace(",", ".").replace(" ", "")
	return address if is_home(address) or address == "127.0.0.1" else ""
