extends RefCounted
## 별빛을 무지개로 펼친 천. 직녀성의 첫인사와 베 짜기 놀이가 같은 천, 같은 실 끝, 같은 가락을 쓴다.
## 자리는 실제 파장(nm)이다.

const FROM := 395.0                       ## 천의 왼쪽 끝(nm)
const TO := 705.0
const HYDROGEN: Array = [410.2, 434.0, 486.1, 656.3]        ## 직녀성의 검은 줄. 네 줄 모두 수소가 가져간 빛이다
const APART := 0.5                        ## 실과 실을 당기는 사이(초). 이보다 붙으면 두 실이 함께 움직여 순서를 놓친다
const PULL := 0.46                        ## 실 하나를 당기는 시간(초)


## 파장(nm) → 천의 색. 어린이 눈에도 또렷하게 조금 진하다.
static func hue(nm: float) -> Color:
	var steps: Array = [[395.0, "#6a4c9c"], [425.0, "#5259b8"], [455.0, "#3c7bcb"], [485.0, "#3aa3c4"], [510.0, "#46b088"], [545.0, "#8fc159"], [578.0, "#f0d052"], [600.0, "#f0a244"], [630.0, "#e36a3c"], [665.0, "#c9402f"], [705.0, "#8d2f2b"]]
	for index: int in range(1, steps.size()):
		if nm <= steps[index][0]:
			return Color(str(steps[index - 1][1])).lerp(Color(str(steps[index][1])), (nm - steps[index - 1][0]) / (steps[index][0] - steps[index - 1][0]))
	return Color(str(steps[-1][1]))


## 천에서 왼쪽부터 어디쯤인가(0~1)
static func along(nm: float) -> float:
	return (nm - FROM) / (TO - FROM)


## 그 실을 당길 때 나는 소리. 물결이 짧을수록 높다
static func pitch(nm: float) -> float:
	return 1100.0 * 400.0 / nm


## 날실 한 올이 4px. 씨실이 위아래로 엇갈려 지나간 자국을 넣는다.
static func cloth(size: Vector2i) -> ImageTexture:
	var picture := Image.create(size.x, size.y, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for thread: int in range(size.x / 4):
		var base := hue(lerpf(FROM, TO, (thread * 4.0 + 2.0) / size.x)).lightened(rng.randf_range(0.0, 0.07))
		picture.fill_rect(Rect2i(thread * 4, 0, 4, size.y), base)
		picture.fill_rect(Rect2i(thread * 4 + 3, 0, 1, size.y), base.darkened(0.12))
		for row: int in range(size.y / 6 + 1):
			if (thread + row) % 2 == 0:
				picture.fill_rect(Rect2i(thread * 4, row * 6, 3, 3), base.lightened(0.17))
	return ImageTexture.create_from_image(picture)


## 줄마다 실을 당기는 때(초). 천에 놓인 자리에 맞춰 당기되 앞 실을 다 당긴 다음에 다음 실을 당긴다.
static func beats(lines: Array, from: float, long: float) -> Array:
	var out: Array = []
	for nm: float in lines:
		var due := from + along(nm) * long
		out.append(due if out.is_empty() else maxf(due, float(out[-1]) + APART))
	return out


## 당긴 지 since 초 된 실이 얼마나 나와 있는가(0~1)
static func pull(since: float) -> float:
	return sin(clampf(since / PULL, 0.0, 1.0) * PI)
