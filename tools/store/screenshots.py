#!/usr/bin/env python3
"""Google Play phone screenshots (1080 x 1920 PNG): headline + app screen in a phone frame.

1. Make the raw screens (real app, 1080 x 2340):
     TZ=Africa/Mogadishu SALAAD_STORE=build/store_raw SALAAD_STORE_LANG=en \
       flutter test test/store_shots_test.dart
2. Frame them:
     python3 tools/store/screenshots.py en
   Output: store/screenshots/<lang>/01_....png

Needs Pillow and the Poppins font (Google Fonts, OFL). Captions are below; keep them short.
"""
import os, random, sys
from PIL import Image, ImageDraw, ImageFont, ImageFilter

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
LANG = sys.argv[1] if len(sys.argv) > 1 else 'en'
RAW = os.path.join(ROOT, 'build', 'store_raw', LANG)
OUT = os.path.join(ROOT, 'store', 'screenshots', LANG)
FONTS = os.environ.get('POPPINS_DIR', '/usr/share/fonts/truetype/google-fonts/')

# (raw file, headline, subline). Simple English.
SHOTS = {
    'en': [
        ('1_home', 'Never miss a prayer', 'Accurate times for your city, even offline'),
        ('2_athan', 'The Athan, right on time', 'Choose a muezzin for each prayer'),
        ('3_qibla', 'Find the Qibla anywhere', 'A clear compass that points to the Kaaba'),
        ('4_daily', 'Ayah and Dua of the Day', "From the Qur'an, with the meaning"),
        ('5_radio', 'Live Quran Radio', '11 reciters, day and night'),
        ('6_timetable', 'Monthly timetable', 'Every prayer time for the month'),
        ('7_languages', 'Speaks your language', 'English, Arabic, Somali, Oromo, Amharic'),
        ('8_reliability', 'Made to be reliable', 'The Athan plays even when your phone sleeps'),
    ],
}

W, H = 1080, 1920
NAVY = [(0x1B, 0x38, 0x54), (0x11, 0x20, 0x3A), (0x0B, 0x12, 0x20)]
GOLD = (227, 183, 92)


