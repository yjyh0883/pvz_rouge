from pathlib import Path
from PIL import Image,ImageDraw,ImageFont,ImageChops
import argparse,json,math,zipfile
R=Image.Resampling.LANCZOS
S=2; W,H=200,232; G=219
ROOT=Path(__file__).resolve().parent;P=ROOT/"parts"
arg=argparse.ArgumentParser();arg.add_argument("--output-dir",type=Path,default=ROOT/"baked")
O=arg.parse_args().output_dir.resolve();O.mkdir(parents=True,exist_ok=True)
dims={"head":(56,59),"helmet":(78,61),"near_guard":(54,58),"far_guard":(48,51),"torso":(84,91),"near_arm":(31,71),"near_stump":(31,71),"arm_drop":(31,71),"far_arm":(64,55),"hips":(69,38),"near_leg":(42,65),"far_leg":(41,64),"blade":(60,159),"grip_fingers":(64,55),"hem":(46,48),"helmet_cracked":(49,33),"guard_cracked":(41,35),"bone_debris":(32,21),"guard_debris":(35,21)}
uv={"head":(.62,.87),"helmet":(.585,.695),"near_guard":(.54,.64),"far_guard":(.51,.60),"torso":(.51,.87),"near_arm":(.615,.12),"near_stump":(.615,.12),"arm_drop":(.615,.12),"far_arm":(.76,.23),"hips":(.54,.24),"blade":(.50,.175),"hem":(.15,.28),"helmet_cracked":(.5,.50),"guard_cracked":(.50,.5),"bone_debris":(.5,.5),"guard_debris":(.5,.5)}
T={k:Image.open(P/(k+".png")).convert("RGBA").resize((w*S,h*S),R) for k,(w,h) in dims.items()}
_hm_raw=Image.open(P/"helmet.png").convert("RGBA")
_hm_mask=Image.new("L",_hm_raw.size,0)
# Far-side cheek guard + dark inner cavity sit behind the zombie head so the brow wraps naturally around the face.
ImageDraw.Draw(_hm_mask).polygon([(66,200),(77,178),(88,174),(103,180),(114,164),(128,175),(141,161),(156,169),(168,154),(181,165),(197,157),(200,269),(66,269)],fill=255)
_hm_a=_hm_raw.getchannel("A")
_hm_back=_hm_raw.copy();_hm_back.putalpha(ImageChops.multiply(_hm_a,_hm_mask))
_hm_front=_hm_raw.copy();_hm_front.putalpha(ImageChops.subtract(_hm_a,_hm_mask))
T["helmet_back"]=_hm_back.resize((78*S,61*S),R);T["helmet_front"]=_hm_front.resize((78*S,61*S),R)
uv["helmet_back"]=uv["helmet"];uv["helmet_front"]=uv["helmet"]
audit={"hold":[],"frames":[]}
def xy(a):return tuple(round(S*v) for v in a)
def bb(a,m=38):return a.getchannel("A").point(lambda x:255 if x>=m else 0).getbbox()
def rotate(vec,a):
    r=math.radians(a);c,s=math.cos(r),math.sin(r)
    return (c*vec[0]+s*vec[1],-s*vec[0]+c*vec[1])
def plus(a,b):return (a[0]+b[0],a[1]+b[1])
def minus(a,b):return (a[0]-b[0],a[1]-b[1])
def tp(img,from_px,wh,at,angle=0,sc=1):
    r=math.radians(angle);co=math.cos(r)/sc;si=math.sin(r)/sc
    qx,qy=from_px;x,y=xy(at)
    return img.transform(wh,Image.Transform.AFFINE,(co,-si,qx-co*x+si*y,si,co,qy-si*x-co*y),Image.Resampling.BICUBIC)
def pivot(k):
    im=T[k];u,v=uv[k]
    return (im.width*u,im.height*v)
def sp(k,wh,at,a=0,sc=1):
    return tp(T[k],pivot(k),wh,at,a,sc)
