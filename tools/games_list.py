"""놀이의 이름을 한 줄에 하나씩 적는다(tools/games_split.sh 가 쓴다)."""
import pathlib
import re

text = (pathlib.Path(__file__).resolve().parent.parent / "scenes/games/registry.gd").read_text(encoding="utf-8")
body = text[text.index("const GAMES := {"):]
body = body[:body.index("\n}")]
print("\n".join(re.findall(r'^\t"(\w+)":', body, re.M)))
