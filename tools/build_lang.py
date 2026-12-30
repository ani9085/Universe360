"""다른 말로 옮긴 글을 모으고 검사한다. 우리말이 원문이고, data/lang/<말>.json 은 {우리말: 옮긴 글} 이다.

python tools/build_lang.py en                 옮기지 않은 글이 몇 개인지, 틀린 자리가 있는지 알려 준다(있으면 1 로 끝난다)
python tools/build_lang.py all                모든 말을 검사한다
python tools/build_lang.py en todo <폴더>     옮기지 않은 글을 묶음마다 파일로 적는다(#번호 [나온 자리] 다음 줄부터 원문). 영어가 아니면 "= " 다음에 영어도 적는다
python tools/build_lang.py en add <파일> …    "#번호" 와 옮긴 글을 적은 파일을 <폴더>/index.json 의 번호로 찾아 합친다
"""
import collections
import glob
import io
import json
import os
import re
import subprocess
import sys

sys.stdout.reconfigure(encoding="utf-8")
sys.path.insert(0, os.path.dirname(__file__))
KOREAN = re.compile("[가-힣ㄱ-ㅎㅏ-ㅣ]")
FORMAT = re.compile(r"%(?:%|[-+ 0]*\d*(?:\.\d+)?[sdfc*])")
SKIP_KEYS = {"license_note", "notes", "sources", "frame", "epoch"}
SKIP_FILES = {"src/content/alien.gd", "src/core/korean.gd", "src/core/json_util.gd", "scenes/common/clay.gd", "src/core/say.gd"}
SKIP_LINES = ("const DAYS :=", "const COUNTS :=", "const COUNT_OF :=", "const ORDER :=", "const NOTES", "const HIGH", "const CHANT", "push_error(", "push_warning(", "print(", "printerr(", "errors.append(", "problems.append(")
# 옮기지 않아도 되는 글: 조사, 우리말 셈말, 계이름, 말투를 가리는 말끝
NOT_SHOWN = {"조", "억", "만", "이", "가", "성", "요", "니다", "%s자리", "이라고", "라고", "'%s'예요", "'%s'라고"}


def spans(text):
    i, n = 0, len(text)
    while i < n:
        c = text[i]
        if c == "#":
            j = text.find("\n", i)
            i = n if j < 0 else j
        elif c == '"':
            j = i + 1
            while text[j] != '"':
                j += 2 if text[j] == "\\" else 1
            yield i, text[i + 1:j]
            i = j + 1
        else:
            i += 1


def unescape(words):
    return words.replace("\\n", "\n").replace('\\"', '"').replace("\\t", "\t").replace("\\\\", "\\")


