extends RefCounted
## 진짜 외계행성에 있는 마을. 자료(exo_catalog.gd)의 온도·크기·한 해·별빛에서 마을의 이름, 이웃, 숨은 물건의 이야기를 짓는다.
## 사실로 적는 문장은 모두 NASA Exoplanet Archive 의 값이나 거기서 셈한 값이다. 이웃과 마을은 상상이다.
## 같은 행성은 언제 가도 같은 마을이다. 이름난 곳의 이야기는 data/worlds/exoplanets.json 에 따로 적었다.

const Exo := preload("res://src/catalog/exo_catalog.gd")
const Cosmos := preload("res://src/catalog/cosmos.gd")
const JsonUtil := preload("res://src/core/json_util.gd")
const Korean := preload("res://src/core/korean.gd")
const Say := preload("res://src/core/say.gd")
const Shapes := preload("res://src/content/sky_shapes.gd")
const Trips := preload("res://src/content/star_trips.gd")

const FAMOUS_PATH := "res://data/worlds/exoplanets.json"
const YEAR := 2026                    ## 별빛이 떠난 해를 셈하는 올해
const NEIGHBOURS := 3
const SUN_SEEN := 61.0                ## 우리 해가 맨눈에 보이는 거리(광년)

const KIND := {
	"ash": "pebble", "pebble": "pebble", "lava": "ember", "scorched": "ember", "desert": "gecko", "dry": "gecko", "meadow": "moss", "eyeball": "owl",
	"frost": "hedgehog", "ice": "hedgehog", "sea_ice": "hedgehog", "sea_steam": "jelly", "sea_mist": "jelly", "cloud_fire": "ray", "cloud_ember": "ray",
	"cloud_dusk": "ray", "cloud_white": "ray", "cloud_cream": "ray", "cloud_blue": "ray",
}
const SPECIES := {"ember": "숯돌이", "gecko": "또롱이", "pebble": "조약이", "moss": "몽실이", "owl": "올빔이", "jelly": "말랑이", "hedgehog": "꽁꽁이", "ray": "둥실이"}
const NAMES := {
	"ember": ["불씨", "토닥", "이글", "다글", "화톳", "뜨끈", "모닥", "파닥", "반짝", "까망"],
	"gecko": ["또롱", "쪼르르", "사막", "볕뉘", "까슬", "또르", "바스락", "살금", "모래", "한낮"],
	"pebble": ["조약", "자갈", "동글", "톡톡", "데굴", "또각", "맨들", "콩돌", "꼬마", "잿빛"],
	"moss": ["몽실", "이끼", "새잎", "촉촉", "보슬", "푸릇", "풀잎", "솜이", "단비", "아침"],
	"owl": ["올빔", "노을", "깜박", "초롱", "어스름", "둥지", "끔벅", "저녁", "새별", "갈색깃"],
	"jelly": ["말랑", "물컹", "하늘하늘", "방울", "젖빛", "출렁", "보글", "아롱", "물비", "너울"],
	"hedgehog": ["꽁꽁", "오들", "눈송", "고드름", "뽀득", "서리", "겨울", "호호", "살얼음", "설기"],
	"ray": ["둥실", "바람결", "나풀", "산들", "뭉게", "훨훨", "하늬", "높새", "새털", "구름"],
}
## 이 별의 인사말을 짓는 소리
const SOUNDS := {
	"ember": ["타", "닥", "투", "카", "불", "토"], "gecko": ["사", "또", "르", "키", "샤", "리"], "pebble": ["도", "콩", "데", "구", "톡", "또"],
	"moss": ["모", "포", "누", "미", "라", "솜"], "owl": ["우", "후", "부", "오", "루", "움"], "jelly": ["보", "로", "말", "루", "무", "뽀"],
	"hedgehog": ["뽀", "드", "꽁", "시", "치", "호"], "ray": ["휘", "하", "푸", "우", "파", "라"],
}
const GROUND_NAMES := {
	"ash": ["잿빛 언덕", "까만 자갈섬"], "pebble": ["조약돌 마을", "작은 돌밭"],
	"lava": ["용암 바닷가", "붉은 강 마을", "녹은 돌 나루"], "scorched": ["숯가마 마을", "검게 탄 언덕", "뜨거운 자갈밭"],
	"desert": ["모래 언덕", "바람 사막", "붉은 모래골"], "dry": ["마른 들판", "따뜻한 돌밭", "볕바른 언덕"],
	"meadow": ["이끼 들판", "풀빛 언덕", "새싹 마을"], "eyeball": ["노을 띠 마을", "눈동자 바닷가"],
	"frost": ["눈꽃 숲", "서리 언덕"], "ice": ["얼음 벌판", "푸른 얼음골"], "sea_ice": ["얼음 낀 바다", "찬 안개 나루"],
	"sea_steam": ["김 오르는 바다", "뜨거운 안개 나루", "하얀 김 온천"], "sea_mist": ["안개 바다", "젖빛 호수 마을", "물안개 나루"],
	"cloud_fire": ["불빛 구름밭", "달아오른 구름섬"], "cloud_ember": ["노을 구름밭", "호박빛 구름섬"], "cloud_dusk": ["저녁 구름 마을", "모래빛 구름밭"],
	"cloud_white": ["흰 구름 목장", "물구름 마을"], "cloud_cream": ["크림빛 구름밭", "보드라운 구름섬"], "cloud_blue": ["푸른 구름밭", "찬 바람 구름섬"],
}
const ARRIVE := {
	"ash": ["까만 자갈 위로 별의 불빛이 또각또각 지나가요.", "재가 눈처럼 내려앉은 언덕이에요."],
	"pebble": ["조약돌 같은 작은 행성이에요. 지평선이 코앞에 있어요.", "돌멩이들이 도란도란 모여 앉은 마을이에요."],
	"lava": ["녹은 돌이 파도처럼 밀려와요. 숯돌이들이 발을 담그고 앉아 있어요.", "붉은 강이 느릿느릿 흘러요. 강가에 숯돌이네 집이 줄지어 있어요."],
	"scorched": ["땅이 갓 구운 빵처럼 뜨끈뜨끈해요. 숯돌이들이 손을 흔들어요.", "검게 탄 언덕 너머로 아지랑이가 피어올라요."],
	"desert": ["모래 언덕이 물결처럼 이어져요. 또롱이들이 모래 위를 쪼르르 달려와요.", "바람이 모래에 그림을 그리는 곳이에요."],
	"dry": ["볕이 좋은 돌밭이에요. 또롱이들이 배를 깔고 낮잠을 자요.", "마른 풀 냄새가 나는 언덕이에요."],
	"meadow": ["푹신한 이끼가 온 땅을 덮었어요. 몽실이들이 데굴데굴 굴러와요.", "물이 졸졸 흐르고 새싹이 고개를 내밀어요."],
	"eyeball": ["한쪽은 늘 낮이고 한쪽은 늘 밤이에요. 그 사이 노을 띠에 마을이 있어요.", "해가 지지도 뜨지도 않는 바닷가예요. 올빔이들이 눈을 끔벅여요."],
	"frost": ["나뭇가지마다 눈꽃이 피었어요. 꽁꽁이들이 눈덩이를 굴려요.", "밤사이 내린 서리가 온통 반짝여요."],
	"ice": ["얼음이 거울처럼 별을 비춰요. 꽁꽁이들이 썰매를 끌고 나왔어요.", "숨을 쉬면 하얀 구름이 생길 만큼 추워요."],
	"sea_ice": ["찬 안개 사이로 얼음 조각이 둥둥 떠다녀요.", "얼음 낀 바다에 꽁꽁이네 배가 묶여 있어요."],
	"sea_steam": ["바다에서 하얀 김이 뭉게뭉게 올라와요. 말랑이들이 온천을 해요.", "뜨거운 안개 속에서 말랑이들이 불쑥 나타나요."],
	"sea_mist": ["젖빛 안개가 물 위에 이불처럼 깔려 있어요.", "안개 바다 위에 작은 섬이 떠 있어요. 말랑이들이 둥실둥실 다가와요."],
	"cloud_fire": ["구름이 숯불처럼 발갛게 달아올랐어요. 구름섬 위에 마을이 떠 있어요.", "발밑이 온통 빛나는 구름이에요. 둥실이들이 바람을 타고 놀아요."],
	"cloud_ember": ["호박빛 구름이 물결처럼 지나가요. 땅은 없어요. 모두 구름 위에 살아요.", "노을빛 구름밭이에요. 둥실이들이 날개를 펴고 맞아 줘요."],
	"cloud_dusk": ["모래빛 구름이 천천히 흘러요. 땅은 없어서 마을이 구름 위에 떠 있어요.", "저녁 하늘 같은 구름 위로 둥실이들이 떠다녀요."],
	"cloud_white": ["흰 구름이 양 떼처럼 모여 있어요. 둥실이들이 구름을 몰고 다녀요.", "물방울로 된 구름밭이에요. 발을 디디면 폭신해요."],
	"cloud_cream": ["크림을 휘저은 것 같은 구름밭이에요.", "보드라운 구름이 겹겹이 쌓여 있어요."],
	"cloud_blue": ["푸르스름한 구름이 끝없이 펼쳐져요. 바람이 꽤 차요.", "찬 바람이 구름을 빗질하듯 쓸고 가요."],
}
const HELLO := {
	"ember": ["앗, 뜨거워! 하고 놀라는 손님 얼굴이 제일 재미있어.", "발이 시리면 말해. 갓 구운 돌을 빌려줄게."],
	"gecko": ["그늘은 저기야. 셋이 나란히 서면 딱 맞아.", "모래에 이름을 써 두면 바람이 읽고 가."],
	"pebble": ["우리는 굴러서 다녀. 멈추는 게 더 어려워.", "주머니에 돌 하나 넣어 가. 여기 기념품이야."],
	"moss": ["신발은 벗어도 돼. 땅이 더 폭신하거든.", "비가 오면 우리는 두 배로 커져."],
	"owl": ["어서 와. 여기는 늘 저녁이라 언제 와도 저녁밥 시간이야.", "한쪽 눈으로는 낮을, 한쪽 눈으로는 밤을 봐."],
	"jelly": ["손을 잡으면 말랑하지? 악수하다가 늘어나도 놀라지 마.", "안개 속에서는 노래로 길을 찾아."],
	"hedgehog": ["안아 줄까? 가시는 눕혀 둘게.", "추울수록 가까이 앉는 게 우리 동네 예절이야."],
	"ray": ["땅이 없어서 넘어질 일도 없어. 좋지?", "구름을 한 움큼 뜯어 봐. 금방 다시 자라."],
}
## 첫 이웃이 놀이를 권하며 하는 말
const HINTS := {
	"transit": "해가 살짝 어두워지는 순간을 잘 봐. 몇 번 보면 다음 차례가 보여.", "lens": "별빛이 갑자기 환해지는 순간이 있어. 놓치지 마.",
	"orbits": "안쪽 행성일수록 빨리 돌아. 줄에 닿을 때 종을 울려 봐.", "tug": "북소리에 맞춰 당기는 거야. 혼자 힘으로는 못 이겨.",
	"ddakji": "너무 세게 치면 빗나가. 숨을 고르고 딱!", "melody": "말이 안 통하면 노래로 하면 돼. 음을 하나씩 따라 불러 봐.",
	"hoop": "넘어질 것 같으면 살살 달려. 굴렁쇠는 달려야 서 있어.", "tops": "작은 것부터 부딪쳐. 큰 팽이는 나중이야.",
	"glide": "고리 한가운데를 봐. 몸은 눈을 따라가거든.", "parasol": "불꽃이 어디로 떨어질지 그림자가 먼저 알려 줘.",
	"dalgona": "가장자리부터 살살. 급한 손이 먼저 부러뜨려.", "reverse": "이기라고 하면 이기고, 지라고 하면 져 줘. 지는 게 더 어려워.",
	"rps": "나는 이기면 같은 걸 또 내는 버릇이 있대. 비밀이야.", "shadows": "하나를 옮기면 그림자 둘이 같이 움직여. 둘 다 봐야 해.",
	"sisters": "반짝인 순서를 소리 내서 외워 봐. 훨씬 쉬워.", "balloon": "떨리기 시작하면 멈출 때야. 욕심내면 뻥이야.",
	"gonggi": "던진 돌만 보면 바닥 돌을 놓쳐. 눈을 크게 떠.", "radio": "지직거리는 소리 사이에 진짜가 숨어 있어. 천천히 돌려 봐.",
	"constellation": "가장 밝은 별부터 외워. 나머지는 따라와.", "pulse": "눈을 감고 들어 봐. 박자가 한 번 어긋나.",
	"redlight": "뒤를 돌아보기 직전에 멈추는 게 비결이야.", "loom": "본보기를 오래 보지 말고, 빈 자리를 외워.",
}
const BYE := [
	"편지는 처음 받아 봐. 매일 볼 수 있게 우체통도 세워 줄 거지?", "다음에 올 때는 친구도 데려와. 자리는 넉넉해.",
	"우리가 여기 있다는 걸 알아줘서 고마워. 조금 외로웠거든.", "네가 가고 나면 로켓 자리에 꽃을 심어 둘게.",
	"먼 데서 온 손님한테는 가장 좋은 자리를 주는 게 우리 법이야.", "우리 이름을 틀리게 불러도 괜찮아. 부르러 와 준 게 어디야.",
	"지구는 어떤 데야? 다 듣기 전에는 못 보내.", "모르는 사이는 한 번이면 끝나. 우리는 이제 아는 사이야.",
]
const SECOND := [
	"처음에는 우리도 다른 데 사는 이웃이 있을 거라고는 생각 못 했어.", "그래서 우리 동네 노래는 다 그 이야기야. 들어 볼래?",
	"어릴 때는 다른 데도 다 그런 줄 알았어.", "그 덕분에 나는 별 보기를 좋아하게 됐어.", "적응하면 이것도 꽤 괜찮아.", "너희 행성은 어떤데? 바꿔서 하루만 살아 보고 싶다.",
]
## 지구에서 찾아낸 이야기. %d 는 찾은 해
const SHADE_TALK := [
	"우리가 해 앞을 지나갈 때 손을 흔들었거든. %d년에 지구 사람들이 그걸 본 거야.", "%d년에 지구에서 우리 해가 깜박한 걸 봤대. 그거 우리야!",
	"해 앞을 지나가면 그림자가 지구까지 간대. %d년에 누가 그 그림자를 주웠다며?", "%d년에 별빛이 아주 조금 어두워진 걸 보고 우리를 찾았대. 눈이 참 좋다.",
	"나는 그냥 해 앞을 지나갔을 뿐인데, %d년에 지구에서 잔치가 났대.", "%d년이었대. 별빛 그래프에 작은 홈이 하나 생겼는데, 그게 우리 동네야.",
]
const WOBBLE_TALK := [
	"우리가 돌 때마다 해가 조금씩 비틀거려. %d년에 지구에서 그걸 알아챘대.", "%d년에 지구에서 우리 해가 춤추는 걸 봤대. 내가 손을 잡고 돌고 있었거든.",
	"작아도 해를 당길 수 있어. %d년에 지구 사람들이 그걸 재어 봤대.", "우리 해가 왔다 갔다 하는 걸 보고 %d년에 우리를 찾았대. 우리는 안 보였는데도!",
]
const ITEM_BOX := "관측 수첩 낱장"
const DAYS := ["하루", "이틀", "사흘", "나흘", "닷새", "엿새", "이레", "여드레", "아흐레", "열흘"]
const COUNTS := ["", "하나", "둘", "셋", "넷", "다섯", "여섯", "일곱", "여덟", "아홉", "열"]
const ORDER := ["", "첫", "두", "세", "네", "다섯", "여섯", "일곱", "여덟"]
const COUNT_OF := ["", "한", "두", "세", "네", "다섯", "여섯", "일곱", "여덟", "아홉", "열"]
const FACILITIES := {
	"Kepler": "케플러 우주망원경", "K2": "케플러 우주망원경", "Transiting Exoplanet Survey Satellite (TESS)": "테스 우주망원경", "CoRoT": "코로 우주망원경",
	"European Space Agency (ESA) Gaia Satellite": "가이아 우주망원경", "Hubble Space Telescope": "허블 우주망원경", "James Webb Space Telescope (JWST)": "제임스 웹 우주망원경",
	"Spitzer Space Telescope": "스피처 우주망원경", "Bohyunsan Optical Astronomical Observatory": "우리나라 보현산천문대", "KMTNet": "우리나라가 만든 외계행성 망원경 KMTNet",
	"CHaracterising ExOPlanets Satellite (CHEOPS)": "키옵스 우주망원경",
}

