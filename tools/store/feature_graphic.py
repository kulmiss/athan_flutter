#!/usr/bin/env python3
"""Google Play featured graphic (1024x500 PNG). Run: python3 tools/store/feature_graphic.py
Needs Pillow with raqm, Poppins (Google Fonts) and Noto Sans Arabic; set FONTS/ARABIC paths below if yours differ."""
import math, random, os
from PIL import Image, ImageDraw, ImageFont, ImageFilter
W,H=1024,500; S=2  # supersample
w,h=W*S,H*S
ROOT=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','..')
P=os.path.join(ROOT,'assets/icon/')
G='/usr/share/fonts/truetype/google-fonts/'
T=os.path.expanduser('~/testfonts/')
def lerp(a,b,t): return tuple(int(a[i]+(b[i]-a[i])*t) for i in range(3))
c1,c2,c3=(0x1B,0x38,0x54),(0x11,0x20,0x3A),(0x0B,0x12,0x20)
bg=Image.new('RGB',(w,h))
px=bg.load()
for y in range(h):
    for x in range(0,w):
        t=min(1,max(0,(x*0.75+y*0.6)/(w*0.75+h*0.6)))
        px[x,y]=lerp(c1,c2,t/0.5) if t<0.5 else lerp(c2,c3,(t-0.5)/0.5)
img=bg.convert('RGBA')
# stars
random.seed(7)
st=Image.new('RGBA',(w,h),(0,0,0,0)); d=ImageDraw.Draw(st)
for _ in range(140):
    x,y=random.randint(0,w),random.randint(0,h); r=random.choice([1,1,2,2,3])*S/2+0.5
    a=random.randint(40,140)
    d.ellipse([x-r,y-r,x+r,y+r],fill=(255,255,255,a))
img=Image.alpha_composite(img,st)
# glow behind mark
cx,cy=int(250*S),int(250*S)
gl=Image.new('RGBA',(w,h),(0,0,0,0)); d=ImageDraw.Draw(gl)
d.ellipse([cx-190*S,cy-190*S,cx+190*S,cy+190*S],fill=(227,183,92,70))
gl=gl.filter(ImageFilter.GaussianBlur(70*S))
img=Image.alpha_composite(img,gl)
# disc + ring
d=ImageDraw.Draw(img)
R=150*S
d.ellipse([cx-R,cy-R,cx+R,cy+R],fill=(17,32,58,255),outline=(227,183,92,110),width=3*S)
R2=172*S
d.ellipse([cx-R2,cy-R2,cx+R2,cy+R2],outline=(227,183,92,45),width=2*S)
# mosque mark
fg=Image.open(P+'app_icon_foreground.png').convert('RGBA')
fg=fg.crop(fg.getbbox())
mh=int(188*S); mw=int(fg.width*mh/fg.height)
fg=fg.resize((mw,mh),Image.LANCZOS)
img.alpha_composite(fg,(cx-mw//2, cy-mh//2-4*S))
# text
d=ImageDraw.Draw(img)
x0=470*S
f1=ImageFont.truetype(G+'Poppins-Bold.ttf',104*S)
f2=ImageFont.truetype(G+'Poppins-Medium.ttf',40*S)
f3=ImageFont.truetype(G+'Poppins-Regular.ttf',23*S)
d.text((x0,108*S),'Salaad',font=f1,fill=(255,255,255))
d.text((x0+4*S,240*S),'Athan & Qibla',font=f2,fill=(227,183,92))
d.line([(x0+6*S,307*S),(x0+86*S,307*S)],fill=(227,183,92,200),width=3*S)
d.text((x0+4*S,326*S),'Accurate prayer times · Offline · No ads',font=f3,fill=(200,212,228))
# languages row
fl=ImageFont.truetype(G+'Poppins-Regular.ttf',19*S)
fa=ImageFont.truetype(T+'NotoSansArabic.ttf',20*S)
fe=ImageFont.truetype(os.path.join(ROOT,'assets/fonts/NotoSansEthiopic.ttf'),18*S)
parts=[('English',fl),('العربية',fa),('Soomaali',fl),('Afaan Oromoo',fl),('አማርኛ',fe)]
x=x0+4*S; y=380*S
for i,(t,f) in enumerate(parts):
    if i: 
        d.text((x,y),' · ',font=fl,fill=(140,158,180)); x+=d.textlength(' · ',font=fl)
    kw={'direction':'rtl','language':'ar'} if f is fa else {}
    yy=y-7*S if f is fa else (y+1*S if f is fe else y)
    d.text((x,yy),t,font=f,fill=(160,176,198),**kw); x+=d.textlength(t,font=f,**kw)
out=img.convert('RGB').resize((W,H),Image.LANCZOS)
out.save(os.path.join(ROOT,'assets/icon/512/play_feature_graphic_1024x500.png'),optimize=True)
print(x/S)
