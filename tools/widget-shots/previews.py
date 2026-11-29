#!/usr/bin/env python3
"""Widget-list preview images from the Paparazzi renders (run after: ./matrix.sh "en dark 1.0").
Writes android/app/src/main/res/drawable-nodpi/w2_preview_<kind>.png with rounded, transparent corners."""
import os
from PIL import Image, ImageDraw
HERE = os.path.dirname(os.path.abspath(__file__))
IMG = os.path.join(HERE, 'src/test/snapshots/images')
OUT = os.path.join(HERE, '../../android/app/src/main/res/drawable-nodpi')
PICK = {'today': '4x2', 'countdown': '2x2', 'minimal': '3x1', 'glass': '4x2', 'clock': '4x2'}
os.makedirs(OUT, exist_ok=True)
for kind, size in PICK.items():
    im = Image.open(f'{IMG}/shots_W2Shots_{kind}_{kind}_{size}.png').convert('RGBA')
    scale = 360 / im.width if im.width > 360 else 1  # small files; the picker shows them small
    im = im.resize((round(im.width * scale), round(im.height * scale)), Image.LANCZOS)
    r = round(20 * 2.75 * scale)  # 20 dp card radius at the render density
    mask = Image.new('L', im.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, im.width - 1, im.height - 1], radius=r, fill=255)
    im.putalpha(mask)
    im.save(f'{OUT}/w2_preview_{kind}.png', optimize=True)
    print(kind, im.size, os.path.getsize(f'{OUT}/w2_preview_{kind}.png'))
