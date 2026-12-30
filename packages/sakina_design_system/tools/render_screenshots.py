#!/usr/bin/env python3
"""Render Sakina screen screenshots from the same tokens as
packages/sakina_design_system/lib/src/tokens.dart (no Flutter SDK here, so the
Dart screens are mirrored 1:1 in PIL; SAMPLE data identical)."""
import math, os
from PIL import Image, ImageDraw, ImageFont

S = 2  # scale: 360x640 logical -> 720x1280
W, H = 360*S, 640*S
DEEP=(14,59,46); GREEN=(23,96,74); MINT=(220,237,227); SAND=(244,239,230)
CARD=(255,255,255); GOLD=(201,162,39); INK=(20,32,27); MUTED=(92,107,99); LINE=(227,220,203)
F="/usr/share/fonts/truetype/noto/"
def font(name,size): return ImageFont.truetype(F+name, int(size*S))
KUFI_B=lambda s: font("NotoKufiArabic-Bold.ttf",s)
SANS=lambda s: font("NotoSansArabic-Regular.ttf",s)
SANS_B=lambda s: font("NotoSansArabic-Bold.ttf",s)
SANS_M=lambda s: font("NotoSansArabic-Medium.ttf",s)

def rr(d,box,r,**kw): d.rounded_rectangle([v*S for v in box], radius=r*S, **kw)
def text(d,xy,s,f,fill,anchor="ra"):
    d.text((xy[0]*S,xy[1]*S),s,font=f,fill=fill,anchor=anchor,direction="rtl",language="ar")
def badge(d,x_right,y):
    label="بيانات نموذجية"; f=SANS_B(10)
    w=d.textlength(label,font=f)/S+16
    rr(d,(x_right-w,y,x_right,y+20),10,fill=(247,238,205),outline=GOLD,width=2)
    text(d,(x_right-8,y+3),label,f,(122,94,0))
    return w
def nav_icon(d,i,cx,cy,col):
    # line icons mirroring Icons.home/menu_book/explore/favorite/settings_outlined
    w=3
    if i==0:  # home
        d.line([(cx-9)*S,(cy-1)*S,cx*S,(cy-10)*S,(cx+9)*S,(cy-1)*S],fill=col,width=w,joint="curve")
        d.line([(cx-6)*S,(cy-4)*S,(cx-6)*S,(cy+9)*S,(cx+6)*S,(cy+9)*S,(cx+6)*S,(cy-4)*S],fill=col,width=w)
    elif i==1:  # open book
        d.line([cx*S,(cy-7)*S,(cx-9)*S,(cy-10)*S,(cx-9)*S,(cy+7)*S,cx*S,(cy+10)*S],fill=col,width=w)
        d.line([cx*S,(cy-7)*S,(cx+9)*S,(cy-10)*S,(cx+9)*S,(cy+7)*S,cx*S,(cy+10)*S],fill=col,width=w)
        d.line([cx*S,(cy-7)*S,cx*S,(cy+10)*S],fill=col,width=w)
    elif i==2:  # compass
        d.ellipse([(cx-10)*S,(cy-10)*S,(cx+10)*S,(cy+10)*S],outline=col,width=w)
        d.polygon([(cx+5)*S,(cy-5)*S,(cx-2)*S,(cy-2)*S,(cx-5)*S,(cy+5)*S,(cx+2)*S,(cy+2)*S],outline=col,width=w)
    elif i==3:  # heart
        d.arc([(cx-10)*S,(cy-8)*S,cx*S,(cy+3)*S],180,360,fill=col,width=w)
        d.arc([cx*S,(cy-8)*S,(cx+10)*S,(cy+3)*S],180,360,fill=col,width=w)
        d.line([(cx-10)*S,(cy-2)*S,cx*S,(cy+10)*S,(cx+10)*S,(cy-2)*S],fill=col,width=w,joint="curve")
    else:  # gear
        for k in range(8):
            a=k*math.pi/4
            d.line([(cx+math.cos(a)*6)*S,(cy+math.sin(a)*6)*S,
                    (cx+math.cos(a)*10)*S,(cy+math.sin(a)*10)*S],fill=col,width=w)
        d.ellipse([(cx-6)*S,(cy-6)*S,(cx+6)*S,(cy+6)*S],outline=col,width=w)
        d.ellipse([(cx-2)*S,(cy-2)*S,(cx+2)*S,(cy+2)*S],outline=col,width=w)

