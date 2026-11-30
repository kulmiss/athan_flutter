#!/usr/bin/env python3
"""Crops each widget render to the widget. W2Shots draws every widget at the top-left of a
white full phone screen, on a coloured test frame; this keeps just that frame.
Run after the Paparazzi task (matrix.sh does)."""
import glob, os, sys
from PIL import Image, ImageChops
d = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), 'src/test/snapshots/images')
for f in glob.glob(f'{d}/shots_W2Shots_*_*.png') + glob.glob(f'{d}/shots_ArtLayoutShots_*.png'):
    if 'settings' in f or 'preview_' in f: continue
    im = Image.open(f).convert('RGB')
    # Everything that is neither the white screen nor the black outside is the widget + its frame.
    white = Image.new('RGB', im.size, (255, 255, 255)); black = Image.new('RGB', im.size, (0, 0, 0))
    a = ImageChops.difference(im, white).convert('L').point(lambda v: 255 if v > 8 else 0)
    b = ImageChops.difference(im, black).convert('L').point(lambda v: 255 if v > 8 else 0)
    box = ImageChops.multiply(a, b).getbbox()
    if box and box != (0, 0, im.width, im.height): im.crop(box).save(f)
