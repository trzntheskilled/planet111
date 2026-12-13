import math, random, sys
from PIL import Image
OUT = sys.argv[1]
def hexc(h): h=h.lstrip('#'); return tuple(int(h[i:i+2],16) for i in (0,2,4))+(255,)
EL = {
 'fire':  dict(shell=['#1a1420','#2a2030','#3a2c3e','#4e3a4c'], crack=['#b3201a','#ff6a1a','#ffd23a'], base=['#2a1a18','#5a2a1a','#ff6a1a'], pat='plates'),
 'water': dict(shell=['#0e1a26','#16304a','#22506a','#3a7a8a'], crack=['#1a6a9a','#3ad0ff','#c8f6ff'], base=['#0e2232','#1e4a6a','#3ad0ff'], pat='scales'),
 'wind':  dict(shell=['#2a2838','#4a4a62','#7a7a98','#b4b8d0'], crack=['#4a8ab0','#9ae6ff','#ffffff'], base=['#3a3a4e','#6a6a86','#cfe8ff'], pat='feathers'),
 'earth': dict(shell=['#1e1812','#3a2e20','#5a4630','#7e6646'], crack=['#4a6a1a','#9ad23a','#f0e070'], base=['#2a2218','#4e4030','#9ad23a'], pat='grooves'),
}
def make(el, cell, ew, eh, seed):
    P = {k:[hexc(c) for c in v] if isinstance(v,list) else v for k,v in EL[el].items()}
    rnd = random.Random(seed)
    im = Image.new('RGBA',(cell,cell),(0,0,0,0)); px = im.load()
    cx = cell//2; feet = cell-3
    by = feet-1  # egg bottom
    cy = by - eh/2
    rx, ry = ew/2, eh/2
    inside = lambda x,y: ((x+0.5-cx)/rx)**2 + ((y+0.5-cy)/(ry*(1.0 if y+0.5>cy else 1.0)))**2 * (1 if y+0.5>cy else 1) <= 1.0
    # egg: narrower top
    def ins(x,y):
        dy=(y+0.5-cy)/ry; w = rx*(1.0 - 0.18*max(0,-dy)) 
        return ((x+0.5-cx)/w)**2 + dy**2 <= 1.0
    mask=[[ins(x,y) for x in range(cell)] for y in range(cell)]
    sh=P['shell']
    for y in range(cell):
        for x in range(cell):
            if not mask[y][x]: continue
            nx=(x+0.5-cx)/rx; ny=(y+0.5-cy)/ry
            l = -0.55*nx -0.6*ny + 0.35*math.sqrt(max(0,1-nx*nx-ny*ny))
            i = 0 if l< -0.25 else 1 if l<0.15 else 2 if l<0.45 else 3
            if i==2 and (x+y)%2==0 and l<0.25: i=1
            if i==3 and (x+y)%2==0 and l<0.55: i=2
            px[x,y]=sh[i]
    # patterns
    pat=P['pat']
    def dark(x,y):
        if 0<=x<cell and 0<=y<cell and mask[y][x]:
            c=px[x,y]; idx=sh.index(c) if c in sh else 1; px[x,y]=sh[max(0,idx-1)]
    def light(x,y):
        if 0<=x<cell and 0<=y<cell and mask[y][x]:
            c=px[x,y]; idx=sh.index(c) if c in sh else 1; px[x,y]=sh[min(3,idx+1)]
    top=int(cy-ry); bot=int(by)
    if pat=='plates':
        for k,yy in enumerate(range(top+8, bot-2, 9)):
            off=(k%2)*5
            for x in range(cell): 
                if mask[yy][x]: dark(x,yy)
            for x in range(cx-int(rx)+off, cx+int(rx), 10):
                for y in range(yy, min(bot,yy+9)): dark(x,y)
    elif pat=='scales':
        for k,yy in enumerate(range(top+6, bot, 6)):
            off=(k%2)*4
            for x0 in range(cx-int(rx)-4+off, cx+int(rx)+4, 8):
                for dx in range(-4,5):
                    dy=int(round(math.sqrt(max(0,16-dx*dx))*0.6))
                    dark(x0+dx, yy+dy)
                light(x0, yy+1)
    elif pat=='feathers':
        for k,yy in enumerate(range(top+4, bot, 7)):
            for x in range(cell):
                if mask[yy][x]:
                    s=int(2*math.sin((x+k*3)*0.5)); dark(x,yy+s)
            for x0 in range(cx-int(rx)+(k%2)*3, cx+int(rx), 6):
                for t in range(5): light(x0+t//2, yy+1+t)
    elif pat=='grooves':
        for k,yy in enumerate(range(top+7, bot, 8)):
            for x in range(cell):
                if mask[yy][x]: dark(x,yy); light(x,yy+1)
            # step glyphs
            for x0 in range(cx-int(rx)+3+(k%2)*6, cx+int(rx)-2, 12):
                for t in range(4): dark(x0,yy-1-t); dark(x0+t,yy-4)
    # cracks: random walk from top, branching
    cr=P['crack']
    def crack(x,y,steps,dirx):
        pts=[]
        for s in range(steps):
            pts.append((x,y))
            y+=1; x+=rnd.choice([-1,0,0,1])+ (dirx if s%3==0 else 0)
            if not(0<=x<cell and 0<=y<cell and mask[y][x]): break
        return pts
    allp=crack(cx+rnd.randint(-3,3), top+3, int(eh*0.55), 0)
    for _ in range(3):
        sx,sy=rnd.choice(allp[3:]) if len(allp)>4 else (cx,cy)
        allp+=crack(sx,sy,int(eh*0.3), rnd.choice([-1,1]))
    glow=set()
    for (x,y) in allp:
        for dx in (-1,0,1):
            if 0<=x+dx<cell and mask[y][x+dx]: glow.add((x+dx,y))
    for (x,y) in glow: px[x,y]=cr[0]
    for (x,y) in allp: px[x,y]=cr[1]
    for (x,y) in allp[::4]: px[x,y]=cr[2]
    # outline
    ol=(12,8,14,255)
    for y in range(cell):
        for x in range(cell):
            if mask[y][x]: continue
            if any(0<=x+dx<cell and 0<=y+dy<cell and mask[y+dy][x+dx] for dx,dy in ((1,0),(-1,0),(0,1),(0,-1))):
                px[x,y]=ol
    # nest base: rocks / shards around the bottom
    b=P['base']
    for i in range(-int(rx)-4, int(rx)+5, 6):
        h=rnd.randint(4,8) if abs(i)<rx-4 else rnd.randint(3,5); w=rnd.randint(6,9); x0=cx+i-w//2; y0=feet-h
        for y in range(y0, feet+1):
            for x in range(x0,x0+w):
                if 0<=x<cell:
                    edge = (y==y0 or x==x0 or x==x0+w-1 or y==feet)
                    px[x,y]= ol if edge else (b[1] if y<=y0+2 and x<x0+w-2 else b[0])
        if rnd.random()<0.5 and 0<=x0+w//2<cell: px[x0+w//2, y0+1]=b[2]
    return im
s = {'fire':1,'water':2,'wind':3,'earth':4}
for el in EL:
    make(el,96,46,62,s[el]).save(f'{OUT}/cocoon_s2_{el}.png')
    make(el,128,62,84,s[el]+10).save(f'{OUT}/cocoon_s3_{el}.png')
sheet=Image.new('RGBA',(4*128,224),(20,18,26,255))
for i,el in enumerate(EL):
    sheet.alpha_composite(Image.open(f'{OUT}/cocoon_s2_{el}.png'),(i*128+16,0))
    sheet.alpha_composite(Image.open(f'{OUT}/cocoon_s3_{el}.png'),(i*128,96))
sheet.resize((sheet.width*3,sheet.height*3),0).save(f'{OUT}/sheet_3x.png')
