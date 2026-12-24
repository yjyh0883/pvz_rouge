from pathlib import Path
from PIL import Image, ImageDraw, ImageChops
import json, math, sys
ROOT=Path(sys.argv[1])
D=ROOT/"assets/zombies/frontyard_tackle_captain"; PART=ROOT/"assets/zombies/parts"
m=json.loads((D/"sheet.json").read_text(encoding="utf-8-sig"))
m["animations"]=[a for a in m["animations"] if a["name"] not in ["die","eat","eat_alt"] and not a.get("sheet","").startswith("state_") and a["name"] not in ["walk_dmg1_armless","walk_dmg2_armless"]]
a0={a["name"]:a for a in m["animations"]}; main=Image.open(D/"sheet.png").convert("RGBA")
W,H=280,240
def raw(name,i):
    a=a0[name];i%=a["count"];return main.crop((i%8*W,(a["row"]+i//8)*H,(i%8+1)*W,(a["row"]+i//8+1)*H))
def bbox(im):return im.getchannel("A").point(lambda n:255 if n>32 else 0).getbbox()
def walk(suffix,i):
    if suffix in ("dmg1_armless","dmg2_armless"):
        b=raw("walk_armless",i); x=raw("walk_"+suffix.split("_")[0],i)
        # All six walk banks share identical body/foot rig; substitute upper helmet only.
        b.alpha_composite(x.crop((0,0,148,99)),(0,0))
        return b
    return raw("walk"+("_"+suffix if suffix else ""),i)
def transformed(im,angle,yscale=1.0,w=W,h=H,ground=229,xshift=0):
    # Transform inside padded intermediate; maintain common ground and sprite origin.
    c=Image.new("RGBA",(600,600)); src=im.resize((W,round(H*yscale)),Image.Resampling.LANCZOS)
    c.alpha_composite(src,(160,160+H-src.height))
    r=c.rotate(angle,Image.Resampling.BICUBIC,center=(160+156,160+229))
    b=bbox(r); dy=ground-b[3]
    # Full-size output, re-center by cell width delta, only vertical contact alignment.
    dst=Image.new("RGBA",(w,h)); dst.alpha_composite(r,(int((w-W)/2)-160+xshift,dy))
    bb=bbox(dst)
    assert bb and 0<bb[0] and bb[2]<w and bb[1]>0 and abs(bb[3]-ground)<=1,(angle,bb)
    return dst
def write_sheet(name, groups, w=W,h=H,cols=8):
    rows=sum(math.ceil(len(frames)/cols) for _,frames,_,_ in groups)
    sheet=Image.new("RGBA",(cols*w,rows*h)); row=0
    for anim,frames,fps,loop in groups:
        m["animations"].append({"name":anim,"sheet":name,"cell_w":w,"cell_h":h,"row":row,"columns":cols,"count":len(frames),"fps":fps,"loop":loop})
        for i,f in enumerate(frames): sheet.alpha_composite(f,(i%cols*w,(row+i//cols)*h))
        row+=math.ceil(len(frames)/cols)
    assert max(sheet.size)<=4096,(name,sheet.size)
    sheet.save(D/name)
walks=[(f"walk_{s}",[walk(s,i) for i in range(16)],12,True) for s in ("dmg1_armless","dmg2_armless")]
states=("dmg1","dmg2","alt","armless","dmg1_armless","dmg2_armless","alt_armless")
for s in ("",)+states:
    e_name="eat_"+s if s else "eat"
    walks.append((e_name,[transformed(walk(s,2*i),2.5+3*math.sin(i*math.pi/4),1-.02*math.sin(i*math.pi/4)) for i in range(8)],10,True))
write_sheet("state_walk_sheet.png",walks)
tr=[];rec=[]
for s in states:
    tr.append(("charge_"+s,[transformed(walk(s,i*2),[4,9,14,18][i],[.98,.92,.87,.83][i]) for i in range(4)],6,False))
    tr.append(("dash_"+s,[transformed(walk(s,i*4),22,.85) for i in range(4)],10,True))
    rec.append(("recover_"+s,[transformed(walk(s,0),[-9,-4,0][i],[.95,.98,1][i]) for i in range(3)],6,False))
write_sheet("state_charge_sheet.png",tr,cols=4)
write_sheet("state_recover_sheet.png",rec,cols=4)
# Death: use the existing bare-headed armless assembly, extract actual head
# along neck seam; separate head, then collapse toward the left.
base=raw("walk_alt_armless",0)
mask=Image.new("L",(W,H)); draw=ImageDraw.Draw(mask)
draw.polygon([(66,17),(125,14),(145,37),(153,51),(145,61),(138,64),(130,81),(121,93),(107,99),(90,92),(79,82),(68,66)],fill=255)
head=base.copy();head.putalpha(ImageChops.multiply(base.getchannel("A"),mask))
body=base.copy();body.putalpha(ImageChops.multiply(base.getchannel("A"),ImageChops.invert(mask)))
head_bb=head.getchannel("A").getbbox();head=head.crop(head_bb)
frames=[]
for i in range(12):
    c=Image.new("RGBA",(440,240))
    f=transformed(body,0 if i<3 else min(83,(i-2)*10),1,440,240,xshift=round(30*max(0,i-3)/8))
    c.alpha_composite(f)
    k=i/11
    # Drop leftward with a short hop before settling in front of the corpse.
    hx=80+head_bb[0]-round(140*k);hy=head_bb[1]+round((180-head_bb[1])*min(1,k*1.4)**1.8)
    dh=head.rotate(55*k,Image.Resampling.BICUBIC,expand=True)
    hy=min(hy,229-dh.height)
    c.alpha_composite(dh,(hx,hy))
    b=bbox(c);assert b and b[0]>0 and b[2]<440 and abs(b[3]-229)<=2,(i,b)
    frames.append(c)
write_sheet("state_death_sheet.png",[("die",frames,12,False)],440,240)
(D/"sheet.json").write_text(json.dumps(m,indent=2)+"\n",encoding="utf-8",newline="\n")
# Extract helmet-only components from the existing parts: no carried eyes.
shell=Image.open(PART/"frontyard_tackle_captain_helmet_broken.png").convert("RGBA").crop((0,0,92,38))
shell.save(PART/"frontyard_tackle_captain_helmet_shell.png")
chip=Image.open(PART/"frontyard_tackle_captain_helmet_dmg1.png").convert("RGBA").crop((44,3,92,34))
chip.save(PART/"frontyard_tackle_captain_helmet_chip.png")
print("TOTAL",sum(a["count"] for a in m["animations"]),len(m["animations"]),"animations")
