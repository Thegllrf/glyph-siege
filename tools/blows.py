#!/usr/bin/env python3
"""Makes what the great blows of game/trial/strikes write on the board, from the serif font of the game:

glyphs.png: 火 水 木 金 土, distance to the edge of the strokes, 128 = on the edge, more = inside, REACH pixels each way.
writing.gd: points along the strokes. There the flames, thorns, swords and rocks stand, so that they are the character.

  python3 tools/blows.py          (needs pillow and numpy)
"""
import pathlib

import numpy as np
from PIL import Image, ImageDraw, ImageFont

GAME = pathlib.Path(__file__).resolve().parent.parent / "game"
OUT = GAME / "trial/strikes"
CELL, MORE, REACH = 128, 4, 16
SIDE = 108  # Of the character in its cell.
GLYPHS = {"火": .17, "水": .17, "木": .115, "金": .15, "土": .17}  # Between two points, in shares of the character.


def picture(glyph: str) -> np.ndarray:
    big = CELL * MORE
    font = ImageFont.truetype(str(GAME / "fonts/serif.otf"), SIDE * MORE)
    canvas = Image.new("L", (big * 2, big * 2))
    ImageDraw.Draw(canvas).text((big // 2, big // 4), glyph, font=font, fill=255)
    left, top, right, low = canvas.getbbox()
    side = max(right - left, low - top)
    body = canvas.crop((left, top, right, low))
    shape = Image.new("L", (big, big))
    scale = SIDE * MORE / side
    body = body.resize((round(body.width * scale), round(body.height * scale)), Image.LANCZOS)
    shape.paste(body, ((big - body.width) // 2, (big - body.height) // 2))
    return np.asarray(shape) > 127


def distance(inside: np.ndarray) -> np.ndarray:
    """In pixels of the large picture, to the closest one that is outside."""
    ys, xs = np.nonzero(~inside & (np.roll(inside, 1, 0) | np.roll(inside, -1, 0) | np.roll(inside, 1, 1) | np.roll(inside, -1, 1)))
    edge = np.stack([ys, xs], 1).astype(np.float32)
    grid = np.stack(np.meshgrid(np.arange(MORE // 2, inside.shape[0], MORE), np.arange(MORE // 2, inside.shape[1], MORE), indexing="ij"), -1).astype(np.float32)
    far = np.full(grid.shape[:2], np.inf, np.float32)
    for part in np.array_split(edge, 24):
        far = np.minimum(far, ((grid[:, :, None, :] - part[None, None]) ** 2).sum(-1).min(-1))
    far = np.sqrt(far)
    return np.where(inside[MORE // 2::MORE, MORE // 2::MORE], far, -far) / MORE


def thin(shape: np.ndarray) -> np.ndarray:
    """Zhang and Suen: the middle line of the strokes."""
    a = shape.astype(np.uint8)
    while True:
        gone = 0
        for step in (0, 1):
            p = [np.roll(a, s, (0, 1)) for s in ((1, 0), (1, -1), (0, -1), (-1, -1), (-1, 0), (-1, 1), (0, 1), (1, 1))]
            count = sum(p)
            turns = sum(((p[i] == 0) & (p[(i + 1) % 8] == 1)).astype(np.uint8) for i in range(8))
            n, e, s, w = p[0], p[2], p[4], p[6]
            free = (n * e * s == 0) & (e * s * w == 0) if step == 0 else (n * e * w == 0) & (n * s * w == 0)
            drop = (a == 1) & (count >= 2) & (count <= 6) & (turns == 1) & free
            a[drop] = 0
            gone += int(drop.sum())
        if not gone:
            return a.astype(bool)


def points(inside: np.ndarray, gap: float) -> list[tuple[float, float]]:
    small = inside[::MORE, ::MORE]
    ys, xs = np.nonzero(thin(small))
    spots = np.stack([xs, ys], 1) - CELL / 2
    spots = spots[np.abs(spots).max(1).argsort()[::-1]]  # The ends first.
    taken = []
    for spot in spots:
        if all(np.hypot(*(spot - other)) >= gap * SIDE for other in taken):
            taken.append(spot)
    return [(float(x) / SIDE * 2, float(y) / SIDE * 2) for x, y in taken]


sheet = np.zeros((CELL * 2, CELL * 4), np.uint8)
lines = []
for i, (glyph, gap) in enumerate(GLYPHS.items()):
    inside = picture(glyph)
    field = np.clip(128 + distance(inside) * 127 / REACH, 0, 255).astype(np.uint8)
    y, x = i // 4 * CELL, i % 4 * CELL
    sheet[y:y + CELL, x:x + CELL] = field
    spots = points(inside, gap)
    lines.append(f'\t"{glyph}": [' + ", ".join(f"{a:.2f}, {b:.2f}" for a, b in spots) + "],")
    print(glyph, len(spots))
Image.fromarray(sheet).save(OUT / "glyphs.png", optimize=True)
(OUT / "writing.gd").write_text(f"""extends RefCounted
## Written by tools/blows.py: points along the strokes of a character, x to the right and y to the player, both from -1 to 1.
## glyphs.png has the same characters in cells, in the order of ORDER, {SIDE} of {CELL} pixels high.

const ORDER := "{''.join(GLYPHS)}"
const SHARE := {SIDE}.0 / {CELL}.0
const SPOTS := {{
""" + "\n".join(lines) + "\n}\n", encoding="utf-8")
