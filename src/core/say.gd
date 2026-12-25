extends RefCounted
## 화면에 나오는 글을 고른 말로 바꾼다. 우리말이 원문이고, 다른 말은 data/lang/<말>/ 에서 찾는다.
## 없는 글은 우리말 그대로 나온다. 값이 들어가는 문장은 "%s" 가 든 원문을 먼저 바꾼 다음 값을 넣는다.
##   Say.t("한 해가 %d일이에요.") % days

static var tongue := "ko"
static var _book: Dictionary = {}


static func t(words: String) -> String:
	return words if tongue == "ko" else str(_book.get(words, words))


## 1234 → "1,234"
static func number(value: float) -> String:
	var whole := str(int(round(absf(value))))
	var out := ""
	while whole.length() > 3:
		out = "," + whole.right(3) + out
		whole = whole.left(whole.length() - 3)
	return ("-" if value < 0.0 and int(round(value)) != 0 else "") + whole + out


## 2.0 → "2", 2.37 → "2.4", 0.043 → "0.04", 37.2 → "37"
static func amount(value: float) -> String:
	if absf(value) >= 10.0:
		return number(value)
	var step := 0.1 if absf(value) >= 1.0 else 0.01
	var near := snappedf(value, step)
	if is_equal_approx(near, roundf(near)):
		return str(int(roundf(near)))
	return "%.1f" % near if step == 0.1 or is_equal_approx(near, snappedf(near, 0.1)) else "%.2f" % near
