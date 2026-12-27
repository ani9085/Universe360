extends Node
## 에픽 등록이 제대로 됐는지 진짜 에픽에 물어보는 점검. 방을 하나 열어 번호를 받고, 이름표를 읽어 본 다음 닫는다. 순위표 둘은 읽기만 하고 올리지 않는다.
##   tools/epic/check.sh        열쇠 파일(epic_keys.txt)을 채운 다음에 돌린다

const EpicRooms := preload("res://src/link/epic_rooms.gd")
const EpicRanks := preload("res://src/link/epic_ranks.gd")

var _main: Node
var _bad := 0


func setup(main: Node, _argument: String) -> void:
	_main = main


func _ready() -> void:
	await _check()
	print("점검 끝: %s" % ("모두 됐어요. 이제 '같이 놀기'의 '인터넷으로'와 '순위표'를 쓸 수 있어요." if _bad == 0 else "아직 고칠 곳이 있어요."))
	get_tree().quit(1 if _bad > 0 else 0)


func _tell(good: bool, words: String, hint: String = "") -> bool:
	print("%s  %s" % ["됨    " if good else "안 됨 ", words])
	if not good:
		_bad += 1
		if not hint.is_empty():
			print("       → %s" % hint)
	return good


func _check() -> void:
	if not _tell(Engine.has_singleton("IEOS") and ClassDB.class_exists(EpicRooms.PEER), "에픽 플러그인이 들어 있다", "tools/epic/fetch.sh 를 먼저 돌려 주세요."):
		return
	if not _tell(FileAccess.file_exists(EpicRooms.KEYS), "열쇠 파일 epic_keys.txt 가 있다", "tools/epic/epic_keys.example.txt 를 저장소 맨 위에 epic_keys.txt 로 복사해서 값을 채워 주세요."):
		return
	var words := FileAccess.get_file_as_string(EpicRooms.KEYS)
	var missing: Array = EpicRooms.NAMES.filter(func(name_: String) -> bool: return EpicRooms.keys_in(_with_rest(words, name_)).is_empty())
	if not _tell(missing.is_empty(), "다섯 값이 모두 채워졌다", "비어 있는 값: %s" % ", ".join(missing)):
		return
	var net: Node = _main.net
	if not _tell(net.awake(), "게임이 에픽을 쓸 준비가 됐다"):
		return
	net.open("haru")
	while net.busy():
		await get_tree().process_frame
	if not _tell(_main.link.leading(), "에픽에 방을 열고 번호를 받았다", "%s (에픽의 대답 %d)" % [_hint(net.last_code), net.last_code]):
		return
	print("       번호 %s" % net.spaced(net.number))
	_tell(net._captain_of(net.number) == net._me, "방에 붙인 이름표를 읽었다", "%s (에픽의 대답 %d)" % [_hint(net.last_code), net.last_code])
	_main.link.leave()
	await get_tree().create_timer(3.0).timeout
	_tell(net.number.is_empty(), "방을 닫았다")
	for board: String in EpicRanks.IDS:
		var got: Dictionary = await _main.ranks.top(board)
		_tell(got["code"] == EpicRanks.GOOD, "순위표 '%s'를 읽었다(기록 %d개)" % [EpicRanks.IDS[board], got["rows"].size()],
				"클라이언트 정책에서 Stats, Leaderboards 를 켰는지, 통계와 순위표의 이름이 똑같이 '%s'인지 봐 주세요 (에픽의 대답 %d)" % [EpicRanks.IDS[board], got["code"]])
		if got["code"] == EpicRanks.GOOD and got["rows"].is_empty():
			print("       아직 기록이 없어요. 게임에서 하나 올린 뒤에도 0개이면 통계와 순위표의 이름을 다시 봐 주세요.")


## 그 이름만 진짜 파일의 값을 쓰고 나머지는 채워 넣은 글. 어느 값이 비었는지 하나씩 가려낸다.
func _with_rest(words: String, name_: String) -> String:
	var out := PackedStringArray()
	for other: String in EpicRooms.NAMES:
		if other != name_:
			out.append(other + "=x")
	for line: String in words.split("\n"):
		if line.get_slice("=", 0).strip_edges().to_lower() == name_:
			out.append(line)
	return "\n".join(out)


func _hint(code: int) -> String:
	match code:
		0:
			return "에픽이 아무 말도 하지 않았어요."
		1, 27:
			return "이 컴퓨터가 인터넷에 이어져 있는지, 방화벽이 막지 않는지 봐 주세요."
		2, 14:
			return "client_id 와 client_secret 이 맞는지, 같은 클라이언트의 것인지 봐 주세요."
		4, 5, 6, 43:
			return "클라이언트 정책(Client Policy)에서 Connect, Lobbies, P2P 가 켜져 있는지 봐 주세요."
		10, 31, 32, 33:
			return "product_id, sandbox_id, deployment_id 를 서로 바꿔 적지 않았는지 봐 주세요."
	if code >= 1000 and code < 2000:
		return "client_id 와 client_secret 이 맞는지 봐 주세요."
	return "docs/epic-setup.md 의 '안 될 때'를 봐 주세요."
