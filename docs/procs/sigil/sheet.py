import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE); import sigil   # writes sheet.html beside itself; node shot.js sheet.png turns it into a picture
PAL={"overpower":"#c9d6ee","revenge":"#f0a04a","execute":"#e8402f","goreDrinker":"#c21a22","victoryRush":"#f2c84b","interrupt":"#9fb6d9"}
NAME={"overpower":"Overpower","revenge":"Revenge","execute":"Execute","goreDrinker":"Gore Drinker","victoryRush":"Victory Rush","interrupt":"Interrupt"}
def piece(key, flip=False):
    top = key in sigil.TOPS
    T = (sigil.TOPS if top else sigil.SIDE)[key]()
    w,h = (256,128) if top else (128,256)
    tr = ' transform="translate(%d,0) scale(-1,1)"'%w if flip else ""
    return '<svg viewBox="0 0 %d %d" width="%d" height="%d" class="sig" style="--c:%s"><g%s><path d="%s"/></g></svg>'%(w,h,w,h,PAL[key],tr,sigil.svg_path(T))
def tile(keys,label,bright,k=0.62):
    inner=""
    for key in keys:
        if key in sigil.TOPS:
            inner+='<div class="p" style="left:50%%;top:calc(50%% + 20px - %dpx)">%s</div>'%(int(110*k),piece(key))
        else:
            sides = ["left","right"] if len(keys)==1 else (["left"] if key in ("overpower","goreDrinker") else ["right"] if key in ("revenge",) else ["left","right"])
            for sd in sides:
                x = (-150 if sd=="left" else 150)*k*(1.3 if key=="execute" and len(keys)>1 else 1)
                sc = 1.3 if key=="execute" and len(keys)>1 else 1
                inner+='<div class="p" style="left:calc(50%% + %dpx);top:calc(50%% + 20px);--s:%s">%s</div>'%(int(x),k*sc,piece(key,sd=="right"))
    return '<div class="tile %s"><div class="lab">%s</div><div class="ch"></div>%s</div>'%("bright" if bright else "dark",label,inner)
def close(key):
    top = key in sigil.TOPS
    return '<div class="tile dark" style="width:244px;height:%dpx"><div class="lab">%s</div><div class="p" style="left:50%%;top:54%%;--s:%s">%s</div></div>'%(330, NAME[key], 0.85 if top else 1.1, piece(key))
closeups="".join(close(k) for k in PAL)
tiles=[([k],NAME[k]) for k in PAL]+[(["overpower","execute"],"Arms: Overpower + Execute"),(["execute","goreDrinker","victoryRush"],"Fury: Execute + Gore Drinker + Victory Rush"),(["revenge","interrupt"],"Prot: Revenge + Interrupt")]
html='''<html><body style="margin:0;background:#0c0c0c;font-family:DejaVu Sans,Arial;width:1500px">
<style>
.wrap{display:grid;grid-template-columns:repeat(5,300px)}
.tile{position:relative;width:294px;height:294px;margin:3px;overflow:hidden}
.dark{background:linear-gradient(#121418,#2a241c)} .bright{background:linear-gradient(#6b85a0,#80785c)}
.lab{position:absolute;left:8px;top:6px;color:#eee;font-weight:bold;font-size:14px;text-shadow:0 0 3px #000,0 0 3px #000;z-index:5}
.ch{position:absolute;left:50%;top:calc(50% + 20px);width:36px;height:78px;transform:translate(-50%,-50%);background:#33281f;border-radius:12px 12px 4px 4px}
.ch:before{content:"";position:absolute;left:10px;top:-20px;width:16px;height:16px;border-radius:50%;background:#33281f}
.p{position:absolute;--s:0.62;transform:translate(-50%,-50%) scale(var(--s))}
.sig path{fill:var(--c)}
.sig{overflow:visible;filter:drop-shadow(0 0 1.5px rgba(0,0,0,.9)) drop-shadow(0 0 4px color-mix(in srgb,var(--c) 70%,transparent)) drop-shadow(0 0 10px color-mix(in srgb,var(--c) 35%,transparent))}
h2{color:#e8dcc0;font-size:20px;margin:10px 10px 4px}
</style>
<h2>Cyber sigilism proc art: first examples</h2>
<div style="display:flex">CLOSE</div><h2 style="font-size:13px;color:#aaa">around the character, alone and together</h2><div class="wrap">%s</div><h2 style="font-size:13px;color:#aaa">the same on a bright scene</h2><div class="wrap">%s</div></body></html>'''
h=html.replace("%s","".join(tile(k,l,0) for k,l in tiles),1).replace("%s","".join(tile(k,l,1) for k,l in tiles),1)
h=h.replace("CLOSE",closeups)
open(os.path.join(HERE, 'sheet.html'), 'w').write(h)
