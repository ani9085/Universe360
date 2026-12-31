extends RefCounted
## 포장지. 가구와 벽과 바닥에 바르는 무늬. 여덟 가지는 처음부터 있고, 스물다섯 가지는 마을의 집에 놀러 가서 얻는다.
## 무늬 틀은 tools/patterns.py 가 그린다(assets/papers). 빨강 칸은 둘째 색, 초록 칸은 셋째 색이고 바탕은 잉크로 고른다.
## 목록의 차례가 곧 번호다(엽서에 번호로 담긴다). 더할 때는 맨 뒤에 붙인다.

const Say := preload("res://src/core/say.gd")

## [이름, 얻는 곳, 어울리는 바탕 잉크, 셋째 색]
const PAPERS: Array = [
	["민무늬", "", 0, ""],
	["줄무늬", "", 12, ""], ["물방울무늬", "", 8, ""], ["바둑판무늬", "", 3, ""], ["별무늬", "", 13, ""],
	["하트 무늬", "", 6, ""], ["꽃무늬", "", 16, "#e0ac3f"], ["물결무늬", "", 15, ""], ["우표 무늬", "", 1, "#c8402f"],
	["나무 마루", "", 20, ""], ["타일", "", 1, ""],
	["편지 무늬", "sol.earth", 12, "#c8402f"], ["달 구덩이 무늬", "sol.earth.moon", 23, ""], ["모래 언덕 무늬", "sol.mars", 6, "#b9643f"], ["거꾸로 시계 무늬", "sol.venus", 3, "#e8913c"],
	["해와 그늘 무늬", "sol.mercury", 2, "#e8913c"], ["구름 띠 무늬", "sol.jupiter", 0, "#c98a5a"], ["화산 무늬", "sol.jupiter.io", 3, "#c8402f"], ["얼음 금 무늬", "sol.jupiter.europa", 1, "#b57f4e"],
	["고리 무늬", "sol.saturn", 2, "#b57f4e"], ["메탄 비 무늬", "sol.saturn.titan", 4, "#5b3b2c"], ["누운 행성 무늬", "sol.uranus", 16, "#3f8f93"], ["큰 바람 무늬", "sol.neptune", 13, "#9cc8e6"],
	["하트 얼음 무늬", "sol.pluto", 0, "#ee8a72"], ["파라솔 무늬", "proxima.b", 6, "#fbf7ec"], ["일곱 자매 무늬", "trappist1.e", 11, "#c8402f"], ["두 그림자 무늬", "kepler16.moon", 2, "#7a4f86"],
	["큰 별 작은 별 무늬", "sirius.isle", 12, "#fbf7ec"], ["전파 무늬", "tauceti.isle", 17, "#3f6b4f"], ["까치 다리 무늬", "altair.isle", 0, "#3a6ea8"], ["베틀 무늬", "vega.isle", 9, "#f3d98b"],
	["푸른 별 무리 무늬", "pleiades.isle", 13, "#fbf7ec"], ["나침반 무늬", "polaris.isle", 0, "#c8402f"], ["부푼 별 무늬", "betelgeuse.isle", 5, "#f3d98b"], ["등대 불빛 무늬", "psr1257.c", 14, "#f3d98b"],
	["나선 은하 무늬", "andromeda.library", 10, "#f2b6bf"],
]
const PLAIN := 0
const PLANKS := 9
const TILES := 10
const BASIC := 11                    ## 처음부터 있는 것


static func size() -> int:
	return PAPERS.size()


static func path(number: int) -> String:
	return "res://assets/papers/%02d.png" % number


static func name_of(number: int) -> String:
	return Say.t(PAPERS[number][0])


static func place_of(number: int) -> String:
	return PAPERS[number][1]


## 그 마을의 집에서 얻는 포장지. 없으면 0
static func of_place(place: String) -> int:
	for number: int in range(BASIC, PAPERS.size()):
		if PAPERS[number][1] == place:
			return number
	return 0


static func own_ink(number: int) -> int:
	return PAPERS[number][2]


## 바탕 위에 찍는 두 색. 둘째 색은 바탕이 밝으면 짙게, 어두우면 밝게
static func inks(number: int, base: Color) -> Array:
	var light := base.get_luminance() > 0.42
	var second := base.darkened(0.24) if light else base.lerp(Color("#fbf7ec"), 0.55)
	if number in [PLANKS, TILES]:
		second = base.darkened(0.20) if light else base.darkened(0.34)
	var third := str(PAPERS[number][3])
	var accent := second if third.is_empty() else Color(third)
	if not third.is_empty() and absf(accent.get_luminance() - base.get_luminance()) < 0.07 and absf(accent.h - base.h) < 0.06:
		accent = accent.lightened(0.45) if not light else accent.darkened(0.35)      # 바탕과 같은 색을 골랐을 때도 무늬가 보이게
	return [second, accent]


## 가진 포장지의 번호들
static func owned(state: Dictionary) -> Array:
	var out: Array = range(BASIC)
	for number: int in range(BASIC, PAPERS.size()):
		if PAPERS[number][1] in state.get("papers", []):
			out.append(number)
	return out
