extends RefCounted
## 화면에 나오는 글을 고른 말로 바꾼다. 우리말이 원문이고, 다른 말은 data/lang/<말>.json 에서 찾는다(우리말 → 그 말).
## 없는 글은 우리말 그대로 나온다. 값이 들어가는 문장은 "%s" 가 든 원문을 먼저 바꾼 다음 값을 넣는다.
##   Say.t("한 해가 %d일이에요.") % days
## 말은 게임을 켤 때 한 번 정한다. 바꾸면 게임을 다시 연다(글을 담아 둔 곳이 많아서 새로 읽는 편이 확실하다).

const FOLDER := "res://data/lang/"
const TONGUES := {"ko": "한국어", "en": "English", "ja": "日本語", "zh": "简体中文", "tw": "繁體中文", "es": "Español",
		"fr": "Français", "de": "Deutsch", "it": "Italiano", "pt": "Português", "pl": "Polski", "ru": "Русский"}      ## 저마다 제 말로 적는다. tw 는 대만과 홍콩, 마카오에서 쓰는 번체
const HELLOS := {"ko": "안녕", "en": "Hello", "ja": "やあ", "zh": "你好", "tw": "哈囉", "es": "Hola", "fr": "Salut", "de": "Hallo", "it": "Ciao", "pt": "Olá",
		"pl": "Cześć", "ru": "Привет"}               ## 말 우표에 적는 인사
const SQUARE := ["ja", "zh", "tw"]                   ## 네모난 글자로 띄어 쓰지 않고 적는 말
const AFTER := ["es", "fr", "it", "pt", "pl", "ru"]      ## 꾸미는 말이 이름 뒤에 오는 말
const COMMA := ["es", "fr", "de", "it", "pt", "pl", "ru"]      ## 소수점을 쉼표로 찍고 천 단위는 띄어 쓰는 말

