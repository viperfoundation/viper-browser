"""Preview sheet: 4 finalists large + 180 + 60 px, and a mock iPhone home-screen row beside the Messenger icon
on light and dark wallpaper. Output: ~/Desktop/viper-browser-icons-v2.png"""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
MSG = os.path.join(HERE, '../../../../Viper/Assets.xcassets/AppIcon.appiconset/Icon-1024.png')
FIN = [('1 Portal globe', 'concept-1-portal-globe.png'), ('2 Rift', 'concept-2-rift.png'),
       ('3 Gateway ring', 'concept-3-ring-portal.png'), ('5 TON-blue globe', 'concept-5-ton-blue.png')]
OUT = os.path.expanduser('~/Desktop/viper-browser-icons-v2.png')
FONT = '/System/Library/Fonts/Helvetica.ttc'


def font(sz):
    try:
        return ImageFont.truetype(FONT, sz)
    except OSError:
        return ImageFont.load_default()


def rounded(path, size):
    """iOS-style mask (rounded rect at 22.4 %), drawn 4x then downsampled."""
    im = Image.open(path).convert('RGB').resize((size, size), Image.LANCZOS)
    m = Image.new('L', (size * 4, size * 4), 0)
    ImageDraw.Draw(m).rounded_rectangle([0, 0, size * 4 - 1, size * 4 - 1], radius=int(size * 4 * 0.224), fill=255)
    im.putalpha(m.resize((size, size), Image.LANCZOS))
    return im


def wallpaper(w, h, dark):
    y = np.linspace(0, 1, h)[:, None, None]
    x = np.linspace(0, 1, w)[None, :, None]
    if dark:
        a, b = np.array([18, 22, 40]), np.array([50, 20, 60])
    else:
        a, b = np.array([235, 205, 190]), np.array([170, 205, 240])
    img = a * (1 - y) * (1 - x * 0.3) + b * (y + x * 0.3) / 1.3
    return Image.fromarray(np.clip(img, 0, 255).astype(np.uint8).repeat(1, 0), 'RGB')


W = 2200
BIG, MID, SMALL = 420, 180, 60
col = W // 4
H = 80 + BIG + 40 + MID + 30 + 120 + 2 * 300 + 60
sheet = Image.new('RGB', (W, H), (28, 28, 30))
d = ImageDraw.Draw(sheet)
d.text((40, 24), 'Viper Browser icon v2: built from the Viper Messenger logo', fill=(235, 235, 235), font=font(36))

y0 = 80
for i, (label, f) in enumerate(FIN):
    x = i * col + (col - BIG) // 2
    sheet.paste(Image.open(os.path.join(HERE, f)).convert('RGB').resize((BIG, BIG), Image.LANCZOS), (x, y0))
    y1 = y0 + BIG + 40
    r = rounded(os.path.join(HERE, f), MID)
    sheet.paste(r, (x, y1), r)
    r = rounded(os.path.join(HERE, f), SMALL)
    sheet.paste(r, (x + MID + 40, y1 + MID - SMALL), r)
    d.text((x, y1 + MID + 10), label, fill=(220, 220, 220), font=font(30))

# home-screen rows: Messenger + 4 finalists, app-icon size 60 pt shown at 2x = 120 px, plus a real 60 px row
y = y0 + BIG + 40 + MID + 70
for dark in (False, True):
    wp = wallpaper(W - 80, 280, dark)
    sheet.paste(wp, (40, y))
    dd = ImageDraw.Draw(sheet)
    names = [('Viper', MSG)] + [(l.split(' ', 1)[0] + ' Browser', os.path.join(HERE, f)) for l, f in FIN]
    tc = (20, 20, 20) if not dark else (240, 240, 240)
    for j, (n, p) in enumerate(names):
        x = 80 + j * 190
        r = rounded(p, 120)
        sheet.paste(r, (x, y + 40), r)
        dd.text((x + 60, y + 172), n, fill=tc, font=font(22), anchor='mt')
    for j, (n, p) in enumerate(names):
        x = 1100 + j * 90
        r = rounded(p, 60)
        sheet.paste(r, (x, y + 100), r)
    dd.text((1100, y + 40), '60 px (actual)', fill=tc, font=font(24))
    y += 300

sheet.save(OUT)
print('wrote', OUT, sheet.size)
