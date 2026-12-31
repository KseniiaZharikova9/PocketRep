"""Makes the font behind ExerciseMotionView: 0 and 5 are full squares, all other characters are empty and as wide.

Needs fontTools: python3 make-motion-window-font.py ../PocketRepWidgets/Resources/MotionWindow.ttf
"""
import sys

from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen

SIZE = 1000
ASCENT, DESCENT = 800, -200
FULL_DIGITS = (0, 5)
NAME = "MotionWindow"


def square():
    pen = TTGlyphPen(None)
    pen.moveTo((0, DESCENT))
    for corner in ((0, ASCENT), (SIZE, ASCENT), (SIZE, DESCENT)):
        pen.lineTo(corner)
    pen.closePath()
    return pen.glyph()


digits = {digit: f"digit{digit}" for digit in range(10)}
names = [".notdef", "space", "colon", *digits.values()]
glyphs = {name: TTGlyphPen(None).glyph() for name in names}
for digit in FULL_DIGITS:
    glyphs[digits[digit]] = square()

font = FontBuilder(SIZE, isTTF=True)
font.setupGlyphOrder(names)
font.setupCharacterMap({ord(" "): "space", ord(":"): "colon", **{ord(str(d)): name for d, name in digits.items()}})
font.setupGlyf(glyphs)
font.setupHorizontalMetrics({name: (SIZE, 0) for name in names})
font.setupHorizontalHeader(ascent=ASCENT, descent=DESCENT)
font.setupNameTable(
    {"familyName": NAME, "styleName": "Regular", "psName": NAME, "fullName": NAME, "uniqueFontIdentifier": NAME, "version": "Version 1.0"}
)
font.setupOS2(sTypoAscender=ASCENT, sTypoDescender=DESCENT, usWinAscent=ASCENT, usWinDescent=-DESCENT)
font.setupPost()
font.save(sys.argv[1])