## 문장 속에서 관사를 붙여 부르는 이름. 문장은 이 이름이 그대로 들어가도 맞게 옮겨 둔다("Destino: %s").
const NAMED := {
	"en": {"Moon": "the Moon", "Sun": "the Sun", "Star with no name": "a star with no name", "The Prime Architect": "The Prime Architect"},
	"es": {"Luna": "la Luna", "Sol": "el Sol", "Tierra": "la Tierra"},
	"fr": {"Lune": "la Lune", "Soleil": "le Soleil", "Terre": "la Terre"},
	"it": {"Luna": "la Luna", "Sole": "il Sole", "Terra": "la Terra"},
	"pt": {"Lua": "a Lua", "Sol": "o Sol", "Terra": "a Terra"},
}
## 큰 수를 끊는 말. 동아시아 말은 네 자리씩, 유럽 말은 세 자리씩 끊는다.
const COUNTS := {
	"ko": [[1.0e12, "%s조"], [1.0e8, "%s억"], [1.0e4, "%s만"]],
	"ja": [[1.0e12, "%s兆"], [1.0e8, "%s億"], [1.0e4, "%s万"]],
	"zh": [[1.0e12, "%s万亿"], [1.0e8, "%s亿"], [1.0e4, "%s万"]],
	"tw": [[1.0e12, "%s兆"], [1.0e8, "%s億"], [1.0e4, "%s萬"]],
	"en": [[1.0e12, "%s trillion", ""], [1.0e9, "%s billion", ""], [1.0e6, "%s million", ""]],
	"es": [[1.0e12, "%s billones", "%s billón"], [1.0e9, "%s mil millones", ""], [1.0e6, "%s millones", "%s millón"]],
	"fr": [[1.0e12, "%s mille milliards", ""], [1.0e9, "%s milliards", "%s milliard"], [1.0e6, "%s millions", "%s million"]],
	"de": [[1.0e12, "%s Billionen", "%s Billion"], [1.0e9, "%s Milliarden", "%s Milliarde"], [1.0e6, "%s Millionen", "%s Million"]],
	"it": [[1.0e12, "%s bilioni", "%s bilione"], [1.0e9, "%s miliardi", "%s miliardo"], [1.0e6, "%s milioni", "%s milione"]],
	"pt": [[1.0e12, "%s trilhões", "%s trilhão"], [1.0e9, "%s bilhões", "%s bilhão"], [1.0e6, "%s milhões", "%s milhão"]],
	"pl": [[1.0e12, "%s bilionów"], [1.0e9, "%s miliardów"], [1.0e6, "%s milionów"]],
	"ru": [[1.0e12, "%s триллионов"], [1.0e9, "%s миллиардов"], [1.0e6, "%s миллионов"]],
}
## 폴란드말과 러시아말은 수에 따라 뒤에 오는 이름의 꼴이 넷으로 바뀐다: 1 год, 2 года, 5 лет, 1,5 года.
## 옮긴 글에는 늘 다섯일 때의 꼴로 적어 두고("%d лет"), 화면에 내보낼 때 수를 보고 고친다. [다섯, 하나, 둘, 반]
const FORMS := {
	"pl": [["bilionów", "bilion", "biliony", "biliona"], ["miliardów", "miliard", "miliardy", "miliarda"], ["milionów", "milion", "miliony", "miliona"],
		["lat", "rok", "lata", "roku"], ["lat świetlnych", "rok świetlny", "lata świetlne", "roku świetlnego"], ["dni", "dzień", "dni", "dnia"], ["godzin", "godzina", "godziny", "godziny"],
		["minut", "minuta", "minuty", "minuty"], ["sekund", "sekunda", "sekundy", "sekundy"], ["razy", "raz", "razy", "raza"], ["miesięcy", "miesiąc", "miesiące", "miesiąca"],
		["tygodni", "tydzień", "tygodnie", "tygodnia"], ["wieków", "wiek", "wieki", "wieku"], ["planet", "planeta", "planety", "planety"], ["gwiazd", "gwiazda", "gwiazdy", "gwiazdy"],
		["gwiazdek", "gwiazdka", "gwiazdki", "gwiazdki"], ["listów", "list", "listy", "listu"], ["znaczków", "znaczek", "znaczki", "znaczka"], ["słów", "słowo", "słowa", "słowa"],
		["punktów", "punkt", "punkty", "punktu"], ["metrów", "metr", "metry", "metra"], ["kilometrów", "kilometr", "kilometry", "kilometra"],
		["centymetrów", "centymetr", "centymetry", "centymetra"], ["kilogramów", "kilogram", "kilogramy", "kilograma"], ["stopni", "stopień", "stopnie", "stopnia"], ["gier", "gra", "gry", "gry"],
		["sąsiadów", "sąsiad", "sąsiedzi", "sąsiada"], ["flag", "flaga", "flagi", "flagi"], ["kroków", "krok", "kroki", "kroku"], ["okrążeń", "okrążenie", "okrążenia", "okrążenia"],
		["obrotów", "obrót", "obroty", "obrotu"], ["miejsc", "miejsce", "miejsca", "miejsca"], ["kropek", "kropka", "kropki", "kropki"], ["pierścieni", "pierścień", "pierścienie", "pierścienia"],
		["księżyców", "księżyc", "księżyce", "księżyca"], ["ruchów", "ruch", "ruchy", "ruchu"], ["prób", "próba", "próby", "próby"], ["dzwonków", "dzwonek", "dzwonki", "dzwonka"],
		["części", "część", "części", "części"], ["kamieni", "kamień", "kamienie", "kamienia"], ["uderzeń", "uderzenie", "uderzenia", "uderzenia"], ["Słońc", "Słońce", "Słońca", "Słońca"], ["średnic", "średnica", "średnice", "średnicy"]],
	"ru": [["триллионов", "триллион", "триллиона", "триллиона"], ["миллиардов", "миллиард", "миллиарда", "миллиарда"], ["миллионов", "миллион", "миллиона", "миллиона"],
		["лет", "год", "года", "года"], ["световых лет", "световой год", "световых года", "светового года"], ["дней", "день", "дня", "дня"], ["часов", "час", "часа", "часа"],
		["минут", "минута", "минуты", "минуты"], ["секунд", "секунда", "секунды", "секунды"], ["раз", "раз", "раза", "раза"], ["месяцев", "месяц", "месяца", "месяца"],
		["недель", "неделя", "недели", "недели"], ["веков", "век", "века", "века"], ["планет", "планета", "планеты", "планеты"], ["звёзд", "звезда", "звезды", "звезды"],
		["писем", "письмо", "письма", "письма"], ["марок", "марка", "марки", "марки"], ["слов", "слово", "слова", "слова"], ["очков", "очко", "очка", "очка"], ["метров", "метр", "метра", "метра"],
		["километров", "километр", "километра", "километра"], ["сантиметров", "сантиметр", "сантиметра", "сантиметра"], ["килограммов", "килограмм", "килограмма", "килограмма"],
		["градусов", "градус", "градуса", "градуса"], ["процентов", "процент", "процента", "процента"], ["игр", "игра", "игры", "игры"], ["соседей", "сосед", "соседа", "соседа"],
		["друзей", "друг", "друга", "друга"], ["флажков", "флажок", "флажка", "флажка"], ["шагов", "шаг", "шага", "шага"], ["кругов", "круг", "круга", "круга"],
		["оборотов", "оборот", "оборота", "оборота"], ["мест", "место", "места", "места"], ["точек", "точка", "точки", "точки"], ["колец", "кольцо", "кольца", "кольца"],
		["спутников", "спутник", "спутника", "спутника"], ["ходов", "ход", "хода", "хода"], ["попыток", "попытка", "попытки", "попытки"],
		["колокольчиков", "колокольчик", "колокольчика", "колокольчика"], ["деталей", "деталь", "детали", "детали"], ["камней", "камень", "камня", "камня"], ["ударов", "удар", "удара", "удара"],
		["сфер", "сфера", "сферы", "сферы"], ["диаметров", "диаметр", "диаметра", "диаметра"]],
}
## 뒤의 이름을 '~의' 꼴로 바꾸는 말("около 2 лет")과, 하나일 때 '~를' 꼴로 바꾸는 말("через 1 минуту")
const OF := {"pl": ["około", "do", "od", "z", "ze", "bez", "ok.", "niecałych", "mniej", "poniżej", "powyżej"], "ru": ["около", "до", "от", "из", "с", "без", "больше", "более", "меньше", "менее", "свыше", "порядка"]}
const AT := {"pl": ["za", "na", "przez", "w", "co", "o"], "ru": ["через", "за", "на", "в", "каждые", "спустя"]}
const BOTH := {"ko": "%s %s", "en": "%s and %s", "ja": "%sと%s", "zh": "%s和%s", "tw": "%s和%s", "es": "%s y %s", "fr": "%s et %s", "de": "%s und %s", "it": "%s e %s", "pt": "%s e %s", "pl": "%s i %s", "ru": "%s и %s"}