static var _famous: Dictionary = {}
static var _made: Dictionary = {}


static func famous() -> Dictionary:
	if _famous.is_empty():
		var loaded: Dictionary = JsonUtil.read(FAMOUS_PATH)
		if loaded["ok"]:
			for entry: Dictionary in loaded["data"].get("planets", []):
				_famous[Exo.id_of(entry["name"])] = entry
		else:
			push_error("이름난 외계행성의 글을 읽지 못했습니다: %s" % loaded["error"])
	return _famous


## 그 마을에 사는 종족
static func kind_of(id: String) -> String:
	var made := Exo.traits(id)
	return "" if made.is_empty() else str(KIND[made["climate"]])


static func forget() -> void:
	_famous = {}
	_made = {}


# ───────────────────────── 마을 ─────────────────────────

## worlds.json 의 한 칸과 같은 꼴
static func world(id: String) -> Dictionary:
	if _made.has(id):
		return _made[id]
	var made := Exo.traits(id)
	if made.is_empty():
		return {}
	var kind: String = KIND[made["climate"]]
	var told: Dictionary = famous().get(id, {})
	var facts := facts_of(made)
	var game := game_of(id, made)
	var names := _three(NAMES[kind], made["seed"])
	var words := greetings(kind, made["seed"])
	var found_fact: Dictionary = facts.filter(func(fact: Dictionary) -> bool: return fact["key"] == "found")[0]
	var rest: Array = facts.filter(func(fact: Dictionary) -> bool: return fact["key"] != "found")
	var items: Array = [[rest[0]["item"], rest[0]["line"]], [found_fact["item"], found_fact["line"]], [rest[1]["item"], rest[1]["line"]]]
	var talk_fact: Dictionary = rest[2 % rest.size()]
	var second := [str(talk_fact["talk"]), Say.t(_pick(SECOND, made["seed"], 5))]
	var third := [str(found_fact["talk"]), Say.t(_pick(BYE, made["seed"], 7))]
	if told.has("items"):
		items = told["items"]
	if told.has("talk"):
		second[0] = told["talk"][0]
		third[0] = told["talk"][1]
	var hint := "lens" if game == "transit" and made["method"] == 2 else game
	_made[id] = {
		"id": id, "title": told.get("title", title_of(made)), "species": Say.t(SPECIES[kind]), "base": false, "game": game,
		"arrive": told.get("arrive", _arrive(made)), "found": {"name": Say.t(ITEM_BOX), "items": items}, "kind": kind,
		"neighbours": [
			{"name": Say.t(names[0]), "word": Say.sound(words[0]), "song": words[0], "means": "안녕", "meaning": Say.t("안녕"), "hello": Say.t(_pick(HELLO[kind], made["seed"], 3)), "talk": Say.t(HINTS[hint])},
			{"name": Say.t(names[1]), "word": Say.sound(words[1]), "song": words[1], "means": "고마워", "meaning": Say.t("고마워"), "hello": second[0], "talk": second[1]},
			{"name": Say.t(names[2]), "word": Say.sound(words[2]), "song": words[2], "means": "또 만나", "meaning": Say.t("또 만나"), "hello": third[0], "talk": third[1]},
		],
	}
	return _made[id]