def collect():
    """{원문: (묶음, 나온 자리)}  나온 차례대로"""
    out = collections.OrderedDict()

    def keep(words, group, where):
        if KOREAN.search(words) and words not in out:
            out[words] = (group, where)

    def walk(value, group, where):
        if isinstance(value, str):
            keep(value, group, where)
        elif isinstance(value, list):
            for index, item in enumerate(value):
                walk(item, group, "%s[%d]" % (where, index))
        elif isinstance(value, dict):
            for key, item in value.items():
                if key not in SKIP_KEYS and not (key == "note" and (where.count(".") < 1 or group == "balance")):
                    walk(item, group, "%s.%s" % (where, key))

    for path in ["data/heroes.json", "data/worlds/worlds.json", "data/letters/letters.json", "data/post/deliveries.json", "data/post/lost.json", "data/worlds/stargazing.json",
                 "data/worlds/skies.json", "data/worlds/exoplanets.json", "data/cosmos/sights.json", "data/cosmos/cosmos.json", "data/balance/balance.json"]:
        walk(json.load(io.open(path, encoding="utf-8")), os.path.basename(path)[:-5], "")
    for name in ["cards", "treasures", "land"]:
        told = json.load(io.open("data/worlds/%s.json" % name, encoding="utf-8"))
        walk({key: item for key, item in told.items() if key != "note"}, name, "")
    for key, tongue in json.load(io.open("data/worlds/tongues.json", encoding="utf-8"))["tongues"].items():
        for part in ("name", "about", "earth"):      # 나머지는 소리라서 옮기지 않는다
            keep(tongue[part], "tongues", "%s.%s" % (key, part))
    easy = io.open("src/content/alien.gd", encoding="utf-8").read().split("const EASY: Array = [", 1)[1].split("\n]", 1)[0]
    for means in re.findall(r'\["([^"]+)"', easy):
        keep(means, "tongues", "alien.gd EASY 쉬운 낱말의 뜻")
    keep("나는", "tongues", "alien.gd 낱말 '나'의 뜻(영어라면 I). '나'는 화면에서 노는 이를 가리킬 때 쓴다")
    for body in json.load(io.open("data/catalog/bodies.json", encoding="utf-8"))["bodies"]:
        keep(body["name_ko"], "bodies", body["name_en"])
        keep(body["name"], "bodies", body["name_en"])
    files = sorted(glob.glob("src/**/*.gd", recursive=True) + glob.glob("scenes/**/*.gd", recursive=True))
    for path in files:
        path = path.replace("\\", "/")
        if "/dev/" in path or path in SKIP_FILES:
            continue
        text = io.open(path, encoding="utf-8").read()
        lines = text.split("\n")
        group = "games" if "/games/" in path else ("exo" if "exo_" in path else "ui")
        for at, words in spans(text):
            number = text.count("\n", 0, at)
            line = lines[number].strip()
            if any(call in line for call in SKIP_LINES) or words in NOT_SHOWN:
                continue
            name = re.match(r"(?:static )?func (\w+)", next((lines[k] for k in range(number, -1, -1) if re.match(r"(static )?func ", lines[k])), ""))
            keep(unescape(words), group, "%s:%d %s | %s" % (path.split("/")[-1], number + 1, name.group(1) if name else "", line[:210]))
    return out


def sure(english):
    """이름처럼 규칙으로 옮길 수 있는 것"""
    for body in json.load(io.open("data/catalog/bodies.json", encoding="utf-8"))["bodies"]:
        english.setdefault(body["name_ko"], body["name_en"])
        english.setdefault(body["name"], body["name_en"])


LATIN = {"es", "fr", "de", "pt", "it", "pl"}
# 유럽 말에서 값 앞에 오면 뒤에 오는 이름의 관사와 붙어 버리거나 이름의 꼴을 바꾸는 말: "de el Sol" → "del Sol"
CLASH = {"es": r"\b(?:de|a) %s", "fr": r"\b(?:de|à) %s|d'%s|l'%s", "pt": r"\b(?:de|a|em|por) %s", "de": r"\b(?:zu|von|bei|mit|nach|aus) %s",
         "it": r"\b(?:di|a|da|in|su) %s|\b(?:l|dell|all|nell|dall|sull|d)'%s",
         # 이름의 꼴이 자리마다 바뀌는 말에서는 전치사 바로 뒤에 이름을 두지 못한다: "на Луна" → "Куда: %s"
         "pl": r"\b(?:do|na|w|we|z|ze|od|dla|o|po|przez|przy|ku|nad|pod|przed|za|u|bez|między|obok|koło|około) %s",
         "ru": r"\b(?:в|во|на|к|ко|из|с|со|у|о|об|от|до|для|за|по|под|над|при|про|через|без|между|около|возле|перед) %s"}
# 값이 이름이 아니라 수나 횟수라서 괜찮은 문장은 원문에 이런 글이 있다
COUNTED = re.compile(r"%s ?(?:광년|년|배|도|개|일|시간|km|kg|킬로|퍼센트|곳|번|까지 커지|걸려|뒤에 닿|떨어져)|해가 %s인|%s 형제가|한 해가 %s인|행성이 %s이야|%s 형제|우리는 %s마다|조금 더 %s|가장 가까운 %s까지는|%d|%\.\d?f")


# 별 이름이 Say.named 를 거쳐 들어가고 화면에 나오기 전에 Say.tight 가 관사를 합쳐 주는 문장은 전치사를 앞에 두어도 된다
JOINED = re.compile(r"^(?:%s 곁|%s 기지|%s의 달|%s의 밤하늘|%s에서 %s|%s에 내리기|%s (?:도착했어요|안쪽에서 %s 행성|뒤를 스쳐|스쳐 지나가며)|%s에서(?:만 짐| 이륙)|%d초 뒤에 %s 도착|다음 편지는 %s에 사는|지금은 %s 가는)")