static var tongue := "ko"
static var swaps: Dictionary = {}         ## 손가락으로 노는 기기에서 바꾸어 보여 줄 문장(src/content/finger_words.gd). 컴퓨터에서는 비어 있다
static var _capped := RegEx.create_from_string("\\s*[(（](?:Esc|Space|[A-Z←→])[)）]$")
static var missed: Dictionary = {}        ## 옮긴 글이 없어 우리말 그대로 나간 것(검사할 때 본다)
static var _book: Dictionary = {}
static var _back: Dictionary = {}         ## 옮긴 글 → 우리말 원문(쓸 때 한 번 만든다)
static var _decimal := RegEx.create_from_string("(\\d)\\.(\\d)")
static var _linked := RegEx.create_from_string("(mill(?:ón|ones|ions?)|milliards?|(?:mi|bi|tri)lh(?:ão|ões)|bill(?:ón|ones)) (?=\\p{L})(?!d'|(?:de|y|et|e|en|em|a|à|por|pour|para) )")
## 이름 앞의 관사가 바로 앞의 짧은 말과 붙는 자리: "de el Sol" → "del Sol", "em a Lua" → "na Lua", "de Io" → "d'Io"
static var _joins := {
	"es": [[RegEx.create_from_string("\\b([Dd])e el (?=Sol\\b)"), "$1el "], [RegEx.create_from_string("\\ba el (?=Sol\\b)"), "al "]],
	"fr": [[RegEx.create_from_string("\\bde le (?=Soleil\\b)"), "du "], [RegEx.create_from_string("\\bDe le (?=Soleil\\b)"), "Du "], [RegEx.create_from_string("(?<!\\p{L})à le (?=Soleil\\b)"), "au "],
			[RegEx.create_from_string("\\b([Dd])e (?=[AEIOUÀÉÈÊÎÔÛ]\\p{L})"), "$1'"]],
	"pt": [[RegEx.create_from_string("\\b([Dd])e ([ao]) (?=(?:Lua|Terra|Sol)\\b)"), "$1$2 "], [RegEx.create_from_string("\\bem ([ao]) (?=(?:Lua|Terra|Sol)\\b)"), "n$1 "],
			[RegEx.create_from_string("\\bpor ([ao]) (?=(?:Lua|Terra|Sol)\\b)"), "pel$1 "]],
	"it": [[RegEx.create_from_string("\\b([Dd])i il (?=Sole\\b)"), "$1el "], [RegEx.create_from_string("\\b([Dd])i la (?=(?:Luna|Terra)\\b)"), "$1ella "],
			[RegEx.create_from_string("\\b([AaDd]a?|[Ss]u) il (?=Sole\\b)"), "$1l "], [RegEx.create_from_string("\\b([AaDd]a?|[Ss]u) la (?=(?:Luna|Terra)\\b)"), "$1lla "],
			[RegEx.create_from_string("\\bin il (?=Sole\\b)"), "nel "], [RegEx.create_from_string("\\bin la (?=(?:Luna|Terra)\\b)"), "nella "]],
}
static var _di := RegEx.create_from_string("(milion[ei]|miliard[oi]|bilion[ei]) (?=\\p{L})(?!(?:di|e|in|a|da|per|o) )")
static var _counted: RegEx                ## "3 лет" 처럼 수 바로 뒤에 이름이 오는 자리. 고른 말의 FORMS 로 한 번 만든다
static var _forms: Dictionary = {}
static var _elided := RegEx.create_from_string("(millions?|milliards?) de (?=[aàâeéèêiîoôuhAEÉIOUH])")


