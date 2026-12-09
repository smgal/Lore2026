"""Import the DOS title typefaces and the Into the Mystic BGI logo.

uv run --with pillow --with fonttools import_title_art.py LORE_1993_runtime myst_win
"""
import argparse
import re
import struct
from pathlib import Path

from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen
from PIL import Image

APP = Path(__file__).resolve().parents[2] / "lore2026_app"

# DungGeunMo's 130/-30 metrics at 160 units per em, on the DOS 16-pixel grid.
# Use the same baseline for the outlines, hhea and OS/2 line metrics.
FONT_EM = 16
FONT_ASCENT = 13
FONT_DESCENT = -3


def glyph_rows(char, hangul, ascii_font):
    if char.isascii():
        offset = (ord(char) - 31) * 16
        return 8, ascii_font[offset:offset + 16]
    # UHANX.PAS OutHPrintXY: overlay the appropriate three Johab components.
    code = int.from_bytes(char.encode("johab"), "big")
    first, vowel, last = (code >> 10) & 31, (code >> 5) & 31, code & 31
    tall = vowel in (13, 19, 20, 26, 27)
    variant = 0 if vowel < 13 or vowel == 29 else (1 if tall else 2)
    parts = [6 * (first - 2) + variant + 3 * (last > 1),
             114 + 2 * (vowel - 3) + (last > 1)]
    if last > 1:
        parts.append(168 + 2 * (last - 2) + tall)
    rows = [0] * 16
    for part in parts:
        for y, row in enumerate(struct.unpack_from(">16H", hangul, part * 32)):
            rows[y] |= row
    return 16, rows


def make_font(name, chars, hangul, ascii_font):
    glyphs = {".notdef": TTGlyphPen(None).glyph()}
    metrics = {".notdef": (8, 0)}
    cmap = {}
    for char in sorted(chars):
        key = f"uni{ord(char):04X}"
        width, rows = glyph_rows(char, hangul, ascii_font)
        pen = TTGlyphPen(None)
        bearing = width
        # The DOS Latin letters and digits sit one row above the shared baseline.
        grid_top = FONT_ASCENT - 1 if char.isascii() and char.isalnum() else FONT_ASCENT
        for y, row in enumerate(rows):
            top = grid_top - y
            for run in re.finditer("1+", f"{row:0{width}b}"):
                l, r = run.span()
                bearing = min(bearing, l)
                pen.moveTo((l, top))
                pen.lineTo((r, top))
                pen.lineTo((r, top - 1))
                pen.lineTo((l, top - 1))
                pen.closePath()
        cmap[ord(char)] = key
        metrics[key] = (width, bearing if bearing < width else 0)
        glyphs[key] = pen.glyph()
    # Sixteen font units at 16 logical pixels reproduces the original grid.
    fb = FontBuilder(FONT_EM, isTTF=True)
    fb.setupGlyphOrder(list(glyphs))
    fb.setupCharacterMap(cmap)
    fb.setupGlyf(glyphs)
    fb.setupHorizontalMetrics(metrics)
    fb.setupHorizontalHeader(ascent=FONT_ASCENT, descent=FONT_DESCENT)
    fb.setupNameTable({"familyName": name, "styleName": "Regular",
                       "psName": name, "fullName": name})
    fb.setupOS2(
        sTypoAscender=FONT_ASCENT,
        sTypoDescender=FONT_DESCENT,
        usWinAscent=FONT_ASCENT,
        usWinDescent=-FONT_DESCENT,
    )
    fb.setupPost()
    fb.font["head"].created = fb.font["head"].modified = 2082844800
    fb.save(APP / "assets/fonts" / f"{name}.ttf")


def make_logo(path):
    data = path.read_bytes()
    xmax, ymax = struct.unpack_from("<HH", data)
    width, height = xmax + 1, ymax + 1
    stride = (width + 7) // 8
    # MYSTTITL.PAS reads 14526 bytes. BGI stores four planes per scanline,
    # highest bit first. Entry 8 is the background.
    assert (width, height, len(data)) == (436, 66, 14526)
    colors = {8: (0, 0, 0, 0), 5: (121, 61, 121, 255), 13: (243, 121, 243, 255)}
    pixels = []
    for y in range(height):
        for x in range(width):
            index = 0
            for plane in range(4):
                value = data[4 + (y * 4 + plane) * stride + x // 8]
                index = index * 2 + ((value >> (7 - x % 8)) & 1)
            pixels.append(colors[index])
    image = Image.new("RGBA", (width, height))
    image.putdata(pixels)
    image.save(APP / "assets/images/myst_title.png")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("lore", type=Path)
    parser.add_argument("myst", type=Path)
    args = parser.parse_args()
    ascii_chars = {chr(i) for i in range(32, 127)}
    title_chars = set(ascii_chars)
    for filename in ("LOREHELP.PAS", "DARKTITL.PAS", "MYSTTITL.PAS"):
        source = next((APP / "reference/pascal_utf8").rglob(filename))
        title_chars.update(re.findall("[가-힣]", source.read_text(encoding="utf-8")))
    for script in (APP / "assets").glob("ep*/episode.cm2"):
        lines = re.findall(r'^\s*Title::Line\("([^"]*)"\)', script.read_text(encoding="utf-8"), re.M)
        title_chars.update(re.findall("[가-힣]", "".join(lines)))
    menu = APP / "lib/application/title_flow.dart"
    # Treat quoted strings as whole tokens so punctuation inside a label
    # (including a semicolon) cannot terminate the constant declaration.
    constants = re.findall(
        r"""\bstatic\s+const\b(?:[^;'"]|'(?:\\.|[^'\\])*'|"(?:\\.|[^"\\])*")*;""",
        menu.read_text(encoding="utf-8"),
    )
    title_chars.update(re.findall("[가-힣]", "".join(constants)))
    hangul = (args.lore / "LORE0.FNT").read_bytes()
    # The surviving 1993 ASCII.FNT contains damaged data. DARK and MYST
    # have identical intact copies with the same UHANX 8x16 glyph indexing.
    ascii_font = (args.myst / "ASCII.FNT").read_bytes()
    make_font("LoreTitle", title_chars, hangul, ascii_font)
    caption = "또다른 지식의 성전  제 1 부캐릭터 만들기 프로그램   제 1.5 탄"
    make_font("LoreCreation", set(caption), (args.lore / "LORE1.FNT").read_bytes(), ascii_font)
    make_logo(args.myst / "TITLE.DAT")
