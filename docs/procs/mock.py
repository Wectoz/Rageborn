import numpy as np
from PIL import Image, ImageDraw, ImageFont
R="/home/user/rageborn/Rageborn/Media/"
S=1.6
def tex(path, w, h, flip=False):
    im=Image.open(path).convert("RGBA").resize((max(1,int(w)),max(1,int(h))),Image.LANCZOS)
    if flip: im=im.transpose(Image.FLIP_LEFT_RIGHT)
    return np.asarray(im).astype(float)/255
def put(c,src,cx,cy,tint=(1,1,1),add=False,alpha=1.0):
    h,w=src.shape[:2]; x=int(cx-w/2); y=int(cy-h/2)
    x0,y0=max(0,x),max(0,y); x1,y1=min(c.shape[1],x+w),min(c.shape[0],y+h)
    s=src[y0-y:y1-y, x0-x:x1-x]; rgb=s[...,:3]*np.array(tint); a=s[...,3:4]*alpha
    reg=c[y0:y1,x0:x1]
    if add: reg+=rgb*a
    else: reg[:]=reg*(1-a)+rgb*a
def panel(w,h):
    c=np.zeros((h,w,3)); yy=np.linspace(0,1,h)[:,None]
    c[:]=np.array([0.10,0.12,0.10])*(1-yy[...,None])+np.array([0.20,0.17,0.12])*yy[...,None]
    return c
def character(c,cx,cy):
    im=Image.new("L",(c.shape[1],c.shape[0]),0); d=ImageDraw.Draw(im)
    d.ellipse([cx-14*S,cy-62*S,cx+14*S,cy-34*S],fill=255)
    d.polygon([(cx-26*S,cy-34*S),(cx+26*S,cy-34*S),(cx+18*S,cy+20*S),(cx-18*S,cy+20*S)],fill=255)
    d.rectangle([cx-16*S,cy+20*S,cx-4*S,cy+62*S],fill=255); d.rectangle([cx+4*S,cy+20*S,cx+16*S,cy+62*S],fill=255)
    m=np.asarray(im).astype(float)[...,None]/255; c[:]=c*(1-m*0.85)+np.array([0.03,0.03,0.03])*m*0.85
def gems(c,cx,cy,n,most,col,size,gap,capped=False,burst=None):
    G=(1,0.83,0.35); col=G if capped else col
    for i in range(most):
        x=cx+gap*(i-(most-1)/2)
        put(c,tex(R+"Textures/socket.tga",size,size),x,cy,tint=(0.8,0.66,0.48))
        if i<n or i==burst:
            k=0.55 if i==burst else 1
            put(c,tex(R+"Textures/glow.tga",size*1.6,size*1.6),x,cy,tint=col,add=True,alpha=0.55*k)
            put(c,tex(R+"Textures/gem.tga",size*(0.7 if i==burst else 1),size*(0.7 if i==burst else 1)),x,cy,tint=col,alpha=k)
            put(c,tex(R+"Textures/gemshine.tga",size,size),x,cy,add=True,alpha=0.9*k)
        if i==burst: put(c,tex(R+"Textures/spark.tga",size*2.2,size*2.2),x,cy,tint=col,add=True,alpha=0.7)

def gore(n,burst=None):
    w,h=560,460; c=panel(w,h); cx,cy=w/2,h/2-10
    character(c,cx,cy)
    for side,flip in ((-1,False),(1,True)):
        put(c,tex(R+"Art/legacy_goreDrinker_side1.tga",120*S,180*S,flip),cx+side*110*S,cy,add=True,alpha=0.9)
    gems(c,cx,cy+88*S,n,3,(0.94,0.27,0.2),26*S,31*S,burst=burst)
    return c
def bar(n,capped=False,urgent=False):
    w,h=560,150; c=panel(w,h); cx,cy=w/2+20,h/2+12; s=1.8
    icon=np.zeros((int(36*s),int(36*s),4)); icon[...,:3]=(0.45,0.38,0.3); icon[...,3]=1
    icon[3:-3,3:-3,:3]=(0.62,0.52,0.38)
    put(c,icon,cx-80*s,cy)
    put(c,tex(R+"Textures/bar.tga",128*s,16*s),cx+4*s,cy,tint=(0,0,0),alpha=0.6)
    col=(1,0.83,0.35) if capped else (0.91,0.59,0.22)
    full=tex(R+"Textures/bar.tga",124*s,12*s); frac=0.35 if urgent else 0.8
    full[:,int(full.shape[1]*frac):,3]=0
    put(c,full,cx+4*s,cy,tint=col)
    gems(c,cx+4*s,cy-24*s,n,5,(0.91,0.59,0.22),22*s,26*s,capped=capped)
    return c,(cx-70*s,cy-10*s),(cx+70*s,cy),n,(4.2 if urgent else 24)
def toimg(c): return Image.fromarray((np.clip(c,0,1)*255).astype('uint8'))
F="/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
def font(n):
    try: return ImageFont.truetype(F,n)
    except: return ImageFont.load_default()
out=Image.new("RGB",(1160,1000),(14,14,14)); d=ImageDraw.Draw(out)
d.text((20,14),"Gore Drinker: three charges",font=font(26),fill=(235,220,190))
for i,(img,lab) in enumerate(((gore(3),"3 of 3"),(gore(2,burst=2),"one used: it bursts out"))):
    out.paste(toimg(img),(20+i*570,56)); d.text((36+i*570,64),lab,font=font(20),fill=(220,220,220))
d.text((20,540),"Sunder Armor on your target",font=font(26),fill=(235,220,190))
for i,(args,lab) in enumerate((((3,),"3 of 5"),((5,True),"5 of 5: the gems turn gold"),((5,True,True),"last seconds: the bar beats"))):
    c,(nx,ny),(tx,ty),n,tleft=bar(*args); im=toimg(c); dd=ImageDraw.Draw(im)
    capped=len(args)>1
    dd.text((nx,ny),str(n),font=font(38),fill=(255,212,90) if capped else (255,255,255),stroke_width=3,stroke_fill=(0,0,0),anchor="mm")
    dd.text((tx+30,ty),"%g"%tleft,font=font(22),fill=(255,255,255),stroke_width=2,stroke_fill=(0,0,0),anchor="mm")
    x,y=(20+(i%2)*570, 580+(i//2)*200); out.paste(im,(x,y)); d.text((x+16,y+8),lab,font=font(18),fill=(220,220,220))
d.text((600,830),"Mock-up drawn from the addon's own textures.\nIn game, Gore Drinker keeps its Tooth and Claw art\n(a used claw fades away), and the gems use the\ngame's own combo-point art when the client has it.",font=font(17),fill=(170,170,160))
out.save("/tmp/rbmock/preview.png")
