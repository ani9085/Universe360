"""제목 글꼴(을지로체)과 편지 글꼴(연성체)에 없는 유럽 글자를, 그 글꼴의 글자와 부호를 겹쳐 만든다.

python tools/build_accents.py        (fontTools 가 있는 파이썬으로)

원래 글꼴은 고치지 않는다. 악센트 글자만 담은 작은 글꼴을 새 이름으로 내고(OFL 은 고친 글꼴에 원래 이름을 쓰지 못하게 한다),
게임에서는 원래 글꼴에 글자가 없을 때 이 글꼴을 먼저 찾는다.
"""
import os
import sys

from fontTools.fontBuilder import FontBuilder
from fontTools.pens.boundsPen import BoundsPen
from fontTools.pens.cu2quPen import Cu2QuPen
from fontTools.pens.transformPen import TransformPen
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.ttLib import TTFont

sys.stdout.reconfigure(encoding="utf-8")
FONTS = os.path.join(os.path.dirname(__file__), "..", "assets", "fonts")
MARKS = {"acute": "´", "grave": "`", "dots": "¨", "roof": "^", "wave": "~", "tail": "¸", "ring": "°"}
LETTERS = {
    "acute": "áéíóúýÁÉÍÓÚÝ", "grave": "àèìòùÀÈÌÒÙ", "dots": "äëïöüÿÄËÏÖÜŸ", "roof": "âêîôûÂÊÎÔÛ", "wave": "ãñõÃÑÕ", "tail": "çÇ", "ring": "åÅ",
}
BASES = {
    "acute": "aeiouyAEIOUY", "grave": "aeiouAEIOU", "dots": "aeiouyAEIOUY", "roof": "aeiouAEIOU", "wave": "anoANO", "tail": "cC", "ring": "aA",
}
# 부호를 얼마나 줄이고(가로, 세로) 글자 위로 얼마나 띄울지
LOOKS = {
    "BMEULJIRO": {"name": "Universe360 Signboard Accents", "file": "U360SignboardAccents.ttf", "gap": 26,
                  "size": {"acute": (0.86, 0.86), "grave": (0.8, 0.72), "dots": (0.84, 0.9), "roof": (0.74, 0.56), "wave": (0.62, 0.62), "tail": (0.9, 0.9), "ring": (0.8, 0.8)}},
    "BMYEONSUNG": {"name": "Universe360 Letter Accents", "file": "U360LetterAccents.ttf", "gap": 34,
                   "size": {"acute": (0.72, 0.62), "grave": (0.74, 0.8), "dots": (0.68, 0.8), "roof": (0.6, 0.46), "wave": (0.58, 0.62), "tail": (0.85, 0.85), "ring": (0.75, 0.75)}},
}


def bounds(glyphs, name):
    pen = BoundsPen(glyphs)
    glyphs[name].draw(pen)
    return pen.bounds


def build(source):
    look = LOOKS[source]
    font = TTFont(os.path.join(FONTS, source + ".ttf"))
    names = font.getBestCmap()
    glyphs = font.getGlyphSet()
    order, chars, outlines, widths = [".notdef"], {}, {}, {}
    outlines[".notdef"] = TTGlyphPen(None).glyph()
    widths[".notdef"] = (500, 0)
    # 글자 모양을 다듬는 프로그램(FreeType)이 기준으로 삼는 글자도 함께 담는다
    for letter in " HOXaehnoxz":
        name = "uni%04X" % ord(letter)
        pen = TTGlyphPen(None)
        glyphs[names[ord(letter)]].draw(pen)
        order.append(name)
        chars[ord(letter)] = name
        outlines[name] = pen.glyph()
        widths[name] = (glyphs[names[ord(letter)]].width, 0)
    for kind, made in LETTERS.items():
        mark = names[ord(MARKS[kind])]
        mx0, my0, mx1, my1 = bounds(glyphs, mark)
        wide, high = look["size"][kind]
        for letter, plain in zip(made, BASES[kind]):
            base = names[ord("ı" if plain == "i" and kind != "tail" else plain)]
            x0, y0, x1, y1 = bounds(glyphs, base)
            narrow = min(1.0, (x1 - x0 + 150) / ((mx1 - mx0) * wide))      # ı 위에서는 부호를 더 좁힌다
            sx, sy = wide * narrow, high
            middle = (x0 + x1) * 0.5 + (14 if kind in ("acute", "grave") else 0) * (1 if kind == "acute" else -1)
            if kind == "tail":
                dy = y0 + 34 - my1 * sy
            else:
                dy = y1 + look["gap"] - my0 * sy
            dx = middle - (mx0 + mx1) * 0.5 * sx
            pen = TTGlyphPen(None)
            glyphs[base].draw(pen)
            glyphs[mark].draw(TransformPen(pen, (sx, 0, 0, sy, dx, dy)))
            name = "uni%04X" % ord(letter)
            order.append(name)
            chars[ord(letter)] = name
            outlines[name] = pen.glyph()
            widths[name] = (glyphs[base].width, 0)
    builder = FontBuilder(font["head"].unitsPerEm, isTTF=True)
    builder.setupGlyphOrder(order)
    builder.setupCharacterMap(chars)
    builder.setupGlyf(outlines)
    builder.setupHorizontalMetrics({name: (width, outlines[name].xMin if outlines[name].numberOfContours else 0) for name, (width, _) in widths.items()})
    builder.setupHorizontalHeader(ascent=font["hhea"].ascent, descent=font["hhea"].descent)
    maker = {"BMEULJIRO": "Copyright (c) 2019, Woowa Brothers Corporation (http://www.woowahan.com)", "BMYEONSUNG": "Copyright (c) 2016, Woowa Brothers Corporation (http://www.woowahan.com)"}[source]
    builder.setupNameTable({
        "copyright": maker + ". Accented letters composed for UNIVERSE 360 from its outlines.",
        "familyName": look["name"], "styleName": "Regular", "uniqueFontIdentifier": look["name"] + " 1.0", "fullName": look["name"],
        "version": "Version 1.000", "psName": look["name"].replace(" ", ""),
        "licenseDescription": "This Font Software is licensed under the SIL Open Font License, Version 1.1.", "licenseInfoURL": "https://openfontlicense.org",
    })
    builder.setupOS2(sTypoAscender=font["hhea"].ascent, sTypoDescender=font["hhea"].descent, usWinAscent=1000, usWinDescent=400, achVendID="U360", ulUnicodeRange1=3, ulCodePageRange1=1,
                     sxHeight=round(bounds(glyphs, names[ord("x")])[3]), sCapHeight=round(bounds(glyphs, names[ord("H")])[3]))
    builder.setupPost()
    # 만들 때마다 같은 파일이 나오게 한다
    builder.font["head"].created = builder.font["head"].modified = font["head"].created
    builder.font.recalcTimestamp = False
    path = os.path.join(FONTS, look["file"])
    builder.save(path)
    print(look["file"], len(chars), "글자", os.path.getsize(path), "바이트")


for one in LOOKS:
    build(one)
