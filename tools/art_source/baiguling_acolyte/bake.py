from pathlib import Path
from PIL import Image,ImageDraw,ImageFont,ImageChops
import math,json,argparse
ROOT=Path(__file__).resolve().parent
parser=argparse.ArgumentParser()
parser.add_argument("--output-dir",type=Path,default=ROOT/"baked")
a=parser.parse_args()
O=a.output_dir.resolve();O.mkdir(parents=True,exist_ok=True);P=ROOT/"parts"
S=2; W,H=174,202; sole=185; R=Image.Resampling.LANCZOS
# Soles are 84 pixels below frame center in every sheet.
sizes={"head":(46,51),"torso":(47,54),"near_arm":(26,50),"near_stump":(26,50),"arm_drop":(26,50),"far_arm":(47,29),"hips":(38,30),"near_leg":(30,49),"far_leg":(28,49),"wand":(21,71),"crown":(47,45),"crown_dmg1":(47,45),"crown_dmg2":(47,45),"broken":(40,27)}
T={k:Image.open(P/(k+".png")).convert("RGBA").resize((w*S,h*S),R) for k,(w,h) in sizes.items()}
uv={"head":(.60,.87),"torso":(.59,.86),"near_arm":(.77,.12),"near_stump":(.77,.12),"arm_drop":(.77,.12),"far_arm":(.87,.20),"hips":(.52,.24),"wand":(.50,.74),"crown":(.50,.89),"crown_dmg1":(.50,.89),"crown_dmg2":(.50,.89)}
audit={"held_parts":[],"poses":[],"limits":[]}
def xy(a):return tuple(round(v*S) for v in a)
def ink(a,n=37):return a.getchannel("A").point(lambda x:255 if x>=n else 0).getbbox()
def pivot(k):
    v=T[k];p=uv[k];return v.width*p[0],v.height*p[1]
def transform(im,ap,viewport,to,deg=0,scale=1.0):
    m=math.radians(deg);c=math.cos(m)/scale;s=math.sin(m)/scale
    u,v=ap;x,y=xy(to)
    return im.transform(viewport,Image.Transform.AFFINE,(c,-s,u-c*x+s*y,s,c,v-s*x-c*y),Image.Resampling.BICUBIC)
def rotate(th,vector):
    q=math.radians(th);c,s=math.cos(q),math.sin(q)
    return (c*vector[0]+s*vector[1],-s*vector[0]+c*vector[1])
def center(im,pivot_point,viewport,to,deg=0,scale=1):
    return transform(im,xy(pivot_point),viewport,to,deg,scale)
def part(k,wh,to,deg=0,scale=1):
    return transform(T[k],pivot(k),wh,to,deg,scale)
def add(im,k,to,deg=0,scale=1):
    im.alpha_composite(part(k,im.size,to,deg,scale))
def attach(origin,d):
    return origin[0]+d[0],origin[1]+d[1]
def detect_wand_grip():
    t=T["wand"];y=round((t.height-1)*uv["wand"][1]);a=t.getchannel("A")
    xs=[x for x in range(t.width) if a.getpixel((x,y))>127]
    assert xs,"wand never reaches lower grip"
    uv["wand"]=((xs[0]+xs[-1]+1)/(2*t.width),y/t.height)
detect_wand_grip()
def fit(im,shoulder,grip,angle_f,key,i):
    t=T["far_arm"];p=pivot("far_arm");f=(t.width*.184,t.height*.57)
    a=((f[0]-p[0])/S,(f[1]-p[1])/S);b=(grip[0]-shoulder[0],grip[1]-shoulder[1])
    scale=math.hypot(*b)/math.hypot(*a)
    assert .45<=scale<=1.72,(key,i,scale)
    angle=math.degrees(math.atan2(a[1],a[0])-math.atan2(b[1],b[0]))
    err=math.dist(b,rotate(angle,(a[0]*scale,a[1]*scale)))
    pad=80*S
    tex=part("wand",(im.width+2*pad,im.height+2*pad),(grip[0]+80,grip[1]+80),angle_f)
    l=ink(tex);m=min(l[0]-pad,l[1]-pad,im.width+pad-l[2],im.height+pad-l[3])
    assert m>=S*3,(key,i,m)
    p=xy((grip[0]+80,grip[1]+80));aa=tex.getchannel("A").crop((p[0]-2,p[1]-2,p[0]+3,p[1]+3)).getextrema()[1]
    assert aa>=170,(key,i,aa)
    audit["held_parts"].append(dict(action=key,frame=i,shaft_alpha=aa,grip_error=round(err,6),clearance=m/S))
    return part("far_arm",im.size,shoulder,angle,scale),tex.crop((pad,pad,im.width+pad,im.height+pad))