## 우리말로는 "셋", "세" 처럼 읽는 말로, 다른 말로는 숫자로 적는다.
static func _how_many(number: int, words: Array) -> String:
	return words[number] if Say.tongue == "ko" else str(number)


static func _days(number: int) -> String:
	if Say.tongue == "ko":
		return DAYS[number - 1]
	return Say.t("하루 동안") if number == 1 else Say.t("%d일 동안") % number


static func _pick(from: Array, seed: int, salt: int) -> Variant:
	return from[(seed / salt) % from.size()]


static func _three(from: Array, seed: int) -> Array:
	var first := seed % from.size()
	var step: int = [1, 3, 7][(seed / 11) % 3]
	return [from[first], from[(first + step) % from.size()], from[(first + step * 2) % from.size()]]


## 그 행성의 인사말 셋. 소리를 이어 지은 상상의 말이다.
static func greetings(kind: String, seed: int) -> Array:
	var sounds: Array = SOUNDS[kind]
	var out: Array = []
	for turn: int in range(3):
		var first := (seed / (turn * 5 + 2)) % sounds.size()
		var second := (first + 1 + (seed / (turn * 7 + 3)) % (sounds.size() - 1)) % sounds.size()      # 늘 다른 소리
		var a: String = sounds[first]
		var b: String = sounds[second]
		var c: String = sounds[(second + 1 + (seed / (turn * 3 + 13)) % (sounds.size() - 1)) % sounds.size()]
		var shapes := [a + b + a + b, a + b + c, a + a + b, a + b + b, a + b]
		var step := 0
		while shapes[(seed / (turn + 17) + step) % shapes.size()] in out:
			step += 1
		out.append(shapes[(seed / (turn + 17) + step) % shapes.size()])
	return out


