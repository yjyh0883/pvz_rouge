"""Bake authorized local DuckyTubeZombie GIFs into Godot atlases; no online assets."""
from pathlib import Path
from PIL import Image, ImageDraw
from collections import deque
import argparse, json, math

W,H,COLS=224,192,16
IDS=("duck_tube","duck_cone","duck_bucket")
def clean(im):
    # Source has transparent stray one-pixel speckles far from the actual swimmer.
    im=im.convert("RGBA"); a=im.getchannel("A"); p=a.load(); w,h=im.size
    seen=set(); comps=[]
    for y in range(h):
        for x in range(w):
            if not p[x,y] or (x,y) in seen: continue
            q=deque([(x,y)]);seen.add((x,y));c=[]
            while q:
                u,v=q.popleft();c.append((u,v))
                for dx,dy in ((-1,0),(1,0),(0,-1),(0,1),(-1,-1),(-1,1),(1,-1),(1,1)):
                    k,l=u+dx,v+dy
                    if 0<=k<w and 0<=l<h and p[k,l] and (k,l) not in seen: seen.add((k,l));q.append((k,l))
            comps.append(c)
    if not comps: return im
    body=max(comps,key=len); xs=[u for u,v in body];ys=[v for u,v in body];lo,hi,bot=min(xs),max(xs),max(ys)
    for c in comps:
        if c is body: continue
        if len(c)>80 or all(lo-5<=u<=hi+5 and bot-8<=v<=bot+5 for u,v in c): continue
        for u,v in c:p[u,v]=0
    im.putalpha(a);return im
def read_gif(f):
    im=Image.open(f);frames=[];dur=[]
    for i in range(im.n_frames):
        im.seek(i);frames.append(clean(im));dur.append(im.info.get("duration",100)/100)
    return frames,dur
def translate(im,n,water=False):
    out=Image.new("RGBA",(W,H))
    out.alpha_composite(im,(18+(9 if n==3 else 0),25-(19 if water else 0)))
    return out
def land_bite(attack,static,n):
    # Source Attack is a seated water pose. Use supplied Walk1/0 lower legs
    # beneath it on shore rather than floating above the lawn.
    src=Image.new("RGBA",static.size); lower=static.crop((0,116,static.width,static.height))
    src.alpha_composite(lower,(0,116));src.alpha_composite(attack,(0,-18))
    return translate(src,n)
def head_cut(im):
    # Crop and alpha-mask the actual face from source 0.gif.
    poly=[(69,31),(77,24),(95,24),(110,27),(117,34),(121,47),(116,54),(111,63),(105,68),(97,73),(81,73),(78,64),(71,58),(69,47)]
    m=Image.new("L",im.size);ImageDraw.Draw(m).polygon(poly,fill=255)
    a=im.getchannel("A"); a=Image.composite(a,Image.new("L",im.size),m)
    crop=im.copy();crop.putalpha(a);return crop.crop((67,22,123,74)),m
def die_water(die,head):
    frames=[]
    for i,src in enumerate(die):
        out=translate(src,1,True)
        if i<9:
            t=i/8; h=head.rotate(100*t,Image.Resampling.BICUBIC,expand=True)
            cx=117-67*t;cy=60-24*math.sin(math.pi*t)+82*t
            layer=Image.new("RGBA",(W,H));layer.alpha_composite(h,(round(cx-h.width/2),round(cy-h.height/2)))
            # The detached head passes under the existing waterline, not onto lawn.
            a=layer.getchannel("A"); ImageDraw.Draw(a).rectangle((0,140,W,H),fill=0);layer.putalpha(a);out.alpha_composite(layer)
        frames.append(out)
    return frames
def die_land(static,head,head_mask):
    b=static.copy(); a=b.getchannel("A");a=Image.composite(Image.new("L",b.size),a,head_mask);b.putalpha(a)
    b=translate(b,1);frames=[]
    for i in range(14):
        t=max(0,(i-3)/10);angle=90*min(1,t*t*1.25)
        # Rotate the headless torso leftward about its feet in a padded work canvas.
        work=Image.new("RGBA",(W*3,H*3));work.alpha_composite(b,(W,H));work=work.rotate(angle,Image.Resampling.BICUBIC,center=(W+130,H+166))
        box=work.getbbox(); dy=166-(box[3]-H);dx=max(3-(box[0]-W),0)
        out=Image.new("RGBA",(W,H));out.alpha_composite(work,(-W+dx,-H+dy))
        q=min(1,i/10);h=head.rotate(125*q,Image.Resampling.BICUBIC,expand=True)
        cx=114-73*q;cy=min(166-h.height/2,70-32*math.sin(math.pi*q)+110*q*q)
        out.alpha_composite(h,(round(max(2,cx-h.width/2)),round(cy-h.height/2)));frames.append(out)
    return frames
def build(src,out):
    gs={}
    for n in (1,2,3):
        folder=src/f"DuckyTubeZombie{n}";gs[n]={k:read_gif(folder/(k+".gif")) for k in ["0","Walk1","Walk2","Attack"]}
    dies,dd=read_gif(src/"DuckyTubeZombie1"/"Die.gif")
    head,mask=head_cut(gs[1]["0"][0][0])
    wat=die_water(dies,head);land=die_land(gs[1]["0"][0][0],head,mask)
    for n,zid in enumerate(IDS,1):
        anim=[]
        def add(name,frames,dur,loop=True): anim.append((name,frames,dur,loop))
        def state(k,suffix=""):
            walk,wd=gs[k]["Walk1"];swim,sd=gs[k]["Walk2"];eat,ed=gs[k]["Attack"]
            add("walk"+suffix,[translate(x,k) for x in walk],wd)
            add("swim"+suffix,[translate(x,k,True) for x in swim],sd)
            add("eat"+suffix,[translate(x,k,True) for x in eat],ed)
            add("eat_land"+suffix,[land_bite(x,gs[k]["0"][0][0],k) for x in eat],ed)
        state(n)
        if n>1:state(1,"_alt")
        add("die",wat,dd,False);add("die_land",land,[1]*len(land),False)
        row=0;meta={"cell_w":W,"cell_h":H,"pos":[-15.6,-27.0],"scale":[0.78,0.78],"animations":[]}; placements=[]
        for name,frames,durs,loop in anim:
            cols=min(len(frames),COLS);meta["animations"].append({"name":name,"row":row,"columns":cols,"count":len(frames),"fps":10,"loop":loop,"durations":durs})
            placements.append((frames,row,cols));row+=(len(frames)+cols-1)//cols
        atlas=Image.new("RGBA",(W*COLS,H*row))
        for frames,r,cols in placements:
            for i,im in enumerate(frames):atlas.alpha_composite(im,((i%cols)*W,(r+i//cols)*H))
        assert atlas.width<=4096 and atlas.height<=4096
        dest=out/zid;dest.mkdir(parents=True,exist_ok=True);atlas.save(dest/"sheet.png",optimize=True);(dest/"sheet.json").write_text(json.dumps(meta,indent=2)+"\n")
        print(zid,atlas.size,[(x[0],len(x[1])) for x in anim],flush=True)
if __name__=="__main__":
    a=argparse.ArgumentParser();a.add_argument("--source",type=Path);a.add_argument("--out",type=Path,default=Path("assets/zombies"));opts=a.parse_args()
    build(opts.source or next(Path("tmp").glob("*/663/images/Zombies")),opts.out)