def limb(im,k,hip,ft):
    t=T[k];w,h=t.size
    u=(w*(.64 if k=="near_leg" else .48),h*.13);v=(w*.52,h*.974)
    dy=v[1]-u[1]
    rx,ry=xy(hip);sx,sy=xy(ft)
    z=(sy-ry)/dy;q=(sx-rx-(v[0]-u[0]))/dy
    ty=ry-u[1]*z;tx=rx-u[0]-q*u[1]
    im.alpha_composite(t.transform(im.size,Image.Transform.AFFINE,(1,-q/z,-tx+q*ty/z,0,1/z,-ty/z),Image.Resampling.BICUBIC))
def lock(x,t,speed=22):
    t%=1;d=speed*(16.0/11)/.78/4
    if t<.5:return x-d+4*d*t,sole
    p=2*(t-.5);return x+d*math.cos(math.pi*p),sole-6.5*math.sin(math.pi*p)
def settle(im,y):
    b=ink(im);assert b
    dy=round(y*S)-b[3]
    if dy==0:return im
    c=Image.new("RGBA",im.size);c.alpha_composite(im,(0,dy));return c
crownkeys={1:"crown",2:"crown_dmg1",3:"crown_dmg2"}
def head(im,stage,pos,rot):
    add(im,"head",pos,rot)
    if stage:
        crown_pt=attach(pos,rotate(rot,(-5.7,-36)))
        add(im,crownkeys[stage],crown_pt,rot)
def sparkle(im,grip,wand_angle,i):
    # Only a hand-local flash. No hit, route, targets or projectiles baked in.
    if i in (0,7): return
    ct=attach(grip,rotate(wand_angle,(0,-48)))
    layer=Image.new("RGBA",im.size);d=ImageDraw.Draw(layer)
    x,y=ct;n=[0,2,4,6,10,5,2,0][i]
    color=[(135,241,214),(90,246,192),(149,255,215)][(i-1)%3]
    if i==4:
        for k in range(7):
            ang=math.pi*2*k/7;dx,dy=math.cos(ang),math.sin(ang)
            d.line((xy((x+dx*(n*.6),y+dy*(n*.6))),xy((x+dx*1.7*n,y+dy*1.7*n))),fill=color+(220,),width=S)
    d.ellipse((*xy((x-n,y-n*.7)),*xy((x+n,y+n*.7))),outline=color+(150,),width=S)
    d.polygon(tuple(xy(p) for p in [(x-2,y+4),(x-3,y),(x+2,y-7),(x+1,y-1),(x+4,y+1),(x+3,y+4)]),fill=(180,255,214,240))
    im.alpha_composite(layer)
