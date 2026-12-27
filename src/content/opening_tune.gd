extends RefCounted
## 오프닝 곡의 박자. 한 마디는 네 박이고 2.5초다. 장면이 마디에 맞춰 바뀐다.
## 가락과 악기는 tools/music/songs.py 의 "opening" 에 있다: 별이 편지를 띄운다(3마디), 우체국에 닿는다(3), 로켓이 떠난다(3), 이웃들을 만난다(3), 우표 한 장(4).

const TEMPO := 96.0
const BAR := 240.0 / TEMPO           ## 한 마디의 길이(초)
const BARS := 16