static func _arrive(made: Dictionary) -> String:
	var words := Say.t(_pick(ARRIVE[made["climate"]], made["seed"], 13))
	if made["doubted"]:
		return words + " " + Say.t("이 행성이 정말 있는지는 천문학자들이 아직 다투고 있어요.")
	if made["around_two"]:
		return words + " " + Say.t("하늘에는 해가 둘이에요.")
	if made["facing"] and made["climate"] != "eyeball" and int(made["seed"]) % 2 == 0:
		return words + " " + Say.t("해는 늘 같은 자리에 걸려 있을 거예요.")
	return words


# ───────────────────────── 이름 붙이기 ─────────────────────────

## 이 행성에서 가장 남다른 점을 앞세운 이름. 같은 별의 형제들은 되도록 다른 점을 고른다.
static func title_of(made: Dictionary) -> String:
	var marks := marks_of(made)
	var place: String = Say.t(_pick(GROUND_NAMES[made["climate"]], made["seed"], 2))
	return Say.placed(marks[(int(made["order"]) - 1) % mini(marks.size(), 3)], place)


static func marks_of(made: Dictionary) -> Array:
	var out: Array = []
	var period: Variant = made["period"]
	var warmth: Variant = made["warmth"]
	if made["doubted"]:
		out.append(Say.t("있을까 말까 한"))
	if made["around_two"]:
		out.append(Say.t("해가 둘 뜨는"))
	if period != null and float(period) < 1.0:
		out.append(Say.t("한 해가 %d시간인") % maxi(roundi(float(period) * 24.0), 1))
	if warmth != null and float(warmth) > 2300.0:
		out.append(Say.t("쇠도 녹는"))
	if made["density"] != null and float(made["density"]) < 0.3:
		out.append(Say.t("솜사탕처럼 가벼운"))
	if made["density"] != null and float(made["density"]) > 9.0 and made["radius"] < 4.0:
		out.append(Say.t("쇳덩이처럼 무거운"))
	if warmth != null and float(warmth) < 60.0:
		out.append(Say.t("꽁꽁 얼어붙은"))
	if made["method"] == 3:
		out.append(Say.t("사진에 찍힌"))
	if made["stars"] >= 3:
		out.append(Say.t("해가 %s인 동네의") % _how_many(made["stars"], COUNTS))
	if made["ly"] < 16.0:
		out.append(Say.t("가까운 이웃 별의"))
	if period != null and float(period) > 73000.0:
		out.append(Say.t("한 해가 %s년인") % Say.number(snappedf(float(period) / 365.25, 100.0)))
	if made["round"] != null and float(made["round"]) > 0.6:
		out.append(Say.t("해가 다가왔다 멀어지는"))
	if made["family"] >= 5:
		out.append(Say.t("%s 형제가 사는") % _how_many(mini(made["family"], 10), COUNT_OF))
	if made["sized"] and absf(float(made["radius"]) - 1.0) < 0.08:
		out.append(Say.t("지구만 한"))
	if made["sized"] and made["radius"] > 18.0:
		out.append(Say.t("커다랗게 부푼"))
	if made["ly"] > 15000.0:
		out.append(Say.t("은하 저편의"))
	if period != null and float(period) >= 1.0 and float(period) < 10.5:
		out.append(Say.t("한 해가 %s인") % _days(clampi(roundi(float(period)), 1, 10)))
	if made["stars"] == 2 and not made["around_two"]:
		out.append(Say.t("해가 하나 더 있는"))
	if period != null and float(period) >= 10.5 and float(period) < 1000.0:
		out.append(Say.t("한 해가 %d일인") % roundi(float(period)))
	if period != null and float(period) >= 1000.0 and float(period) <= 73000.0:
		out.append(Say.t("한 해가 %d년인") % roundi(float(period) / 365.25))
	out.append(Say.t("%s 별 곁의") % light_name(made))
	return out


## 별빛의 빛깔(온도에서)
static func light_name(made: Dictionary) -> String:
	if made["pulsar"]:
		return Say.t("깜빡이는")
	var kelvin := float(made["kelvin"]) if made["kelvin"] != null else 5000.0
	for step: Array in [[3900.0, Say.t("붉은")], [5200.0, Say.t("주황빛")], [6000.0, Say.t("노란")], [7500.0, Say.t("하얀")]]:
		if kelvin < step[0]:
			return Say.t(step[1])
	return Say.t("푸르스름한")


# ───────────────────────── 사실 ─────────────────────────

## 이 행성에 관한 사실들. 남다른 것부터 늘어놓는다. {key, item(수첩 낱장의 이름), line(해요체), talk(이웃의 말), rank}
static func facts_of(made: Dictionary) -> Array:
	var out: Array = []
	_add_year(out, made)
	_add_size(out, made)
	_add_pull(out, made)
	_add_warmth(out, made)
	_add_sky(out, made)
	_add_family(out, made)
	_add_far(out, made)
	_add_found(out, made)
	# 남다른 정도가 비슷하면 행성마다 다른 사실이 먼저 나오게 섞는다
	for index: int in range(out.size()):
		out[index]["rank"] = float(out[index]["rank"]) + float((int(made["seed"]) / (index * 6 + 5)) % 100) / 100.0
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["rank"] > b["rank"])
	return out


static func _add(out: Array, rank: float, key: String, item: String, line: String, talk: String) -> void:
	out.append({"rank": rank, "key": key, "item": Say.t(item), "line": Say.counted(line), "talk": Say.counted(talk)})


