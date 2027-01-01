extends RefCounted
## 내 행성에 놀러 오는 이웃과 그 부탁. 처음 올 때의 부탁은 마을마다 하나씩 정해져 있고(GUESTS), 또 올 때는 가진 물건에서 고른다(AGAIN).
## 말은 그 마을 첫 이웃의 말투로 적는다(data/worlds/worlds.json).
## need 부탁의 모양, gives 두고 가는 재료, want 부탁하는 말, thanks 고맙다는 말(실제 사실. 근거는 docs/data-sources.md).
## need 의 갈래: near{of, by} 둘을 가까이 · group{of, many} 여럿을 모아 · lone{of} 둘레를 비우고 · far{of} 착륙장에서 멀리
##   · path{of} 착륙장에서 징검돌로 잇기 · line{of, pen} 곁에 선 긋기 · water{of} 강이나 시내나 연못 곁에

const Say := preload("res://src/core/say.gd")
const Things := preload("res://src/content/home_things.gd")
const Lines := preload("res://src/content/home_lines.gd")
const Scenery := preload("res://src/colony/scenery.gd")

const GUESTS := {
	"sol.earth": {"need": {"type": "near", "of": "postbox", "by": "house"}, "gives": ["clay", "sand"],
		"want": "빨간 집 곁에 꼬마 우체통이 하나 있으면 좋겠어요. 그러면 여기로도 편지가 올 수 있어요.",
		"thanks": "이제 이 행성에도 주소가 생겼어요. 편지가 닿는 곳은 어디든 우리 이웃이에요."},
	"sol.earth.moon": {"need": {"type": "near", "of": "bench", "by": "laurel"}, "gives": ["olivine", "iron"],
		"want": "콩콩! 계수나무 곁에 긴 의자를 놓아 줄래? 앉아서 나뭇잎 소리를 들어 보고 싶어.",
		"thanks": "달에는 공기가 없어서 나뭇잎이 흔들려도 조용할 거야. 사각사각, 이런 소리였구나!"},
	"sol.mars": {"need": {"type": "path", "of": "rover"}, "gives": ["iron", "clay"],
		"want": "찰칵! 여기 탐사차도 달리고 싶대. 착륙장에서 탐사차까지 징검돌을 이어 줘.",
		"thanks": "화성의 탐사차는 온 힘을 다해도 1초에 4센티미터쯤 가. 이만한 길이면 한참 신나게 달리겠다!"},
	"sol.venus": {"need": {"type": "line", "of": "clock", "pen": "lights"}, "gives": ["obsidian", "iron"],
		"want": "녕안! 시계탑 곁에 등불 줄을 그어 줄래? 밤에도 몇 시인지 보이게.",
		"thanks": "금성은 구름이 온통 덮고 있어서 땅에서는 별이 안 보여. 여기서는 별도 보고 시계도 보네!"},
	"sol.mercury": {"need": {"type": "near", "of": "bench", "by": "tent"}, "gives": ["iron", "quartz"],
		"want": "노올! 해를 피해 쉴 곳이 있으면 좋겠어. 천막 곁에 긴 의자를 놓아 줄래?",
		"thanks": "수성은 낮에 430도, 밤에는 영하 180도야. 이렇게 딱 좋은 그늘은 처음 만났어."},
	"sol.jupiter": {"need": {"type": "near", "of": "bench", "by": "carousel"}, "gives": ["ice", "quartz"],
		"want": "빙글! 회전목마가 도는 걸 앉아서 보고 싶어. 곁에 긴 의자를 놓아 줄래?",
		"thanks": "목성은 열 시간쯤이면 한 바퀴를 돌아. 가만히 앉아 본 건 참 오랜만이야!"},
	"sol.jupiter.io": {"need": {"type": "near", "of": "flowers", "by": "lollipop"}, "gives": ["obsidian", "olivine"],
		"want": "보글! 막대사탕 곁에 꽃이 피면 더 달콤하겠다. 꽃을 심어 줄래?",
		"thanks": "우리 동네에는 화산이 수백 개나 있어. 꽃을 이렇게 가까이서 본 건 처음이야."},
	"sol.jupiter.europa": {"need": {"type": "water", "of": "icebell"}, "gives": ["ice", "clay"],
		"want": "도미솔! 얼음 종을 시내나 연못 곁에 놓아 줄래? 소리가 물을 타고 퍼지게.",
		"thanks": "우리 바다는 두꺼운 얼음 밑에 있어. 하늘이 보이는 물가는 꿈만 같아."},
	"sol.saturn": {"need": {"type": "line", "of": "sheep", "pen": "fence"}, "gives": ["ice", "ice"],
		"want": "도르르! 달양이 멀리 굴러가면 어떡해. 곁에 울타리를 그어 줄래?",
		"thanks": "토성의 고리도 양치기 달이 곁에서 지켜 줘. 이제 달양도 걱정 없겠다!"},
	"sol.saturn.titan": {"need": {"type": "lone", "of": "windvane"}, "gives": ["ice", "sand"],
		"want": "파닥! 풍향계는 바람이 잘 드는 데가 좋아. 둘레가 빈 곳에 세워 줄래?",
		"thanks": "타이탄은 공기가 짙고 몸이 가벼워서 날기 좋아. 여기서는 풍향계를 보고 날아 볼게!"},
	"sol.uranus": {"need": {"type": "near", "of": "pillows", "by": "tent"}, "gives": ["ice", "quartz"],
		"want": "하암… 천막 곁에 베개 더미가 있으면 낮잠 자기 좋겠어. 놓아 줄래?",
		"thanks": "천왕성의 겨울밤은 21년이나 이어져. 그래서 우리는 베개에 아주 까다로운데, 이건 합격!"},
	"sol.neptune": {"need": {"type": "far", "of": "pinwheel"}, "gives": ["ice", "quartz"],
		"want": "휘리릭! 바람개비를 착륙장에서 먼 곳에 세워 줄래? 로켓 바람 말고 진짜 바람을 맞게.",
		"thanks": "해왕성의 바람은 한 시간에 2,000킬로미터도 넘게 불어. 여기 바람은 살랑살랑, 참 착하다."},
	"sol.pluto": {"need": {"type": "path", "of": "heart"}, "gives": ["ice", "ice"],
		"want": "꾸벅! 하트 문까지 걸어가 보고 싶어. 착륙장에서 징검돌을 이어 줄래?",
		"thanks": "명왕성에는 하트처럼 생긴 얼음 들판이 있어. 거기에도 이런 길을 놓아야겠다."},
	"proxima.b": {"need": {"type": "near", "of": "potted", "by": "parasol"}, "gives": ["clay", "sand"],
		"want": "바스락! 화분이 햇볕을 너무 쬐면 안 돼. 파라솔 곁에 화분을 놓아 줄래?",
		"thanks": "우리 해는 가끔 갑자기 번쩍하고 불꽃을 내뿜어. 그래서 우리는 그늘을 보면 마음이 놓여."},
	"sirius.isle": {"need": {"type": "group", "of": "lamp", "many": 2}, "gives": ["iron", "quartz"],
		"want": "아우우! 가로등 둘을 나란히 세워 줄래? 우리 하늘의 큰 별과 작은 별처럼.",
		"thanks": "우리 별은 둘이서 쉰 해에 한 바퀴씩 서로를 돌아. 나란히 서 있으니까 정말 닮았다!"},
	"tauceti.isle": {"need": {"type": "lone", "of": "bench"}, "gives": ["sand", "clay"],
		"want": "쫑긋! 조용한 데 앉아서 귀를 기울이고 싶어. 둘레가 빈 곳에 긴 의자를 놓아 줄래?",
		"thanks": "1960년에 지구 사람들이 커다란 접시로 우리 쪽에 귀를 기울였어. 이번에는 내가 지구 쪽을 들어 볼게."},
	"altair.isle": {"need": {"type": "group", "of": "tree", "many": 3}, "gives": ["clay", "quartz"],
		"want": "음매! 사과나무 세 그루를 모아 심어 줄래? 소들이 쉴 그늘이 되게.",
		"thanks": "우리 해는 하루에 세 바퀴쯤 돌아. 빙글빙글 보다가 그늘에 앉으니 이제 안 어지러워."},
	"vega.isle": {"need": {"type": "line", "of": "house", "pen": "brook"}, "gives": ["quartz", "sand"],
		"want": "스르륵! 빨간 집 곁에 시내를 그어 줄래? 색실을 헹굴 자리가 있으면 좋겠어.",
		"thanks": "별빛도 풀어 보면 무지개색 실이야. 오늘은 네 별의 빛으로 한 필 짜 갈게."},
	"trappist1.e": {"need": {"type": "near", "of": "chime", "by": "bell"}, "gives": ["quartz", "iron"],
		"want": "딸랑! 풍경이랑 종을 가까이 놓아 줄래? 같이 울리면 노래가 되거든.",
		"thanks": "우리 행성 일곱은 서로 박자를 맞춰 돌아. 여기 풍경이랑 종도 벌써 박자가 맞는걸!"},
	"kepler16.moon": {"need": {"type": "line", "of": "tent", "pen": "lights"}, "gives": ["obsidian", "quartz"],
		"want": "하나둘! 천막 곁에 등불 줄을 그어 줄래? 밤에 그림자놀이를 하고 싶어.",
		"thanks": "우리는 해가 둘이라 그림자도 둘이야. 등불이 많으니까 그림자가 더 많아졌어!"},
	"pleiades.isle": {"need": {"type": "group", "of": "flowers", "many": 3}, "gives": ["quartz", "quartz"],
		"want": "오순도순! 꽃을 세 군데 모아 심어 줄래? 자매처럼 붙어 있게.",
		"thanks": "우리 별들은 한 구름에서 같이 태어났어. 이 꽃들도 나란히 피었으니 이제 자매야."},
	"polaris.isle": {"need": {"type": "path", "of": "postbox"}, "gives": ["iron", "iron"],
		"want": "파르르! 착륙장에서 꼬마 우체통까지 징검돌을 이어 줄래? 아무도 길을 잃지 않게.",
		"thanks": "지구에서 보면 온 하늘이 우리 해를 가운데 두고 도는 것 같대. 그래서 옛날부터 길잡이별이었어."},
	"betelgeuse.isle": {"need": {"type": "far", "of": "bell"}, "gives": ["clay", "obsidian"],
		"want": "후우! 종을 착륙장에서 먼 곳에 놓아 줄래? 큰 소리로 울려도 아무도 안 놀라게.",
		"thanks": "2019년에 우리 해가 어두워졌을 때 다들 깜짝 놀랐대. 별이 내뿜은 먼지 때문이었는데 말이야."},
	"psr1257.c": {"need": {"type": "water", "of": "lighthouse"}, "gives": ["iron", "obsidian"],
		"want": "깜빡! 등대를 시내나 연못 곁에 세워 줄래? 불빛이 비치면 멋질 거야.",
		"thanks": "우리 등대는 1초에 160번쯤 돌아. 네 등대는 느긋해서 참 좋다."},
	"andromeda.library": {"need": {"type": "near", "of": "bench", "by": "lamp"}, "gives": ["obsidian", "quartz"],
		"want": "사락. 가로등 곁에 긴 의자를 놓아 주세요. 밤에도 책을 읽을 수 있게요.",
		"thanks": "안드로메다의 빛은 250만 년을 달려서 여기까지 와요. 책을 읽으며 기다리기에 딱 좋은 자리예요."},
}
## 또 놀러 왔을 때의 부탁. 물건은 그때 가진 것에서 정한다.
const AGAIN: Array = ["near", "path", "lights", "water", "lone"]

