"""The two sheets every machine shares: tile.png (wear, repeats) and marks.png (stencils, one channel).
python3 blender/art2-b/sheets.py"""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter

HERE = Path(__file__).resolve().parents[2] / 'game'
rng = np.random.default_rng(7)


def noise(size, fx, fy=None):
    """Periodic value noise from a random grid, smooth."""
    fy = fy or fx
    g = Image.fromarray(np.tile(rng.random((fy, fx)).astype('f4'), (3, 3)), 'F').resize((size*3, size*3), Image.BICUBIC)
    return np.asarray(g)[size:2*size, size:2*size]


def fbm(size, fx, fy=None, octaves=5, gain=.5):
    fy = fy or fx
    out, total = 0, 0
    for k in range(octaves):
        if max(fx, fy) << k > size:
            break
        out = out + gain**k * noise(size, fx << k, fy << k)
        total += gain**k
    return out / total


def level(a):
    """Uniform histogram, so thresholds in the shader are shares of the area."""
    order = np.argsort(np.argsort(a.ravel(), kind='stable'), kind='stable')
    return (order / (a.size - 1)).reshape(a.shape)


def cells(size, n):
    p = rng.random((n, 2)) * size
    y, x = np.mgrid[0:size, 0:size]
    d = np.full((size, size), 1e9)
    for q in p:
        dx = np.abs(x - q[0])
        dy = np.abs(y - q[1])
        d = np.minimum(d, np.minimum(dx, size - dx)**2 + np.minimum(dy, size - dy)**2)
    return np.sqrt(d)


S = 512
cloud = level(fbm(S, 4))
chip = level(.62*level(cells(S, 420)) + .55*fbm(S, 16, octaves=4))
grain = level(fbm(S, 64, octaves=3) + .9*(fbm(S, 5, 128, 2) > .60) * fbm(S, 8))
streak = level(fbm(S, 48, 2, 3) + .35*fbm(S, 8, 3, 3))
Image.fromarray((np.dstack([cloud, chip, grain, streak])*255).astype('u1'), 'RGBA').save(HERE/'art2b/tile.png')

M = 1024
cell = M // 4
sheet = Image.new('L', (M, M), 0)
pen = ImageDraw.Draw(sheet)


def stencil(text, box, gap=.045):
    """Brushed through a cut plate: the heavy face with bridges across it."""
    x0, y0, x1, y1 = box
    w, h = x1 - x0, y1 - y0
    face = lambda s: ImageFont.truetype(str(HERE/'fonts/sans.ttf'), s)
    size = 40
    while True:
        b = face(size + 4).getbbox(text)
        if b[2] - b[0] > w*.88 or b[3] - b[1] > h*.84:
            break
        size += 4
    b = face(size).getbbox(text)
    im = Image.new('L', (w, h), 0)
    d = ImageDraw.Draw(im)
    d.text(((w - b[2] + b[0])/2 - b[0], (h - b[3] + b[1])/2 - b[1]), text, 255, font=face(size), stroke_width=max(1, size//26), stroke_fill=255)
    for k in (.36, .68):
        d.line([(w*k + h*.05, 0), (w*k - h*.05, h)], fill=0, width=max(3, int(h*gap)))
    sheet.paste(im, (x0, y0))


# Row 0 and 1: stencils. Row 2: hazard stripes. Row 3: bars, arrow, crossed ring, serial.
for i, t in enumerate(['柒', '叁', '危', '炉']):
    stencil(t, (i*cell, 0, (i+1)*cell, cell))
for i, t in enumerate(['七号', '重甲', '高温', '勿近']):
    stencil(t, (i*cell, cell, (i+1)*cell, 2*cell))
for x in range(-256, M + 64, 128):
    pen.polygon([(x, 3*cell - 1), (x + 64, 3*cell - 1), (x + 64 + 128, 2*cell), (x + 128, 2*cell)], fill=255)
for k in range(3):
    pen.rectangle((24 + k*76, 3*cell + 24, 24 + k*76 + 44, M - 24), fill=255)
pen.polygon([(cell + 128, 3*cell + 20), (2*cell - 20, 3*cell + 150), (cell + 165, 3*cell + 150), (cell + 165, M - 20), (cell + 91, M - 20), (cell + 91, 3*cell + 150), (cell + 20, 3*cell + 150)], fill=255)
pen.ellipse((2*cell + 16, 3*cell + 16, 3*cell - 16, M - 16), outline=255, width=26)
pen.line((2*cell + 128, 3*cell + 50, 2*cell + 128, M - 50), fill=255, width=22)
pen.line((2*cell + 50, 3*cell + 128, 3*cell - 50, 3*cell + 128), fill=255, width=22)
stencil('甲字〇七', (3*cell, 3*cell + 64, M, 3*cell + 192), .03)
sheet.filter(ImageFilter.GaussianBlur(.8)).save(HERE/'art2b/marks.png')
