# Cuts the painted icons out of a sheet (10 columns, names under each picture, plain background) into
# assets/icons/<name>.png, 128 px with transparency. Usage: python3 tools/slice_icons.py sheet.png [names.txt]
import sys
import cv2, numpy as np
src=cv2.imread(sys.argv[1]).astype(np.float32)
H,W=src.shape[:2]
names=open(sys.argv[2] if len(sys.argv)>2 else 'tools/icon_names.txt').read().split()
# the grid of the sheet of December 2026 (895x1108): change it for a sheet of another size
xs=[(5+89*i, 90+89*i) for i in range(10)]
ys=[(int(round(5+91.82*i)), int(round(93+91.82*i))) for i in range(12)]
SOFT={'sun','summer','moon','spark','bolt','plague','winter','star','torch','fog'}
for k,n in enumerate(names):
    x0,x1=xs[k%10]; y0,y1=ys[k//10]
    c=src[y0+1:y1-17, x0+1:x1-1].copy()
    h,w=c.shape[:2]
    ring=np.concatenate([c[0:3].reshape(-1,3), c[:,0:3].reshape(-1,3), c[:,-3:].reshape(-1,3)])
    bg=np.median(ring,axis=0)
    d=np.sqrt(((c-bg)**2).sum(axis=2))
    soft=n in SOFT
    lo,hi,reach=(9,75,60) if soft else (9,34,24)
    cand=(d<reach).astype(np.uint8)
    num,lab=cv2.connectedComponents(cand,connectivity=4)
    edge=set(lab[0])|set(lab[-1])|set(lab[:,0])|set(lab[:,-1])
    out=np.isin(lab,[e for e in edge if e]) & (cand>0)
    for e in range(1,num):
        m=lab==e
        if e not in edge and m.sum()>=10 and d[m].mean()<9: out|=m
    zone=cv2.dilate(out.astype(np.uint8),np.ones((3,3),np.uint8))>0
    a=np.ones((h,w),np.float32)
    a[zone]=np.clip((d[zone]-lo)/(hi-lo),0,1)
    a[out & (d<lo)]=0
    # drop stray specks left from the sheet
    num2,lab2,stat,_=cv2.connectedComponentsWithStats((a>0.25).astype(np.uint8),connectivity=8)
    big=stat[1:,4].max() if num2>1 else 0
    for e in range(1,num2):
        if stat[e,4]<min(6,big): a[lab2==e]=0
    rgb=np.where(a[...,None]>0.02,(c-(1-a[...,None])*bg)/np.maximum(a[...,None],0.12),0)
    # a touch lighter: they sit on dark wood, often very small
    rgb=255.0*(np.clip(rgb,0,255)/255.0)**0.84
    yy,xx=np.where(a>0.12)
    ya,yb,xa,xb=yy.min(),yy.max()+1,xx.min(),xx.max()+1
    side=int(round(max(yb-ya,xb-xa)*1.07))
    pre=np.zeros((side,side,4),np.float32)
    oy=(side-(yb-ya))//2; ox=(side-(xb-xa))//2
    al=a[ya:yb,xa:xb][...,None]
    pre[oy:oy+yb-ya,ox:ox+xb-xa]=np.concatenate([rgb[ya:yb,xa:xb]*al, al*255],axis=2)
    big_=cv2.resize(pre,(128,128),interpolation=cv2.INTER_LANCZOS4)
    big_=np.clip(big_+0.45*(big_-cv2.GaussianBlur(big_,(0,0),1.1)),0,255)
    al=big_[...,3:4]/255.0
    final=np.concatenate([np.where(al>0.004,big_[...,:3]/np.maximum(al,0.004),0), big_[...,3:4]],axis=2)
    cv2.imwrite('assets/icons/%s.png'%n, np.clip(final,0,255).astype(np.uint8))
