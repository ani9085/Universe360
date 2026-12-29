extends RefCounted
## JSON 읽기 도우미.
## Godot의 JSON 파서는 모든 숫자를 float로 돌려주므로, 정수로 표현되는 값은 int로 되돌린다.


const Say := preload("res://src/core/say.gd")


## 게임 자료(res://)의 글은 고른 말로 바꿔 돌려준다. 저장 파일은 적힌 그대로 읽는다.
static func read(path: String) -> Dictionary:
	var loaded := read_raw(path)
	if loaded["ok"] and path.begins_with("res://"):
		loaded["data"] = Say.over(loaded["data"])
	return loaded


static func read_raw(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"ok": false, "error": "파일이 없습니다: %s" % path, "data": null}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {"ok": false, "code": "READ_FAILED", "error": "파일을 열 수 없습니다: %s" % path, "data": null}
	var text := file.get_as_text()
	file.close()
	return parse(text)


static func parse(text: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(text) != OK:
		var detail := "JSON 형식 오류 (줄 %d): %s" % [json.get_error_line(), json.get_error_message()]
		return {"ok": false, "error": detail, "data": null}
	return {"ok": true, "error": "", "data": integerize(json.data)}


static func integerize(value: Variant) -> Variant:
	match typeof(value):
		TYPE_FLOAT:
			var number: float = value
			if is_finite(number) and number == floor(number) and absf(number) < 9.0e15:
				return int(number)
			return number
		TYPE_ARRAY:
			var items: Array = []
			for item: Variant in value:
				items.append(integerize(item))
			return items
		TYPE_DICTIONARY:
			var result := {}
			for key: Variant in value:
				result[key] = integerize(value[key])
			return result
	return value
