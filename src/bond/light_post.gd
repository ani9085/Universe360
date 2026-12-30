extends "res://src/bond/lost_post.gd"
## 빛 편지의 규칙(글과 그림은 src/content/light_mail.gd). 시계는 읽지 않는다. 부치고 읽는 때는 화면이 명령에 담아 보낸다.
##   LIGHT_SEND{place_id, stamps, now}   그 순간의 지구와 그곳 사이를 빛이 다녀오는 때를 적어 둔다
##   LIGHT_READ{place_id, now}           답장이 닿은 다음에만 읽는다
## 친밀도도 연료도 주지 않는다. 기다려야 넘어가는 길도 아니고, 기기의 시계를 돌려 미리 보아도 잃을 것이 없다.

const LightMail := preload("res://src/content/light_mail.gd")
const Ephemeris := preload("res://src/catalog/ephemeris.gd")
const WallClock := preload("res://src/core/wall_clock.gd")

const LATEST := 4.0e9             ## 이보다 먼 앞날(2096년)의 시계는 잘못 맞춘 것으로 본다

var _sky: RefCounted


func apply(state: Dictionary, command: Dictionary) -> Dictionary:
	match command.get("type"):
		"LIGHT_SEND":
			return _light_send(state, command)
		"LIGHT_READ":
			return _light_read(state, command)
	return super.apply(state, command)


## 그 순간의 지구에서 그곳까지(km)
func light_km(place: String, now: float) -> float:
	if _sky == null:
		_sky = Ephemeris.new(_catalog)
	return _sky.distance_ly(Schema.EARTH, place, WallClock.jd(now)) * float(_catalog.constants()["light_year_km"])


## 빛이 다녀오는 데 걸리는 시간(초)
func light_trip(place: String, now: float) -> float:
	return light_km(place, now) * 2.0 / LightMail.LIGHT_KMS


func _light_send(state: Dictionary, command: Dictionary) -> Dictionary:
	var place: Variant = command.get("place_id")
	var now: Variant = command.get("now")
	if not place is String or not LightMail.met(state, place):
		return _error(state, "LOCKED", Say.t("먼저 만나 인사한 이웃에게 부칠 수 있어요."))
	if not LightMail.fits(command.get("stamps")):
		return _error(state, "INVALID_TARGET", Say.t("그림 우표를 세 장 골라 주세요."))
	if typeof(now) != TYPE_INT or now <= 0 or now > LATEST:
		return _error(state, "INVALID_TARGET", Say.t("기기의 날짜가 이상해요. 날짜를 맞추고 다시 부쳐 주세요."))
	match LightMail.step(state, place, now):
		"way":
			return _error(state, "LOCKED", Say.t("앞서 부친 편지가 아직 가고 있어요."))
		"here":
			return _error(state, "LOCKED", Say.t("답장이 와 있어요. 먼저 읽어 주세요."))
	var next := state.duplicate(true)
	next["light"][place] = {
		"stamps": command["stamps"].duplicate(), "who": int(Schema.bond_of(state, place)["greeted"][0]), "sent": now,
		"back": now + maxi(int(light_trip(place, now)), 1),      # 초보다 잘게는 적지 않는다. 달까지의 2.5초는 화면이 제 빠르기로 보여 준다
		"read": false, "trips": int(LightMail.of(state, place).get("trips", 0)),
	}
	return Schema.result(true, "OK", "", next)


func _light_read(state: Dictionary, command: Dictionary) -> Dictionary:
	var place: Variant = command.get("place_id")
	var now: Variant = command.get("now")
	if not place is String or typeof(now) != TYPE_INT or LightMail.step(state, place, now) != "here":
		return _error(state, "LOCKED", Say.t("답장이 아직 오는 중이에요."))
	var next := state.duplicate(true)
	next["light"][place]["read"] = true
	next["light"][place]["trips"] = int(next["light"][place]["trips"]) + 1
	return Schema.result(true, "OK", "", next)
