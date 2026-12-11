# Cuts the approved UI Component Kit v1 sheet (docs/art_reference/ui_component_kit_v1.png)
# into pixelized pieces: 1/4 box downscale, crisp alpha, x2 nearest. Usage:
#   python3 tools/cut_ui_kit.py docs/art_reference/ui_component_kit_v1.png assets/ui/kit_v1 4
from PIL import Image; import numpy as np, json, sys, os
SRC=sys.argv[1]; OUT=sys.argv[2]; os.makedirs(OUT,exist_ok=True)
im=np.array(Image.open(SRC).convert('RGB')).astype(float)
bg=np.array([20,24,35.])
B={'topbar':(14,13,1652,113),'plate_cyan':(42,141,280,222),'plate_gear':(330,140,605,225),
'plate_biomass':(627,140,915,223),'btn_gold':(964,140,1293,219),'btn_gold_hover':(1313,136,1650,223),
'panel_gold':(18,254,441,458),'check_off':(469,300,514,346),'check_on':(469,367,514,412),
'unit_card':(547,254,1010,451),'row':(26,483,501,633),'row_selected':(535,476,1024,636),
'minimap_frame':(18,656,476,922),'legend_tera':(558,650,621,711),'legend_ally':(682,650,744,711),
'crown':(944,650,1023,711),'node_hex':(1080,649,1141,716),'objective':(1196,649,1264,715),
'bar_biomass':(531,736,881,808),'bar_city':(941,736,1292,808),'banner_kaiju':(522,828,890,930),
'banner_tera':(926,830,1294,922),'btn_confirm':(1334,828,1489,915),'btn_cancel':(1502,828,1656,915)}
icx=[(1056,1168),(1180,1291),(1302,1414),(1425,1537),(1547,1659)]
icy=[(258,363,'normal'),(375,489,'hover'),(503,609,'disabled')]
for i,n in enumerate(['move','attack','skill','radar','support']):
  for y0,y1,s in icy: B['icon_%s_%s'%(n,s)]=(icx[i][0],y0,icx[i][1],y1)
F=int(sys.argv[3]) if len(sys.argv)>3 else 4
meta={}
for name,(x0,y0,x1,y1) in B.items():
  x0-=3;y0-=3;x1+=4;y1+=4
  c=im[y0:y1,x0:x1]
  d=np.abs(c-bg).sum(2)
  a=np.clip((d-18)/50.0,0,1)
  pre=(c-bg*(1-a[...,None]))  # premultiplied colour
  w=(x1-x0)//F; h=(y1-y0)//F
  # box downscale of premultiplied + alpha
  pre=pre[:h*F,:w*F].reshape(h,F,w,F,3).mean((1,3)); al=a[:h*F,:w*F].reshape(h,F,w,F).mean((1,3))
  col=np.where(al[...,None]>0.02, pre/np.maximum(al[...,None],1e-3),0)
  al=np.where(al<0.25,0,np.where(al>0.7,1,al))  # crisp pixel edges
  rgba=np.dstack([np.clip(col,0,255),al*255]).astype(np.uint8)
  img=Image.fromarray(rgba,'RGBA')
  img=img.resize((w*2,h*2),Image.NEAREST)
  img.save(f'{OUT}/{name}.png'); meta[name]=[w*2,h*2]
json.dump(meta,open(f'{OUT}/sizes.json','w'),indent=1)
print(len(meta))