const NEAR := 9.0            ## 둘의 둘레 사이가 이만큼(m) 안이면 곁에 있는 것이다
const ALONE := 14.0          ## 둘레에서 이만큼 비어 있으면 따로 서 있는 것이다
const AWAY := 90.0           ## 착륙장에서 이만큼 멀면 먼 곳이다
const START := 34.0          ## 길은 착륙장에서 이만큼 안에서 시작한다
const LINK := 9.0            ## 길 두 도막의 끝이 이만큼 안이면 이어진 것이다


static func has(place: Variant) -> bool:
	return place is String and GUESTS.has(place)


## 또 왔을 때의 부탁 하나
static func again(index: int, of: String) -> Dictionary:
	var type: String = AGAIN[index % AGAIN.size()]
	match type:
		"near":
			return {"type": "near", "of": "bench", "by": of}
		"lights":
			return {"type": "line", "of": of, "pen": type}
	return {"type": type, "of": of}


static func gives(place: String) -> Array:
	return GUESTS[place]["gives"]


## 처음 온 손님이 부탁하는 말
static func want(place: String) -> String:
	return Say.t(GUESTS[place]["want"])


static func thanks(place: String) -> String:
	return Say.t(GUESTS[place]["thanks"])


## 할 일을 짧게 적은 글. 목표 쪽지와 꾸미기 종이에 쓴다
static func task(need: Dictionary) -> String:
	var name_ := Things.name_of(need["of"])
	match need["type"]:
		"near":
			return Say.t("가까이 놓기: %s, %s") % [name_, Things.name_of(need["by"])]
		"group":
			return Say.t("모아 놓기: %s × %d") % [name_, need["many"]]
		"lone":
			return Say.t("둘레가 빈 곳에 놓기: %s") % name_
		"far":
			return Say.t("착륙장에서 먼 곳에 놓기: %s") % name_
		"path":
			return Say.t("착륙장에서 징검돌 잇기: %s") % name_
		"water":
			return Say.t("시내나 연못 곁에 놓기: %s") % name_
	match need["pen"]:
		"fence":
			return Say.t("곁에 울타리 긋기: %s") % name_
		"brook":
			return Say.t("곁에 시내 긋기: %s") % name_
	return Say.t("곁에 등불 줄 긋기: %s") % name_


