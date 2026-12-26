"""스크립트 속 우리말 글을 Say.t("…") 로 감싼다. 여러 번 돌려도 같다.

python tools/wrap_text.py            감쌀 수 있는 것을 모두 감싸고, const 나 match 처럼 손으로 봐야 하는 자리를 알려 준다.
python tools/wrap_text.py --check    바꾸지 않고 감싸지 않은 글만 알려 준다(있으면 1 로 끝난다).
"""
import glob
import io
import re
import sys

sys.stdout.reconfigure(encoding="utf-8")
KOREAN = re.compile("[가-힣ㄱ-ㅎㅏ-ㅣ]")
# 화면에 나오지 않는 글: 개발용 오류, 자료를 만드는 곳, 우리말 조사표
SKIP_FILES = {"src/core/korean.gd", "src/core/json_util.gd", "scenes/common/clay.gd"}
SKIP_CALLS = ("push_error(", "push_warning(", "print(", "printerr(", "assert(")


def spans(text):
    """(시작, 끝, 안쪽 글) 을 차례로 낸다. 주석과 여러 줄 글은 건너뛴다."""
    i, n = 0, len(text)
    while i < n:
        c = text[i]
        if c == "#":
            j = text.find("\n", i)
            i = n if j < 0 else j
        elif c == '"':
            if text.startswith('"""', i):
                j = text.find('"""', i + 3)
                i = n if j < 0 else j + 3
                continue
            j = i + 1
            while text[j] != '"':
                j += 2 if text[j] == "\\" else 1
            yield i, j + 1, text[i + 1:j]
            i = j + 1
        else:
            i += 1


def statement(text, at):
    """at 이 든 문장의 처음부터 at 까지. 괄호가 열려 있는 동안은 같은 문장이다."""
    start = 0
    depth = 0
    last = 0
    for i, j, _ in [(a, b, c) for a, b, c in spans(text[:at])] + [(at, at, "")]:
        part = text[last:i]
        part = re.sub(r"#[^\n]*", lambda m: " " * len(m.group()), part)
        for k, c in enumerate(part):
            if c in "([{":
                depth += 1
            elif c in ")]}":
                depth -= 1
            elif c == "\n" and depth <= 0:
                start = last + k + 1
        last = j
    return text[start:at]


def main():
    check = "--check" in sys.argv
    by_hand = []
    wrapped = 0
    for path in sorted(glob.glob("src/**/*.gd", recursive=True) + glob.glob("scenes/**/*.gd", recursive=True)):
        path = path.replace("\\", "/")
        if "/dev/" in path or path in SKIP_FILES:
            continue
        text = io.open(path, encoding="utf-8", newline="").read()
        cuts = []
        for start, end, words in spans(text):
            if not KOREAN.search(words):
                continue
            before = text[max(0, start - 12):start]
            if re.search(r"(Say|SAY)\.(t|k)\($", before) or before.endswith("&") or before.endswith("^"):
                continue
            head = statement(text, start)
            line = text.count("\n", 0, start) + 1
            stripped = head.lstrip()
            if stripped.startswith("const ") or stripped.startswith("extends") or stripped.startswith("@"):
                by_hand.append((path, line, "const", words))
                continue
            if any(call in head for call in SKIP_CALLS):
                continue
            after = text[end:end + 40]
            if stripped == "" or re.fullmatch(r'("[^"]*",\s*)*', stripped):
                by_hand.append((path, line, "match", words))
                continue
            if re.match(r"\s*:(?!=)", after) and re.search(r"[{,]\s*$", head):
                by_hand.append((path, line, "key", words))
                continue
            if re.search(r"(==|!=|\bin)\s*$", head) or re.match(r"\s*(==|!=)", after):
                by_hand.append((path, line, "compare", words))
                continue
            if re.search(r"Korean\.josa\([^()]*,\s*$", head) or re.search(r"Korean\.josa\((?:[^()]|\([^()]*\))*,\s*$", head):
                continue
            cuts.append((start, end))
        if cuts and not check:
            for start, end in reversed(cuts):
                text = text[:start] + "Say.t(" + text[start:end] + ")" + text[end:]
            if 'const Say := preload("res://src/core/say.gd")' not in text and not inherits(path, text):
                text = add_import(text)
            io.open(path, "w", encoding="utf-8", newline="").write(text)
        wrapped += len(cuts)
        if check:
            for start, _ in cuts:
                print("%s:%d 감싸지 않은 글" % (path, text.count("\n", 0, start) + 1))
    print("감쌈 %d" % wrapped)
    for path, line, why, words in by_hand:
        print("%-8s %s:%d  %s" % (why, path, line, words[:70]))
    sys.exit(1 if check and wrapped else 0)


def inherits(path, text):
    """물려받은 스크립트에 Say 가 이미 있으면 다시 적지 않는다."""
    seen = set()
    while True:
        m = re.match(r'(?:@tool\s*)?extends "res://([^"]+)"', text)
        if not m or m.group(1) in seen:
            return False
        seen.add(m.group(1))
        text = io.open(m.group(1), encoding="utf-8").read()
        if "const Say := preload" in text:
            return True


def add_import(text):
    m = re.search(r"^const \w+ := preload\(", text, re.M)
    line = 'const Say := preload("res://src/core/say.gd")\n'
    if m:
        return text[:m.start()] + line + text[m.start():]
    lines = text.split("\n")
    at = 0
    while at < len(lines) and (lines[at].startswith(("extends", "@", "class_name", "##")) or lines[at].strip() == ""):
        at += 1
    return "\n".join(lines[:at]) + ("\n" if at else "") + line + "\n\n" + "\n".join(lines[at:])


main()