def bottom_nav(d,active):
    d.rectangle([0,(640-64)*S,W,H],fill=CARD)
    d.line([0,(640-64)*S,W,(640-64)*S],fill=LINE,width=2)
    labels=["الرئيسية","القرآن","القبلة","الأذكار","الإعدادات"]
    for i,lab in enumerate(labels):
        cx=360-(i+0.5)*72  # RTL: first item at right
        col=DEEP if i==active else MUTED
        if i==active: rr(d,(cx-26,640-60,cx+26,640-34),13,fill=MINT)
        nav_icon(d,i,cx,640-49,col)
        text(d,(cx,640-30),lab,SANS_B(10.5) if i==active else SANS_M(10.5),col,anchor="ma")

def base():
    img=Image.new("RGB",(W,H),SAND); return img,ImageDraw.Draw(img)

# ---- Home ----
img,d=base()
text(d,(340,26),"سَكِينَة",KUFI_B(30),INK)
badge(d,150,36)
text(d,(340,74),"القاهرة - ١١ رجب ١٤٤٨هـ",SANS(13),MUTED)
rr(d,(20,104,340,204),26,fill=DEEP)
text(d,(320,118),"الصلاة القادمة",SANS_M(11),MINT)
text(d,(320,138),"المغرب",KUFI_B(30),SAND)
text(d,(40,146),"٠١:٢٣:٤٥",SANS_B(19),GOLD,anchor="la")
text(d,(320,182),"متبقّي على الأذان - عدّاد نموذجي",SANS(11),MINT)
text(d,(340,214),"مواقيت اليوم",SANS_B(16),INK)
rr(d,(20,244,340,520),18,fill=CARD,outline=LINE,width=2)
prayers=[("الفجر","٠٥:١٢",0),("الشروق","٠٦:٤٠",0),("الظهر","١١:٥٥",0),
         ("العصر","٠٢:٤٧",0),("المغرب","٠٥:١١",1),("العشاء","٠٦:٣٤",0)]
y=252
for name,t,nxt in prayers:
    if nxt: rr(d,(28,y,332,y+42),18,fill=DEEP)
    fg=SAND if nxt else INK
    if nxt: d.ellipse([314*S,(y+17)*S,322*S,(y+25)*S],fill=GOLD)
    text(d,(306 if nxt else 320,y+9),name,SANS_B(14) if nxt else SANS_M(14),fg)
    text(d,(92,y+9),t,SANS_B(14),fg,anchor="la")
    # bell
    bc=GOLD if nxt else MUTED
    d.arc([44*S,(y+10)*S,62*S,(y+30)*S],180,360,fill=bc,width=3)
    d.line([44*S,(y+24)*S,62*S,(y+24)*S],fill=bc,width=3)
    d.ellipse([50*S,(y+27)*S,56*S,(y+33)*S],fill=bc)
    y+=45
text(d,(340,532-8),"اختصارات",SANS_B(16),INK)
# shortcuts row (compact, above nav)
labels=["القرآن","القبلة","الأذكار","الإعدادات"]
x=340
for lab in labels:
    rr(d,(x-76,548,x,568),12,fill=CARD,outline=LINE,width=2)
    text(d,(x-38,551),lab,SANS_B(11),INK,anchor="ma")
    x-=84
bottom_nav(d,0)
img.save(os.path.join(os.path.dirname(__file__),"screenshots","sakina-home.png"))

# ---- Qibla ----
img,d=base()
text(d,(340,26),"اتجاه القبلة",SANS_B(20),INK); badge(d,150,30)
cx,cy,r=180,300,128
d.ellipse([(cx-r)*S,(cy-r)*S,(cx+r)*S,(cy+r)*S],fill=CARD,outline=LINE,width=3)
for i in range(72):
    a=i*math.pi/36; long=i%18==0
    r1=r-(18 if long else 10); r2=r-4
    d.line([(cx+math.sin(a)*r1)*S,(cy-math.cos(a)*r1)*S,
            (cx+math.sin(a)*r2)*S,(cy-math.cos(a)*r2)*S],
           fill=GREEN if long else LINE,width=4 if long else 2)
