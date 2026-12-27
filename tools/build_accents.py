"""제목 글꼴(을지로체)과 편지 글꼴(연성체), 본문 글꼴(Noto Sans KR)에 없는 유럽 글자를, 그 글꼴의 글자와 부호를 겹쳐 만든다.
본문 글꼴에는 폴란드 글자 열넷만 없다. 부호만 따로 가지고 있어서 엔진이 글자와 부호를 떼어 어긋나게 그리므로,
로마자를 통째로 담은 글꼴을 게임에서 쓰는 두 굵기로 하나씩 내고 폴란드말일 때 먼저 쓴다.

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
from fontTools.varLib import instancer

sys.stdout.reconfigure(encoding="utf-8")
FONTS = os.path.join(os.path.dirname(__file__), "..", "assets", "fonts")
MARKS = {"acute": "´", "grave": "`", "dots": "¨", "roof": "^", "wave": "~", "tail": "¸", "ring": "°", "dot": "˙", "hook": "˛"}
LETTERS = {
    "acute": "áéíóúýÁÉÍÓÚÝćńśźĆŃŚŹ", "grave": "àèìòùÀÈÌÒÙ", "dots": "äëïöüÿÄËÏÖÜŸ", "roof": "âêîôûÂÊÎÔÛ", "wave": "ãñõÃÑÕ", "tail": "çÇ", "ring": "åÅ", "dot": "żŻ", "hook": "ąęĄĘ",
}
BASES = {
    "acute": "aeiouyAEIOUYcnszCNSZ", "grave": "aeiouAEIOU", "dots": "aeiouyAEIOUY", "roof": "aeiouAEIOU", "wave": "anoANO", "tail": "cC", "ring": "aA", "dot": "zZ", "hook": "aeAE",
}
# 부호를 얼마나 줄이고(가로, 세로) 글자 위로 얼마나 띄울지
LOOKS = {
    "BMEULJIRO": {"name": "Universe360 Signboard Accents", "file": "U360SignboardAccents.ttf", "gap": 26,
                  "size": {"acute": (0.86, 0.86), "grave": (0.8, 0.72), "dots": (0.84, 0.9), "roof": (0.74, 0.56), "wave": (0.62, 0.62), "tail": (0.9, 0.9), "ring": (0.8, 0.8), "dot": (1.0, 1.0), "hook": (0.95, 0.9)}},
    "BMYEONSUNG": {"name": "Universe360 Letter Accents", "file": "U360LetterAccents.ttf", "gap": 34,
                   "size": {"acute": (0.72, 0.62), "grave": (0.74, 0.8), "dots": (0.68, 0.8), "roof": (0.6, 0.46), "wave": (0.58, 0.62), "tail": (0.85, 0.85), "ring": (0.75, 0.75), "dot": (0.62, 0.62), "hook": (0.75, 0.85)}},
}
NOTO = "NotoSansKR-VF"
NOTO_LETTERS = {"acute": ("ćśźĆŚŹ", "cszCSZ"), "dot": ("żŻ", "zZ"), "hook": ("ąęĄĘ", "aeAE"), "bar": ("łŁ", "lL")}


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
            elif kind == "hook":            # 꼬리는 글자의 오른쪽 아래에 매단다
                dy = y0 + 40 - my1 * sy
                middle = x0 + (x1 - x0) * (0.72 if letter in "ęĘ" else 0.86)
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
    maker = {"BMEULJIRO": "Copyright (c) 2019, Woowa Brothers Corporation (http://www.woowahan.com)", "BMYEONSUNG": "Copyright (c) 2016, Woowa Brothers Corporation (http://www.woowahan.com)"}[source]
    save(font, order, chars, outlines, widths, look["name"], look["file"], maker, bounds(glyphs, names[ord("x")])[3], bounds(glyphs, names[ord("H")])[3])


def save(font, order, chars, outlines, widths, title, file, maker, low, high):
    builder = FontBuilder(font["head"].unitsPerEm, isTTF=True)
    builder.setupGlyphOrder(order)
    builder.setupCharacterMap(chars)
    builder.setupGlyf(outlines)
    builder.setupHorizontalMetrics({name: (width, outlines[name].xMin if outlines[name].numberOfContours else 0) for name, (width, _) in widths.items()})
    builder.setupHorizontalHeader(ascent=font["hhea"].ascent, descent=font["hhea"].descent)
    builder.setupNameTable({
        "copyright": maker + ". Accented letters composed for UNIVERSE 360 from its outlines.",
        "familyName": title, "styleName": "Regular", "uniqueFontIdentifier": title + " 1.0", "fullName": title,
        "version": "Version 1.000", "psName": title.replace(" ", ""),
        "licenseDescription": "This Font Software is licensed under the SIL Open Font License, Version 1.1.", "licenseInfoURL": "https://openfontlicense.org",
    })
    builder.setupOS2(sTypoAscender=font["hhea"].ascent, sTypoDescender=font["hhea"].descent, usWinAscent=1000, usWinDescent=400, achVendID="U360", ulUnicodeRange1=7, ulCodePageRange1=3,
                     sxHeight=round(low), sCapHeight=round(high))
    builder.setupPost()
    # 만들 때마다 같은 파일이 나오게 한다
    builder.font["head"].created = builder.font["head"].modified = font["head"].created
    builder.font.recalcTimestamp = False
    path = os.path.join(FONTS, file)
    builder.save(path)
    print(file, len(chars), "글자", os.path.getsize(path), "바이트")


def area(points):
    return sum(points[i][0] * points[(i + 1) % len(points)][1] - points[(i + 1) % len(points)][0] * points[i][1] for i in range(len(points))) / 2


def body(weight):
    """본문 글꼴의 로마자에 폴란드 글자를 더한 글꼴. 획의 굵기는 소문자 l 의 폭에서 잰다."""
    source = TTFont(os.path.join(FONTS, NOTO + ".ttf"))
    wanted = list(range(0x20, 0x7F)) + list(range(0xA0, 0x100)) + [ord(letter) for letter in "ńŃ–—‘’“”„…•×−"]
    from fontTools import subset
    keep = subset.Subsetter(subset.Options(layout_features=["kern"], notdef_outline=True, name_IDs=["*"], hinting=False))
    keep.populate(unicodes=wanted)
    keep.subset(source)
    font = instancer.instantiateVariableFont(source, {"wght": weight})
    names = font.getBestCmap()
    glyphs = font.getGlyphSet()
    stem = bounds(glyphs, names[ord("l")])
    thick = stem[2] - stem[0]
    made_now = []

    def put(letter, draw, width):
        name = "uni%04X" % ord(letter)
        pen = TTGlyphPen(None)
        draw(Cu2QuPen(pen, 1.0))
        made_now.append((ord(letter), name, pen.glyph(), width))

    # 빗금은 é 에서, 점은 i 에서 떼어 온다
    from fontTools.pens.recordingPen import DecomposingRecordingPen

    def pieces(letter):
        pen = DecomposingRecordingPen(glyphs)
        glyphs[names[ord(letter)]].draw(pen)
        out = []
        for step in pen.value:
            if step[0] == "moveTo":
                out.append([])
            out[-1].append(step)
        return out

    def box(steps):
        points = [p for step in steps for p in step[1] if p]
        return min(p[0] for p in points), min(p[1] for p in points), max(p[0] for p in points), max(p[1] for p in points)

    def top_of(letter):
        return max(pieces(letter), key=lambda steps: box(steps)[1])

    for kind, (made, plain) in NOTO_LETTERS.items():
        for letter, base in zip(made, plain):
            x0, y0, x1, y1 = bounds(glyphs, names[ord(base)])
            width = glyphs[names[ord(base)]].width
            steps = []
            if kind in ("acute", "dot"):
                model = {"acute": "é" if letter.islower() else "É", "dot": "i"}[kind]
                steps = top_of(model)
                mx0, my0, mx1, my1 = box(steps)
                under = bounds(glyphs, names[ord("x" if letter.islower() else "H")])[3]
                model_under = bounds(glyphs, names[ord({"é": "e", "É": "E", "i": "x"}[model])])[3]
                middle = (x0 + x1) / 2 + (0 if kind == "dot" else (mx0 + mx1) / 2 - sum(bounds(glyphs, names[ord("e" if model == "é" else "E")])[0::2]) / 2)
                move = (1, 0, 0, 1, middle - (mx0 + mx1) / 2, max(under, y1 - 13) - model_under)
            elif kind == "hook":
                t = 38 + thick * 0.24
                deep = 212
                path = [("moveTo", ((84, 6),)), ("curveTo", ((34, -32), (0, -74), (0, -118))), ("curveTo", ((0, -176), (40, -deep), (98, -deep))),
                        ("curveTo", ((128, -deep), (152, -204), (172, -192))), ("lineTo", ((156, -192 + t * 0.86),)), ("curveTo", ((142, -deep + t + 6), (128, -deep + t), (114, -deep + t))),
                        ("curveTo", ((88, -deep + t), (t, -128), (t, -98))), ("curveTo", ((t, -62), (t + 34, -26), (84 + t * 1.15, 6))), ("closePath", ())]
                steps = path
                at = {"ą": x1 - 118, "Ą": x1 - 150, "ę": x0 + (x1 - x0) * 0.52, "Ę": x1 - 175}[letter]
                move = (1, 0, 0, 1, at, 0)
            else:
                left, right = x0, x0 + thick
                rise = 62 if letter == "ł" else 70
                low = 318 if letter == "ł" else 292
                a, b = left - (74 if letter == "ł" else 66), right + (70 if letter == "ł" else 190)
                t = 26 + thick * 0.55
                steps = [("moveTo", ((a, low - rise),)), ("lineTo", ((a, low - rise + t),)), ("lineTo", ((b, low + rise * (b - left) / (left - a + 0.0) * 0.62 + t),)), ("lineTo", ((b, low + rise * (b - left) / (left - a + 0.0) * 0.62),)), ("closePath", ())]
                move = (1, 0, 0, 1, 0, 0)

            def draw(pen, base=base, steps=steps, move=move, kind=kind):
                glyphs[names[ord(base)]].draw(pen)
                turned = steps
                if kind in ("hook", "bar"):          # 획이 겹쳐도 구멍이 나지 않게 도는 쪽을 맞춘다
                    corners = [step[1][-1] for step in steps if step[1]]
                    if area(corners) > 0:
                        points = [step[1] for step in steps if step[1]]
                        turned = [("moveTo", (points[-1][-1],))]
                        for number in range(len(points) - 1, 0, -1):
                            back = points[number - 1][-1]
                            turned.append(("lineTo", (back,)) if len(points[number]) == 1 else ("curveTo", (points[number][1], points[number][0], back)))
                        turned.append(("closePath", ()))
                moved = TransformPen(pen, move)
                for name, points in turned:
                    getattr(moved, name)(*points)

            extra = 30 if letter == "ł" else 0
            put(letter, draw, width + extra)
    font["hmtx"], font["vmtx"] if "vmtx" in font else None      # 글자를 더하기 전에 읽어 둔다
    for unused in ("vmtx", "vhea", "VORG", "STAT", "DSIG"):
        if unused in font:
            del font[unused]
    for code, name, glyph, width in made_now:
        font["glyf"][name] = glyph
        glyph.recalcBounds(font["glyf"])
        font["hmtx"][name] = (int(width), glyph.xMin)
        for table in font["cmap"].tables:
            if table.isUnicode():
                table.cmap[code] = name
    font["maxp"].numGlyphs = len(font.getGlyphOrder())
    title = "Universe360 Text %d" % weight
    rights = font["name"].getDebugName(0)
    font["name"].names = []
    for number, words in {0: rights + " Polish letters composed for UNIVERSE 360 from its outlines.", 1: title, 2: "Regular", 3: title + " 1.0", 4: title, 5: "Version 1.000", 6: title.replace(" ", ""),
                          13: "This Font Software is licensed under the SIL Open Font License, Version 1.1.", 14: "https://openfontlicense.org"}.items():
        font["name"].setName(words, number, 3, 1, 0x409)
    font.recalcTimestamp = False
    path = os.path.join(FONTS, "U360Text%d.ttf" % weight)
    font.save(path)
    print(os.path.basename(path), len(font.getBestCmap()), "글자", os.path.getsize(path), "바이트")


for one in LOOKS:
    build(one)
for one in (480, 700):
    body(one)