## 부탁에 드는 물건들의 그림 이름(assets/things). 화면에서 무엇이 필요한지 그림으로 보인다
static func pictures(need: Dictionary, brook: String) -> Array:
	var out: Array = ["home_" + str(need["of"])]
	match need["type"]:
		"near":
			out.append("home_" + str(need["by"]))
		"path":
			out.append("line_stones")
		"line":
			out.append("line_" + (Lines.brook_of(brook) if need["pen"] == "brook" else str(need["pen"])))
		"water":
			out.append("line_" + Lines.brook_of(brook))
	return out


## 부탁을 들어주려면 더 놓을 물건들
static func still(home: Dictionary, need: Dictionary) -> Array:
	var out: Array = []
	for what: String in [need.get("by", ""), need["of"]]:
		var many: int = need.get("many", 2 if need.get("by", "") == need["of"] else 1)
		if not what.is_empty() and what not in out and _all_of(home, what).size() < many:
			out.append(what)
	return out


static func _all_of(home: Dictionary, kind: String) -> Array:
	return home["things"].filter(func(one: Dictionary) -> bool: return one["kind"] == kind)


## 물건은 다 서 있는데 자리가 맞지 않을 때, 옮기면 되는 물건의 번호. 더 놓을 것이 있거나 선만 그으면 되면 -1.
## 모으는 부탁은 혼자 떨어진 것을, 나머지는 마지막에 놓은 것을 고른다
static func stray(home: Dictionary, need: Dictionary) -> int:
	if need["type"] in ["line", "path"] or not still(home, need).is_empty():
		return -1
	var all := _all_of(home, need["of"])
	if need["type"] == "group":
		all.sort_custom(func(one: Dictionary, other: Dictionary) -> bool: return _between(one, _nearest(one, all)) < _between(other, _nearest(other, all)))
	return int(all[-1]["id"])


