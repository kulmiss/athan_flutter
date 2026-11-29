#!/usr/bin/env python3
"""Google Play phone screenshots in the app's dark theme (1080 x 1920 PNG).

Each picture: a bold headline with one gold word, the real dark app screen in a
phone with a gold rim, and a pop-out close-up of the best part of that screen,
lifted above the phone so the text is large. Phones alternate left and right.

1. Raw dark screens (real app, 1080 x 2340):
     TZ=Africa/Mogadishu SALAAD_STORE=build/store_raw_dark SALAAD_STORE_LANG=en SALAAD_STORE_THEME=dark \\
       flutter test test/store_shots_test.dart
2. Frame them:
     python3 tools/store/screenshots_dark.py en [raw dir]
   Output: store/screenshots_dark/<lang>/01_....png

Needs Pillow and the Poppins font (Google Fonts, OFL).
"""
import math, os, random, sys
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
LANG = sys.argv[1] if len(sys.argv) > 1 else 'en'
RAW = os.path.join(sys.argv[2] if len(sys.argv) > 2 else os.path.join(ROOT, 'build', 'store_raw_dark'), LANG)
OUT = os.path.join(ROOT, 'store', 'screenshots_dark', LANG)
FONTS = os.environ.get('POPPINS_DIR', '/usr/share/fonts/truetype/google-fonts/')

W, H = 1080, 1920
# The app's dark theme (lib/core/theme/app_theme.dart).
BG = (0x0B, 0x12, 0x20)
CARD = (0x12, 0x1C, 0x2E)
GOLD = (0xE3, 0xB7, 0x5C)
EMERALD = (0x3F, 0xCB, 0xA6)
TEXT = (0xF2, 0xF5, 0xFA)
MUTED = (0xC9, 0xD2, 0xDF)

# (raw screen, headline line 1, line 2, gold word, subline, close-up box in the raw screen)
SHOTS = {
    'en': [
        ('1_home', 'Never miss', 'a prayer', 'prayer', 'Accurate times for your city, even offline', (30, 1030, 1050, 1530)),
        ('2_athan', 'The Athan,', 'right on time', 'Athan,', 'Choose the Athan for each prayer', (30, 1030, 1050, 1400)),
        ('3_qibla', 'Find the Qibla', 'anywhere', 'Qibla', 'A clear compass that points to the Kaaba', (30, 1790, 1050, 2040)),
        ('4_daily', 'Ayah and Dua', 'of the Day', 'Ayah', "From the Qur'an, with the meaning", (30, 290, 1050, 1215)),
        ('5_radio', 'Live', 'Quran Radio', 'Quran', '11 reciters, day and night', (30, 1360, 1050, 2032)),
        ('6_timetable', 'The whole month', 'at a glance', 'month', 'Every prayer time, every day', (0, 120, 1080, 972)),
        ('7_languages', 'Speaks', 'your language', 'language', 'English, Arabic, Somali, Amharic, Oromo', (30, 420, 1050, 1595)),
        ('8_reliability', 'Made to be', 'reliable', 'reliable', 'The Athan plays even when your phone sleeps', (30, 1560, 1050, 2025)),
    ],
}

HEAD_Y = 96            # top of the headline
PHONE_TOP = 520
SCREEN_W = 700          # phone screen width on the picture
CALLOUT_W = 900         # close-up width (larger than the phone's screen scale)
PHONE_Y0 = {'4_daily': 80}  # start the phone screen lower on these raw screens


def font(name, size):
    return ImageFont.truetype(FONTS + name, size)


def radial(size, center, radius, color, alpha):
    layer = Image.new('RGBA', size, (0, 0, 0, 0))
    ImageDraw.Draw(layer).ellipse([center[0] - radius, center[1] - radius, center[0] + radius, center[1] + radius],
                                   fill=color + (alpha,))
    return layer.filter(ImageFilter.GaussianBlur(radius * 0.45))


def background(i, phone_left):
    img = Image.new('RGBA', (W, H), BG + (255,))
    # Soft emerald and gold light, on opposite sides each time.
    gx = 230 if phone_left else W - 230
    img = Image.alpha_composite(img, radial((W, H), (W - gx, 260), 520, EMERALD, 70))
    img = Image.alpha_composite(img, radial((W, H), (gx, 1300), 640, GOLD, 60))
    rnd = random.Random(i)
    d = ImageDraw.Draw(img)
    for _ in range(80):
        x, y, r = rnd.randint(0, W), rnd.randint(0, 470), rnd.choice([1, 1.2, 1.6, 2.2])
        d.ellipse([x - r, y - r, x + r, y + r], fill=(255, 255, 255, rnd.randint(50, 170)))
    # Girih-style eight-pointed stars (original pattern), faint gold.
    pat = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    pd = ImageDraw.Draw(pat)
    for cx, cy, R in ((gx, 1250, 560), (W - gx, 330, 230)):
        for rot in (0, 22.5):
            pts = [(cx + R * math.cos(math.radians(rot + k * 135 - 90)), cy + R * math.sin(math.radians(rot + k * 135 - 90))) for k in range(8)]
            pd.line(pts + [pts[0]], fill=GOLD + (34,), width=3)
    img = Image.alpha_composite(img, pat)
    return img


def crescent(img, phone_left):
    mx, my, r = (W - 110 if phone_left else 110), 72, 34
    off = 20 if phone_left else -20
    mask = Image.new('L', (W, H), 0)
    md = ImageDraw.Draw(mask)
    md.ellipse([mx - r, my - r, mx + r, my + r], fill=255)
    md.ellipse([mx - r + off, my - r - 8, mx + r + off - 4, my + r - 12], fill=0)
    img.paste(Image.new('RGBA', (W, H), GOLD + (255,)), (0, 0), mask)


