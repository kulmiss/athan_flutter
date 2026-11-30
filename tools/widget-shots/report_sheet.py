#!/usr/bin/env python3
"""One sheet per language/theme for the report: each new-look widget at small, medium and large
sizes. usage: report_sheet.py <images dir> <out.png> <title>"""
import sys, os
from PIL import Image, ImageDraw, ImageFont
d, out, title = sys.argv[1], sys.argv[2], sys.argv[3]
kinds = ['today', 'countdown', 'minimal', 'glass', 'clock']
sizes = ['1x1', '2x1', '2x2', '4x2', '3x3', '4x4']
f = ImageFont.load_default()
cells = []
for k in kinds:
    row = []
    for s in sizes:
        p = f'{d}/shots_W2Shots_{k}_{k}_{s}.png'
        row.append(Image.open(p).convert('RGB') if os.path.exists(p) else None)
    cells.append(row)
colw = [max((r[i].width for r in cells if r[i]), default=0) for i in range(len(sizes))]
rowh = [max((c.height for c in r if c), default=0) for r in cells]
W = 90 + sum(colw) + 12 * len(sizes); H = 40 + sum(rowh) + 12 * len(kinds)
sheet = Image.new('RGB', (W, H), (236, 238, 241)); g = ImageDraw.Draw(sheet)
g.text((10, 10), title, fill=(20, 20, 20), font=f)
x = 90
for i, s in enumerate(sizes):
    g.text((x, 26), s, fill=(60, 60, 60), font=f); x += colw[i] + 12
y = 40
for k, r, h in zip(kinds, cells, rowh):
    g.text((10, y + h // 2), k.capitalize(), fill=(20, 20, 20), font=f)
    x = 90
    for i, c in enumerate(r):
        if c: sheet.paste(c, (x, y))
        x += colw[i] + 12
    y += h + 12
sheet.save(out); print(out, sheet.size)