## 같은 목록에서 가장 가까운 다른 물건. 없으면 빈 사전
static func _nearest(one: Dictionary, among: Array) -> Dictionary:
	var best := {}
	var least := INF
	for other: Dictionary in among:
		if other["id"] != one["id"] and _between(one, other) < least:
			least = _between(one, other)
			best = other
	return best


## 물건을 이 자리에 놓으면 부탁이 어떻게 되는가. 물건을 드는 동안 한 줄로 알려 준다.
##   {"type": "met"} 이루어진다 · near{gap, mate} 이 물건 곁으로 · group{have, many} 몇이 모인다 · lone{gap} 가장 가까운 물건까지 · far{gap} 착륙장까지 · water 물가로
##   이 물건만으로는 할 말이 없으면 빈 사전
static func advice(home: Dictionary, need: Dictionary, streams: Array, one: Dictionary) -> Dictionary:
	var rest: Array = home["things"].filter(func(other: Dictionary) -> bool: return other["id"] != one["id"])
	if met({"things": rest + [one], "lines": home["lines"]}, need, streams) >= 0:
		return {"type": "met"}
	if not uses(need, one["kind"]):
		return {}
	match need["type"]:
		"far":
			return {"type": "far", "gap": Lines.spot(one["at"]).length()}
		"water":
			return {"type": "water"}
		"lone":
			return {"type": "lone", "gap": maxf(_between(one, _nearest(one, rest)), 0.0)}
		"near", "group":
			var mate: String = need["by"] if need["type"] == "near" and one["kind"] == need["of"] else need["of"]
			var mates := rest.filter(func(other: Dictionary) -> bool: return other["kind"] == mate)
			var next := _nearest(one, mates)
			if next.is_empty():
				return {}
			var gap := maxf(_between(one, next), 0.0)
			if need["type"] == "near" or gap > NEAR + 3.0:
				return {"type": "near", "gap": gap, "mate": int(next["id"])}
			var have: Array = (mates + [one]).map(func(middle: Dictionary) -> int: return 1 + (mates + [one]).filter(func(other: Dictionary) -> bool: return other["id"] != middle["id"] and _between(middle, other) <= NEAR + 3.0).size())
			return {"type": "group", "have": have.max(), "many": int(need["many"])}
	return {}