def background(seed):
    img = Image.new('RGB', (W, H))
    px = img.load()
    c1, c2, c3 = NAVY
    for y in range(H):
        for x in range(W):
            t = (x * 0.35 + y) / (W * 0.35 + H)
            a, b, u = (c1, c2, t / 0.5) if t < 0.5 else (c2, c3, (t - 0.5) / 0.5)
            px[x, y] = tuple(int(a[i] + (b[i] - a[i]) * u) for i in range(3))
    img = img.convert('RGBA')
    random.seed(seed)
    stars = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(stars)
    for _ in range(90):
        x, y = random.randint(0, W), random.randint(0, 520)
        r = random.choice([1, 1, 1.5, 2, 2.5])
        d.ellipse([x - r, y - r, x + r, y + r], fill=(255, 255, 255, random.randint(40, 130)))
    img = Image.alpha_composite(img, stars)
    glow = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse([W // 2 - 420, 700, W // 2 + 420, 1700], fill=GOLD + (55,))
    return Image.alpha_composite(img, glow.filter(ImageFilter.GaussianBlur(160)))


def status_bar(width, color, dark_text):
    """A simple Android status bar: time on the left, signal and battery on the right."""
    h = int(width * 24 / 360)
    bar = Image.new('RGBA', (width, h), color)
    d = ImageDraw.Draw(bar)
    ink = (20, 24, 32) if dark_text else (240, 240, 240)
    f = ImageFont.truetype(FONTS + 'Poppins-Medium.ttf', int(h * 0.5))
    d.text((int(h * 0.75), h // 2), '5:02', font=f, fill=ink, anchor='lm')
    s = h / 24
    x = width - int(16 * s)
    # battery
    d.rounded_rectangle([x - 18 * s, h / 2 - 5 * s, x, h / 2 + 5 * s], radius=2 * s, fill=ink)
    d.rectangle([x, h / 2 - 2 * s, x + 1.6 * s, h / 2 + 2 * s], fill=ink)
    x -= 26 * s
    # signal
    for i in range(4):
        bh = (3 + i * 2.5) * s
        d.rectangle([x + i * 3.6 * s, h / 2 + 5 * s - bh, x + i * 3.6 * s + 2.4 * s, h / 2 + 5 * s], fill=ink)
    x -= 18 * s
    # wifi
    cx, cy = x + 6 * s, h / 2 + 5 * s
    for r in (11, 7.5, 4):
        d.pieslice([cx - r * s, cy - r * s, cx + r * s, cy + r * s], 225, 315, fill=ink if r == 4 else None,
                   outline=None)
        if r != 4:
            d.arc([cx - r * s, cy - r * s, cx + r * s, cy + r * s], 225, 315, fill=ink, width=max(1, int(1.8 * s)))
    return bar


def phone(raw, screen_w):
    shot = Image.open(raw).convert('RGBA')
    sw = screen_w
    sh = int(shot.height * sw / shot.width)
    shot = shot.resize((sw, sh), Image.LANCZOS)
    top = shot.getpixel((sw // 2, 2))
    bar = status_bar(sw, top, sum(top[:3]) > 380)
    screen = Image.new('RGBA', (sw, sh + bar.height))
    screen.paste(bar, (0, 0))
    screen.paste(shot, (0, bar.height))
    bez, rad = 16, 64
    fw, fh = sw + 2 * bez, screen.height + 2 * bez
    frame = Image.new('RGBA', (fw, fh), (0, 0, 0, 0))
    d = ImageDraw.Draw(frame)
    d.rounded_rectangle([0, 0, fw - 1, fh - 1], radius=rad + bez, fill=(10, 14, 22, 255))
    d.rounded_rectangle([1, 1, fw - 2, fh - 2], radius=rad + bez - 1, outline=(70, 82, 102, 255), width=2)
    mask = Image.new('L', screen.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, sw - 1, screen.height - 1], radius=rad, fill=255)
    frame.paste(screen, (bez, bez), mask)
    # camera hole
    cx = fw // 2
    ImageDraw.Draw(frame).ellipse([cx - 9, bez + 12, cx + 9, bez + 30], fill=(10, 14, 22, 255))
    return frame


def fit(draw, text, path, size, max_w):
    while size > 30:
        f = ImageFont.truetype(path, size)
        if draw.textlength(text, font=f) <= max_w:
            return f
        size -= 2
    return ImageFont.truetype(path, size)


def make(i, name, head, sub):
    img = background(i)
    d = ImageDraw.Draw(img)
    fh = fit(d, head, FONTS + 'Poppins-Bold.ttf', 76, W - 120)
    fs = fit(d, sub, FONTS + 'Poppins-Regular.ttf', 38, W - 140)
    d.text((W // 2, 170), head, font=fh, fill=(255, 255, 255), anchor='mm')
    d.text((W // 2, 262), sub, font=fs, fill=(214, 222, 234), anchor='mm')
    d.rounded_rectangle([W // 2 - 40, 318, W // 2 + 40, 324], radius=3, fill=GOLD)
    p = phone(os.path.join(RAW, name + '.png'), 640)
    shadow = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    x, y = (W - p.width) // 2, 395
    ImageDraw.Draw(shadow).rounded_rectangle([x + 10, y + 30, x + p.width - 10, y + p.height + 20], radius=80,
                                             fill=(0, 0, 0, 150))
    img = Image.alpha_composite(img, shadow.filter(ImageFilter.GaussianBlur(30)))
    img.alpha_composite(p, (x, y))
    os.makedirs(OUT, exist_ok=True)
    out = os.path.join(OUT, f'{i:02d}_{name.split("_", 1)[1]}.png')
    img.convert('RGB').save(out, optimize=True)
    return out


if __name__ == '__main__':
    for i, (name, head, sub) in enumerate(SHOTS[LANG], 1):
        print(make(i, name, head, sub))
