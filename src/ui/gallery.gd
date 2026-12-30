extends RefCounted
## 그림 한 장을 이 기기의 사진 폴더에 넣는다. 넣기만 하고 거기 있는 것은 보지 않는다.
## 안드로이드 10부터는 앱이 사진 폴더에 파일을 바로 쓸 수 없어서, 사진을 맡아 두는 곳(MediaStore)에 건넨다. 권한은 필요 없다.

const ALBUM := "Pictures/Dear Universe"


## 넣은 자리. 못 넣었으면 빈 글. folder 를 주면 사진 폴더 대신 그곳에 넣는다
static func keep(image: Image, file: String, folder: String = "") -> String:
	if image == null:
		return ""
	if folder.is_empty() and OS.has_feature("android"):
		return ALBUM.path_join(file) if _hand_over(image, file) else ""
	var into := folder if not folder.is_empty() else OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
	var path := into.path_join(file)
	return path if not into.is_empty() and image.save_png(path) == OK else ""


static func _hand_over(image: Image, file: String) -> bool:
	if not Engine.has_singleton("JavaClassWrapper") or not Engine.has_singleton("AndroidRuntime"):
		return false
	var java: Object = Engine.get_singleton("JavaClassWrapper")
	var resolver: Variant = Engine.get_singleton("AndroidRuntime").getActivity().getContentResolver()
	var values: Variant = java.wrap("android.content.ContentValues").ContentValues()
	values.put("_display_name", file)
	values.put("mime_type", "image/png")
	values.put("relative_path", ALBUM)
	var place: Variant = java.wrap("android.provider.MediaStore$Images$Media").getContentUri("external")
	var slot: Variant = resolver.insert(place, values)
	if java.get_exception() != null or slot == null:          # 안드로이드 9까지는 이 길이 없다
		return false
	var out: Variant = resolver.openOutputStream(slot)
	if java.get_exception() != null or out == null:
		return false
	out.write(image.save_png_to_buffer())
	var written: bool = java.get_exception() == null
	out.close()
	return written and java.get_exception() == null
