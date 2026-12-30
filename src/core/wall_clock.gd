extends RefCounted
## 게임 밖의 진짜 시각. 빛 편지(light_mail.gd)만 쓴다. 화면이 여기서 읽은 시각을 명령에 담아 보내고, 규칙은 시계를 보지 않는다.

const EPOCH := 2440587.5          ## 1970년 1월 1일의 율리우스일

static var shift := 0.0           ## 시험과 촬영에서 시계를 앞당겨 보는 만큼(초)


static func now() -> int:
	return int(sharp())


static func sharp() -> float:
	return Time.get_unix_time_from_system() + shift


static func jd(unix: float) -> float:
	return EPOCH + unix / 86400.0


## 이 기기가 있는 곳의 날짜와 시각 {year, month, day, hour, minute}. 먼 앞날도 지금의 시간대로 셈한다
static func local(unix: float) -> Dictionary:
	return Time.get_datetime_dict_from_unix_time(int(unix) + int(Time.get_time_zone_from_system()["bias"]) * 60)
