# Mock-up of the redesigned main menu (640x360 logical, shown x2). Labels use a stand-in font.
import numpy as np
from PIL import Image, ImageDraw, ImageFont
D='/mnt/project-files/kaiju_noids/ui_menu_v1/'
bg=Image.open(D+'menu_bg_640x360.png').convert('RGBA')
# dark gradient behind the menu column
g=np.zeros((360,640,4),np.uint8); a=np.clip(230-np.arange(640)*1.05,0,230).astype(np.uint8); g[...,3]=a[None,:]; g[...,:3]=(10,10,18)
bg.alpha_composite(Image.fromarray(g))
logo=Image.open(D+'logo_240.png'); bg.alpha_composite(logo,(14,12))
def slice9(im,h):
  a=np.array(im); t=11; top=a[:t]; bot=a[-t:]; mid=a[t:t+1]
  return Image.fromarray(np.concatenate([top]+[mid]*(h-2*t)+[bot]))
font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',11)
items=[('CONTINUE','button_normal'),('NEW BATTLE','button_primary'),('LOAD GAME','button_normal'),('HANGAR & PILOTS','button_hover'),('HOLLOW EARTH','button_normal'),('MAP BUILDER','button_normal'),('HOW TO PLAY','button_normal'),('QUIT','button_pressed')]
y=78
for label,kind in items:
  b=Image.open(D+kind+'.png'); b=slice9(b,27 if kind!='button_primary' else 30)
  x=22 if kind!='button_primary' else 15
  bg.alpha_composite(b,(x,y))
  # crisp (non anti-aliased) text
  m=Image.new('L',(200,20),0); ImageDraw.Draw(m).text((0,2),label,font=font,fill=255)
  m=m.point(lambda v:255 if v>110 else 0); bb=m.getbbox()
  col=(30,20,10,255) if kind=='button_primary' else (235,235,240,255)
  txt=Image.new('RGBA',m.size,col); txt.putalpha(m)
  bg.alpha_composite(txt.crop(bb),(x+(b.width-(bb[2]-bb[0]))//2, y+(b.height-(bb[3]-bb[1]))//2))
  y+=29 if kind!='button_primary' else 32
m=Image.new('L',(300,12),0); ImageDraw.Draw(m).text((0,0),'v0.14  ·  Planet 111 Studio  ·  local play',font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',8),fill=255)
m=m.point(lambda v:255 if v>100 else 0); t=Image.new('RGBA',m.size,(150,150,170,255)); t.putalpha(m); bg.alpha_composite(t,(16,346))
bg.save(D+'menu_mock_640.png'); bg.resize((1280,720),Image.NEAREST).save(D+'menu_mock_1280.png')