static func advice_words(told: Dictionary, mate: String) -> String:
	match told.get("type", ""):
		"met":
			return Say.t("여기에 놓으면 손님이 부탁한 대로 돼요.")
		"near":
			return Say.t("%s 곁으로 더 가까이 가요. 지금은 %s 떨어져 있어요.") % [mate, Say.metres(str(ceili(told["gap"])))]
		"group":
			return Say.t("여기에 놓으면 %d개가 모여요. %d개를 모으면 돼요.") % [told["have"], told["many"]]
		"lone":
			return Say.t("둘레 %s 안에 다른 물건이 없으면 돼요. 지금 가장 가까운 물건은 %s 옆에 있어요.") % [Say.metres(str(int(ALONE))), Say.metres(str(int(told["gap"])))]
		"far":
			return Say.t("착륙장에서 %s 넘게 떨어진 곳이면 돼요. 지금은 %s 떨어져 있어요.") % [Say.metres(str(int(AWAY))), Say.metres(str(int(told["gap"])))]
		"water":
			return Say.t("시내나 연못 곁으로 더 가까이 가요.")
	return ""


## 부탁에 쓰는 붓. 물건만으로 되는 부탁이면 빈 글
static func pen(need: Dictionary) -> String:
	return {"path": "stones", "line": need.get("pen", "stones"), "water": "brook"}.get(need["type"], "")