## 쓸 말을 고른다. 모르는 말이면 우리말로 둔다.
static func use(wanted: String) -> void:
	tongue = wanted if wanted in TONGUES else "ko"
	_book = {}
	_back = {}
	_forms = {}
	for row: Array in FORMS.get(tongue, []):
		_forms[row[0]] = row
	if not _forms.is_empty():
		var nouns: Array = _forms.keys()
		nouns.sort_custom(func(a: String, b: String) -> bool: return a.length() > b.length())
		_counted = RegEx.create_from_string("(?<![\\d,.])(\\d{1,3}(?:\\x{a0}\\d{3})+|\\d+)(,\\d+)?([ \\x{a0}])(%s)(?!\\p{L})" % "|".join(PackedStringArray(nouns)))
	if tongue == "ko":
		return
	var file := FileAccess.open(FOLDER + tongue + ".json", FileAccess.READ)
	var parsed: Variant = JSON.parse_string(file.get_as_text()) if file != null else null
	if parsed is Dictionary:
		_book = parsed
	else:
		push_error("다른 말로 옮긴 글을 읽지 못했습니다: %s" % tongue)
		tongue = "ko"


static func t(words: String) -> String:
	if not swaps.is_empty():
		return _capped.sub(_look(swaps.get(words, words)), "")      # "닫기 (Esc)" 에 붙은 글쇠 이름도 뗀다
	return _look(words)