def add(c,k,at,a=0,sc=1):c.alpha_composite(sp(k,c.size,at,a,sc))
def tight_grip():
    blade=T["blade"];a=blade.getchannel("A");y=round(blade.height*uv["blade"][1])
    col=[x for x in range(blade.width) if a.getpixel((x,y))>120]
    assert col
    uv["blade"]=((col[0]+col[-1]+1)/(2*blade.width),y/blade.height)
tight_grip()
T["hilt"]=T["blade"].copy()
_hilt_mask=Image.new("L",T["hilt"].size)
ImageDraw.Draw(_hilt_mask).rectangle((0,0,T["hilt"].width,round(T["hilt"].height*.372)),fill=255)
T["hilt"].putalpha(ImageChops.multiply(T["hilt"].getchannel("A"),_hilt_mask))
uv["hilt"]=uv["blade"]
def lower(c,k,hip,foot):
    t=T[k];w,h=t.size
    u,v=(w*.62,h*.14),(w*.52,h*.975)
    x,y=xy(hip);fx,fy=xy(foot);dy=v[1]-u[1]
    z=(fy-y)/dy;q=(fx-x-(v[0]-u[0]))/dy
    ty=y-z*u[1];tx=x-u[0]-q*u[1]
    c.alpha_composite(t.transform(c.size,Image.Transform.AFFINE,(1,-q/z,-tx+q*ty/z,0,1/z,-ty/z),Image.Resampling.BICUBIC))
def lock(x,p):
    r=p%1;d=22*(16/11)/.78/4
    if r<.5:return x-d+4*d*r,G
    u=2*(r-.5);return x+d*math.cos(math.pi*u),G-8.6*math.sin(math.pi*u)
def floor_lock(im,y):
    b=bb(im);assert b
    dy=round(S*y)-b[3]
    v=Image.new("RGBA",im.size)
    v.alpha_composite(im,(0,dy))
    return v,dy/S
def glove(c,shoulder,grip):
    t=T["far_arm"];pv=pivot("far_arm")
    src=(t.width*.151,t.height*.641)
    a=((src[0]-pv[0])/S,(src[1]-pv[1])/S);b=minus(grip,shoulder)
    ang=math.degrees(math.atan2(a[1],a[0])-math.atan2(b[1],b[0]))
    sc=math.hypot(*b)/math.hypot(*a)
    assert .35<=sc<=1.82,(round(sc,2),shoulder,grip)
    fitted=rotate((a[0]*sc,a[1]*sc),ang)
    assert math.dist(b,fitted)<1.0e-5
    arm=sp("far_arm",c.size,shoulder,ang,sc)
    # Original painted knuckles articulated separately; circular masking obscured the grip.
    x,y=grip
    fore=tp(T["grip_fingers"],pv,c.size,shoulder,ang,sc)
    assert fore.getchannel("A").crop((*xy((x-1,y-1)),*xy((x+2,y+2)))).getextrema()[1]>190
    return arm,fore
def weapon(c,grip,want,floor,key,i,max_correction=52):
    # Fit with extra padding first, so even blade pixels outside the viewport would be counted.
    p=148*S;wh=c.width+2*p,c.height+2*p
    gx,gy=grip;at=(gx+148,gy+148)
    # Fast conservative proxy for early candidate angles: actual full alpha check for used frame.
    b=bb(T["blade"]);pv=pivot("blade")
    silhouette=[((x-pv[0])/S,(y-pv[1])/S) for x,y in [(b[0],b[1]),(b[2],b[1]),(b[0],b[3]),(b[2],b[3])]]
    order=[0]+[j for n in range(4,max_correction+1,4) for j in (n,-n)]
    proposed=[]
    for j in order:
        a=want+j
        vertices=[plus(grip,rotate(x,a)) for x in silhouette]
        bad=sum(max(0,3-x,x-c.width/S+3,3-y,y-floor+1) for x,y in vertices)
        proposed.append((bad*.39+abs(j),abs(j),a))
    for _,_,a in sorted(proposed):
        probe=sp("blade",wh,at,a);b=bb(probe)
        limits=(b[0]-p,b[1]-p,c.width+p-b[2],c.height+p-b[3])
        if min(limits)<3*S or b[3]>p+floor*S+1:continue
        px,py=xy(at);aa=probe.getchannel("A").crop((px-2,py-2,px+3,py+3)).getextrema()[1]
        assert aa>=180,(key,i,aa)
        audit["hold"].append(dict(action=key,frame=i,raster_alpha_at_grip=aa,min_edge_px=min(limits)/S,angle=round(a,2),correction=round(a-want,2),grip_xy=(round(gx,2),round(gy,2))))
        return probe.crop((p,p,c.width+p,c.height+p)),a
    raise AssertionError(("blade out of canvas or ground",key,i,grip,want,floor))
