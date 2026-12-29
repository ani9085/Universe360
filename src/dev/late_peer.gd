extends MultiplayerPeerExtension
## 인터넷처럼 늦게 닿는 길(검사용). 이 컴퓨터 안에서 이은 길을 감싸서, 받은 말을 정한 시간만큼 묵혔다가 차례대로 내준다.
## 묵히는 시간은 말마다 조금씩 다르다. 그래서 한꺼번에 몰려오기도 한다.

var _inner: ENetMultiplayerPeer
var _late := 75                    ## 한쪽으로 가는 데 걸리는 시간(밀리초). 오가면 두 배
var _queue: Array = []             ## [내줄 때, 보낸 이, 글, 방식]
var _rng := RandomNumberGenerator.new()


func wrap(inner: ENetMultiplayerPeer, late: int) -> MultiplayerPeerExtension:
	_inner = inner
	_late = late
	_rng.seed = 360
	# inner를 담은 익명 함수를 inner 자신에게 달면 방을 닫아도 서로 놓지 못한다.
	inner.peer_connected.connect(_joined)
	inner.peer_disconnected.connect(_left)
	return self


func _joined(id: int) -> void:
	_inner.get_peer(id).set_timeout(32, 30000, 60000)
	peer_connected.emit(id)


func _left(id: int) -> void:
	peer_disconnected.emit(id)


func _poll() -> void:
	# 작별 인사가 지연된 동안에는 모아 둔 말만 꺼낸다. 끊긴 ENet을 다시 부르지 않는다.
	if _inner.get_connection_status() == CONNECTION_DISCONNECTED:
		return
	_inner.poll()
	while _inner.get_available_packet_count() > 0:
		var from := _inner.get_packet_peer()
		var mode := _inner.get_packet_mode()
		var due := Time.get_ticks_msec() + _late + _rng.randi_range(0, _late / 2)
		if not _queue.is_empty():
			due = maxi(due, _queue[-1][0])
		_queue.append([due, from, _inner.get_packet(), mode])


func _get_available_packet_count() -> int:
	var now := Time.get_ticks_msec()
	var count := 0
	while count < _queue.size() and _queue[count][0] <= now:
		count += 1
	return count


func _get_packet_script() -> PackedByteArray:
	return _queue.pop_front()[2]


func _get_packet_peer() -> int:
	return _queue[0][1] if not _queue.is_empty() else 0


func _get_packet_mode() -> TransferMode:
	return _queue[0][3] if not _queue.is_empty() else TRANSFER_MODE_RELIABLE


func _get_packet_channel() -> int:
	return 0


func _put_packet_script(bytes: PackedByteArray) -> Error:
	# 아직 읽을 인사가 있어도 끊긴 길로 새 몸짓을 보낼 수는 없다.
	if _inner.get_connection_status() != CONNECTION_CONNECTED:
		return ERR_CONNECTION_ERROR
	return _inner.put_packet(bytes)


## 묵혀 둔 말이 남아 있으면 아직 이어진 것으로 본다. 작별 인사가 끊긴 소식보다 먼저 닿는다.
func _get_connection_status() -> ConnectionStatus:
	return CONNECTION_CONNECTED if not _queue.is_empty() else _inner.get_connection_status()


func _get_max_packet_size() -> int:
	return 1 << 24


func _get_unique_id() -> int:
	return _inner.get_unique_id()


func _is_server() -> bool:
	return _inner.get_unique_id() == 1


func _set_target_peer(id: int) -> void:
	_inner.set_target_peer(id)


func _set_transfer_mode(mode: TransferMode) -> void:
	_inner.transfer_mode = mode


func _get_transfer_mode() -> TransferMode:
	return _inner.transfer_mode


func _set_transfer_channel(_channel: int) -> void:
	pass


func _get_transfer_channel() -> int:
	return 0


func _set_refuse_new_connections(on: bool) -> void:
	_inner.refuse_new_connections = on


func _is_refusing_new_connections() -> bool:
	return _inner.refuse_new_connections


func _is_server_relay_supported() -> bool:
	return false


func _disconnect_peer(id: int, force: bool) -> void:
	_inner.disconnect_peer(id, force)


func _close() -> void:
	_queue = []
	if _inner.peer_connected.is_connected(_joined):
		_inner.peer_connected.disconnect(_joined)
	if _inner.peer_disconnected.is_connected(_left):
		_inner.peer_disconnected.disconnect(_left)
	_inner.close()