def pose(mode,stage,broke,i,n,cell,key,cut_head=False,audit_pose=True):
    w,h=cell;ox,oy=(w-W)/2,(h-H)/2;y=sole+oy
    c=Image.new("RGBA",(w*S,h*S))
    bx=by=rot=near=head_ang=gx=gy=0;wang=9
    p=i/n;r=math.sin(2*math.pi*p);q=0
    if mode=="walk":
        by=-1.4*r*r;rot=2.1*r;near=10*r;head_ang=2*math.sin(2*math.pi*(p-.12));wang+=3*r
    elif mode=="eat":
        q=[0,.17,.5,1,.88,.55,.22,0][i]
        bx=-5.4*q;by=2*q;rot=9*q;near=-90*q;head_ang=13*q;gx=-3.4*q;wang+=6*q
    elif mode=="cast":
        q=[0,.20,.43,.74,1,.74,.32,0][i]
        bx=-4*q;by=-2.5*q;rot=3*q;near=-22*q;head_ang=(-6*q if i<4 else 8*q);gx=-9*q;gy=-13*q;wang=[9,1,-7,-15,45,35,19,9][i]
    def at(x,y):return (ox+x+bx,oy+y+by)
    gp=at(74+gx,125+gy)
    arm,rod=fit(c,at(112,117),gp,wang,key,i)
    if not audit_pose:audit["held_parts"].pop()
    c.alpha_composite(arm)
    for k,x,p2 in (("far_leg",116,.5),("near_leg",136,0)):
        ft=lock(x,p+p2) if mode=="walk" else (x+(2 if p2 else -1)*q,sole)
        limb(c,k,at(x-1,143),(ox+ft[0],oy+ft[1]))
    add(c,"hips",at(124,142),rot*.55)
    add(c,"torso",at(121,138),rot)
    c.alpha_composite(rod)
    m=Image.new("L",c.size);d=ImageDraw.Draw(m);xg,yg=gp
    d.ellipse((*xy((xg-4,yg-4.7)),*xy((xg+4,yg+4.7))),fill=255)
    arm.putalpha(ImageChops.multiply(arm.getchannel("A"),m));c.alpha_composite(arm)
    add(c,"near_stump" if broke else "near_arm",at(125,112),near+rot*.3)
    ht=at(106-5*q if mode=="eat" else 106,115)
    if not cut_head:head(c,stage,ht,head_ang+rot*.34)
    if mode=="cast":sparkle(c,gp,wang,i)
    if audit_pose:audit["poses"].append(dict(action=key,frame=i,stage=stage,armless=broke,head="attached"))
    return settle(c,y)
def die(i,cell,key):
    # The crown is already broken by runtime. All deaths show only the bare head.
    stage=0
    w,h=cell;ox,oy=(w-W)/2,(h-H)/2;floor=sole+oy
    if i==0:return pose("eat",stage,True,0,8,cell,key)
    angles=[0,0,0,0,0,12,29,48,70,85,94,94]
    ang=angles[i];c=Image.new("RGBA",(w*S,h*S))
    pivotpt=(ox+132,floor)
    p=pose("eat",stage,True,0,8,cell,key,True,False)
    body=settle(center(p,pivotpt,c.size,(pivotpt[0]-max(0,i-4),floor),ang),floor)
    c.alpha_composite(body)
    q=i-1;hx=ox+[88,80,65,55,46,44,43,43,43,43,43][q];hy=min(floor-12,oy+[104,102,134,173,173,173,173,173,173,173,173][q])
    lay=Image.new("RGBA",c.size)
    head(lay,stage,(hx,hy),min(79,16+18*q))
    if q>=3 or ink(lay)[3]>=S*floor:lay=settle(lay,floor-1)
    c.alpha_composite(lay)
    audit["poses"].append(dict(action=key,frame=i,stage=stage,armless=True,head="detached",head_landed=q>=3,body_left_angle=ang,sole=floor,body_floor=ink(body)[3]/S,crown_on_head=bool(stage)))
    return c
groups=[]
for mode,filename,wh,fps,n in (("walk","sheet.png",(190,202),11,16),("eat","attack_sheet.png",(190,202),10,8),("cast","cast_sheet.png",(226,226),10,8)):
    rows=[]
    for stage,suffix in ((1,""),(2,"_dmg1"),(3,"_dmg2"),(0,"_alt")):
        if mode=="cast" and stage==0: continue
        for ar in (False,True):
            name=("bone_flame" if mode=="cast" else mode)+suffix+("_armless" if ar else "")
            rows.append((mode,name,stage,ar,n,fps))
    groups.append((filename,wh,rows))
