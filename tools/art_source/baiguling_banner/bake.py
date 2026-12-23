from pathlib import Path
from PIL import Image,ImageDraw,ImageFont,ImageChops
import json,math,zipfile
import argparse
SOURCE=Path(__file__).resolve().parent
parser=argparse.ArgumentParser(description="Bake the approved V3 ordinary Bone Flag Zombie art.")
parser.add_argument("--output-dir", required=True, type=Path)
O=parser.parse_args().output_dir.resolve()
O.mkdir(parents=True,exist_ok=True)
P=SOURCE/"parts"
S=3; W,H=174,222; sole=204; R=Image.Resampling.LANCZOS
sizes={"head":(48,50),"torso":(46,55),"near_arm":(27,49),"near_stump":(27,49),"arm_drop":(27,49),"far_arm":(45,28),"hips":(32,25),"near_leg":(31,51),"far_leg":(28,51),"banner":(63,105),"hem_patch":(15,19)}
tex={k:Image.open(P/(k+".png")).convert("RGBA").resize((w*S,h*S),R) for k,(w,h) in sizes.items()}
uv={"head":(.64,.92),"torso":(.59,.87),"near_arm":(.67,.11),"near_stump":(.67,.11),"arm_drop":(.67,.11),"far_arm":(.91,.18),"hips":(.52,.20),"banner":(.121,.899),"hem_patch":(.5,.38)}
audit={"banner":[],"poses":[],"motion_pixels":[]}
def XY(x):
    return tuple(round(S*v) for v in x)
def ink(im):
    return im.getchannel("A").point(lambda x:255 if x>=42 else 0).getbbox()
def trans(im,pivot,wh,anchor,deg=0,scale=1):
    r=math.radians(deg);c=math.cos(r)/scale;s=math.sin(r)/scale;x,y=XY(anchor)
    u,v=pivot
    return im.transform(wh,Image.Transform.AFFINE,(c,-s,u-c*x+s*y,s,c,v-s*x-c*y),Image.Resampling.BICUBIC)
def pivot(k):
    a,b=uv[k];t=tex[k]
    return (t.width*a,t.height*b)
def sprite(k,c,pos,deg=0,scale=1):
    return trans(tex[k],pivot(k),c,pos,deg,scale)
def add(im,k,p,deg=0,scale=1):
    im.alpha_composite(sprite(k,im.size,p,deg,scale))
def hold(im,shoulder,grip,flag_rot,key,f):
    t=tex["far_arm"];pv=pivot("far_arm")
    qgrip=(t.width*.144,t.height*.447)
    vx,vy=((qgrip[0]-pv[0])/S,(qgrip[1]-pv[1])/S)
    dx,dy=(grip[0]-shoulder[0],grip[1]-shoulder[1])
    sc=math.hypot(dx,dy)/math.hypot(vx,vy)
    assert .50<=sc<=1.65,(key,f,sc)
    angle=math.atan2(vy,vx)-math.atan2(dy,dx)
    er=math.dist((dx,dy),(sc*(math.cos(angle)*vx+math.sin(angle)*vy),sc*(-math.sin(angle)*vx+math.cos(angle)*vy)))
    padding=96*S
    fl=sprite("banner",(im.width+2*padding,im.height+2*padding),(grip[0]+96,grip[1]+96),flag_rot)
    b=ink(fl)
    margins=(b[0]-padding,b[1]-padding,im.width+padding-b[2],im.height+padding-b[3])
    assert min(margins)>=4*S,(key,f,margins)
    # Verify the actual opaque shaft passes through the actual rendered grip, before occlusion.
    x,y=XY((grip[0]+96,grip[1]+96))
    opacity=max(fl.getchannel("A").crop((x-4,y-4,x+5,y+5)).getdata())
    assert opacity>=185,(key,f,opacity)
    audit["banner"].append({"action":key,"frame":f,"clip_margin_px":round(min(margins)/S,3),"grip_error_px":round(er,5),"shaft_alpha_at_grip":opacity})
    return (sprite("far_arm",im.size,shoulder,math.degrees(angle),sc),fl.crop((padding,padding,im.width+padding,im.height+padding)))
def leg(im,k,hip,foot):
    t=tex[k];w,h=t.size
    top=(w*(.69 if k=="near_leg" else .43),h*.105)
    bottom=(w*.53,h*.968)
    dy=bottom[1]-top[1];q=((foot[0]-hip[0])*S-(bottom[0]-top[0]))/dy
    sy=(foot[1]-hip[1])*S/dy
    x,y=XY(hip);ty=y-sy*top[1];tx=x-top[0]-q*top[1]
    im.alpha_composite(t.transform(im.size,Image.Transform.AFFINE,(1,-q/sy,-tx+q*ty/sy,0,1/sy,-ty/sy),Image.Resampling.BICUBIC))