static func _look(words: String) -> String:
	if tongue == "ko" or words.is_empty():
		return words
	if not _book.has(words):
		if missed.size() < 4000:
			missed[words] = true
		return words
	return _book[words]


## 화면에 나온 글의 우리말 원문. 값이 들어간 문장처럼 찾을 수 없으면 받은 글을 그대로 돌려준다.
static func source(words: String) -> String:
	if tongue == "ko":
		return words
	if _back.is_empty():
		for key: String in _book:
			if not _back.has(_book[key]):
				_back[_book[key]] = key
	return _back.get(words, words)


## 문장 속에 넣을 이름. 영어로는 달과 해 앞에 the 를 붙이고(Fly to the Moon), 이름 앞의 The 는 작게 쓴다
static func named(name: String) -> String:
	if tongue == "en" and name.begins_with("The ") and not NAMED["en"].has(name):
		return "the " + name.substr(4)
	return NAMED.get(tongue, {}).get(name, name)


## 값을 넣은 문장을 그 말의 맞춤법에 맞춘다: 1.5 → 1,5, "2 millones años" → "2 millones de años"
static func fit(words: String) -> String:
	if tongue not in COMMA:
		return words
	var out := _decimal.sub(words, "$1,$2", true)
	if tongue == "it":
		return _di.sub(out, "$1 di ", true)
	if tongue not in ["es", "fr", "pt"]:
		return counted(out)
	return _elided.sub(_linked.sub(out, "$1 de ", true), "$1 d'", true)


## 수 뒤에 오는 이름의 꼴을 수에 맞춘다: "3 лет" → "3 года", "1,5 lat" → "1,5 roku". 이미 맞는 글은 그대로 둔다.
static func counted(words: String) -> String:
	if _forms.is_empty():
		return words
	var out := ""
	var from := 0
	for found: RegExMatch in _counted.search_all(words):
		var form := _form(found.get_string(1).replace("\u00a0", ""), not found.get_string(2).is_empty())
		var before := words.substr(0, found.get_start()).strip_edges().get_slice(" ", words.substr(0, found.get_start()).strip_edges().get_slice_count(" ") - 1).to_lower()
		if before in OF[tongue]:
			form = 3 if form in [1, 3] else 0
		var noun: String = _forms[found.get_string(4)][form]
		if form == 1 and before in AT[tongue] and noun.right(1) in ["a", "а"]:
			noun = noun.left(-1) + ("ę" if tongue == "pl" else "у")
		out += words.substr(from, found.get_start(4) - from) + noun
		from = found.get_end(4)
	return out + words.substr(from)


## 0 다섯(많은 것), 1 하나, 2 둘에서 넷, 3 소수
static func _form(whole: String, broken: bool) -> int:
	if broken:
		return 3
	var last := int(whole.right(1))
	if whole.length() > 1 and whole[whole.length() - 2] == "1":
		return 0
	if last == 1:
		return 1 if tongue == "ru" or whole == "1" else 0
	return 2 if last >= 2 and last <= 4 else 0


## 꾸미는 말과 이름을 붙인다: "해가 둘 뜨는 용암 바닷가", "Costa de Lava de los dos soles", "Zwei-Sonnen-Lavaküste"
static func placed(mark: String, name: String) -> String:
	mark = counted(mark)
	if tongue in AFTER:
		return name + " " + mark
	return mark + ("" if tongue in SQUARE or mark.ends_with("-") else " ") + name


## 미터로 잰 길이. 러시아말만 키릴 글자로 적는다: "3,5 м"
static func metres(value: String) -> String:
	return fit(value) + (" м" if tongue == "ru" else " m")


static func kilometres(value: String) -> String:
	return fit(value + " km").trim_suffix(" km") + (" км" if tongue == "ru" else " km")


## 여럿을 늘어놓는다: "얼음, 철", "氷、鉄"
static func listed(parts: Variant) -> String:
	return ("、" if tongue in SQUARE else ", ").join(PackedStringArray(parts))