text(d,(cx,cy-r+16),"شمال",SANS_B(12),GREEN,anchor="ma")
a=math.radians(136); tip=(cx+math.sin(a)*(r-34),cy-math.cos(a)*(r-34))
d.line([cx*S,cy*S,tip[0]*S,tip[1]*S],fill=GOLD,width=10)
d.ellipse([(tip[0]-9)*S,(tip[1]-9)*S,(tip[0]+9)*S,(tip[1]+9)*S],fill=GOLD)
d.ellipse([(cx-9)*S,(cy-9)*S,(cx+9)*S,(cy+9)*S],fill=DEEP)
rr(d,(20,452,340,548),18,fill=CARD,outline=LINE,width=2)
text(d,(180,466),"١٣٦ درجة من الشمال",SANS_B(19),INK,anchor="ma")
text(d,(180,500),"زوّر الهاتف حتى يستقر السهم الذهبي لأعلى.",SANS(12.5),MUTED,anchor="ma")
text(d,(180,520),"الزاوية نموذجية حتى تُوصَل بمنطق الصلاة.",SANS(12.5),MUTED,anchor="ma")
bottom_nav(d,2)
img.save(os.path.join(os.path.dirname(__file__),"screenshots","sakina-qibla.png"))

# ---- Quran ----
img,d=base()
text(d,(340,26),"القرآن الكريم",SANS_B(20),INK); badge(d,150,30)
rr(d,(20,70,340,132),18,fill=CARD,outline=LINE,width=2)
text(d,(320,82),"نص المصحف يدخل بعد اعتماد حزمة المحتوى",SANS(13),INK)
text(d,(320,104),"المرخّصة ومراجعتها. القائمة هيكل واجهة فقط.",SANS(13),INK)
rr(d,(20,148,340,452),18,fill=CARD,outline=LINE,width=2)
surahs=[("الفاتحة","٧ آيات"),("البقرة","٢٨٦ آية"),("آل عمران","٢٠٠ آية"),
        ("الكهف","١١٠ آيات"),("يس","٨٣ آية"),("الملك","٣٠ آية")]
y=158
for name,count in surahs:
    text(d,(320,y),name,SANS_B(15),INK)
    text(d,(40,y+2),count,SANS(12),MUTED,anchor="la")
    y+=48
    if name!="الملك": d.line([36*S,(y-8)*S,324*S,(y-8)*S],fill=LINE,width=2)
rr(d,(20,464,340,532),18,fill=DEEP)
text(d,(180,476),"تطبيق مجاني بالكامل، بدون إعلانات،",SANS_B(14),SAND,anchor="ma")
text(d,(180,500),"وبدون جمع بيانات أو إرسالها لخوادم.",SANS_B(14),SAND,anchor="ma")
bottom_nav(d,1)
img.save(os.path.join(os.path.dirname(__file__),"screenshots","sakina-quran.png"))
# ---- Adhkar (categories only, no dhikr text: screens.dart SakinaAdhkarScreen) ----
img,d=base()
text(d,(340,26),"الأذكار",SANS_B(20),INK); badge(d,150,30)
y=76
for cat in ["أذكار الصباح","أذكار المساء","أذكار بعد الصلاة","أذكار النوم"]:
    rr(d,(20,y,340,y+64),18,fill=CARD,outline=LINE,width=2)
    nav_icon(d,3,316,y+32,GREEN)
    text(d,(296,y+18),cat,SANS_B(15),INK)
    d.line([52*S,(y+24)*S,40*S,(y+32)*S,52*S,(y+40)*S],fill=MUTED,width=3,joint="curve")
    y+=76
text(d,(340,y+6),"نصوص الأذكار تدخل بعد اعتماد حزمة المحتوى المرخّصة.",SANS(12),MUTED)
bottom_nav(d,3)
img.save(os.path.join(os.path.dirname(__file__),"screenshots","sakina-adhkar.png"))

# ---- Settings (screens.dart SakinaSettingsScreen rows verbatim) ----
img,d=base()
text(d,(340,26),"الإعدادات",SANS_B(20),INK); badge(d,150,30)
rr(d,(20,76,340,396),18,fill=CARD,outline=LINE,width=2)
rows=[("طريقة الحساب","الهيئة المصرية العامة للمساحة"),("المذهب (العصر)","الجمهور"),
      ("تنبيه الأذان","مفعّل"),("المظهر","حسب النظام"),("الموقع","القاهرة")]