static func _add_year(out: Array, made: Dictionary) -> void:
	if made["period"] == null:
		return
	var period := float(made["period"])
	if period < 1.0:
		var hours := maxi(roundi(period * 24.0), 1)
		_add(out, 3.0, "year", Say.t("짧은 달력"), Say.t("이곳의 한 해는 %d시간이에요. 지구의 하루가 다 가기도 전에 별을 한 바퀴 돌아요.") % hours,
				Say.t("우리는 %d시간마다 새해야. 떡국을 다 먹기도 전에 또 새해라니까.") % hours)
	elif period < 10.5:
		var days := _days(roundi(period))
		var birthdays := roundi(365.25 / period)
		_add(out, 1.6, "year", Say.t("짧은 달력"), Say.t("이곳의 한 해는 %s쯤이에요. 지구에서 한 해가 가는 동안 별을 %d바퀴 돌아요.") % [days, birthdays],
				Say.t("우리는 %s마다 생일이야. 케이크 굽는 이웃이 제일 바빠.") % days)
	elif period < 300.0:
		_add(out, 1.2, "year", Say.t("벽에 걸린 달력"), Say.t("이곳의 한 해는 %d일이에요. 지구의 한 해보다 짧아요.") % roundi(period),
				Say.t("한 해가 %d일이야. 생일이 자주 와서 초를 넉넉히 사 둬.") % roundi(period))
	elif period < 450.0:
		_add(out, 2.6, "year", Say.t("벽에 걸린 달력"), Say.t("이곳의 한 해는 %d일이에요. 지구의 한 해와 비슷해요.") % roundi(period),
				Say.t("한 해가 %d일이야. 너희랑 비슷하다며? 같이 새해를 맞아도 되겠다.") % roundi(period))
	elif period < 7300.0:
		_add(out, 1.4, "year", Say.t("두꺼운 달력"), Say.t("이곳의 한 해는 지구의 %s년이에요.") % Say.amount(period / 365.25),
				Say.t("한 해가 지구의 %s년이나 돼. 방학도 그만큼 길어.") % Say.amount(period / 365.25))
	else:
		var years := period / 365.25
		var counted := Say.number(years) if years < 1000.0 else Say.number(snappedf(years, 100.0))
		_add(out, 2.8, "year", Say.t("끝없는 달력"), Say.t("이곳의 한 해는 지구의 %s년쯤이에요. 아직 한 바퀴를 다 도는 것을 본 사람이 없어요.") % counted if made["method"] == 3
				else Say.t("이곳의 한 해는 지구의 %s년쯤이에요.") % counted,
				Say.t("한 해가 지구의 %s년쯤이야. 우리 동네에는 아직 두 살이 없어.") % counted)


static func _add_size(out: Array, made: Dictionary) -> void:
	var radius: float = made["radius"]
	if not made["sized"]:
		_add(out, 0.2, "size", Say.t("빈 자"), Say.t("크기는 아직 재지 못했어요. 무게로 짐작하면 지름이 지구의 %s배쯤이에요.") % Say.amount(radius),
				Say.t("지구 사람들은 우리 행성이 얼마나 큰지 아직 못 쟀대. 줄자를 빌려줄까?"))
	elif absf(radius - 1.0) < 0.08:
		_add(out, 3.2, "size", Say.t("똑같은 신발"), Say.t("지구와 크기가 거의 같은 행성이에요."), Say.t("우리 행성은 지구랑 크기가 거의 같대. 신발도 바꿔 신을 수 있을걸?"))
	elif radius < 0.75:
		_add(out, 2.4, "size", Say.t("작은 자"), Say.t("지름이 지구의 %s배밖에 안 되는 작은 행성이에요.") % Say.amount(radius), Say.t("우리 행성은 작아서 산책 한 번이면 온 동네를 다 만나."))
	elif radius < 3.5:
		_add(out, 0.8, "size", Say.t("나무 자"), Say.t("지름이 지구의 %s배인 행성이에요.") % Say.amount(radius), Say.t("우리 행성은 지구보다 %s배 넓적해. 줄넘기 줄도 길어야 해.") % Say.amount(radius))
	else:
		_add(out, 1.0 + clampf((radius - 14.0) / 4.0, 0.0, 2.0), "size", Say.t("접는 자"), Say.t("지구를 %d개 나란히 놓아야 이 행성의 지름만큼 돼요.") % roundi(radius),
				Say.t("지구 %d개를 나란히 놓으면 우리 행성 너비래. 숨바꼭질하기 딱 좋지.") % roundi(radius))
	if made["sized"] and made["star_radius"] != null and made["method"] == 0:
		var dip := pow(radius * Exo.EARTH_KM / (float(made["star_radius"]) * Exo.SUN_KM), 2.0) * 100.0
		if dip < 60.0:
			_add(out, 0.6, "dip", Say.t("빛 그래프"), Say.t("이 행성이 앞을 지날 때 별빛은 %s퍼센트 어두워져요. 그 빛의 양으로 크기를 쟀어요.") % _percent(dip),
					Say.t("우리가 해 앞을 지나갈 때 그림자가 생긴대. 지구 사람들은 그 그림자로 우리 키를 쟀어."))


static func _percent(value: float) -> String:
	if value >= 1.0:
		return Say.amount(value)
	for step: float in [0.01, 0.001, 0.0001]:
		if value >= step:
			return str(snappedf(value, step)).pad_decimals({0.01: 2, 0.001: 3, 0.0001: 4}[step])
	return "0.0001"


static func _add_pull(out: Array, made: Dictionary) -> void:
	var pull: float = made["pull"]
	if made["density"] != null and float(made["density"]) < 0.95 and made["radius"] > 2.0:
		var lighter := 1.0 / float(made["density"])
		if lighter > 1.5:
			_add(out, 1.8 + clampf(lighter / 5.0, 0.0, 1.6), "density", Say.t("물에 뜬 공"), Say.t("같은 크기의 물보다 %s배나 가벼운 행성이에요. 아주 큰 욕조가 있다면 둥둥 떠요.") % Say.amount(lighter),
					Say.t("우리 행성은 솜뭉치 같아. 커다란 목욕탕이 있으면 둥둥 뜰걸?"))
	elif made["density"] != null and float(made["density"]) > 8.0 and made["radius"] < 4.0:
		_add(out, 2.2, "density", Say.t("묵직한 돌"), Say.t("같은 크기의 물보다 %s배 무거운 행성이에요. 쇠가 많이 들어 있을 거라고 봐요.") % Say.amount(float(made["density"])),
				Say.t("우리 행성은 작아도 묵직해. 돌멩이 하나도 둘이 들어야 해."))
	if not made["weighed"] or not made["sized"] or pull > 12.0 or pull < 0.03:
		return
	var felt := maxf(pull * 30.0, 0.1)
	var line := Say.t("지구에서 30킬로그램인 친구는 이곳에서 %s킬로그램으로 느껴져요.") % Say.amount(felt)
	var talk := Say.t("여기서는 네 몸무게가 지구보다 %s배로 느껴져. 천천히 걸어.") % Say.amount(pull) if pull >= 1.3 \
			else (Say.t("여기서는 몸이 가볍지? 폴짝 뛰어 봐. 천천히 내려올 거야.") if pull < 0.75 else Say.t("몸무게가 지구랑 비슷하지? 걷기 편할 거야."))
	_add(out, 0.7 + clampf(absf(log(maxf(pull, 0.05))), 0.0, 1.6), "pull", Say.t("저울 쪽지"), line, talk)