groups.append(("death_sheet.png",(276,226),[("die","die",0,True,12,12)]))
meta=dict(zombie_id="baiguling_acolyte",cell_w=190,cell_h=202,pos=[-16.0,-30.52],scale=[.78,.78],foot_center_offset_px=84,animations=[])
frames={}
for filename,wh,rows in groups:
    w,h=wh
    mesh=Image.new("RGBA",(w*max(r[4] for r in rows),h*len(rows)))
    assert max(mesh.size)<=4096
    for j,(mode,key,stage,ar,n,fps) in enumerate(rows):
        frames[key]=[]
        for i in range(n):
            im=die(i,wh,key) if mode=="die" else pose(mode,stage,ar,i,n,wh,key)
            a=im.resize(wh,R);b=ink(a)
            assert b and min(b[0],b[1],w-b[2],h-b[3])>=3,(key,i,b)
            assert abs(b[3]-h/2-84)<=1,(key,i,b)
            audit["limits"].append(dict(anim=key,frame=i,alpha_bounds=b))
            mesh.alpha_composite(a,(i*w,j*h));frames[key].append(a)
        r=dict(name=key,row=j,count=n,fps=fps,loop=mode in ("walk","eat"))
        if filename!="sheet.png":r.update(sheet=filename,cell_w=w,cell_h=h)
        if mode=="cast":r["release_frame"]=4
        meta["animations"].append(r)
    mesh.save(O/filename);print(filename,mesh.size,flush=True)
assert sum(r["count"] for r in meta["animations"])==252
for a in audit["poses"]:
    if a["head"]=="detached":
        assert abs(a["sole"]-a["body_floor"])<.01 and a["armless"]
        assert not a["body_left_angle"] or a["head_landed"]
(O/"sheet.json").write_text(json.dumps(meta,indent=2),encoding="utf-8")
(O/"motion_audit.json").write_text(json.dumps(audit,indent=2),encoding="utf-8")
def save_drop(k,sfx):
    v=T[k].resize(sizes[k],R)
    if k!="head": v=v.crop(ink(v,14))
    v.save(O/("baiguling_acolyte_"+sfx+".png"))
for k,sfx in (("arm_drop","arm"),("head","head"),("crown","crown"),("crown_dmg1","dmg1"),("crown_dmg2","dmg2"),("broken","broken")):save_drop(k,sfx)
print("252 actor frames; held wand, floor and armless stable.",flush=True)
def font(n):
    for f in ("C:/Windows/Fonts/msyh.ttc","/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc"):
        if Path(f).exists():return ImageFont.truetype(f,n,index=2 if "NotoSans" in f else 0)
    return ImageFont.load_default(size=n)
def text(c,s,x,y,n):
    ImageDraw.Draw(c).text((x,y),s,font=font(n),fill=(226,248,243))
