"""다른 말로 옮긴 글을 모으고 검사한다. 우리말이 원문이고, data/lang/<말>.json 은 {우리말: 옮긴 글} 이다.

python tools/build_lang.py en                 옮기지 않은 글이 몇 개인지, 틀린 자리가 있는지 알려 준다(있으면 1 로 끝난다)
python tools/build_lang.py en todo <폴더>     옮기지 않은 글을 묶음마다 파일로 적는다(#번호 [나온 자리] 다음 줄부터 원문)
python tools/build_lang.py en add <파일> …    "#번호" 와 옮긴 글을 적은 파일을 <폴더>/index.json 의 번호로 찾아 합친다
"""
import collections
import glob
import io
import json
import os
import re
import sys

sys.stdout.reconfigure(encoding="utf-8")
sys.path.insert(0, os.path.dirname(__file__))
KOREAN = re.compile("[가-힣ㄱ-ㅎㅏ-ㅣ]")
FORMAT = re.compile(r"%(?:%|[-+ 0]*\d*(?:\.\d+)?[sdfc*])")
SKIP_KEYS = {"license_note", "notes", "sources", "frame", "epoch"}
SKIP_FILES = {"src/core/korean.gd", "src/core/json_util.gd", "scenes/common/clay.gd", "src/core/say.gd"}
SKIP_LINES = ("const DAYS :=", "const COUNTS :=", "const COUNT_OF :=", "const ORDER :=", "const NOTES", "const HIGH", "const CHANT", "push_error(", "push_warning(", "print(", "printerr(", "errors.append(", "problems.append(")
# 옮기지 않아도 되는 글: 조사, 우리말 셈말, 계이름
NOT_SHOWN = {"조", "억", "만", "이", "가", "성", "%s자리", "이라고", "라고", "'%s'예요", "'%s'라고"}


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

    for path in ["data/heroes.json", "data/worlds/worlds.json", "data/letters/letters.json", "data/post/deliveries.json", "data/worlds/stargazing.json",
                 "data/worlds/skies.json", "data/worlds/exoplanets.json", "data/cosmos/sights.json", "data/cosmos/cosmos.json", "data/balance/balance.json"]:
        walk(json.load(io.open(path, encoding="utf-8")), os.path.basename(path)[:-5], "")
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


def faults(source, target, where):
    out = []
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
    if re.search("[‘’“”…]", target) and not re.search("[‘’“”…]", source):
        out.append("둥근 따옴표나 줄임표")
    return out


def main():
    tongue = sys.argv[1]
    path = "data/lang/%s.json" % tongue
    book = json.load(io.open(path, encoding="utf-8")) if os.path.exists(path) else {}
    texts = collect()
    if tongue == "en":
        sure(book)
    if len(sys.argv) > 3 and sys.argv[2] == "add":
        folder = os.path.dirname(sys.argv[3])
        index = json.load(io.open(folder + "/index.json", encoding="utf-8"))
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
            groups.setdefault(texts[words][0], []).append("#%d [%s]\n%s\n" % (number, texts[words][1], words))
        io.open(folder + "/index.json", "w", encoding="utf-8", newline="\n").write(json.dumps(index, ensure_ascii=False))
        for group, rows in groups.items():
            io.open("%s/%s.txt" % (folder, group), "w", encoding="utf-8", newline="\n").write("\n".join(rows))
            print("%-12s %4d개 %6d자" % (group, len(rows), sum(map(len, rows))))
    wrong = 0
    for words, target in ordered.items():
        for fault in faults(words, target, texts[words]):
            wrong += 1
            print("틀림 [%s] %s\n   %r\n   %r" % (texts[words][1][:90], fault, words[:160], target[:160]))
    print("원문 %d, 옮김 %d, 남음 %d, 틀림 %d, 버림 %d" % (len(texts), len(ordered), len(missing), wrong, len(gone)))
    sys.exit(1 if missing or wrong else 0)


main()
