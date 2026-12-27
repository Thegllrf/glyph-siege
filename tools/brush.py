"""Draws the eight strokes of 永 for the page 永字八法: game/strokes/ink/*.png and game/strokes/shapes.gd.

  uv run --with numpy --with scipy --with pillow python tools/brush.py [folder for a picture to look at]

Every stroke is an outline of our own on a square of 1000 x 1000 (y down), no font is used. From the outline come
the shape for the red model and the mouse, and a picture of the ink with the hairs of the brush along the stroke.
"""
import pathlib
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage
from scipy.spatial import cKDTree

GAME = pathlib.Path(__file__).resolve().parent.parent / "game/strokes"
SIZE = 1000
FINE = 2 # Pixels for one unit while drawing. The finished pictures have one.
ROOM = 14 # Units around a stroke, for the soft edge.
PAPER = 512
# How far the hairs of the brush run dry towards the end.
DRY = {"点": 0.1, "横": 0.25, "竖": 0.0, "钩": 0.35, "提": 0.3, "长撇": 0.75, "短撇": 0.6, "捺": 0.55}

# Outline, with the corners marked by a third value, and the way of the brush from the first touch to the end.
STROKES = {
    "点": ([(418, 92, 1), (462, 96), (520, 118), (572, 152), (600, 186), (603, 214), (584, 236), (552, 232), (512, 204), (470, 158), (436, 118)],
           [(425, 98), (500, 148), (588, 220)]),
    "横": ([(268, 326, 1), (300, 322), (352, 318), (420, 306), (480, 292), (522, 278), (556, 280, 1), (566, 318), (540, 336, 1), (480, 344), (410, 358), (350, 374), (318, 380), (294, 364), (278, 342)],
           [(272, 340), (400, 334), (560, 304)]),
    "竖": ([(498, 288, 1), (520, 270), (548, 264), (578, 282), (590, 304), (584, 340), (580, 440), (580, 600), (584, 740), (586, 820), (574, 872), (552, 908), (530, 922, 1), (508, 880), (498, 820), (500, 700), (504, 560), (504, 420), (502, 330)],
           [(530, 270), (542, 600), (540, 915)]),
    "钩": ([(506, 772), (502, 812), (494, 834), (470, 836), (430, 818), (378, 786, 1), (400, 826), (440, 866), (480, 900), (512, 922), (536, 924), (560, 900), (578, 860), (585, 806), (578, 762), (544, 742)],
           [(560, 850), (500, 870), (380, 788)]),
    "提": ([(120, 452, 1), (158, 456), (214, 448), (290, 430), (352, 410), (392, 394), (424, 392, 1), (440, 420), (426, 446, 1), (376, 452), (310, 468), (240, 488), (190, 506), (160, 508), (138, 486)],
           [(126, 466), (280, 460), (432, 418)]),
    "长撇": ([(392, 396, 1), (420, 386), (448, 402), (452, 428), (432, 482), (388, 566), (322, 656), (240, 736), (150, 794), (70, 826, 1), (142, 772), (214, 702), (278, 618), (328, 530), (356, 466), (370, 430)],
           [(420, 392), (380, 520), (270, 670), (72, 824)]),
    "短撇": ([(762, 262, 1), (800, 272), (836, 296), (850, 322), (836, 346), (792, 382), (724, 426), (650, 464), (574, 494, 1), (628, 448), (686, 396), (732, 346), (758, 304)],
           [(800, 280), (740, 374), (576, 492)]),
    "捺": ([(562, 400, 1), (586, 446), (630, 520), (692, 602), (766, 682), (842, 742), (912, 780), (978, 800, 1), (930, 820), (880, 846), (838, 870), (806, 872), (776, 850), (716, 782), (654, 696), (606, 610), (574, 530), (560, 462)],
           [(562, 410), (640, 580), (800, 780), (975, 802)]),
}


