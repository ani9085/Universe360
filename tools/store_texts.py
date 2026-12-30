"""상점 소개 글(docs/store/<말>.md)의 글자 수와 모양을 재고, 상점에 붙여 넣을 파일로 바꾼다.

    python -X utf8 tools/store_texts.py            # 재기만 한다
    python -X utf8 tools/store_texts.py --write    # build/store/<말>/ 에 붙여 넣을 글을 만든다

스팀의 긴 소개는 [h2], [list] 꼴로, 구글 플레이의 긴 설명은 꾸밈없는 글로 바꾼다.
"""
import pathlib
import re
import sys

HOME = pathlib.Path(__file__).resolve().parent.parent
FROM = HOME / "docs" / "store"
TO = HOME / "build" / "store"
PARTS = ["이름", "한 줄", "짧은 소개", "긴 소개", "스팀", "플레이", "체험판"]
# 구글 플레이: 이름 30, 짧은 설명 80, 자세한 설명 4,000. 스팀: 짧은 소개 300.
LIMITS = {"이름": 30, "한 줄": 80, "짧은 소개": 300}
FULL = 4000
# 스팀은 다른 곳으로 가는 주소를, 구글은 그림 글자와 되풀이한 기호를 받지 않는다.
BANNED = re.compile(r"https?://|www\.|[\U0001F000-\U0001FAFF\u2600-\u27BF]|!!|\?\?|\*\*")


def read(path: pathlib.Path) -> dict:
    parts = re.split(r"^## (.+)$", path.read_text(encoding="utf-8"), flags=re.M)
    return {name.strip(): text.strip() for name, text in zip(parts[1::2], parts[2::2])}


def blocks(text: str) -> list:
    return [b.strip() for b in re.split(r"\n\s*\n", text) if b.strip()]


def with_extra(long: str, extra: str) -> list:
    """그 상점에만 더하는 글은 마지막 목록 바로 앞에 넣는다."""
    made = blocks(long)
    return made[:-1] + [extra, made[-1]]


def steam(long: str, extra: str) -> str:
    out = []
    for block in with_extra(long, extra):
        if block.startswith("### "):
            out.append("[h2]%s[/h2]" % block[4:])
        elif block.startswith("- "):
            out.append("[list]\n%s\n[/list]" % "\n".join("[*]" + line[2:] for line in block.splitlines()))
        else:
            out.append(block)
    return "\n\n".join(out)


def play(long: str, extra: str) -> str:
    return "\n\n".join(b[4:] if b.startswith("### ") else b for b in with_extra(long, extra))


def shape(long: str) -> list:
    return ["제목" if b.startswith("### ") else "목록 %d" % len(b.splitlines()) if b.startswith("- ") else "글"
            for b in blocks(long)]


def main() -> int:
    wrong = []
    first = shape(read(FROM / "ko.md")["긴 소개"])
    print("%-4s %6s %6s %6s %8s %8s" % ("말", "이름", "한 줄", "짧은", "플레이", "스팀"))
    for path in sorted(FROM.glob("*.md"), key=lambda p: (p.stem != "ko", p.stem != "en", p.stem)):
        said = read(path)
        tongue = path.stem
        if list(said) != PARTS:
            wrong.append("%s: 칸이 다르다 %s" % (tongue, list(said)))
            continue
        for name, limit in LIMITS.items():
            if len(said[name]) > limit or "\n" in said[name]:
                wrong.append("%s: %s %d자 (한도 %d, 한 줄)" % (tongue, name, len(said[name]), limit))
        if shape(said["긴 소개"]) != first:
            wrong.append("%s: 긴 소개의 짜임이 한국어와 다르다" % tongue)
        found = BANNED.search(path.read_text(encoding="utf-8"))
        if found:
            wrong.append("%s: 상점이 받지 않는 글 '%s'" % (tongue, found.group()))
        made = {"steam_about.txt": steam(said["긴 소개"], said["스팀"]), "play_full.txt": play(said["긴 소개"], said["플레이"]),
                "steam_short.txt": said["짧은 소개"], "play_short.txt": said["한 줄"], "play_title.txt": said["이름"],
                "steam_demo.txt": said["체험판"]}
        if len(made["play_full.txt"]) > FULL:
            wrong.append("%s: 플레이 설명 %d자 (한도 %d)" % (tongue, len(made["play_full.txt"]), FULL))
        print("%-4s %6d %6d %6d %8d %8d" % (tongue, len(said["이름"]), len(said["한 줄"]), len(said["짧은 소개"]),
                len(made["play_full.txt"]), len(made["steam_about.txt"])))
        if "--write" in sys.argv:
            (TO / tongue).mkdir(parents=True, exist_ok=True)
            for name, text in made.items():
                (TO / tongue / name).write_text(text + "\n", encoding="utf-8", newline="\n")
    for line in wrong:
        print("✗", line)
    print("모두 맞음" if not wrong else "%d곳을 고쳐야 함" % len(wrong))
    return 1 if wrong else 0


if __name__ == "__main__":
    sys.exit(main())