y=92
for idx,(title,val) in enumerate(rows):
    cx,cy=316,y+18
    if idx==0:  # calculator
        rr(d,(cx-8,cy-11,cx+8,cy+11),3,outline=GREEN,width=3)
        d.line([(cx-5)*S,(cy-6)*S,(cx+5)*S,(cy-6)*S],fill=GREEN,width=3)
        for dx in (-4,0,4):
            for dy in (0,5): d.ellipse([(cx+dx-1)*S,(cy+dy-1)*S,(cx+dx+1)*S,(cy+dy+1)*S],fill=GREEN)
    elif idx==1:  # balance
        d.line([cx*S,(cy-10)*S,cx*S,(cy+8)*S],fill=GREEN,width=3)
        d.line([(cx-10)*S,(cy-7)*S,(cx+10)*S,(cy-7)*S],fill=GREEN,width=3)
        d.line([(cx-10)*S,(cy-7)*S,(cx-14)*S,(cy+2)*S,(cx-6)*S,(cy+2)*S,(cx-10)*S,(cy-7)*S],fill=GREEN,width=2)
        d.line([(cx+10)*S,(cy-7)*S,(cx+6)*S,(cy+2)*S,(cx+14)*S,(cy+2)*S,(cx+10)*S,(cy-7)*S],fill=GREEN,width=2)
        d.line([(cx-6)*S,(cy+10)*S,(cx+6)*S,(cy+10)*S],fill=GREEN,width=3)
    elif idx==2:  # bell
        d.arc([(cx-8)*S,(cy-10)*S,(cx+8)*S,(cy+8)*S],180,360,fill=GREEN,width=3)
        d.line([(cx-8)*S,(cy+4)*S,(cx+8)*S,(cy+4)*S],fill=GREEN,width=3)
        d.ellipse([(cx-2.5)*S,(cy+7)*S,(cx+2.5)*S,(cy+12)*S],fill=GREEN)
    elif idx==3:  # moon
        d.arc([(cx-9)*S,(cy-10)*S,(cx+9)*S,(cy+10)*S],110,250,fill=GREEN,width=3)
        d.arc([(cx-2)*S,(cy-10)*S,(cx+13)*S,(cy+10)*S],110,250,fill=GREEN,width=3)
    else:  # location pin
        d.ellipse([(cx-8)*S,(cy-11)*S,(cx+8)*S,(cy+5)*S],outline=GREEN,width=3)
        d.line([(cx-6)*S,(cy+2)*S,cx*S,(cy+12)*S,(cx+6)*S,(cy+2)*S],fill=GREEN,width=3)
        d.ellipse([(cx-2.5)*S,(cy-5.5)*S,(cx+2.5)*S,(cy-0.5)*S],fill=GREEN)
    if title=="المذهب (العصر)":
        # Arabic font has no parentheses glyphs: draw them as arcs
        f=SANS_B(14); w1=d.textlength("المذهب ",font=f)/S; w2=d.textlength("العصر",font=f)/S
        text(d,(294,y),"المذهب",f,INK)
        x2=294-w1
        d.arc([(x2-8)*S,(y+1)*S,(x2)*S,(y+21)*S],90,270,fill=INK,width=3)
        text(d,(x2-11,y),"العصر",f,INK)
        x3=x2-11-w2
        d.arc([(x3-8)*S,(y+1)*S,x3*S,(y+21)*S],270,90,fill=INK,width=3)
    else:
        text(d,(294,y),title,SANS_B(14),INK)
    text(d,(294,y+26),val,SANS(12),MUTED)
    y+=62
    if title!="الموقع": d.line([36*S,(y-8)*S,324*S,(y-8)*S],fill=LINE,width=2)
rr(d,(20,412,340,480),18,fill=CARD,outline=LINE,width=2)
text(d,(320,426),"تطبيق مجاني بالكامل، بدون إعلانات،",SANS(13.5),INK)
text(d,(320,450),"وبدون جمع بيانات أو إرسالها لخوادم.",SANS(13.5),INK)
bottom_nav(d,4)
img.save(os.path.join(os.path.dirname(__file__),"screenshots","sakina-settings.png"))
print("rendered 5 screenshots")