static func _add_warmth(out: Array, made: Dictionary) -> void:
	if made["warmth"] == null:
		return
	var here := float(made["warmth"]) - 273.15
	var shown := Say.number(snappedf(absf(here), 10.0 if absf(here) >= 100.0 else 1.0))
	var gas: bool = made["radius"] >= 3.5
	if made["method"] == 3 and not made["warmth_reckoned"] and not made["young"]:
		_add(out, 1.8, "warmth", Say.t("초록 온도계"), (Say.t("이 행성의 온도는 영상 %s도쯤이에요. 별에서 멀어서, 제 속의 열로 따뜻해요.") if here >= 0.0 else Say.t("이 행성의 온도는 영하 %s도쯤이에요. 별에서 멀어서, 제 속의 열로 버텨요.")) % shown,
				Say.t("해가 멀어도 괜찮아. 우리 행성은 속이 따뜻하거든."))
		return
	var lead := (Say.t("별빛으로만 셈한 온도는 영상 %s도쯤이에요.") if here >= 0.0 else Say.t("별빛으로만 셈한 온도는 영하 %s도쯤이에요.")) % shown
	if made["young"]:
		_add(out, 2.4, "warmth", Say.t("빨간 온도계"), Say.t("태어난 지 얼마 안 된 행성이라 아직 %s도쯤으로 달아올라 있어요.") % shown, Say.t("우리 행성은 아직 아기야. 막 태어나서 온몸이 따끈따끈해."))
	elif here >= 1538.0:
		_add(out, 2.9, "warmth", Say.t("빨간 온도계"), lead + " " + Say.t("쇠도 녹는 뜨거움이에요."), Say.t("여기는 쇠도 녹아. 그래서 숟가락은 돌로 만들어."))
	elif here >= 328.0:
		_add(out, 1.1, "warmth", Say.t("빨간 온도계"), lead + " " + Say.t("납이 녹을 만큼 뜨거워요."), Say.t("여기는 납도 녹을 만큼 뜨거워. 빵은 땅에 올려 두면 구워져."))
	elif here >= 100.0:
		_add(out, 0.9, "warmth", Say.t("빨간 온도계"), lead + " " + Say.t("물을 떠 놓으면 끓어 버려요."), Say.t("물을 떠 놓으면 바로 끓어. 차 마시기에는 최고지."))
	elif here >= 0.0 and gas:
		_add(out, 2.0, "warmth", Say.t("초록 온도계"), lead + " " + Say.t("구름 속에 물방울이 맺힐지도 몰라요."), Say.t("구름을 짜면 물이 나와. 세수는 아무 데서나 해도 돼."))
	elif here >= 0.0:
		_add(out, 3.0, "warmth", Say.t("초록 온도계"), lead + " " + Say.t("공기가 알맞다면 물이 흐를 수도 있어요."), Say.t("여기는 물이 얼지도 끓지도 않을 만한 자리래. 운이 좋았지."))
	elif here >= -80.0 and not gas:
		_add(out, 2.6, "warmth", Say.t("초록 온도계"), lead + " " + Say.t("지구도 공기가 없다면 영하 18도예요. 공기가 담요가 되어 주면 더 따뜻해져요."), Say.t("햇볕만으로는 조금 추워. 그래서 우리는 공기를 이불처럼 덮고 살아."))
	else:
		_add(out, 1.4, "warmth", Say.t("파란 온도계"), lead, Say.t("여기서는 입김이 바로 눈송이가 돼. 말할 때마다 눈이 와."))


static func _add_sky(out: Array, made: Dictionary) -> void:
	if made["around_two"]:
		_add(out, 3.6, "two", Say.t("겹친 그림자"), Say.t("두 별을 한꺼번에 도는 행성이에요. 하늘에 해가 둘이라 그림자도 둘이에요."), Say.t("해가 둘이라 그림자 친구도 둘이야. 심심할 틈이 없어."))
	elif made["stars"] >= 2:
		_add(out, 1.7, "two", Say.t("겹친 그림자"), Say.t("이 행성의 동네에는 별이 %s 있어요. 다른 별은 멀리서 아주 밝은 점으로 보일 거예요.") % _how_many(made["stars"], COUNTS),
				Say.t("저기 유난히 밝은 별 보여? 우리 해의 짝이야."))
	if made["pulsar"]:
		_add(out, 3.4, "star", Say.t("별의 맥박"), Say.t("이 행성이 도는 별은 펄서예요. 커다란 별이 터지고 남은, 아주 작고 빨리 도는 별이에요."), Say.t("우리 해는 한 번 터졌다가 남은 별이야. 그래도 꺼지지 않고 깜빡여."))
	elif made["kelvin"] != null:
		var shown := Say.number(snappedf(float(made["kelvin"]) - 273.15, 100.0))
		_add(out, 0.5, "star", Say.t("별빛 조각"), Say.t("이 행성의 해는 겉이 %s도쯤인 %s 별이에요. 우리 해의 겉은 5,500도쯤이에요.") % [shown, light_name(made)],
				Say.t("우리 해는 %s 별이야. 네 그림자 빛깔도 지구에서랑 조금 다를걸?") % light_name(made))
	if made["star_radius"] != null and made["away"] != null and float(made["away"]) > 0.0:
		var wide := float(made["star_radius"]) / float(made["away"])
		if wide >= 1.3:
			_add(out, 0.9 + clampf(wide / 25.0, 0.0, 1.7), "disc", Say.t("커다란 해"), Say.t("이곳의 해는 지구에서 보는 해보다 %s배 크게 보여요.") % Say.amount(wide),
					Say.t("하늘에 뜬 해 봤어? 지구에서 보는 것보다 %s배는 커.") % Say.amount(wide))
		elif wide < 0.6:
			_add(out, 1.0, "disc", Say.t("작은 해"), Say.t("이곳의 해는 지구에서 보는 해의 %d분의 1 크기로 보여요.") % maxi(roundi(1.0 / wide), 2), Say.t("우리 해는 콩알만 하게 보여. 그래도 우리한테는 제일 큰 별이야."))
	if made["round"] != null and float(made["round"]) >= 0.3:
		var e := clampf(float(made["round"]), 0.0, 0.97)
		_add(out, 1.4 + e * 2.0, "round", Say.t("길쭉한 고리"), Say.t("별에 다가갔다 멀어졌다 하며 길쭉하게 돌아요. 가장 멀 때는 가장 가까울 때보다 %s배 멀어요.") % Say.amount((1.0 + e) / (1.0 - e)),
				Say.t("해가 커졌다 작아졌다 해. 가까운 철에는 창문을 꼭 닫아야 해."))


static func _add_family(out: Array, made: Dictionary) -> void:
	if made["family"] < 2:
		return
	var many: int = made["family"]
	_add(out, 0.6 + 0.4 * many, "family", Say.t("가족사진"), Say.t("이 별에서는 지금까지 행성을 %s 찾았어요. 이곳은 별에서 %s 번째예요.") % [Say.t("%s 곳") % _how_many(mini(many, 10), COUNT_OF), _how_many(mini(made["order"], 8), ORDER)],
			Say.t("우리 집은 형제 행성이 %s이야. 밤에는 서로 등불을 흔들어.") % _how_many(mini(many, 10), COUNTS) if many != 2 else Say.t("형제 행성이 하나 더 있어. 밤에는 서로 등불을 흔들어."))