def preview(w,h,g,fr,u=.75):
    c=Image.new("RGBA",(w,h),(39,64,66,255));d=ImageDraw.Draw(c)
    d.rectangle((0,g,w,h),fill=(58,90,75));d.line((0,g,w,g),fill=(132,169,127),width=2)
    r=fr.resize((round(fr.width*u),round(fr.height*u)),R)
    c.alpha_composite(r,((w-r.width)//2,g-round((fr.height/2+84)*u)))
    return c
main=Image.new("RGBA",(1880,1190),(20,37,50,255))
text(main,"白骨法冠僵尸 · 同根骨火",15,12,33)
text(main,"四档冠态 × 两档手臂  |  252 帧资源（节选）  |  法杖独立握持、死亡先掉头再前倒",490,22,19)
sel=[("walk","完整法冠行进"),("walk_dmg1","轻损冠行进"),("walk_dmg2_armless","重损冠断臂行进"),("eat_alt_armless","无冠断臂啃咬"),("bone_flame","骨火 · F4 释放"),("bone_flame_dmg2_armless","重损断臂仍可施法"),("die","死亡 · 裸头先落地")]
for j,(name,label) in enumerate(sel):
    y=70+j*156;n=len(frames[name]); sel_i=list(range(0,n,2)) if n==16 else list(range(n));width=min(185,1648//len(sel_i))
    text(main,label,14,y+12,17)
    for u,i in enumerate(sel_i):
        x=222+u*width;main.alpha_composite(preview(width-4,129,118,frames[name][i],.63 if n<=8 else .52),(x,y));text(main,f"{i:02}",x+5,y+131,13)
main.convert("RGB").save(O/"acolyte_actions.png")
details=Image.new("RGBA",(1470,855),(20,37,50,255));text(details,"白骨法冠僵尸 · 冠态、施法与落地检查",17,10,29)
for j,(k,i,label) in enumerate([("walk",0,"完好 · 暗银骨冠"),("walk_dmg1",0,"轻损 · 缺角与裂纹"),("walk_dmg2_armless",0,"重损 · 双缺角、左臂断袖"),("bone_flame",4,"骨火释放 · F04"),("die",4,"F04 · 裸头先落地"),("die",11,"F11 · 残身向左前扑完毕")]):
    x=15+(j%3)*485;y=58+(j//3)*396
    details.alpha_composite(preview(474,376,347,frames[k][i],1.6),(x,y));text(details,label,x+12,y+11,20)
details.convert("RGB").save(O/"acolyte_detail.png")
mov=[];ms=[]
for name,label in sel:
    for i,a in enumerate(frames[name]):
        c=preview(552,396,352,a,1.62)
        text(c,label,18,12,20)
        mov.append(c.convert("RGB"));ms.append(710 if name.startswith("die") and i==len(frames[name])-1 else 90 if name.startswith("walk") else 104)
mov[0].save(O/"acolyte_motion.gif",save_all=True,append_images=mov[1:],duration=ms,loop=0,disposal=2,optimize=True)

# Death-only review: the independent fragment sheet is overlaid here, never in actor PNG.
source_frags=Image.open(P/"broken.png").convert("RGBA")
a=source_frags.getchannel("A")
ax=[a.crop((j,0,j+1,source_frags.height)).getextrema()[1]>45 for j in range(source_frags.width)]
intervals=[];i=0
while i<len(ax):
    if not ax[i]:i+=1;continue
    j=i+1
    while j<len(ax) and ax[j]:j+=1
    if j-i>8:intervals.append((i,j))
    i=j
assert len(intervals)==3,intervals
pieces=[]
for j,k in enumerate(intervals):
    q=source_frags.crop((k[0],0,k[1],source_frags.height))
    q=q.crop(q.getbbox());q.thumbnail((30 if j==1 else 18,27),R)
    pieces.append(q)
def debris_preview(c,idx,floor):
    if idx>=8:return
    for k,r in enumerate(pieces):
        x=c.width/2+23+[-44,1,47][k]+[-9,-3,8][k]*idx
        y=floor-198-([1,2,6][k]*idx)+idx*idx*3.3
        y=min(floor-r.height*.5,y)
        f=r.rotate((idx+1)*[-19,27,23][k],resample=Image.Resampling.BICUBIC,expand=True)
        if idx>=6:f.putalpha(f.getchannel("A").point(lambda a:round(a*(.76 if idx==6 else .46))))
        c.alpha_composite(f,(round(x-f.width/2),round(y-f.height/2)))
states=[(0,"F00 · 有冠时触发独立碎冠特效"),(1,"F01 · 裸头离开身体"),(4,"F04 · 裸头先落地"),(11,"F11 · 断臂残躯向左前倒完毕")]
page=Image.new("RGBA",(1550,870),(20,37,50,255))
text(page,"白骨法冠僵尸 · 修正死亡顺序",20,8,29)
text(page,"先碎落法冠，再掉裸头；普通破冠后死亡不会再弹碎冠。下图碎冠为独立特效示意，不在尸体图集内。",20,44,17)
for j,(i,label) in enumerate(states):
    x=15+(j%2)*765;y=73+(j//2)*396
    c=preview(752,383,356,frames["die"][i],1.6)
    debris_preview(c,i,356)
    text(c,label,13,11,21);page.alpha_composite(c,(x,y))
page.convert("RGB").save(O/"acolyte_death_fixed.png")
dm=[];dt=[]
for i,q in enumerate(frames["die"]):
    c=preview(640,424,385,q,1.6)
    debris_preview(c,i,385)
    label="有冠时先碎冠（独立特效）" if i==0 else ("裸头脱离" if i<4 else ("裸头已着地，残躯开始前倒" if i<8 else "残躯向左前扑落地"))
    text(c,f"F{i:02}  {label}",16,13,21)
    text(c,"先破冠的单位死亡，不额外生成碎冠",16,47,16)
    dm.append(c.convert("RGB"));dt.append(760 if i==11 else 88)
dm[0].save(O/"acolyte_death_fixed.gif",save_all=True,append_images=dm[1:],duration=dt,loop=0,disposal=2,optimize=True)
