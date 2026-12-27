extends RefCounted
## 다른 말로 볼 때 화면에 남은 우리말과, 제자리를 벗어난 글을 찾는다(개발용 검사).

const Say := preload("res://src/core/say.gd")
const OURS := ["한국어"]          ## 일부러 우리말로 적는 것


static func find(root: Node) -> Array:
	var out: Array = []
	if Say.tongue == "ko":
		return out
	var hangul := RegEx.create_from_string("[가-힣ㄱ-ㅎㅏ-ㅣ]")
	for kind: String in ["Label", "Button", "LineEdit", "Label3D"]:
		for node: Node in root.find_children("*", kind, true, false):
			if not node.is_visible_in_tree():
				continue
			for words: String in [str(node.get("text")), str(node.get("tooltip_text")) if node is Control else ""]:
				if words not in OURS and hangul.search(words) != null and words not in out:
					out.append(words)
	for words: String in Say.missed:
		if words not in OURS and words not in out and hangul.search(words) != null:
			out.append(words)
	return out


## 화면 밖으로 나가거나 담긴 상자보다 넓은 글
static func spilled(root: Node) -> Array:
	var out: Array = []
	var screen := (root.get_viewport() as Viewport).get_visible_rect().grow(2.0)
	for node: Node in root.find_children("*", "Label", true, false):
		var label := node as Label
		if not label.is_visible_in_tree() or label.text.is_empty() or label.modulate.a < 0.05:
			continue
		var place := label.get_global_rect()
		if not screen.intersects(place):
			continue
		if place.position.x < screen.position.x or place.end.x > screen.end.x:
			out.append("화면 밖: %s" % label.text.left(60))
		elif label.autowrap_mode == TextServer.AUTOWRAP_OFF and label.get_minimum_size().x > label.size.x + 1.0:
			out.append("잘림: %s" % label.text.left(60))
	return out