# 별이 아니라 집배원 이름이나 걸린 시간이 들어가는 문장. 집배원 이름에는 관사가 붙지 않는다
PERSON = {"%s 겨루기", "%s 기다려요", "%s 연 방", "이번에는 %s 차례!", "%s %s 만에 깃발에 닿았어요."}
# 이름이 아니라 '몇 배'나 별의 빛깔이 들어가는 문장, 수가 아니라 '셋째'나 별의 빛깔이 들어가는 문장
NOT_NAME = {"%s 태양 %s만큼 무거워요. 검은 부분은 %s예요.", "%s 별 곁의"}
NOT_COUNT = re.compile("%s 별(?:이|빛| 곁)|%s 안쪽에서 %s 행성")


TIGHT = {"es", "fr", "pt", "de", "it"}      # Say.tight 가 관사를 합쳐 주거나, 이름의 꼴이 바뀌지 않는 말
MIXED = re.compile("[А-Яа-яЁё][A-Za-z]|[A-Za-z][А-Яа-яЁё]")
# 수 바로 뒤의 이름은 '다섯일 때의 꼴'로 적는다. Say.counted 가 수를 보고 고친다. 아래는 그 꼴이 아닌 것들
ONE_OR_TWO = {"ru": re.compile(r"%(?:d|s|\.\df) (?:год|года|день|дня|час|часа|минута|минуту|минуты|секунда|секунду|секунды|раза|планета|планеты|звезда|звезды|письмо|письма|балл|балла|очко|очка|метра|километра|градуса|процента|световой|световых года)\b"),
              "pl": re.compile(r"%(?:d|s|\.\df) (?:rok|roku|lata|dzień|dni[ea]|godzin[aęy]|minut[aęy]|sekund[aęy]|raz|planet[aęy]|gwiazd[aęy]|list|listy|punkty|metry|kilometry|stopnie|procenty)\b")}


def faults(source, target, where, tongue, english):
    out = []
    if tongue in CLASH and re.search(CLASH[tongue], target, re.I if tongue in ("pl", "ru", "it") else 0) and not COUNTED.search(source) and not (JOINED.search(source) and tongue in TIGHT) and not (source in PERSON and tongue not in ("pl", "ru")) and source not in NOT_NAME:
        out.append("이름 앞의 전치사")
    if tongue in LATIN and target == english and len(re.findall("[a-z]{3,}", target)) > 3:
        out.append("영어 그대로")
    if tongue in ("ja", "zh", "tw", "ru") and re.search("[a-z]{3,} [a-z]{3,} [a-z]{3,}", target.replace("gung hwa", "")):
        out.append("영어가 남음")
    if tongue in ("ja", "zh", "tw") and re.search(r"(?<=[\u3040-\u30ff\u4e00-\u9fff])[,.!?](?=[\u3040-\u30ff\u4e00-\u9fff]|$)", target):
        out.append("반각 부호")
    if tongue in ("zh", "tw") and re.search("[\u3040-\u30ff]", target):
        out.append("가나가 섞임")
    if tongue == "tw" and re.search("[“”]", target):
        out.append("번체의 따옴표는 「」")
    if tongue == "ru" and MIXED.search(target):
        out.append("키릴 글자와 로마자가 한 낱말에 섞임")
    if tongue in ONE_OR_TWO and ONE_OR_TWO[tongue].search(target) and not NOT_COUNT.search(source):
        out.append("수 뒤의 이름이 다섯일 때의 꼴이 아님")
    if FORMAT.findall(source) != FORMAT.findall(target):
        out.append("값 자리가 다름 %s → %s" % (FORMAT.findall(source), FORMAT.findall(target)))
    if KOREAN.search(target):
        out.append("우리말이 남음")
    if source.count("\n") and abs(source.count("\n") - target.count("\n")) > 1:
        out.append("줄 수가 다름 %d → %d" % (source.count("\n"), target.count("\n")))
    if target != target.strip(" ") and source == source.strip(" "):
        out.append("앞뒤 빈칸")
    if "—" in target or "–" in target:
        out.append("긴 줄표")
    if re.search("[‘’…]" if tongue in ("zh", "tw") else "[‘’“”…]", target) and not re.search("[‘’“”…]", source):
        out.append("둥근 따옴표나 줄임표")
    return out


