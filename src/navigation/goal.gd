extends RefCounted
## 목표로 꽂은 엽서 한 장. 계약: apply(state, command) -> {ok, code, message, state}
##   GOAL{place_id}   가고 싶은 곳을 하나 꽂는다. 빈 글이면 뺀다. 새로 꽂으면 앞의 것은 저절로 빠진다
##   GOAL_TOLD{}      떠날 만큼 모였다고 국장님이 알려 주었다(목표 하나에 한 번)
## 그곳에 닿으면 엽서에 그날의 소인을 찍어 남긴다(reached). 얼마나 더 모아야 하는지는 way.gd 가 셈한다.

const Say := preload("res://src/core/say.gd")
const Schema := preload("res://src/contracts/schema.gd")
const Demo := preload("res://src/core/demo.gd")
const Own := preload("res://src/content/own_world.gd")

var _balance: RefCounted


func _init(balance: RefCounted) -> void:
	_balance = balance


## 지금의 목표. 없으면 빈 글
static func of(state: Dictionary) -> String:
	return str(state["goal"].get("place", ""))


## 목표로 삼을 수 없는 까닭. 삼을 수 있으면 빈 글
func why_not(state: Dictionary, place: Variant) -> String:
	if not _balance.has_route(place):
		return Say.t("우체국 배가 갈 수 있는 곳을 골라 주세요.")
	if not Demo.allows(place):
		return Demo.refusal()
	if place == Own.PLANET and state["home"].is_empty():
		return Say.t("먼저 별과 행성을 골라 주세요.")
	var ship: Dictionary = state["ship"]
	if place == ship["body_id"] and ship["mode"] != Schema.FLIGHT:
		return Say.t("지금 있는 곳이에요. 다른 곳을 골라 주세요.")
	if ship["mode"] == Schema.FLIGHT and place == ship["destination_id"]:
		return Say.t("지금 가고 있는 곳이에요.")
	return ""


func apply(state: Dictionary, command: Dictionary) -> Dictionary:
	var next := state.duplicate(true)
	if command.get("type") == "GOAL_TOLD":
		if of(state).is_empty():
			return Schema.result(false, "INVALID_TARGET", Say.t("꽂아 둔 목표가 없어요."), state)
		next["goal"]["told"] = true
		return Schema.result(true, "OK", "", next)
	var place: Variant = command.get("place_id")
	if place is String and place.is_empty():
		next["goal"] = {}
		return Schema.result(true, "OK", "", next)
	var refusal := why_not(state, place)
	if not refusal.is_empty():
		return Schema.result(false, "INVALID_TARGET", refusal, state)
	if place != of(state):
		next["goal"] = {"place": place, "told": false}
	return Schema.result(true, "OK", "", next)


## 배가 닿은 곳이 목표였으면 소인을 찍고 목표를 비운다. 목표였는지 돌려준다.
static func arrive(state: Dictionary, place: String) -> bool:
	if of(state) != place:
		return false
	state["goal"] = {}
	state["reached"][place] = int(state["tick"])
	return true