## 이어 붙인 자리를 다듬는다. 일본말과 중국말은 문장을 띄어 쓰지 않고, 라틴 말들은 이름의 관사를 앞말과 합친다.
static func tight(words: String) -> String:
	if tongue in SQUARE:
		return words.replace("。 ", "。").replace("！ ", "！").replace("？ ", "？")
	for join: Array in _joins.get(tongue, []):
		words = join[0].sub(words, join[1], true)
	return counted(words)


## 두 문장을 마침표로 잇는다. 일본말과 중국말은 마침표 모양이 다르고 빈칸을 두지 않는다.
static func after(first: String, second: String) -> String:
	return ("%s。%s" if tongue in SQUARE else "%s. %s") % [first, second]


## 두 가지를 잇는다: "얼음과 돌", "ice and stone". 우리말은 앞 낱말에 조사가 이미 붙어 있다.
static func both(first: String, second: String) -> String:
	return BOTH[tongue] % [first, second]


## 표나 자료에 든 글을 모두 바꾼 사본. 우리말이면 그대로 돌려준다.
static func over(value: Variant) -> Variant:
	if tongue == "ko" and swaps.is_empty():
		return value.duplicate(true) if value is Dictionary or value is Array else value
	if value is String:
		var words := str(swaps.get(value, value))
		return str(_book.get(words, words))
	if value is Array:
		return (value as Array).map(over)
	if value is Dictionary:
		var out := {}
		for key: Variant in value:
			out[key] = over(value[key])
		return out
	return value


## 종이에 바로 그리는 글도 옮긴 것인지 본다(개발판에서만). 남은 우리말은 missed 에 적힌다.
static func drawn(words: String) -> void:
	if tongue == "ko" or not OS.is_debug_build():
		return
	for index: int in range(words.length()):
		var code := words.unicode_at(index)
		if code >= 0xAC00 and code < 0xD7A4:
			missed[words] = true
			return


## 지어낸 별나라 말의 소리. 다른 말로 볼 때는 로마자로, 일본말로는 가타카나로, 러시아말로는 키릴 글자로 적는다: "타닥" → "Tadak", "タダク", "Тадак"
static func sound(words: String) -> String:
	if tongue == "ko":
		return words
	if tongue == "ja":
		return _kana(words)
	if tongue == "ru":
		return _spell(words, ["г", "кк", "н", "д", "тт", "р", "м", "б", "пп", "с", "сс", "", "дж", "ч", "ч", "к", "т", "п", "х"],
				["а", "э", "я", "е", "о", "е", "ё", "е", "о", "ва", "вэ", "вэ", "ё", "у", "во", "вэ", "ви", "ю", "ы", "ый", "и"],
				["", "к", "к", "к", "н", "н", "н", "т", "ль", "к", "м", "ль", "ль", "ль", "п", "ль", "м", "п", "п", "т", "т", "н", "т", "т", "к", "т", "п", "т"])
	const FIRST := ["g", "kk", "n", "d", "tt", "r", "m", "b", "pp", "s", "ss", "", "j", "jj", "ch", "k", "t", "p", "h"]
	const MIDDLE := ["a", "ae", "ya", "yae", "eo", "e", "yeo", "ye", "o", "wa", "wae", "oe", "yo", "u", "wo", "we", "wi", "yu", "eu", "ui", "i"]
	const LAST := ["", "k", "k", "k", "n", "n", "n", "t", "l", "k", "m", "l", "l", "l", "p", "l", "m", "p", "p", "t", "t", "ng", "t", "t", "k", "t", "p", "t"]
	return _spell(words, FIRST, MIDDLE, LAST)


static func _spell(words: String, first: Array, middle: Array, last: Array) -> String:
	var out := ""
	for index: int in range(words.length()):
		var code := words.unicode_at(index) - 0xAC00
		if code < 0 or code >= 11172:
			out += words[index]
		else:
			out += first[code / 588] + middle[(code % 588) / 28] + last[code % 28]
	return out.left(1).to_upper() + out.substr(1)


