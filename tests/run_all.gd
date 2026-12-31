extends SceneTree
## 헤드리스 테스트 러너. 성공 0, 실패 1 로 끝난다.
##   godot --headless --path . --script res://tests/run_all.gd
##   godot --headless --path . --script res://tests/run_all.gd -- colony   (이름에 colony 가 든 묶음만)

const Harness := preload("res://tests/harness.gd")
const SUITES := {
	"core": preload("res://tests/suites/test_core.gd"),
	"catalog": preload("res://tests/suites/test_catalog.gd"),
	"navigation": preload("res://tests/suites/test_navigation.gd"),
	"drift": preload("res://tests/suites/test_drift.gd"),
	"colony": preload("res://tests/suites/test_colony.gd"),
	"scenery": preload("res://tests/suites/test_scenery.gd"),
	"watching": preload("res://tests/suites/test_watching.gd"),
	"bond": preload("res://tests/suites/test_bond.gd"),
	"light": preload("res://tests/suites/test_light.gd"),
	"tonight": preload("res://tests/suites/test_tonight.gd"),
	"hearing": preload("res://tests/suites/test_hearing.gd"),
	"home": preload("res://tests/suites/test_home.gd"),
	"rooms": preload("res://tests/suites/test_rooms.gd"),
	"rack": preload("res://tests/suites/test_rack.gd"),
	"maker": preload("res://tests/suites/test_maker.gd"),
	"postcard": preload("res://tests/suites/test_postcard.gd"),
	"envelope": preload("res://tests/suites/test_envelope.gd"),
	"outing": preload("res://tests/suites/test_outing.gd"),
	"dances": preload("res://tests/suites/test_dances.gd"),
	"opening": preload("res://tests/suites/test_opening.gd"),
	"yard": preload("res://tests/suites/test_yard.gd"),
	"alien": preload("res://tests/suites/test_alien.gd"),
	"content": preload("res://tests/suites/test_content.gd"),
	"games": preload("res://tests/suites/test_games.gd"),
	"moves": preload("res://tests/suites/test_moves.gd"),
	"deep": preload("res://tests/suites/test_deep.gd"),
	"pairmail": preload("res://tests/suites/test_pairmail.gd"),
	"lost": preload("res://tests/suites/test_lost.gd"),
	"demo": preload("res://tests/suites/test_demo.gd"),
	"together": preload("res://tests/suites/test_together.gd"),
	"link": preload("res://tests/suites/test_link.gd"),
	"ranks": preload("res://tests/suites/test_ranks.gd"),
	"duel": preload("res://tests/suites/test_duel.gd"),
	"starroad": preload("res://tests/suites/test_starroad.gd"),
	"exo": preload("res://tests/suites/test_exo.gd"),
	"surface": preload("res://tests/suites/test_surface.gd"),
	"screens": preload("res://tests/suites/test_screens.gd"),
	"autonomy": preload("res://tests/suites/test_autonomy.gd"),
	"integration": preload("res://tests/suites/test_integration.gd"),
	"playthrough": preload("res://tests/suites/test_playthrough.gd"),
	"tongue": preload("res://tests/suites/test_tongue.gd"),
	"sound": preload("res://tests/suites/test_sound.gd"),
}


const TEMP := "user://test_tmp_"     ## 끝나고 치워도 되는 폴더의 앞머리(harness.gd)


## 장면을 세워 보는 묶음이 있어, 나무가 다 선 첫 프레임에 시작한다.
func _init() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	# 스크립트 하나라도 풀리지 않으면 시험 폴더의 이름이 비고, 빈 이름으로 연 폴더는 프로젝트의 맨 위다. 그대로 치우면 project.godot 까지 지워진다.
	if not str(Harness.TEST_FOLDER).begins_with(TEMP):
		printerr("시험을 시작하지 못했다: 풀리지 않는 스크립트가 있다. tools/check_scripts.sh 로 찾는다.")
		quit(1)
		return
	var filters: PackedStringArray = OS.get_cmdline_user_args()
	preload("res://src/ui/settings.gd").set_aside()       # 시험이 사람의 설정 파일을 고쳐 쓰지 않게 한다
	var harness := Harness.new()
	for name: String in SUITES:
		var wanted := filters.is_empty()
		for filter: String in filters:
			if name.contains(filter):
				wanted = true
		if wanted:
			SUITES[name].run(harness)
	var exit_code: int = harness.summary()
	var cleanup := DirAccess.open(Harness.TEST_FOLDER)
	if cleanup != null:
		for file: String in cleanup.get_files():
			cleanup.remove(file)
		DirAccess.remove_absolute(Harness.TEST_FOLDER)
	quit(exit_code)