## 이 부탁에 이 물건이 쓰이는가
static func uses(need: Dictionary, kind: String) -> bool:
	return kind in [need["of"], need.get("by", "")]


## 부탁이 이루어졌으면 손님이 가 볼 물건의 번호, 아니면 -1. streams 는 처음부터 있던 강들
static func met(home: Dictionary, need: Dictionary, streams: Array) -> int:
	var all: Array = home["things"]
	for one: Dictionary in all:
		if one["kind"] == need["of"] and _fits(one, all, home["lines"], need, streams):
			return int(one["id"])
	return -1


static func _fits(one: Dictionary, all: Array, lines: Array, need: Dictionary, streams: Array) -> bool:
	var flat := Lines.spot(one["at"])
	var room := _room(one)
	match need["type"]:
		"near":
			return all.any(func(other: Dictionary) -> bool: return other["kind"] == need["by"] and other["id"] != one["id"] and _between(one, other) <= NEAR)
		"group":
			return all.filter(func(other: Dictionary) -> bool: return other["kind"] == one["kind"] and (other["id"] == one["id"] or _between(one, other) <= NEAR + 3.0)).size() >= int(need["many"])
		"lone":
			return not all.any(func(other: Dictionary) -> bool: return other["id"] != one["id"] and _between(one, other) < ALONE)
		"far":
			return flat.length() >= AWAY
		"line":
			return lines.any(func(line: Dictionary) -> bool: return line["kind"] == need["pen"] and _gap_to(line["pts"], flat) <= room + NEAR)
		"path":
			return _reached(lines, flat, room + NEAR)
		"water":
			if all.any(func(other: Dictionary) -> bool: return other["kind"] == "pond" and _between(one, other) <= NEAR) \
					or lines.any(func(line: Dictionary) -> bool: return line["kind"] == "brook" and _gap_to(line["pts"], flat) <= room + NEAR):
				return true
			for stream: Dictionary in streams:
				var beside: float = room + NEAR + float(stream["wide"]) * 0.5
				if (stream["points"] as PackedVector2Array).size() > 0 and Array(stream["points"]).any(func(point: Vector2) -> bool: return Scenery.gap(point, flat) <= beside):
					return true
				if not stream["lake"].is_empty() and Scenery.gap(stream["lake"]["flat"], flat) <= room + NEAR + float(stream["lake"]["radius"]):
					return true
	return false


static func _room(thing: Dictionary) -> float:
	return float(Things.of(thing["kind"])["room"]) * 0.1


## 두 물건의 둘레 사이(m)
static func _between(one: Dictionary, other: Dictionary) -> float:
	return Scenery.gap(Lines.spot(one["at"]), Lines.spot(other["at"])) - _room(one) - _room(other)


static func _gap_to(points: Array, flat: Vector2) -> float:
	var least := INF
	for at: Array in points:
		least = minf(least, Scenery.gap(Lines.spot(at), flat))
	return least


## 징검돌을 따라 착륙장에서 그 자리까지 갈 수 있는가. 여러 번에 나누어 그은 길도 끝이 만나면 잇는다
static func _reached(lines: Array, flat: Vector2, near: float) -> bool:
	var paths: Array = lines.filter(func(line: Dictionary) -> bool: return line["kind"] == "stones").map(func(line: Dictionary) -> Array: return line["pts"])
	var open: Array = paths.filter(func(points: Array) -> bool: return _gap_to(points, Vector2.ZERO) <= START)
	var seen: Array = open.duplicate()
	while not open.is_empty():
		var points: Array = open.pop_back()
		if _gap_to(points, flat) <= near:
			return true
		for other: Array in paths:
			if other not in seen and points.any(func(at: Array) -> bool: return _gap_to(other, Lines.spot(at)) <= LINK):
				seen.append(other)
				open.append(other)
	return false