def helmet_and_head(c,at,a,armored):
    if armored:
        add(c,"helmet_back",plus(at,rotate((1,-25),a)),a-3,1.08)
    add(c,"head",at,a)
    if armored:
        add(c,"helmet_front",plus(at,rotate((1,-25),a)),a-3,1.08)
def spec(mode,i,n):
    p=i/n;s=math.sin(2*math.pi*p)
    # shift x,y, torso lean, near arm angle, wrist dx/dy, blade angle, shoulder twist
    if mode=="walk":return (-1.0*s,-1.8*s*s,2.0*s,9*s,1.8*s,0,66+2.4*s,0)
    if mode=="eat":
        q=[0,.21,.63,1,1,.86,.52,.31,.12,0][i]
        return (-6*q,1*q,8*q,-48*q,[0,1,7,13,12,-5,-6,-4,-2,0][i],[0,-6,-15,-27,-32,-11,1,2,1,0][i],[66,105,149,-171,-142,-86,-63,-112,171,66][i],2*q)
    if mode=="sweep":
        q=[0,.18,.4,.68,.87,1,1,.74,.49,.29,.1,0][i]
        return ([0,3,5,8,10,8,-8,-12,-8,-4,-2,0][i],-1.3*q,[-1,-4,-7,-9,-11,-12,13,11,7,4,1,0][i],-40*q,[0,4,9,16,23,27,-9,-11,-8,-4,-2,0][i],[0,-7,-12,-17,-21,-23,-6,1,0,-1,0,0][i],[66,100,132,155,174,-175,-99,-72,-63,-111,165,66][i],[-1,-2,-3,-4,-5,-6,6,7,5,3,1,0][i])
    if mode=="dash":
        q=[0,.23,.53,.72,.98,1,.75,.43,.2,0][i]
        return ([0,2,4,1,-6,-18,-17,-9,-5,0][i],[-1,-4,-7,-6,-3,5,4,1,0,0][i],[0,-6,-11,-8,8,20,16,8,3,0][i],-37*q,[0,3,7,10,6,-11,-10,-4,-1,0][i],[0,-10,-24,-37,-31,-8,0,-2,0,0][i],[66,106,150,-171,-144,-83,-66,-120,167,66][i],0)
    if mode in ("break","stagger"):
        q=[0,.38,.64,1,.82,.59,.26,0][i]
        return (4*q,-3.4*q,-9*q,13*q,3*q,2*q,66+8*q,0)
    return (0,0,0,0,0,0,66,0)
def hand_pos(mode,i,p):
    if mode=="walk":
        q=math.sin(2*math.pi*p)
        return (172+3*q,164+1.7*q)
    if mode=="eat":
        return [(172,164),(168,153),(157,137),(137,120),(110,114),(80,141),(87,154),(111,126),(150,145),(172,164)][i]
    if mode=="sweep":
        return [(172,164),(172,158),(171,150),(159,131),(152,118),(144,116),(78,142),(81,148),(91,151),(115,133),(151,141),(172,164)][i]
    if mode=="dash":
        return [(172,164),(166,148),(150,135),(126,118),(113,108),(76,145),(84,154),(110,133),(146,140),(172,164)][i]
    if mode in ("break","stagger"):
        q=[0,.32,.62,1,.85,.53,.22,0][i]
        return (172+3*q,164-7*q)
    return (172,164)