def smooth(points, closed, steps=14):
    """A curve through all points. It breaks at the corners."""
    count = len(points)
    result = []
    for i in range(count if closed else count - 1):
        a, b = points[i], points[(i + 1) % count]
        before = points[(i - 1) % count] if closed or i > 0 else a
        after = points[(i + 2) % count] if closed or i + 2 < count else b
        p0, p1, p2, p3 = (np.array(p[:2], float) for p in (before, a, b, after))
        if len(a) > 2:
            p0 = p1 - (p2 - p1)
        if len(b) > 2:
            p3 = p2 + (p2 - p1)
        # Centripetal, so that close points make no loops.
        t = [0.0]
        for u, v in ((p0, p1), (p1, p2), (p2, p3)):
            t.append(t[-1] + max(np.linalg.norm(v - u), 1e-6) ** 0.5)
        for k in range(steps):
            at = t[1] + (t[2] - t[1]) * k / steps
            a1 = (t[1] - at) / (t[1] - t[0]) * p0 + (at - t[0]) / (t[1] - t[0]) * p1
            a2 = (t[2] - at) / (t[2] - t[1]) * p1 + (at - t[1]) / (t[2] - t[1]) * p2
            a3 = (t[3] - at) / (t[3] - t[2]) * p2 + (at - t[2]) / (t[3] - t[2]) * p3
            b1 = (t[2] - at) / (t[2] - t[0]) * a1 + (at - t[0]) / (t[2] - t[0]) * a2
            b2 = (t[3] - at) / (t[3] - t[1]) * a2 + (at - t[1]) / (t[3] - t[1]) * a3
            result.append((t[2] - at) / (t[2] - t[1]) * b1 + (at - t[1]) / (t[2] - t[1]) * b2)
    if not closed:
        result.append(np.array(points[-1][:2], float))
    return np.array(result)


def mask(outline):
    picture = Image.new("L", (SIZE * FINE, SIZE * FINE))
    ImageDraw.Draw(picture).polygon([tuple(p * FINE) for p in outline], fill=255)
    return np.asarray(picture, float) / 255


def noise(shape, scale, dice):
    """Soft noise from -1 to 1, with another scale in each direction."""
    grid = dice.standard_normal(shape)
    soft = ndimage.gaussian_filter(grid, scale, mode="wrap")
    return np.clip(soft / (soft.std() * 2.5), -1, 1)


def crop(picture, box):
    (x0, y0), (x1, y1) = box
    return np.pad(picture, FINE * 60)[(y0 + 60) * FINE:(y1 + 60) * FINE, (x0 + 60) * FINE:(x1 + 60) * FINE]