def headline(img, l1, l2, gold, sub, left):
    d = ImageDraw.Draw(img)
    fb = font('Poppins-Bold.ttf', 92)
    # shrink to fit
    while max(d.textlength(l1, font=fb), d.textlength(l2, font=fb)) > W - 140:
        fb = font('Poppins-Bold.ttf', fb.size - 4)
    x0 = 70 if left else None
    y = HEAD_Y
    for line in (l1, l2):
        words = line.split(' ')
        widths = [d.textlength(w + ' ', font=fb) for w in words]
        total = sum(widths) - d.textlength(' ', font=fb)
        x = x0 if left else W - 70 - total
        for w, wd in zip(words, widths):
            d.text((x, y), w, font=fb, fill=GOLD if w == gold else TEXT)
            x += wd
        y += int(fb.size * 1.12)
    fs = font('Poppins-Medium.ttf', 38)
    while d.textlength(sub, font=fs) > W - 140:
        fs = font('Poppins-Medium.ttf', fs.size - 2)
    sx = 70 if left else W - 70 - d.textlength(sub, font=fs)
    d.text((sx, y + 14), sub, font=fs, fill=MUTED)
    bx = 72 if left else W - 72 - 90
    d.rounded_rectangle([bx, y + 82, bx + 90, y + 90], radius=4, fill=GOLD)


def phone(raw):
    shot = Image.open(raw).convert('RGBA')
    y0 = PHONE_Y0.get(os.path.basename(raw)[:-4], 0)
    shot = shot.crop((0, y0, shot.width, shot.height))
    scale = SCREEN_W / shot.width
    vis = int((H - PHONE_TOP) / scale) + 40
    crop = shot.crop((0, 0, shot.width, min(shot.height, vis))).resize((SCREEN_W, int(min(vis, shot.height) * scale)), Image.LANCZOS)
    bez, rad = 16, 64
    fw, fh = SCREEN_W + 2 * bez, crop.height + bez + rad
    frame = Image.new('RGBA', (fw, fh), (0, 0, 0, 0))
    d = ImageDraw.Draw(frame)
    d.rounded_rectangle([0, 0, fw - 1, fh + rad], radius=rad + bez, fill=(5, 8, 15, 255))
    d.rounded_rectangle([0, 0, fw - 1, fh + rad], radius=rad + bez, outline=GOLD + (255,), width=4)
    mask = Image.new('L', crop.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, crop.width - 1, crop.height + rad], radius=rad, fill=255)
    frame.paste(crop, (bez, bez), mask)
    d.ellipse([fw // 2 - 9, bez + 11, fw // 2 + 9, bez + 29], fill=(5, 8, 15, 255))
    return frame


def callout(raw, box):
    shot = Image.open(raw).convert('RGBA').crop(box)
    s = CALLOUT_W / shot.width
    shot = shot.resize((CALLOUT_W, int(shot.height * s)), Image.LANCZOS)
    pad, rad = 0, 40
    card = Image.new('RGBA', (shot.width, shot.height), (0, 0, 0, 0))
    mask = Image.new('L', shot.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, shot.width - 1, shot.height - 1], radius=rad, fill=255)
    card.paste(shot, (0, 0), mask)
    ImageDraw.Draw(card).rounded_rectangle([1, 1, shot.width - 2, shot.height - 2], radius=rad, outline=GOLD + (255,), width=4)
    return card


def glow_shadow(size, box, rad, color, alpha, blur):
    layer = Image.new('RGBA', size, (0, 0, 0, 0))
    ImageDraw.Draw(layer).rounded_rectangle(box, radius=rad, fill=color + (alpha,))
    return layer.filter(ImageFilter.GaussianBlur(blur))


def make(i, name, l1, l2, gold, sub, box):
    phone_left = i % 2 == 0
    img = background(i, phone_left)
    crescent(img, phone_left)
    headline(img, l1, l2, gold, sub, left=True)
    raw = os.path.join(RAW, name + '.png')
    p = phone(raw)
    px = 40 if phone_left else W - 40 - p.width
    # gold halo + deep shadow make the dark phone stand out from the dark background
    img = Image.alpha_composite(img, glow_shadow((W, H), [px - 6, PHONE_TOP - 6, px + p.width + 6, H + 300], 90, GOLD, 90, 40))
    img = Image.alpha_composite(img, glow_shadow((W, H), [px + 20, PHONE_TOP + 40, px + p.width - 20, H + 300], 90, (0, 0, 0), 200, 30))
    img.alpha_composite(p, (px, PHONE_TOP))
    c = callout(raw, box)
    # The close-up sits low, over the side of the phone that has open space.
    cy = max(PHONE_TOP + 330, min(H - c.height - 70, 1230 - c.height // 2))
    cx = (W - c.width) // 2
    img = Image.alpha_composite(img, glow_shadow((W, H), [cx, cy + 24, cx + c.width, cy + c.height + 40], 50, (0, 0, 0), 230, 36))
    img = Image.alpha_composite(img, glow_shadow((W, H), [cx - 4, cy - 4, cx + c.width + 4, cy + c.height + 4], 44, GOLD, 120, 18))
    img.alpha_composite(c, (cx, cy))
    os.makedirs(OUT, exist_ok=True)
    out = os.path.join(OUT, f'{i:02d}_{name.split("_", 1)[1]}.png')
    img.convert('RGB').save(out, optimize=True)
    return out


if __name__ == '__main__':
    for i, row in enumerate(SHOTS[LANG], 1):
        print(os.path.basename(make(i, *row)))
