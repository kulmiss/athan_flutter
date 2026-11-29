import sys, glob, os
from PIL import Image, ImageDraw, ImageFont
pat, out = sys.argv[1], sys.argv[2]
files = sorted(glob.glob(pat), key=lambda f: ["1x1","2x1","3x1","4x1","2x2","4x2","5x2","3x3","4x3","4x4"].index(f.rsplit('_',1)[1][:-4]) if f.rsplit('_',1)[1][:-4] in ["1x1","2x1","3x1","4x1","2x2","4x2","5x2","3x3","4x3","4x4"] else 99)
ims = [(os.path.basename(f).rsplit('_',1)[1][:-4], Image.open(f).convert('RGB')) for f in files]
sc = 0.5
ims = [(n, i.resize((int(i.width*sc), int(i.height*sc)))) for n, i in ims]
W = 1500; x = y = 10; rowh = 0; pos = []
for n, i in ims:
    if x + i.width > W: x = 10; y += rowh + 34; rowh = 0
    pos.append((n, i, x, y)); x += i.width + 14; rowh = max(rowh, i.height)
H = y + rowh + 40
s = Image.new('RGB', (W, H), (235, 237, 240)); d = ImageDraw.Draw(s)
f = ImageFont.truetype('/usr/share/fonts/truetype/google-fonts/Poppins-Medium.ttf', 16)
for n, i, x, y in pos:
    s.paste(i, (x, y + 22)); d.text((x, y), n, fill=(40, 40, 40), font=f)
s.save(out)
