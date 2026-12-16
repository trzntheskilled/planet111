from PIL import Image; import numpy as np
import sys; sys.path.insert(0,'/tmp/terr')
a=np.asarray(Image.open('terrain_v3_sheet.png').convert('RGB')).astype(int)
boxes=[(54,394,19,413),(456,798,19,357),(860,1200,19,413),(55,394,430,820),(456,798,427,820),(859,1200,425,820),(54,394,832,1227),(456,798,832,1229),(860,1200,829,1230)]
names=['plains','forest_floor','hills','desert','shallow','ocean','volcanic','hive','urban_ground']
W,H=64,74
NC=int(sys.argv[1]) if len(sys.argv)>1 else 24
from PIL import ImageDraw
mk=Image.new('L',(W,H),0); ImageDraw.Draw(mk).polygon([(32,0),(63.5,18.5),(63.5,55.5),(32,73.5),(0,55.5),(0,18.5)],fill=255); MASK=np.array(mk)>0
for n,(x0,x1,y0,y1) in zip(names,boxes):
    w=x1-x0+1; p=w/64; h=p*74
    top=y0
    o=np.zeros((H,W,3),np.uint8)
    for j in range(H):
        for i in range(W):
            xa=x0+i*p; ya=top+j*p
            blk=a[int(ya+p*0.3):int(ya+p*0.7)+1, int(xa+p*0.3):int(xa+p*0.7)+1].reshape(-1,3)
            if len(blk): o[j,i]=np.median(blk,0)
    from scipy import ndimage
    from scipy.cluster.vq import kmeans2
    X=o.reshape(-1,3).astype(float)
    np.random.seed(1)
    cent,lab_=kmeans2(X,NC,minit='++',iter=30,seed=1)
    idx=lab_.reshape(H,W); pal=np.clip(cent,0,255)
    for _ in range(2):
        for c in range(NC):
            lab,k=ndimage.label(idx==c)
            if not k: continue
            sz=ndimage.sum(np.ones_like(idx),lab,range(1,k+1))
            for jj in np.where(sz<2)[0]:
                ys,xs=np.where(lab==jj+1); nb=[]
                for y,x in zip(ys,xs):
                    for dy,dx in ((1,0),(-1,0),(0,1),(0,-1)):
                        if 0<=y+dy<H and 0<=x+dx<W and lab[y+dy,x+dx]!=jj+1: nb.append(idx[y+dy,x+dx])
                if nb: idx[ys,xs]=np.bincount(nb).argmax()
    o=pal[idx].astype(np.uint8)
    # replace bg-ish pixels inside mask (edge) with nearest inner
    out=o.astype(np.int32)
    pad=np.pad(MASK,1)
    e1=MASK&~(pad[:-2,1:-1]&pad[2:,1:-1]&pad[1:-1,:-2]&pad[1:-1,2:])
    er=np.pad(MASK&~e1,1); e2=(MASK&~e1)&~(er[:-2,1:-1]&er[2:,1:-1]&er[1:-1,:-2]&er[1:-1,2:])
    yy,xx=np.mgrid[0:H,0:W]; light=(yy+xx*0.55)<H*0.62
    out[e2&light]=np.minimum(out[e2&light]*1.15+12,255); out[e2&~light]=out[e2&~light]*0.72
    out[e1]=out[e1]*0.3
    rgba=np.dstack([np.clip(out,0,255),MASK*255]).astype(np.uint8)
    Image.fromarray(rgba).resize((128,148),Image.NEAREST).save(f'v3_{n}.png')
    print(n,round(p,2),len({tuple(c) for c in rgba[MASK][:,:3]}))