def ink(name, outline, way, whole, written, dice):
    """The opacity of one stroke written with full ink. `whole` is the character, whose inner edges stay
    without a rim, and `written` what lies there already: the ink of two strokes must not add up in the joints."""
    box = (np.floor(outline.min(0)).astype(int) - ROOM, np.ceil(outline.max(0)).astype(int) + ROOM)
    (x0, y0), (x1, y1) = box
    shape = crop(mask(outline), box)
    rows, columns = np.indices(shape.shape) / FINE + np.array([y0, x0])[:, None, None]
    # Where each pixel lies along the way of the brush and beside it.
    path = smooth(way, False, 60)
    run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))])
    _, near = cKDTree(path).query(np.stack([columns, rows], -1).reshape(-1, 2))
    near = near.reshape(shape.shape)
    step = np.gradient(path, axis=0)
    step /= np.linalg.norm(step, axis=1)[:, None]
    beside = (columns - path[near, 0]) * -step[near, 1] + (rows - path[near, 1]) * step[near, 0]
    along = run[near]
    share = along / run[-1]
    inside = ndimage.distance_transform_edt(shape > 0.5) / FINE
    # Every hair leaves a line of its own. It is wide awake at the start and dry at the end.
    hairs = noise((1024, 256), (64, 1.0), dice)
    line = ndimage.map_coordinates(hairs, [along.ravel() * 1.1 % 1023, (beside.ravel() + 128) % 255], order=1, mode="wrap").reshape(shape.shape)
    grain = noise(shape.shape, 1.6 * FINE, dice)
    cloud = noise(shape.shape, 26 * FINE, dice)
    thirst = DRY[name] * np.clip((share - 0.42) / 0.58, 0, 1) ** 1.4
    gap = np.clip((line * 0.8 + grain * 0.2 - (0.98 - thirst * 1.2)) * 5, 0, 1) * np.clip(inside / 5, 0, 1)
    # Thin ink pools at the edge and lies in clouds within.
    rim = np.exp(-np.clip(ndimage.distance_transform_edt(crop(whole, box) > 0.5) / FINE - 2, 0, None) / 3.5)
    body = 0.80 + 0.07 * cloud + 0.05 * line + 0.18 * rim
    # The edge is a little rough, more where the brush is dry.
    ragged = ndimage.gaussian_filter(shape, 1.0 * FINE) + 0.22 * noise(shape.shape, 2.2 * FINE, dice) * (0.5 + thirst)
    edge = np.clip((ragged - 0.5) * 3.2 + 0.5, 0, 1) * (ndimage.gaussian_filter(shape, 2.0 * FINE) > 0.12)
    result = np.clip(body, 0, 1) * edge * (1 - 0.92 * gap) * (1 - 0.65 * crop(written, box))
    full = np.pad(written, FINE * 60)
    part = full[(y0 + 60) * FINE:(y1 + 60) * FINE, (x0 + 60) * FINE:(x1 + 60) * FINE]
    part[:] = np.maximum(part, edge)
    written[:] = full[FINE * 60:-FINE * 60, FINE * 60:-FINE * 60]
    small = result.reshape(result.shape[0] // FINE, FINE, result.shape[1] // FINE, FINE).mean((1, 3))
    return small, (int(x0), int(y0))


def paper(dice):
    """A tile of rice paper: clouds, fibres and a few flecks of bark."""
    shape = (PAPER, PAPER)
    light = 0.022 * noise(shape, 40, dice) + 0.012 * noise(shape, 1.0, dice)
    fibre = Image.new("L", (PAPER * 3, PAPER * 3), 0)
    pen = ImageDraw.Draw(fibre)
    for i in range(150):
        at, turn = dice.random(2) * PAPER, dice.random() * 6.28
        points = []
        for k in range(12):
            points.append(tuple(at + PAPER))
            turn += dice.normal() * 0.22
            at = at + np.array([np.cos(turn), np.sin(turn)]) * dice.uniform(3, 8)
        for x in (-PAPER, 0, PAPER):
            for y in (-PAPER, 0, PAPER):
                pen.line([(a + x, b + y) for a, b in points], fill=int(dice.uniform(60, 190)), width=1)
    fibre = np.asarray(fibre, float)[PAPER:2 * PAPER, PAPER:2 * PAPER] / 255
    fibre = ndimage.gaussian_filter(fibre, 0.6, mode="wrap")
    fleck = np.clip(noise(shape, 1.5, dice) - 0.975, 0, 1) * 9
    colour = np.array([240, 228, 200]) / 255
    page = colour[None, None] * (1 + light[..., None]) + 0.05 * fibre[..., None] * np.array([1, 1, 0.9])
    page -= np.clip(fleck, 0, 0.16)[..., None] * np.array([0.5, 0.75, 1.0])
    return (np.clip(page, 0, 1) * 255 + 0.5).astype("uint8")


def main():
    dice = np.random.default_rng(8)
    folder = GAME / "ink"
    folder.mkdir(parents=True, exist_ok=True)
    text = ['extends RefCounted', '## Drawn by tools/brush.py, do not edit. A square of 1000 x 1000 with 永 on it, y down.',
            '## `edge` is the outline and `way` the path of the brush, as x and y in turn. `at` is the place of the picture.', '', 'const SIZE := 1000.0', 'const LIST := {']
    pictures = {}
    whole = np.max([mask(smooth(outline, True)) for outline, _ in STROKES.values()], 0)
    written = np.zeros_like(whole)
    for number, (name, (outline, way)) in enumerate(STROKES.items(), 1):
        curve = smooth(outline, True)
        alpha, at = ink(name, curve, way, whole, written, dice)
        pictures[name] = alpha, at
        picture = np.stack([np.full(alpha.shape, 255), alpha * 255], -1).astype("uint8")
        Image.fromarray(picture, "LA").save(folder / f"{number}.png", optimize=True)
        flat = lambda points: ", ".join(str(round(float(v))) for p in points for v in p)
        text.append(f'\t"{name}": {{"picture": preload("res://strokes/ink/{number}.png"), "at": Vector2({at[0]}, {at[1]}),\n'
                    f'\t\t"edge": [{flat(smooth(outline, True, 5))}],\n\t\t"way": [{flat(smooth(way, False, 5))}]}},')
    text += ["}", ""]
    (GAME / "shapes.gd").write_text("\n".join(text), encoding="utf-8")
    sheet = paper(dice)
    Image.fromarray(sheet).save(folder / "paper.png", optimize=True)
    for path in sorted(folder.glob("*.png")):
        print(path.name, Image.open(path).size, path.stat().st_size // 1024, "KB")
    if len(sys.argv) > 1:
        look(pathlib.Path(sys.argv[1]), sheet, pictures)


def look(folder, sheet, pictures):
    """The five tones of the ink, to look at."""
    tile = np.tile(sheet, (2, 2, 1))[:SIZE, :SIZE] / 255
    pages = []
    for passes in ([0.3], [0.46], [0.66], [0.9], [1.0, 1.0, 0.9]):
        page = tile.copy()
        for alpha, (x, y) in pictures.values():
            for strength in passes:
                part = page[y:y + alpha.shape[0], x:x + alpha.shape[1]]
                a = alpha[:part.shape[0], :part.shape[1], None] * strength
                part[:] = part * (1 - a) + np.array([26, 25, 24]) / 255 * a
        pages.append(page)
    big = Image.fromarray((pages[4] * 255).astype("uint8"))
    big.save(folder / "yong-full.png")
    row = np.concatenate([page[::2, ::2] for page in pages[:4]], 1)
    Image.fromarray((row * 255).astype("uint8")).save(folder / "yong-tones.png")


if __name__ == "__main__":
    main()
