#!/usr/bin/env python3
"""Widget-list preview images from W2Shots.previews (run after: ./matrix.sh "en dark 1.0").
Writes android/app/src/main/res/drawable-nodpi/w2_preview_<kind>.png with rounded, transparent corners."""
import os
from PIL import Image, ImageDraw
HERE = os.path.dirname(os.path.abspath(__file__))
IMG = os.path.join(HERE, 'src/test/snapshots/images')
OUT = os.path.join(HERE, '../../android/app/src/main/res/drawable-nodpi')
PICK = {'today': '4x2', 'countdown': '2x2', 'minimal': '3x1', 'glass': '4x2', 'clock': '4x2'}
DP_W = {'4x2': 290, '2x2': 140, '3x1': 210}  # widget widths in W2Shots
os.makedirs(OUT, exist_ok=True)
for kind, size in PICK.items():
    im = Image.open(f'{IMG}/shots_W2PreviewShots_previews_preview_{kind}.png').convert('RGBA')
    scale = 600 / im.width if im.width > 600 else 1  # sharp in the widget list, still small files
    im = im.resize((round(im.width * scale), round(im.height * scale)), Image.LANCZOS)
    r = round(20 * im.width / DP_W[size])  # 20 dp card radius at this image's scale
    mask = Image.new('L', im.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, im.width - 1, im.height - 1], radius=r, fill=255)
    im.putalpha(mask)
    im.save(f'{OUT}/w2_preview_{kind}.png', optimize=True)
    print(kind, im.size, os.path.getsize(f'{OUT}/w2_preview_{kind}.png'))
