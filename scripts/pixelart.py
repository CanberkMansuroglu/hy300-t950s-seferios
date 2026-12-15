"""Shared pixel-art drawing for the boot animation and the bootloader logo.

The text is drawn with a hand-made 5x7 block font. Only the glyphs needed for the
default brand are defined; add rows to GLYPHS to spell something else.
"""
import random
from PIL import Image, ImageDraw

W, H = 1280, 720          # native panel resolution of the projector
CELL, BLOCK = 22, 19      # grid step and drawn block size, in pixels
BRAND = "seferiOS"
ACCENT_CHARS = "OS"       # characters drawn in the accent color
WHITE, ACCENT = (235, 235, 235), (0, 200, 170)
STAR_COUNT = 70
CURSOR_COLS = 3

GLYPHS = {
    "s": [".....", ".....", ".####", "#....", ".###.", "....#", "####."],
    "e": [".....", ".....", ".###.", "#...#", "#####", "#....", ".###."],
    "f": ["..##.", ".#...", "####.", ".#...", ".#...", ".#...", ".#..."],
    "r": [".....", ".....", "#.##.", "##..#", "#....", "#....", "#...."],
    "i": ["#", ".", "#", "#", "#", "#", "#"],
    "O": [".###.", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."],
    "S": [".####", "#....", "#....", ".###.", "....#", "....#", "####."],
}
TWINKLE = [0.15, 0.25, 0.45, 0.75, 1.0, 1.0, 0.75, 0.45, 0.25, 0.15]  # one 10-frame cycle

_cols = sum(len(GLYPHS[c][0]) for c in BRAND) + len(BRAND) - 1 + 1 + CURSOR_COLS
X0, Y0 = (W - _cols * CELL) // 2, (H - 7 * CELL) // 2


def _make_stars():
    rnd = random.Random(7)  # fixed seed: the logo and every animation frame share the same sky
    stars = []
    while len(stars) < STAR_COUNT:
        x, y = rnd.randrange(30, W - 40, 8), rnd.randrange(30, H - 40, 8)
        if X0 - 50 < x < X0 + _cols * CELL + 50 and Y0 - 50 < y < Y0 + 7 * CELL + 50:
            continue  # keep the text area clear
        stars.append((x, y, rnd.choice([6, 6, 6, 10]), rnd.randrange(10), rnd.random() < 0.2))
    return stars


STARS = _make_stars()


def _background(d, t, strength):
    for x, y, size, phase, tinted in STARS:
        p = TWINKLE[(t + phase) % 10] * strength
        base = ACCENT if tinted else (200, 210, 255)
        d.rectangle([x, y, x + size - 1, y + size - 1], fill=tuple(int(v * p) for v in base))
    k, n, m = 12, 5, 36  # corner brackets: block size, arm length, margin
    dim = tuple(int(v * 0.5 * strength) for v in ACCENT)
    for sx, sy in ((0, 0), (1, 0), (0, 1), (1, 1)):
        for i in range(n):
            x = m + i * k if sx == 0 else W - m - (i + 1) * k
            y = m if sy == 0 else H - m - k
            d.rectangle([x, y, x + k - 2, y + k - 2], fill=dim)
            x = m if sx == 0 else W - m - k
            y = m + i * k if sy == 0 else H - m - (i + 1) * k
            d.rectangle([x, y, x + k - 2, y + k - 2], fill=dim)


def frame(letters, t=0, strength=1.0, cursor=True):
    """Return one 1280x720 frame.

    letters:  how many characters of BRAND are already "typed"
    t:        twinkle phase (frame number modulo 10)
    strength: background brightness 0..1
    cursor:   draw the block cursor after the typed text
    """
    im = Image.new("RGB", (W, H), (0, 0, 0))
    d = ImageDraw.Draw(im)
    _background(d, t, strength)
    col = 0
    for ch in BRAND[:letters]:
        color = ACCENT if ch in ACCENT_CHARS else WHITE
        for r, row in enumerate(GLYPHS[ch]):
            for c, px in enumerate(row):
                if px == "#":
                    x, y = X0 + (col + c) * CELL, Y0 + r * CELL
                    d.rectangle([x, y, x + BLOCK, y + BLOCK], fill=color)
        col += len(GLYPHS[ch][0]) + 1
    if cursor:
        for r in range(7):
            for c in range(CURSOR_COLS):
                x, y = X0 + (col + c) * CELL, Y0 + r * CELL
                d.rectangle([x, y, x + BLOCK, y + BLOCK], fill=ACCENT)
    return im
