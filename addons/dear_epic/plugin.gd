@tool
extends EditorPlugin
## 앱을 만들 때만 쓴다. 에픽 플러그인(tools/epic/fetch.sh 가 받는다)이 있으면 안드로이드 앱에 라이브러리를 넣는 일을 맡긴다.
## 플러그인의 plugin.gd 를 바로 켜면 쓰지 않는 자동 실행 열다섯이 함께 들어오므로, 필요한 것 하나만 부른다.

const HELPER := "res://addons/epic-online-services-godot/android_export_plugin.gd"

var _helper: EditorExportPlugin


func _enter_tree() -> void:
	if ResourceLoader.exists(HELPER):
		_helper = load(HELPER).new()
		add_export_plugin(_helper)


func _exit_tree() -> void:
	if _helper != null:
		remove_export_plugin(_helper)
	_helper = null