def actor(mode,i,n,cell,armor,ar,no_head=False,draw_right=True):
    w,h=cell;ox,oy=(w-W)/2,(h-H)/2
    floor=G+oy;c=Image.new("RGBA",(w*S,h*S))
    bx,by,rot,near,wx,wy,bladeang,twist=spec(mode,i,n)
    p=i/n
    def at(x,y):return (ox+x+bx,oy+y+by)
    lx,ly=hand_pos(mode,i,p)
    # Weapon is in the anatomical right (near side), under the visible shoulder plate.
    # Let that shoulder roll a few pixels toward the swing before fitting its only wrist.
    right_s=at(151-min(17,max(0,126-lx)*.37)+twist*.26,126+max(0,rot)*.10)
    gr=at(lx,ly)
    if math.dist(gr,right_s)<19: gr=(right_s[0]+19,gr[1])
    right_arm,fore=glove(c,right_s,gr)
    # Non-weapon left goes on the far side before torso/plates. Its short open fingers
    # hang toward the ground and do not swing across the right-hand grip.
    left_s=at(103-twist*.45,126)
    sway=4.0*math.sin(2*math.pi*p) if mode=="walk" else max(-5,min(11,-rot*.60))
    add(c,"near_stump" if ar else "near_arm",left_s,6+sway, .80)
    if armor:
        add(c,"far_guard",at(114-twist*.41,125),rot*.53)
    add(c,"hem",at(153,137),rot*.32+2*math.sin(2*math.pi*p))
    for k,x,shift in (("far_leg",132,.5),("near_leg",160,0)):
        if mode=="walk": sx,sy=lock(x,p+shift)
        elif mode=="dash":
            approach=[0,0,5,4,-4,-17,-21,-15,-7,0][i]
            lift=[0,2,10,16,10,0,0,1,0,0][i]
            sx=x+approach*(1 if shift else .30);sy=G-lift*(1 if shift else 0)
        else:
            sx=x+bx*(.32 if shift else .13);sy=G
        lower(c,k,at(x-1,164),(ox+sx,oy+sy))
    add(c,"hips",at(143,161),rot*.34)
    add(c,"torso",at(142,169),rot)
    if draw_right:c.alpha_composite(right_arm)
    if armor:
        add(c,"near_guard",at(158+twist*.41,129),rot*.75+near*.095)
    if not no_head:
        delta=-4.5 if mode=="eat" and i in (4,5,6) else 0
        helmet_and_head(c,at(133+delta,122),rot*.65,armor)
    a,d=floor_lock(c,floor)
    rect=Image.new("RGBA",c.size);rect.alpha_composite(fore,(0,round(d*S)))
    return a,rect,(gr[0],gr[1]+d),bladeang,(ox,oy),floor,(right_s[0],right_s[1]+d)
def add_spell_line(c,key,mode,i,point,blade_ang):
    # Candidate silhouette trails, separate overlay in review images only (not in sprite atlases).
    return
def shards(c,i,ox,oy,floor):
    if 2<=i<8:
        t=i-2
        for j,(k,x,y,dx,dy) in enumerate([("helmet_cracked",108,68,-12,-10),("guard_cracked",167,108,12,-9),("bone_debris",116,113,-11,-6),("guard_debris",171,124,12,-6)]):
            part_pos=(ox+x+dx*t,oy+y+dy*t+5*t*t)
            q=sp(k,c.size,part_pos,(j+.5)*(17*t+9)*(-1 if j%2 else 1),.94-.05*t)
            if bb(q) is None:continue
            if bb(q)[3]>=floor*S:q,_=floor_lock(q,floor)
            if i>=6:q.putalpha(q.getchannel("A").point(lambda x:round(x*(.62 if i==6 else .39))))
            c.alpha_composite(q)
def normal(mode,key,i,n,cell,armor,ar):
    active=armor if mode!="break" else i<2
    c,f,pt,theta,(ox,oy),floor,_=actor(mode,i,n,cell,active,ar)
    li,final=weapon(c,pt,theta,floor,key,i)
    behind_pose=mode in ("walk","rest","break","stagger") or (mode=="eat" and i in (0,1,2,9)) or (mode=="sweep" and i in (0,1,2,3,4,5,11)) or (mode=="dash" and i in (0,1,2,3,9))
    if behind_pose:
        behind=li.copy();behind.alpha_composite(c);c=behind
        # The broad blade travels behind the cloak, only the installed grip is redrawn
        # at the really exposed hand plane, then the original painted fingers cover it.
        c.alpha_composite(sp("hilt",c.size,pt,final))
    else:c.alpha_composite(li)
    c.alpha_composite(f)
    if mode=="break":shards(c,i,ox,oy,floor)
    return c,dict(armor=active,armless=ar,head="attached",near_right_grip=True,far_left_stump=ar,weapon_degrees=round(final,2))