def gait(x,t):
    # 25 world px/s at original 11 FPS, two stance intervals per 16-frame gait.
    half=25.0*(16.0/11.0)/.78/4
    t%=1
    if t<.5: return x-half+4.0*half*t,sole
    u=2*(t-.5)
    return x+half*math.cos(math.pi*u),sole-7.4*math.sin(math.pi*u)
def ground(im,floor,fall=False):
    b=ink(im);assert b
    y=round(floor*S)
    dy=y-b[3]
    if not fall and abs(dy)<=1: return im
    ret=Image.new("RGBA",im.size)
    ret.alpha_composite(im,(0,dy))
    return ret
def live(mode,armless,i,n,cell,key,hide_head=False,hide_banner=False,keep_audit=True):
    w,h=cell;ox,oy=(w-W)/2,(h-H)/2;g=sole+oy;im=Image.new("RGBA",(w*S,h*S))
    p=i/n;s=math.sin(2*math.pi*p);hitch=0;by=0;bx=0;t=0;ha=0;near=0;gripx=0;gripy=0;flag=14
    if mode=="walk":
        t=1.45*s;by=-1.35*math.sin(2*math.pi*p)**2;ha=2.2*math.sin(2*math.pi*(p-.12))
        near=11.0*s;flag=14+4.0*math.sin(2*math.pi*(p-.16))
    elif mode=="eat":
        hitch=[0,.21,.66,1,.95,.56,.22,0][i]
        bx=-5*hitch;by=2.2*hitch;t=8*hitch;ha=14*hitch;near=-87*hitch
        gripx=-4*hitch;gripy=3.0*hitch;flag=14+4.5*hitch
    elif mode=="loss":
        hitch=[0,.22,.68,1,.8,.46,.18,0][i]
        bx=2.1*hitch;by=-2*hitch;t=-7*hitch;ha=-7*hitch;near=12*hitch;flag=14-4*hitch
    def at(x,y,dx=0,dy=0):return (ox+x+bx+dx,oy+y+by+dy)
    shoulder=at(116,123)
    grip=at(78,132,gripx,gripy)
    rear,banner=hold(im,shoulder,grip,flag,key,i)
    if not keep_audit: audit["banner"].pop()
    im.alpha_composite(rear)
    for k,c,p2 in (("far_leg",124,.5),("near_leg",143,0)):
        ft=gait(c,p+p2) if mode=="walk" else (c+((-1 if p2==0 else 2)*hitch),sole)
        leg(im,k,at(c-2,157), (ox+ft[0],oy+ft[1]))
    add(im,"hips",at(133,154),t*.34)
    add(im,"torso",at(128,151),t)
    if not hide_banner:
        im.alpha_composite(banner)
        # The same rear-arm glove is re-composited over the pole; palm remains behind it.
        mask=Image.new("L",im.size);d=ImageDraw.Draw(mask)
        x,y=grip
        d.ellipse((*XY((x-3.8,y-5.7)),*XY((x+4.9,y+3.8))),fill=255)
        rear.putalpha(ImageChops.multiply(rear.getchannel("A"),mask));im.alpha_composite(rear)
    broke=armless or (mode=="loss" and i>=2)
    add(im,"near_stump" if broke else "near_arm",at(129,120),near+t*.35)
    if not hide_head:
        add(im,"head",at(116,122,-4.8*hitch if mode=="eat" else 0),ha+t*.25)
    if mode=="loss" and 2<=i<8:
        j=i-2
        dropped=sprite("arm_drop",im.size,(ox+128-10*j,oy+120+12*j-3.8*math.sin(j)),24*j-10)
        b=ink(dropped)
        if b[3]>g*S: dropped=ground(dropped,g)
        if i>=6: dropped.putalpha(dropped.getchannel("A").point(lambda a:round(a*(.70 if i==6 else .34))))
        im.alpha_composite(dropped)
    if keep_audit:
        audit["poses"].append({"action":key,"frame":i,"left":"stump" if broke else "intact","right":"hold","head":"connected"})
    return ground(im,g)
def die(i,cell):
    w,h=cell;ox,oy=(w-W)/2,(h-H)/2
    floor=sole+oy
    # Beat 1: armless stagger, then head falls while the torso remains upright.
    if i==0:return live("loss",True,0,8,cell,"die")
    angle=[0,0,0,0,0,10,29,52,72,88,94,94][i]
    c=Image.new("RGBA",(w*S,h*S))
    body=live("loss",True,0,8,cell,"die_body",True,i>=7,False)
    off=(ox+143,floor)
    body=ground(trans(body,XY(off),c.size,(off[0]-max(0,i-4)*1.25,floor),angle),floor,True)
    if i>=7:
        # Release the flag only after the actual forward collapse has started.
        j=i-7
        fallen=sprite("banner",c.size,(ox+53+j*1.1,floor-6), min(93,77+6*j),1.0-j*.025)
        c.alpha_composite(ground(fallen,floor,True))
    c.alpha_composite(body)
    j=i-1
    # Head leaves the neck and hits the ground before the body leans forward.
    x=ox+[102,92,78,65,57,53,50,49,49,49,49][j]
    y=min(floor-14,oy+[108,104,137,193,193,193,193,193,193,193,193][j])
    head=sprite("head",c.size,(x,y),min(76,18+19*j))
    if ink(head)[3]>=floor*S or j>=3:head=ground(head,floor-1,True)
    c.alpha_composite(head)
    audit["poses"].append({"action":"die","frame":i,"left":"stump","right":"released" if i>=7 else "hold","head":"detached","angle_left":angle,"body_floor":ink(body)[3]/S,"sole":floor})
    return c
