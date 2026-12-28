extends RefCounted
## 놀이의 이름과 파일. 세계마다 하나씩(달·이오·타이탄·천왕성에는 그곳의 중력과 땅으로 노는 몸 놀이가 하나 더), 블랙홀 중계소에는 편지 새총, 가는 길에 연료가 떨어지면 스윙바이. 별길 달리기는 어느 행성에나 있는 별길 문에서 한다. 외계행성에서는 배워 온 놀이를 돌려 쓰고, 이름은 그곳에 맞게 바꿔 부른다.

const Say := preload("res://src/core/say.gd")


const GAMES := {
	"rps": {"name": "가위바위보", "do": "가위바위보 하기"},
	"mill": {"name": "달방아 찧기", "do": "달방아 찧기"},
	"workshop": {"name": "뚝딱 공방", "do": "뚝딱 공방에서 부탁 들어주기"},
	"reverse": {"name": "거꾸로 놀이", "do": "거꾸로 놀이 하기"},
	"redlight": {"name": "무궁화 꽃이 피었습니다", "do": "무궁화 꽃 놀이 하기"},
	"dalgona": {"name": "달고나 뽑기", "do": "달고나 뽑기"},
	"melody": {"name": "얼음 밑 노래", "do": "노래 말 배우기"},
	"glide": {"name": "날개 첫 수업", "do": "날개 첫 수업 받기"},
	"ddakji": {"name": "딱지치기", "do": "딱지치기 하기"},
	"parasol": {"name": "양산 씌우기", "do": "양산 씌우기"},
	"orbits": {"name": "일곱 행성 연주", "do": "행성 연주하기"},
	"shadows": {"name": "그림자 맞추기", "do": "그림자 맞추기"},
	"pulse": {"name": "등대 박자 듣기", "do": "등대 박자 듣기"},
	"constellation": {"name": "별자리 잇기", "do": "별자리 잇기"},
	"tops": {"name": "팽이치기", "do": "팽이치기 하기"},
	"hoop": {"name": "굴렁쇠 굴리기", "do": "굴렁쇠 굴리기"},
	"gonggi": {"name": "공기놀이", "do": "공기놀이 하기"},
	"kite": {"name": "연날리기", "do": "연날리기"},
	"tug": {"name": "줄다리기", "do": "줄다리기 하기"},
	"radio": {"name": "소리 찾기", "do": "소리 찾기"},
	"magpie": {"name": "까치 다리 건너기", "do": "까치 다리 건너기"},
	"loom": {"name": "별빛 베 짜기", "do": "별빛 베 짜기"},
	"sisters": {"name": "일곱 자매 찾기", "do": "일곱 자매 찾기"},
	"yut": {"name": "윷놀이", "do": "윷놀이 하기"},
	"balloon": {"name": "별 부풀리기", "do": "별 부풀리기"},
	"transit": {"name": "별빛 가리기", "do": "별빛 지켜보기"},
	"swingby": {"name": "스윙바이", "do": "스윙바이 하기"},
	"slingshot": {"name": "편지 새총", "do": "편지 새총 쏘기"},
	"starroad": {"name": "별길 달리기", "do": "별길 달리기"},
	"moonjump": {"name": "세 걸음 멀리뛰기", "do": "세 걸음 멀리뛰기"},
	"lavafloor": {"name": "바닥은 용암", "do": "바닥은 용암 놀이 하기"},
	"wingrun": {"name": "뗏목 착륙 시험", "do": "뗏목 착륙 시험 보기"},
	"slowfall": {"name": "미란다 느린 낙하", "do": "미란다로 느린 낙하 가기"},
	"jegi": {"name": "제기차기", "do": "제기차기 하기"},
	"bisa": {"name": "비석치기", "do": "비석치기 하기"},
	"tuho": {"name": "투호", "do": "투호 던지기"},
	"neol": {"name": "널뛰기", "do": "널뛰기 하기"},
	"geune": {"name": "그네뛰기", "do": "그네 타기"},
}


## '같이 놀기'에서만 하는 놀이. 행성의 놀이가 아니라서 위의 서른여덟 가지에 넣지 않는다.
const TOGETHER := {
	"pairmail": {"name": "둘이서 한 통", "do": "둘이서 한 통 배달하기"},
}


## 태어난 곳이 이름에 들어간 놀이는 외계행성에서 이렇게 부른다.
const ABROAD := {
	"melody": {"name": "노래 말 배우기", "do": "노래 말 배우기"},
	"orbits": {"name": "형제 행성 연주", "do": "행성 연주하기"},
	"sisters": {"name": "반짝 친구 찾기", "do": "반짝 친구 찾기"},
}


static func name_of(id: String, abroad: bool = false) -> String:
	return Say.t(str(_entry(id, abroad).get("name", "놀이")))


static func verb(id: String, abroad: bool = false) -> String:
	return Say.t(str(_entry(id, abroad).get("do", "같이 놀기")))


static func _entry(id: String, abroad: bool) -> Dictionary:
	return ABROAD[id] if abroad and ABROAD.has(id) else GAMES.get(id, TOGETHER.get(id, {}))


static func has(id: String) -> bool:
	return (GAMES.has(id) or TOGETHER.has(id)) and ResourceLoader.exists(path(id))


static func path(id: String) -> String:
	return "res://scenes/games/%s_game.gd" % id


static func create(id: String) -> Control:
	return load(path(id)).new()