static func _add_far(out: Array, made: Dictionary) -> void:
	var far: float = made["ly"]
	var left := YEAR - int(Trips.rounded(far))
	var talk := Say.t("여기서 지구를 보면 옛날 지구가 보인대. 빛이 오는 데 그만큼 걸리거든.")
	if far < 100.0:
		talk = Say.t("여기서 지구를 보면 %d년 전 모습이 보여. 너 그때 뭐 하고 있었어?") % roundi(far)
	elif left >= 1392 and left < 1897:
		talk = Say.t("아주 좋은 망원경으로 지구를 보면 조선 시대가 보일 거야. 임금님은 잘 계셔?")
	elif far >= 15000.0:
		talk = Say.t("여기서 지구를 보면 빙하 시대가 보일 거야. 매머드한테 안부 전해 줘.")
	_add(out, 0.8 + (1.6 if far < 16.0 else 0.0) + (1.4 if far > 15000.0 else 0.0), "far", Say.t("거리 표"), Say.t("지구에서 %s 떨어져 있어요. %s") % [Trips.far_words(far), Trips.light_words(far, YEAR)], talk)


static func _add_found(out: Array, made: Dictionary) -> void:
	var how := _how(made)
	_add(out, 0.0, "found", Say.t("찾은 날의 쪽지"), _found_line(made) + " " + Say.t(how[0]), Say.t(how[1]) % int(made["year"]))


## 행성 카드에 적는 두 문장: 언제 누가 찾았는지, 어떻게 찾았는지
static func told_found(id: String) -> Array:
	var made := Exo.traits(id)
	return [_found_line(made), Say.t(_how(made)[0])]


static func _found_line(made: Dictionary) -> String:
	if made["doubted"]:
		return Say.t("%d년에 찾았다고 발표됐지만, 정말 있는지는 아직 다투고 있어요.") % int(made["year"])
	var who := Say.t(FACILITIES.get(made["facility"], ""))
	return Say.t("%d년에 %s 찾았어요.") % [int(made["year"]), Korean.josa(Say.t(who), "으로")] if not who.is_empty() else Say.t("%d년에 찾았어요.") % int(made["year"])


## 찾은 방법: [알려 주는 문장, 이웃이 하는 말]
static func _how(made: Dictionary) -> Array:
	return [
		[Say.t("행성이 별 앞을 지날 때 별빛이 살짝 어두워지는 것을 보고 알아냈어요."), Say.t(_pick(SHADE_TALK, made["seed"], 19))],
		[Say.t("행성이 당겨서 별이 비틀거리는 것을 보고 알아냈어요."), Say.t(_pick(WOBBLE_TALK, made["seed"], 19))],
		[Say.t("앞에 있는 별과 행성이 뒤에 있는 별빛을 돋보기처럼 모으는 순간을 보고 알아냈어요."), Say.t("%d년에 우리 해가 뒤쪽 별빛을 돋보기처럼 모았대. 딱 한 번이었는데 지구에서 놓치지 않았어.")],
		[Say.t("망원경으로 직접 사진을 찍어 찾은 드문 행성이에요."), Say.t("%d년에 지구에서 우리 사진을 찍었다며? 말해 줬으면 웃었을 텐데.")],
		[Say.t("형제 행성이 별 앞을 지나는 때가 조금씩 어긋나는 것을 보고 알아냈어요."), Say.t("내가 형제들을 살짝 잡아당겼거든. %d년에 지구 사람들이 그 장난을 눈치챘어.")],
		[Say.t("별의 자리가 하늘에서 아주 조금 흔들리는 것을 재서 알아냈어요."), Say.t("%d년에 지구에서 우리 해가 흔들리는 걸 자로 쟀대. 눈금이 엄청 작았을걸?")],
		[Say.t("두 별이 서로 가리는 때가 조금씩 어긋나는 것을 보고 알아냈어요."), Say.t("해 둘이 숨바꼭질하는 때가 조금 어긋났거든. %d년에 지구에서 그걸 보고 우리를 찾았어.")],
		[Say.t("행성이 별을 도는 동안 빛이 조금씩 달라지는 것을 보고 알아냈어요."), Say.t("우리가 돌면 해의 빛깔이 조금 바뀐대. %d년에 지구에서 그걸 봤어.")],
		[Say.t("펄서의 깜빡임이 조금 이르거나 늦어지는 것을 재서 알아냈어요."), Say.t("우리 해는 박자가 정확해. %d년에 박자가 살짝 어긋나는 걸 듣고 우리를 찾아냈대.")],
		[Say.t("맥박처럼 뛰는 별의 박자가 어긋나는 것을 보고 알아냈어요."), Say.t("해의 박자가 살짝 어긋났거든. %d년에 지구에서 알아챘어.")],
		[Say.t("별을 둘러싼 먼지 원반의 흐름이 흐트러진 것을 보고 알아냈어요."), Say.t("먼지 속에 숨어 있었는데 %d년에 들켰어. 발자국이 남았나 봐.")],
	][made["method"]]


# ───────────────────────── 놀이 ─────────────────────────

## 놀이는 행성을 찾은 방법이나 그곳의 날씨에서 고른다.
static func game_of(id: String, made: Dictionary) -> String:
	var told: Dictionary = famous().get(id, {})
	if told.has("game"):
		return told["game"]
	if made["pulsar"]:
		return "radio"
	if made["around_two"]:
		return "shadows"
	var from: Array = [{0: "transit", 1: "tug", 2: "transit", 3: "constellation", 4: "orbits", 5: "tug", 6: "shadows", 7: "transit", 9: "melody", 10: "sisters"}[made["method"]]]
	from.append(from[0])
	if made["family"] >= 4 and _in_step(id):
		from.append("orbits")
	from.append_array({
		"ash": ["radio"], "pebble": ["gonggi", "ddakji", "rps"], "lava": ["dalgona", "dalgona", "ddakji"], "scorched": ["redlight", "dalgona", "ddakji"],
		"desert": ["ddakji", "rps", "redlight"], "dry": ["parasol", "ddakji", "rps"], "meadow": ["parasol", "gonggi", "sisters"], "eyeball": ["parasol", "redlight"],
		"frost": ["melody", "gonggi"], "ice": ["melody", "ddakji"], "sea_ice": ["melody", "sisters"], "sea_steam": ["balloon", "melody", "reverse"], "sea_mist": ["melody", "sisters", "gonggi"],
		"cloud_fire": ["balloon", "tops"], "cloud_ember": ["tops", "glide", "balloon"], "cloud_dusk": ["glide", "tops", "hoop"], "cloud_white": ["glide", "hoop", "tops"],
		"cloud_cream": ["tops", "glide", "reverse"], "cloud_blue": ["glide", "hoop", "tops"],
	}[made["climate"]])
	return from[(int(made["seed"]) / 3) % from.size()]


## 행성 연주를 할 만큼 도는 때가 서로 가까운 형제가 셋 넘게 있는지
static func _in_step(id: String) -> bool:
	return players(id).size() >= 3