static func _kana(words: String) -> String:
	const ROWS := ["ガギグゲゴ", "カキクケコ", "ナニヌネノ", "ダ", "タ", "ラリルレロ", "マミムメモ", "バビブベボ", "パピプペポ", "サ", "サ", "アイウエオ", "ジャ", "チャ", "チャ", "カキクケコ", "タ", "パピプペポ", "ハヒフヘホ"]
	# 고르지 않은 줄은 가, 기, 구, 게, 고 자리를 하나씩 적는다
	const ODD := {"ダ": ["ダ", "ディ", "ドゥ", "デ", "ド"], "タ": ["タ", "ティ", "トゥ", "テ", "ト"], "サ": ["サ", "シ", "ス", "セ", "ソ"],
			"ジャ": ["ジャ", "ジ", "ジュ", "ジェ", "ジョ"], "チャ": ["チャ", "チ", "チュ", "チェ", "チョ"]}
	# 모음마다 [어느 자리, 뒤에 붙는 작은 글자]
	const VOWELS := [[0, ""], [3, ""], [1, "ャ"], [3, ""], [4, ""], [3, ""], [1, "ョ"], [3, ""], [4, ""], [2, "ァ"], [2, "ェ"], [2, "ェ"], [1, "ョ"], [2, ""], [2, "ォ"], [2, "ェ"], [2, "ィ"], [1, "ュ"], [2, ""], [2, "ィ"], [1, ""]]
	const ALONE := {"イャ": "ヤ", "イョ": "ヨ", "イュ": "ユ", "ウァ": "ワ", "ジャ": "ジャ", "ジョ": "ジョ"}
	const LAST := ["", "ク", "ク", "ク", "ン", "ン", "ン", "ッ", "ル", "ク", "ム", "ル", "ル", "ル", "プ", "ル", "ム", "プ", "プ", "ッ", "ッ", "ン", "ッ", "ッ", "ク", "ッ", "プ", "ッ"]
	var out := ""
	for index: int in range(words.length()):
		var code := words.unicode_at(index) - 0xAC00
		if code < 0 or code >= 11172:
			out += words[index]
			continue
		var row: String = ROWS[code / 588]
		var vowel: Array = VOWELS[(code % 588) / 28]
		var piece: String = (ODD[row][vowel[0]] if ODD.has(row) else row[vowel[0]]) + vowel[1]
		out += str(ALONE.get(piece, piece)) + LAST[code % 28]
	return out


## 큰 수를 짧게. 1.23e8 → "123 million", "1.2億"
static func large(value: float) -> String:
	for unit: Array in COUNTS[tongue]:
		if absf(value) >= unit[0] * 0.9995:
			var count: float = value / unit[0]
			var shown := number(count) if absf(count) >= 99.95 else _comma(str(snappedf(count, 0.1)).trim_suffix(".0"))
			# 프랑스말과 포르투갈말은 2보다 작으면, 스페인말과 독일말, 이탈리아말은 딱 1일 때만 하나로 센다
			var single: bool = unit.size() > 2 and not str(unit[2]).is_empty() and (absf(count) < 1.95 if tongue in ["fr", "pt"] else shown == "1")
			return counted((unit[2] if single else unit[1]) % shown)
	return number(value)


static func _comma(shown: String) -> String:
	return shown.replace(".", ",") if tongue in COMMA else shown


## 1234 → "1,234", 유럽 말로는 "1 234"(줄이 바뀌지 않는 빈칸)
static func number(value: float) -> String:
	var whole := str(int(round(absf(value))))
	var gap := "\u00a0" if tongue in COMMA else ","
	var out := ""
	while whole.length() > 3:
		out = gap + whole.right(3) + out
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
	return _comma("%.1f" % near if step == 0.1 or is_equal_approx(near, snappedf(near, 0.1)) else "%.2f" % near)