def dead(i,n,cell):
    w,h=cell; ox,oy=(w-W)/2,(h-H)/2;floor=G+oy
    if i==0:
        c,r=normal("rest","die",0,12,cell,False,True)
        r.update(lean_left=0,head_landed=False)
        return c,r
    c,f,pt,_,base,floor,shoulder=actor("rest",0,12,cell,False,True,True,False)
    angle=[0,0,0,0,0,12,28,44,66,83,94,94][i]
    orig=(ox+158,floor);to=(orig[0]-max(0,i-4)*1.8,floor)
    body=tp(c,xy(orig),c.size,to,angle);body,d=floor_lock(body,floor)
    g=plus(plus(to,rotate(minus(pt,orig),angle)),(0,d))
    s=plus(plus(to,rotate(minus(shoulder,orig),angle)),(0,d))
    if i>=7:
        g=(g[0],min(g[1],floor-25))
        s=(s[0],min(s[1],floor-17))
    if math.dist(g,s)<18:g=(s[0]-18,g[1])
    r,lay=glove(body,s,g)
    if bb(r)[3]>floor*S:
        raise_by=bb(r)[3]/S-floor
        g=(g[0],g[1]-raise_by);s=(s[0],s[1]-raise_by)
        r,lay=glove(body,s,g)
    body.alpha_composite(r)
    want=[66,66,66,66,66,75,84,94,104,103,91,81][i]
    sword,deg=weapon(body,g,want,floor,"die",i,104)
    body.alpha_composite(sword);body.alpha_composite(lay)
    l=i-1
    hx=ox+[108,93,76,59,49,45,43,43,43,43,43][l]
    hy=min(floor-13,oy+[114,110,145,206,208,210,210,210,210,210,210][l])
    hd=sp("head",body.size,(hx,hy),min(77,14+20*l))
    if l>=3 or bb(hd)[3]>=floor*S:hd,_=floor_lock(hd,floor-1)
    body.alpha_composite(hd)
    return body,dict(armor=False,armless=True,head="detached",head_landed=l>=3,lean_left=angle,near_right_grip=True,far_left_stump=True,weapon_degrees=round(deg,2))
groups=[]
for mode,anim,file,wh,n,fps,loop,hit in [
 ("walk","walk","sheet.png",(460,250),16,11,True,-1),
 ("eat","eat","attack_sheet.png",(440,302),10,11,True,5),
 ("sweep","bone_sweep","sweep_sheet.png",(440,302),12,12,False,6),
 ("dash","bone_dash_slash","dash_sheet.png",(440,302),10,12,False,5),
]:
    rows=[]
    for armored in (True,False):
        for armless in (False,True):
            key=anim+("" if armored else "_alt")+("_armless" if armless else "")
            rows.append((mode,key,armored,armless,n,fps,loop,hit))
    groups.append((file,wh,rows))