base=(196,222);large=(310,244)
rows=[("walk","行走",16,11,True,"walk",False,base),("walk_armless","断臂行走",16,11,True,"walk",True,base),("eat","咬击",8,10,True,"eat",False,base),("eat_armless","断臂咬击",8,10,True,"eat",True,base),("left_arm_loss","左臂脱落",8,10,False,"loss",False,base),("die","先掉头再前扑",12,12,False,"die",True,large)]
atlas_meta={"zombie_id":"baiguling_banner","candidate":False,"cell_w":base[0],"cell_h":base[1],"pos":[-21.8,-37.66],"scale":[.78,.78],"foot_center_offset_px":sole-H/2,"animations":[]}
anim={}
for cell,name in ((base,"sheet.png"),(large,"death_sheet.png")):
    listed=[r for r in rows if r[-1]==cell]
    atlas=Image.new("RGBA",(cell[0]*max(a[2] for a in listed),cell[1]*len(listed)))
    assert max(atlas.size)<=4096
    for j,(key,label,n,fps,loop,mode,armless,_) in enumerate(listed):
        anim[key]=[]
        for i in range(n):
            c=die(i,cell) if key=="die" else live(mode,armless,i,n,cell,key)
            fr=c.resize(cell,R);b=ink(fr)
            assert b and min(b[0],b[1],cell[0]-b[2],cell[1]-b[3])>=3,(key,i,b)
            assert abs(b[3]-sole-(cell[1]-H)/2)<=1,(key,i,b)
            audit["motion_pixels"].append({"action":key,"frame":i,"alpha_bounds":b})
            atlas.alpha_composite(fr,(cell[0]*i,cell[1]*j));anim[key].append(fr)
        m=dict(name=key,row=j,count=n,fps=fps,loop=loop)
        if cell!=base:m.update(sheet=name,cell_w=cell[0],cell_h=cell[1])
        atlas_meta["animations"].append(m)
    atlas.save(O/name)
    print(name,atlas.size,flush=True)
(O/"sheet.json").write_text(json.dumps(atlas_meta,indent=2),encoding="utf-8")
assert sum(r[2] for r in rows)==68
assert all(x["left"]=="stump" for x in audit["poses"] if x["action"] in ("walk_armless","eat_armless","die"))
assert all(x["body_floor"]==x["sole"] for x in audit["poses"] if x["head"]=="detached")

# Independent render track for the *existing* death feedback; not composited into any actor PNG.
fx=[]
for i in range(8):
    p=(i+1)/8;c=Image.new("RGBA",(224*2,72*2));d=ImageDraw.Draw(c)
    for j in range(2):
        rx=(20+77*p-8*j)*2; ry=(6+12*p-2*j)*2;x,y=224,82
        alpha=round((1-p)*200)-(30*j)
        if alpha>0:d.ellipse((x-rx,y-ry,x+rx,y+ry),outline=(114,244,231,alpha),width=3)
    for j in range(9):
        a=(j+2)*2.39;dx=(20+82*p)*math.cos(a);dy=(4+17*p)*math.sin(a)-10*p
        x,y=224+dx*2,82+dy*2;v=(1-p)*190
        d.polygon([(x,y-4),(x+2.6,y),(x,y+4),(x-2.6,y)],fill=(171,255,239,round(v)))
    fx.append(c.resize((224,72),R))
fs=Image.new("RGBA",(224*8,72))
for i,q in enumerate(fx):fs.alpha_composite(q,(224*i,0))
fs.save(O/"soul_haste_fx_preview.png")
audit["foot_center_offset_px"]=sole-H/2
audit["soul_haste_preview_only"]={"separate_track":True,"runtime_lane_radius":240,"runtime_multiplier":1.2,"new_mechanic":False}
(O/"motion_audit.json").write_text(json.dumps(audit,indent=2),encoding="utf-8")

# Baked limb on hit at the native actor scale; death includes the only head.
for key, source_key in (("arm","arm_drop"),("head","head")):
    size=sizes[source_key]
    art=Image.open(P/(source_key+".png")).convert("RGBA").resize(size,R)
    if key=="arm":
        bounds=art.getchannel("A").point(lambda a:255 if a>=18 else 0).getbbox()
        art=art.crop(bounds)
    art.save(O/("baiguling_banner_"+key+".png"))
