#!/usr/bin/env python3
"""Draws the digits of the damage numbers and bakes them as a distance field: python3 tools/digits.py
Twelve cells of 48 x 64: 0 to 9, minus, plus. 0.5 is the edge of a stroke, brighter is inside. Needs numpy and Pillow."""
from pathlib import Path

import numpy as np
from PIL import Image

# On a grid of 4 x 6, cut corners like the plates of the mechs.
LOOP = [(1, 0), (3, 0), (4, 1), (4, 5), (3, 6), (1, 6), (0, 5), (0, 1), (1, 0)]
SIX = [(3.6, 0), (1, 0), (0, 1), (0, 5), (1, 6), (3, 6), (4, 5), (4, 3.6), (3, 2.6), (0, 2.6)]
GLYPHS = [
    [LOOP],
    [[(0.7, 1.3), (2.2, 0), (2.2, 6)]],
    [[(0, 1), (1, 0), (3, 0), (4, 1), (4, 2.2), (0, 6), (4.1, 6)]],
    [[(0, 0.9), (0.9, 0), (3, 0), (4, 1), (4, 2), (3, 2.9), (1.4, 2.9)], [(3, 2.9), (4, 3.9), (4, 5), (3, 6), (0.9, 6), (0, 5.1)]],
    [[(3, 6), (3, 0), (0, 4.2), (4.3, 4.2)]],
    [[(3.9, 0), (0.2, 0), (0, 2.5), (3, 2.5), (4, 3.5), (4, 5), (3, 6), (0, 6)]],
    [SIX],
    [[(0, 0), (4, 0), (4, 0.8), (1.6, 6)]],
    [[(1, 0), (3, 0), (3.8, 0.9), (3.8, 2), (3, 2.8), (1, 2.8), (0.2, 2), (0.2, 0.9), (1, 0)],
     [(1, 2.8), (0, 3.8), (0, 5), (1, 6), (3, 6), (4, 5), (4, 3.8), (3, 2.8)]],
    [[(4 - x, 6 - y) for x, y in SIX]],
    [[(0.5, 3), (3.5, 3)]],
    [[(0.5, 3), (3.5, 3)], [(2, 1.5), (2, 4.5)]],
]
CELL = (48, 64)
UNIT = 6.5  # Pixels for one step of the grid.
HALF = 0.56  # Half the width of a stroke, in steps.
SPREAD = 9.0  # Pixels from the edge to black.
LEAN = 0.13

height, width = CELL[1], CELL[0]
y, x = np.mgrid[0:height, 0:width] + 0.5
gy = (y - height / 2) / UNIT + 3
gx = (x - width / 2) / UNIT + 2 + LEAN * (gy - 3)
cells = []
for strokes in GLYPHS:
    near = np.full(x.shape, 99.0)
    for line in strokes:
        for (ax, ay), (bx, by) in zip(line, line[1:]):
            dx, dy = bx - ax, by - ay
            t = np.clip(((gx - ax) * dx + (gy - ay) * dy) / (dx * dx + dy * dy), 0, 1)
            near = np.minimum(near, np.hypot(gx - ax - t * dx, gy - ay - t * dy))
    cells.append(np.clip(0.5 + (HALF - near) * UNIT / (2 * SPREAD), 0, 1))
sheet = Image.fromarray((np.hstack(cells) * 255).round().astype("uint8"))
path = Path(__file__).resolve().parent.parent / "game" / "feel" / "digits.png"
sheet.save(path)
print(path, sheet.size)