groups.extend([
 ("break_sheet.png",(460,274),[("break","armor_break",True,False,8,10,False,2),("break","armor_break_armless",True,True,8,10,False,2)]+[("stagger","stance_break"+("" if a else "_alt")+("_armless" if r else ""),a,r,8,11,False,1) for a in (True,False) for r in (False,True)]),
 ("death_sheet.png",(420,282),[("die","die",False,True,12,12,False,-1)])
])
meta=dict(zombie_id="baiguling_lord",candidate=False,cell_w=460,cell_h=250,pos=[-23,-45.34],scale=[.78,.78],foot_center_offset_px=103,animations=[])
frames={}
for file,wh,rows in groups:
    w,h=wh;y=G+(h-H)/2
    cols=8
    atlas=Image.new("RGBA",(w*cols,h*sum(math.ceil(r[4]/cols) for r in rows)))
    assert max(atlas.size)<=4096
    row=0
    for mode,key,armor,ar,n,fps,loop,hit in rows:
        frames[key]=[]
        for i in range(n):
            c,pose=dead(i,n,wh) if mode=="die" else normal(mode,key,i,n,wh,armor,ar)
            f=c.resize(wh,R);b=bb(f)
            assert b and min(b[0],b[1],w-b[2],h-b[3])>=3,(key,i,b)
            assert abs(b[3]-y)<=1,(key,i,b,y)
            atlas.alpha_composite(f,(w*(i%cols),h*(row+i//cols)));frames[key].append(f)
            audit["frames"].append(dict(name=key,frame=i,bounds=b,floor=y,**pose))
        m=dict(name=key,row=row,count=n,columns=cols,fps=fps,loop=loop)
        row+=math.ceil(n/cols)
        if file!="sheet.png":m.update(sheet=file,cell_w=w,cell_h=h)
        if hit!=-1:m["impact_frame"]=hit
        meta["animations"].append(m)
    atlas.save(O/file);print(file,atlas.size,flush=True)
assert len(meta["animations"])==23 and sum(a["count"] for a in meta["animations"])==252
assert len(audit["hold"])==252
assert all(a["armless"] for a in audit["frames"] if a["name"].endswith("_armless") or a["name"]=="die")
m=[a for a in audit["frames"] if a["name"]=="die"]
assert all(not a["armor"] for a in m) and m[1]["head"]=="detached" and m[4]["head_landed"] and m[4]["lean_left"]==0 and m[5]["lean_left"]>0
meta["part_offsets"]={'arm': [-23.79, -11.02], 'head': [-2.5, -58.47], 'helmet': [-5.55, -77.24], 'shoulder_left': [-12.45, -43.08], 'shoulder_right': [20.56, -42.31]}
(O/"sheet.json").write_text(json.dumps(meta,indent=2),encoding="utf-8")
(O/"motion_audit.json").write_text(json.dumps(audit,indent=2),encoding="utf-8")
print("Packed 252 poses, full sword and grip checked in every pose; death only bare.",flush=True)
DROPS = {'arm': ('arm_drop', (31, 71), (25, 57), True), 'head': ('head', (56, 59), (56, 59), False), 'helmet': ('helmet', (78, 61), (78, 61), False), 'helmet_broken': ('helmet_cracked', (49, 33), (49, 33), True), 'shoulder_left': ('far_guard', (48, 51), (48, 51), False), 'shoulder_right': ('near_guard', (54, 58), (54, 58), False), 'shoulder_left_broken': ('bone_debris', (32, 21), (32, 21), True), 'shoulder_right_broken': ('guard_cracked', (41, 35), (41, 35), True), 'broken': ('guard_debris', (35, 21), (35, 21), True)}

def export_debris(parts_folder, dest_folder):
    dest_folder.mkdir(parents=True,exist_ok=True)
    for name,(key,native,out,crop) in DROPS.items():
        img=Image.open(parts_folder/(key+".png")).convert("RGBA").resize(tuple(2*v for v in native),Image.Resampling.LANCZOS).resize(native,Image.Resampling.LANCZOS)
        if out!=native:img=img.resize(out,Image.Resampling.LANCZOS)
        if crop:
            border=img.getchannel("A").point(lambda a:255 if a>=18 else 0).getbbox()
            assert border,name
            img=img.crop(border)
        img.save(dest_folder/("baiguling_lord_"+name+".png"))

export_debris(P,O/'runtime_parts')

def export_portrait(frame, output):
    b=frame.getchannel("A").point(lambda a:255 if a>=20 else 0).getbbox()
    assert b
    art=frame.crop(b)
    u=238/max(art.size)
    f=art.resize((round(art.width*u),round(art.height*u)),Image.Resampling.LANCZOS)
    result=Image.new("RGBA",(256,256))
    result.alpha_composite(f,((256-f.width)//2,247-f.height))
    result.save(output)

export_portrait(frames["walk"][0],O/"a3_baiguling_lord.png")