def main():
    if sys.argv[1] == "all":
        wrong = [os.path.basename(path)[:-5] for path in sorted(glob.glob("data/lang/*.json"))
                 if subprocess.call([sys.executable, __file__, os.path.basename(path)[:-5]])]
        sys.exit(1 if wrong else 0)
    tongue = sys.argv[1]
    english = json.load(io.open("data/lang/en.json", encoding="utf-8"))
    path = "data/lang/%s.json" % tongue
    book = json.load(io.open(path, encoding="utf-8")) if os.path.exists(path) else {}
    texts = collect()
    if tongue == "en":
        sure(book)
    if len(sys.argv) > 3 and sys.argv[2] == "add":
        folder = os.path.dirname(sys.argv[3])
        index = json.load(io.open(folder + "/index.json", encoding="utf-8"))
        old = [words for words in index.values() if words in book]
        if old:
            sys.exit("%s/index.json 은 예전 번호표예요(이미 옮긴 글이 %d개). 번역 파일을 todo 로 만든 폴더에 두고 다시 해 주세요." % (folder, len(old)))
        for name in sys.argv[3:]:
            now = None
            made = {}
            for line in io.open(name, encoding="utf-8").read().replace("\r", "").split("\n"):
                m = re.fullmatch(r"#(\d+)\s*(\[.*\])?\s*", line)
                if m:
                    now = m.group(1)
                    made[now] = []
                elif now is not None:
                    made[now].append(line)
            for number, lines in made.items():
                while lines and lines[-1] == "":
                    lines.pop()
                book[index[number]] = "\n".join(lines).replace("<EMPTY>", "")
            print(name, len(made))
    working = len(sys.argv) > 2
    ordered = collections.OrderedDict((words, book[words]) for words in texts if words in book)
    gone = [words for words in book if words not in texts]
    if working:
        io.open(path, "w", encoding="utf-8", newline="\n").write(json.dumps(ordered, ensure_ascii=False, indent=0) + "\n")
    missing = [words for words in texts if words not in book]
    if len(sys.argv) > 3 and sys.argv[2] == "todo":
        folder = sys.argv[3]
        os.makedirs(folder, exist_ok=True)
        index = {}
        groups = collections.OrderedDict()
        for number, words in enumerate(missing):
            index[str(number)] = words
            where = texts[words][1] if tongue == "en" else texts[words][1].split(" | ")[0][:46]
            beside = "" if tongue == "en" else "= %s\n" % english.get(words, "")
            groups.setdefault(texts[words][0], []).append("#%d [%s]\n%s\n%s" % (number, where, words, beside))
        io.open(folder + "/index.json", "w", encoding="utf-8", newline="\n").write(json.dumps(index, ensure_ascii=False))
        for group, rows in groups.items():
            # 한 번에 옮기기 좋게 나눈다
            parts, size = [[]], 0
            for row in rows:
                if size + len(row) > 34000:
                    parts.append([])
                    size = 0
                parts[-1].append(row)
                size += len(row)
            for number, part in enumerate(parts):
                name = group if len(parts) == 1 else "%s_%d" % (group, number + 1)
                io.open("%s/%s.txt" % (folder, name), "w", encoding="utf-8", newline="\n").write("\n".join(part))
                print("%-14s %4d개 %6d자" % (name, len(part), sum(map(len, part))))
    wrong = 0
    for words, target in ordered.items():
        for fault in faults(words, target, texts[words], tongue, english.get(words, "")):
            wrong += 1
            print("틀림 [%s] %s\n   %r\n   %r" % (texts[words][1][:90], fault, words[:160], target[:160]))
    print("%s: 원문 %d, 옮김 %d, 남음 %d, 틀림 %d, 버림 %d" % (tongue, len(texts), len(ordered), len(missing), wrong, len(gone)))
    sys.exit(1 if missing or wrong else 0)


if __name__ == "__main__":
    main()