## 행성 연주에 나올 형제들 [id…]. 이 행성을 넣고, 가장 빠른 것과 가장 느린 것의 한 해가 일곱 배를 넘지 않게 고른다.
static func players(id: String) -> Array:
	var made := Exo.traits(id)
	var all: Array = Exo.planets_of(Exo.host_index(id)).filter(func(other: String) -> bool: return not Exo.row_of(other).is_empty() and Exo.row_of(other)[Exo.PERIOD] != null and Exo.row_of(other)[Exo.AWAY] != null)
	all.sort_custom(func(a: String, b: String) -> bool: return float(Exo.row_of(a)[Exo.PERIOD]) < float(Exo.row_of(b)[Exo.PERIOD]))
	var at := all.find(id)
	if made.is_empty() or at < 0:
		return []
	var from := at
	var to := at
	while to - from < 4:
		var down := float(Exo.row_of(all[to])[Exo.PERIOD]) / float(Exo.row_of(all[from - 1])[Exo.PERIOD]) if from > 0 else INF
		var up := float(Exo.row_of(all[to + 1])[Exo.PERIOD]) / float(Exo.row_of(all[from])[Exo.PERIOD]) if to < all.size() - 1 else INF
		if minf(down, up) > 7.0:
			break
		if down <= up:
			from -= 1
		else:
			to += 1
	return all.slice(from, to + 1)


## 태어난 곳의 이야기가 든 놀이 설명을 바꿔 쓰는 말
const GAME_TALK := {
	"melody": {"goal": "노래로 된 말을 배워서 이웃과 이야기해요."},
	"hoop": {"goal": "굴러온 알갱이를 모으며 한 바퀴를 굴러요.", "how": [[["Space"], "채로 밀면 빨라져요. 너무 느려지면 굴렁쇠가 비틀거려요."], [["←", "→"], "왼쪽 오른쪽으로 몰아요. 마우스로 이끌어도 돼요."], "커다란 덩이는 피하고, 앞서 달리는 이웃을 따라가요."]},
	"sisters": {"goal": "반짝인 친구를 다섯 번 찾아요.", "how": ["한 아이가 반짝! 빛나요. 그 아이만 계속 봐요.", "친구들이 자리를 바꿔요.", [["←", "→"], "골라서"], [["Space"], "가리켜요. 아이를 바로 눌러도 돼요."]]},
}


## 놀이 끝에 읽는 글. 이 행성을 어떻게 찾았는지, 어떤 곳인지를 놀이와 이어 준다.
static func game_words(id: String, game: String) -> Dictionary:
	var made := Exo.traits(id)
	if made.is_empty():
		return {}
	var told: Dictionary = famous().get(id, {})
	var name_: String = made["name"]
	var words: Dictionary = Say.over(GAME_TALK.get(game, {}))
	words["lines"] = {3: Say.t("이웃들이 모자를 던지며 좋아해요!"), 2: Say.t("멋졌어요. 이웃들이 손뼉을 쳐요."), 1: Say.t("재미있었어요. 한 판 더 하면 더 잘할 수 있어요.")}
	if told.has("why"):
		words["why_title"] = told["why"][0]
		words["why"] = told["why"][1]
		return words
	var facts := facts_of(made)
	var found_fact: Dictionary = facts.filter(func(fact: Dictionary) -> bool: return fact["key"] == "found")[0]
	var other: Dictionary = facts.filter(func(fact: Dictionary) -> bool: return fact["key"] != "found")[0]
	match game:
		"transit":
			words["why_title"] = Say.t("정말 이렇게 행성을 찾을까요?")
			words["why"] = str(found_fact["line"]) + " " + (Say.t("이런 일은 딱 한 번뿐이라 여러 나라의 망원경이 번갈아 지켜봐요.") if made["method"] == 2
					else Say.t("같은 어두워짐이 똑같은 간격으로 되풀이되면 행성이라고 짐작할 수 있어요."))
		"tug":
			words["why_title"] = Say.t("행성도 별을 당길까요?")
			words["why"] = Say.t("별이 행성을 당기는 만큼 행성도 별을 당겨요. 별이 훨씬 무거워서 아주 조금만 비틀거릴 뿐이에요.") + " " + str(found_fact["line"])
		"orbits":
			words["why_title"] = Say.t("행성들은 왜 저마다 다르게 돌까요?")
			words["why"] = Say.t("별에 가까운 행성일수록 빨리 돌아요. 이 놀이의 빠르기는 %s에 있는 진짜 행성들의 비율 그대로예요.") % made["star_name"]
		_:
			words["why_title"] = Say.t("%s 어떤 곳일까요?") % Korean.josa(name_, "은")
			words["why"] = str(other["line"]) + " " + str(found_fact["line"])
	return words


# ───────────────────────── 밤하늘 ─────────────────────────

## 이웃과 나란히 앉아 보는 별자리. 별은 진짜 자리에서 다시 셈한다.
static func sky(id: String) -> Dictionary:
	var made := Exo.traits(id)
	if made.is_empty():
		return {}
	var here: Vector3 = made["place"]
	var far: float = here.length()
	var known: Array = []
	var best: Array = []
	for entry: Dictionary in Cosmos.constellations():
		var made_shape: Dictionary = Shapes.of_place(id, {"known": [{"id": entry["id"], "words": ""}]}, here)[0]
		if made_shape["lines"].is_empty() or int(made_shape["faint"]) * 2 > (made_shape["ways"] as PackedVector3Array).size():
			continue
		best.append([made_shape["sun"], made_shape["home"] >= 0, float((int(made["seed"]) / 3 + entry["id"].hash() % 9973) % 97), entry["id"], made_shape])
	best.sort_custom(func(a: Array, b: Array) -> bool:
		if a[0] != b[0]:
			return a[0]
		if a[1] != b[1]:
			return a[1]
		return a[2] > b[2])
	for entry: Array in best.slice(0, 2):
		known.append({"id": entry[3], "words": _shape_words(entry[4])})
	if far < SUN_SEEN and (best.is_empty() or not best[0][0]):
		known.append({"id": "sun", "words": Say.t("저 작은 별이 너희 해야. 여기서는 %s 떨어져 있어. 손을 흔들어 볼까?") % Trips.far_words(far)})
	var open := Say.t("해가 지면 별이 총총해. 네가 아는 별자리가 여기서도 보이는지 찾아보자.")
	if known.is_empty():
		open = Say.t("여기서는 지구에서 보던 별자리가 하나도 안 보여. 그 별들이 너무 멀어졌거든. 새로 이어서 우리 별자리를 만들자.")
	return {"open": open, "known": known}


static func _shape_words(shape: Dictionary) -> String:
	var turned: float = shape["bend"]
	var words := Say.t("여기서도 거의 똑같은 모양이야. 저 별들은 아주 멀리 있거든.")
	if turned >= 12.0:
		words = Say.t("별들이 뿔뿔이 흩어졌지? 원래부터 서로 멀리 떨어진 별이거든.")
	elif turned >= 2.0:
		words = Say.t("모양이 조금 찌그러졌지? 우리가 옆으로 비켜서서 보고 있어서 그래.")
	if shape["home"] >= 0:
		words += " " + Say.t("별 하나가 빠졌는데, 그게 바로 우리 해야.")
	if shape["sun"]:
		words += " " + Say.t("새로 이어진 별은 너희 해야.")
	elif int(shape["faint"]) > 0:
		words += " " + Say.t("어두워져서 안 보여도 거기 있는 별도 있어.")
	return words
