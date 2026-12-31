extends "res://scenes/ui/sheet.gd"
## 여행하다가 펴는 받은 엽서 종이. 내용은 cards_page.gd 가 그린다.

const CardsPage := preload("res://scenes/together/cards_page.gd")

var page: Control


func setup_cards(main: Node) -> void:
	setup(Say.t("친구의 엽서"), 1240.0)
	page = CardsPage.new().setup(main)
	body.add_child(page)
