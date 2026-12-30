extends RefCounted
## 체험판. 지구에서 달, 화성, 금성까지 편지를 전하고, 다시 달로 돌아와 절구에게 서윤의 봉투를 보이면 끝난다.
## 규칙과 저장은 정식 게임과 똑같고 갈 수 있는 곳만 좁다. 그래서 체험판에서 하던 저장은 정식 게임에서 그대로 이어진다.
## 사람에게 주는 체험판에는 demo 표시가 붙고(tools/windows/export.sh demo), 검사할 때는 --demo 를 건넨다.

const Say := preload("res://src/core/say.gd")
const Args := preload("res://src/dev/args.gd")

const PLACES := ["sol.earth", "sol.earth.moon", "sol.mars", "sol.venus"]
const LETTERS := 3                 ## 전하는 편지. 네 번째부터는 정식 게임에서 전한다

static var on := OS.has_feature("demo") or "--demo" in Args.list()
static var over := false           ## 이번에 켠 동안 끝 장면을 봤는지. 저장하지 않는다(다시 켜면 다시 볼 수 있다)


static func allows(place: Variant) -> bool:
	return not on or place in PLACES


## 체험판이 다니는 길을 벗어난 여행인가. 정식 게임에서 하던 것이라 체험판에서는 이어서 하지 않고, 덮어쓰지도 않는다.
static func beyond(state: Dictionary) -> bool:
	return on and (int(state["mail"]) > LETTERS or state["ship"]["body_id"] not in PLACES or (state["ship"]["destination_id"] != null and state["ship"]["destination_id"] not in PLACES))


static func refusal() -> String:
	return Say.t("이곳은 정식 게임에서 갈 수 있어요. 체험판에서는 지구, 달, 화성, 금성을 다녀요.")


## 세 통을 전한 다음의 할 일. 편지가 아니라 봉투를 보이러 가는 길이라 전한 편지의 수는 늘지 않는다.
## first: 절구가 받은 첫 편지
static func errand(first: Dictionary) -> Dictionary:
	return {"id": "demo", "to": first["to"], "to_name": first["to_name"], "title": Say.t("서윤의 봉투"), "shows": true}
