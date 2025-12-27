"""small.png: three fronts side by side, each 170 pixels high, blurred by 2 pixels, in grey."""
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageFilter

source, target = Path(sys.argv[1]), Path(sys.argv[2])
HIGH, BLUR = 170, 2


def strongest(picture):
    """The largest of the three channels: dark red on slate hardly differs in grey."""
    r, g, b = picture.split()
    return ImageChops.lighter(ImageChops.lighter(r, g), b)


sheet = Image.new("L", (1920, 1080), 46)
for i, name in enumerate(["chariot", "corpse", "giant"]):
    shot = Image.open(source / f"small_{name}.png").convert("RGB")
    plain = Image.new("RGB", shot.size, shot.getpixel((4, 4)))
    left, top, right, low = strongest(ImageChops.difference(shot, plain)).point(lambda v: 255 * (v > 22)).getbbox()
    around = (low - top) * 20 // HIGH  # A margin for the blur.
    tile = Image.new("RGB", (right - left + 2 * around, low - top + 2 * around), shot.getpixel((4, 4)))
    tile.paste(shot.crop((left, top, right, low)), (around, around))
    scale = HIGH / (low - top)
    little = tile.convert("L").resize((round(tile.width * scale), round(tile.height * scale)), Image.LANCZOS)
    little = little.filter(ImageFilter.GaussianBlur(BLUR))
    middle = 330 + i * 630
    sheet.paste(little, (middle - little.width // 2, 70))
    # Below, the same pixels larger, to look at.
    large = little.resize((round(little.width * 2.6), round(little.height * 2.6)), Image.NEAREST)
    sheet.paste(large, (middle - large.width // 2, 420))
    print(name, "on the sheet", round((right - left) * scale), "x", HIGH)
sheet.save(target)
