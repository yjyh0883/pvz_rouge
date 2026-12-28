from PIL import Image, ImageDraw, ImageFont
from pathlib import Path
import math,json,numpy as np
ROOT=Path(__file__).resolve().parent
SRC=ROOT/"red_eye_ironbreaker_v1"/"parts"
OUT=ROOT/"red_eye_ironbreaker_rig_v1"; OUT.mkdir(exist_ok=True)
W,H,FLOOR=672,400,372
# Render at 2x for clean rotation and subpixel positioning, then downsample.
S=2
R=Image.Resampling.BICUBIC
L=Image.Resampling.LANCZOS
parts={p.stem:Image.open(p).convert("RGBA") for p in SRC.glob("*.png")}
def rot(v,ang):
 a=math.radians(ang);x,y=v;return np.array([x*math.cos(a)-y*math.sin(a),x*math.sin(a)+y*math.cos(a)])
def V(x,y):return np.array([float(x),float(y)])
def layer(canvas,name,src,dst,scale,angle=0):
 im=parts[name]
 scale=np.array(scale if isinstance(scale,(tuple,list,np.ndarray)) else [scale,scale],float)
 a=math.radians(angle);c,s=math.cos(a),math.sin(a);M=np.array([[c,-s],[s,c]])@np.diag(scale)
 inv=np.linalg.inv(M)/S; offset=np.array(src)-inv@(np.array(dst)*S)
 data=(inv[0,0],inv[0,1],offset[0],inv[1,0],inv[1,1],offset[1])
 canvas.alpha_composite(im.transform(canvas.size,Image.Transform.AFFINE,data,R))
 return M
def link(canvas,name,a,b,A,B,width=1.):
 a,b,A,B=map(np.array,(a,b,A,B));svec=b-a;dvec=B-A
 # Two-point joint constraint: source shoulder and grip remain on both actual joints.
 sl=np.linalg.norm(svec);dl=np.linalg.norm(dvec);u=svec/sl;v=dvec/dl;u2=V(-u[1],u[0]);v2=V(-v[1],v[0])
 M=dl/sl*(np.outer(v,u)+width*np.outer(v2,u2));inv=np.linalg.inv(M)/S;off=a-inv@(A*S)
 data=(inv[0,0],inv[0,1],off[0],inv[1,0],inv[1,1],off[1])
 canvas.alpha_composite(parts[name].transform(canvas.size,Image.Transform.AFFINE,data,R))
 return A+M@(b-a)
# source pivot calibration in each actual cropped component
PIV={"head_red_eyes":(215,280),"torso":(146,72),"hips":(179,38),
"grip_shoulder":(242,58),"grip_palm":(76,266),"free_shoulder":(68,61),"free_fist":(143,281),
"near_thigh":(165,42),"near_sole":(125,296),"far_thigh":(121,42),"far_sole":(103,298),
"hammer_palm":(344,137),"shoulder_armor":(221,99),"back_harness":(80,67),"armless_stump":(64,66),"imp":(157,252)}
# global root is the midpoint of the hips; all upper joints follow its parent pose.
def leg_link(canvas,name,a,b,A,B,width):
 temp=Image.new("RGBA",canvas.size);link(temp,name,a,b,A,B,width);bbox=temp.getchannel("A").point(lambda a:255 if a>=48 else 0).getbbox();
 canvas.alpha_composite(temp,(0,round(B[1]*S)-bbox[3]))
def pose(walk=None,bob=0.0,lean=0.0,grip=None,hammer_ang=-6,free=None,arm_loss=False,head_on=True,imp_on=True,throw_imp=None,debug=False,free_front=False,hammer_on=True):
 can=Image.new("RGBA",(W*S,H*S))
 root=V(378,261+bob)
 def joint(x,y):return root+rot(V(x,y),lean)
 hip=joint(0,0);torso=joint(-10,-91);neck=joint(-48,-111)
 shg=joint(-48,-77);shf=joint(42,-78)
 grip=joint(-96,48) if grip is None else joint(*grip)
 free=joint(58,45) if free is None else joint(*free)
 # foot locking: soles fixed in each stance half; only swing foot lifts.
 def foot(p,center):
  p=p%1
  if p<.5:return V(center-10+40*p,FLOOR-2)
  t=(p-.5)*2;return V(center+10-20*(.5-.5*math.cos(math.pi*t)),FLOOR-2-8*math.sin(math.pi*t))
 nearsole=foot(walk,348) if walk is not None else V(342,FLOOR-2);farsole=foot(walk+.5,409) if walk is not None else V(412,FLOOR-2)
 hnear=joint(-25,37);hfar=joint(31,37)
 # layer order: far leg, harness, carried imp, far/free arm, near leg, hips, torso, weapon, gripping arm, shoulder, head.
 leg_link(can,"far_leg_boot",PIV["far_thigh"],PIV["far_sole"],hfar,farsole,1.0)
 layer(can,"back_harness",PIV["back_harness"],joint(22,-118),.34,lean+5)
 if imp_on and throw_imp is None:layer(can,"imp",PIV["imp"],joint(78,-102),.21,lean)
 if not arm_loss and not free_front:link(can,"free_arm",PIV["free_shoulder"],PIV["free_fist"],shf,free,.95)
 leg_link(can,"near_leg_boot",PIV["near_thigh"],PIV["near_sole"],hnear,nearsole,1.1)
 layer(can,"hips",PIV["hips"],hip,(.37,.29),lean)
 layer(can,"torso",PIV["torso"],torso,(.42,.41),lean)
 # Hammer pivot equals palm joint; it never slips relative to the closed fist.
 # Move the palm up just enough to keep the hammer head over the ground plane.
 hpoints=np.array(np.where(np.asarray(parts["concrete_hammer"])[:,:,3]>=48))[::-1].T
 htheta=math.radians(hammer_ang); hm=np.array([[math.cos(htheta),-math.sin(htheta)],[math.sin(htheta),math.cos(htheta)]])*.365
 rel=(hpoints-np.array(PIV["hammer_palm"]))@hm.T
 grip[1]-=max(0.0,grip[1]+rel[:,1].max()-(FLOOR-2))
 grip[0]+=max(0.0,4.0-(grip[0]+rel[:,0].min()))
 if hammer_on:layer(can,"concrete_hammer",PIV["hammer_palm"],grip,.365,hammer_ang)
 actual=link(can,"grip_arm",PIV["grip_shoulder"],PIV["grip_palm"],shg,grip,1.05)
 if not arm_loss and free_front:link(can,"free_arm",PIV["free_shoulder"],PIV["free_fist"],shf,free,.95)
 if arm_loss:layer(can,"armless_stump",PIV["armless_stump"],shf+V(11,16),.31,lean+12)
 layer(can,"shoulder_armor",PIV["shoulder_armor"],shf+V(5,-9),.33,lean-3)
 if head_on:layer(can,"head_red_eyes",PIV["head_red_eyes"],neck,.36,lean*.75)
 if throw_imp is not None:
  layer(can,"imp",PIV["imp"],throw_imp,.21,0)
 out=can.resize((W,H),L)
 if debug:
  dr=ImageDraw.Draw(out);joints=[root,torso,neck,shg,shf,grip,free,hnear,hfar,nearsole,farsole]
  for a,b in [(root,torso),(torso,neck),(torso,shg),(torso,shf),(shg,grip),(shf,free),(root,hnear),(root,hfar),(hnear,nearsole),(hfar,farsole)]:
   dr.line((tuple(a),tuple(b)),fill=(255,198,55,235),width=3)
  for j in joints:dr.ellipse((j[0]-4,j[1]-4,j[0]+4,j[1]+4),fill=(47,222,235,255),outline=(15,40,50,255))
 return out,{"grip_error":float(np.linalg.norm(actual-grip)),"root":list(root),"grip":list(grip),"neck":list(neck),"free_shoulder":list(shf),"free_fist":list(free),"feet":[list(nearsole),list(farsole)]}

def preview(im,name):
 bg=Image.new("RGBA",im.size,(116,165,89,255));bg.alpha_composite(im)
 ImageDraw.Draw(bg).line((0,FLOOR,W,FLOOR),fill=(65,103,48,255),width=1)
 bg.convert("RGB").save(OUT/name)
if __name__=="__main__":
 frame,_=pose()
 preview(frame,"neutral_preview.jpg")
 frame,_=pose(debug=True);preview(frame,"rig_preview.jpg")

def alpha_bbox(im):
 return im.getchannel("A").point(lambda a:255 if a>=48 else 0).getbbox()
def motion_walk(i, armless=False):
 p=i/16;t=2*math.pi*p
 return pose(walk=p,bob=-2.2*math.cos(2*t),lean=1.8*math.sin(t),grip=(-96+4*math.sin(t),48+2*math.cos(t)),hammer_ang=-6+2*math.sin(t),free=(58+11*math.sin(t),45+2*math.sin(t)),arm_loss=armless,imp_on=not armless)
def motion_smash(i, armless=False):
 # Two heavy strikes, held windup then ground contact, recoil and recovery.
 aa=[0,20,45,70,87,58,5,-8,10,37,65,88,54,4,-7,0]
 ha=[-6,1,14,29,38,40,3,-6,0,11,28,38,39,2,-6,-6]
 lean=[0,4,8,11,9,1,-9,-8,-3,4,10,9,1,-9,-7,0]
 bob=[0,-1,-3,-4,-4,0,6,4,1,-2,-4,-4,0,7,4,0]
 p=V(-48,-77)+rot(V(-48,125),aa[i])
 return pose(bob=bob[i],lean=lean[i],grip=p,hammer_ang=ha[i],free=(58+5*math.sin(i*math.pi/8),45-7*(aa[i]/90)),arm_loss=armless,imp_on=not armless)
def motion_throw(i):
 # Visible imp on back for initial windup; no duplicated imp after pick-up/release.
 hands=[(58,45),(75,20),(87,-40),(66,-85),(33,-125),(-2,-142),(-45,-125),(-59,-98),(-35,-40),(3,0),(58,35),(58,45)]
 le=[0,2,5,7,5,1,-4,-7,-5,-1,0,0]
 b=[0,0,-1,-2,-3,-3,-1,2,2,1,0,0]
 imp=None
 # The hand location is the same parent/world transform used by the arm.
 if 3<=i<=6:imp=V(378,261+b[i])+rot(V(*hands[i]),le[i])+V(0,13)
 return pose(bob=b[i],lean=le[i],free=hands[i],free_front=i>=4,imp_on=i<3,throw_imp=imp,grip=(-96,48),hammer_ang=-6)
def motion_arm_loss(i):
 im,meta=pose(arm_loss=i>0,imp_on=False,bob=[0,1,2,2,1,0,0,0][i],lean=[0,2,3,1,-1,0,0,0][i])
 if i==0:return im,meta
 # Detached free left arm starts at its shoulder and tumbles independently.
 t=i/7
 overlay=Image.new("RGBA",(W*S,H*S))
 sh=V(*meta["free_shoulder"])+V(112*t,-29*math.sin(t*math.pi)+166*t*t)
 ang=-10-80*t
 layer(overlay,"free_arm",PIV["free_shoulder"],sh,.33,ang)
 drop=overlay.resize((W,H),L);bb=alpha_bbox(drop)
 if bb and bb[3]>FLOOR:
  tmp=Image.new("RGBA",(W,H));tmp.alpha_composite(drop,(0,FLOOR-bb[3]));drop=tmp
 im.alpha_composite(drop)
 return im,meta
def motion_death(i):
 # Headless body rotated on a padded intermediate canvas, NOT clipped to frame.
 fold=min(1.0,max(0.0,(i-3)/4))
 body,meta=pose(arm_loss=True,head_on=False,imp_on=False,hammer_on=i<3,grip=(-96+80*fold,48+6*fold))
 angles=[0,0,0,8,22,37,52,67,78,86,90,90]
 pad=420;big=Image.new("RGBA",(W+2*pad,H+2*pad))
 big.alpha_composite(body,(pad,pad))
 big=big.rotate(angles[i],resample=R,center=(378+pad,FLOOR-2+pad),expand=False)
 bb=alpha_bbox(big); dx=-pad-min(i,8); dy=FLOOR-bb[3]
 dx+=max(0,6-(bb[0]+dx));dx-=max(0,bb[2]+dx-(W-6))
 result=Image.new("RGBA",(W,H));result.alpha_composite(big,(dx,dy))
 body_bb=alpha_bbox(result)
 if i>=3:
  # Weapon leaves the grasp when the torso collapses, settles independently on the lawn.
  hz=Image.new("RGBA",((W+2*pad)*S,(H+2*pad)*S));u=min(1.,(i-3)/5);palm=V(*meta["grip"])+V(-13*u,8*u)
  layer(hz,"concrete_hammer",PIV["hammer_palm"],palm+V(pad,pad),.365,-6+25*u);hz=hz.resize((W+2*pad,H+2*pad),L);wb=alpha_bbox(hz)
  weapon=Image.new("RGBA",(W,H));weapon.alpha_composite(hz,(-pad,FLOOR-wb[3]));weapon.alpha_composite(result);result=weapon
  meta["weapon_bbox"]=[wb[0]-pad,FLOOR-(wb[3]-wb[1]),wb[2]-pad,FLOOR]
 # Head first flies front-left, then lands at ground BESIDE the body.
 t=i/11
 p=V(*meta["neck"])+V(-246*t,-42*math.sin(math.pi*t)+240*t*t)
 bighead=Image.new("RGBA",((W+2*pad)*S,(H+2*pad)*S))
 layer(bighead,"head_red_eyes",PIV["head_red_eyes"],p+V(pad,pad),.36,-130*t)
 bighead=bighead.resize((W+2*pad,H+2*pad),L);hb=alpha_bbox(bighead)
 hx=-pad;hy=-pad
 if i>=8:
  blend=(i-7)/4
  closest=body_bb[0]-8-(hb[2]+hx)
  hx+=round(min(0,closest)*blend)
 hx+=max(0,4-(hb[0]+hx))
 if hb[3]+hy>FLOOR:hy+=FLOOR-(hb[3]+hy)
 if i==11:hy=FLOOR-hb[3]
 result.alpha_composite(bighead,(hx,hy))
 meta["body_bbox"]=list(body_bb);meta["head_bbox"]=[hb[0]+hx,hb[1]+hy,hb[2]+hx,hb[3]+hy]
 return result,meta
SEQ=[("walk",16,12,lambda i:motion_walk(i)),("double_slam",16,10,lambda i:motion_smash(i)),("throw_imp",12,10,motion_throw),("left_arm_loss",8,10,motion_arm_loss),("walk_armless",16,12,lambda i:motion_walk(i,True)),("double_slam_armless",16,10,lambda i:motion_smash(i,True)),("death_forward",12,10,motion_death)]
CN={"walk":"拖锤行走","double_slam":"双重重砸","throw_imp":"投掷小鬼","left_arm_loss":"残血左臂脱落","walk_armless":"断臂行走","double_slam_armless":"断臂重砸","death_forward":"掉头前倾死亡"}
def render(only_death=False):
 old=json.loads((OUT/"rig_manifest.json").read_text())["checks"] if only_death else {}
 data={};metrics={};metadata={"cell_w":W,"cell_h":H,"fps":12,"floor":FLOOR,"animations":[],"note":"Review atlas; independent imp projectile should be spawned after frame 6."}
 for name,num,fps,func in SEQ:
  seq=[];m=[]
  if only_death and name!="death_forward":
   atlas=Image.open(OUT/f"{name}.png").convert("RGBA");cols=min(6,num)
   seq=[atlas.crop(((i%cols)*W,(i//cols)*H,(i%cols+1)*W,(i//cols+1)*H)) for i in range(num)]
   data[name]=seq;metrics[name]=old[name];continue
  for i in range(num):
   im,meta=func(i);bb=alpha_bbox(im); assert bb
   meta["bbox"]=list(bb);m.append(meta);seq.append(im)
  data[name]=seq;metrics[name]=m
  print(name,"bounds",min(x["bbox"][0] for x in m),min(x["bbox"][1] for x in m),max(x["bbox"][2] for x in m),max(x["bbox"][3] for x in m),"grip",max(x["grip_error"] for x in m))
 # Android <=4096 width: 8 frames per row, individual optimized atlas per action.
 for name,num,fps,func in SEQ:
  cols=min(6,num);rows=(num+cols-1)//cols
  atlas=Image.new("RGBA",(W*cols,H*rows))
  for i,im in enumerate(data[name]):atlas.alpha_composite(im,((i%cols)*W,(i//cols)*H))
  if not only_death or name=="death_forward":atlas.save(OUT/f"{name}.png",optimize=True)
  metadata["animations"].append({"name":name,"sheet":name+".png","count":num,"columns":cols,"row":0,"fps":fps,"loop":name in ("walk","walk_armless")})
 (OUT/"rig_manifest.json").write_text(json.dumps({"pivots":PIV,"sheet":metadata,"checks":metrics},indent=2),encoding="utf8")
 # contact sheets for fast scanning. Zoom preview consistent across frames.
 font=ImageFont.truetype("/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc",22,index=2)
 tiny=ImageFont.truetype("/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc",14,index=2)
 cw,ch=336,200
 for start,end,labelstr in [(0,3,"A"),(3,7,"B")]:
  subset=SEQ[start:end]
  im=Image.new("RGB",(cw*6, (ch+49)*len(subset)+46),(235,240,229))
  draw=ImageDraw.Draw(im);draw.text((18,10),"铁锤暴君 · 骨骼绑定动作帧 "+labelstr,font=font,fill=(28,48,32))
  for r,(name,num,fps,_) in enumerate(subset):
   y=46+r*(ch+49);draw.text((12,y+2),f"{CN[name]}  {num} 帧 / {fps} fps",font=font,fill=(33,52,38))
   ids=([0,4,6,11,13,15] if "slam" in name else ([0,3,6,7,9,11] if name=="throw_imp" else ([0,2,4,7,9,11] if name=="death_forward" else np.linspace(0,num-1,6).round().astype(int))))
   for c,i in enumerate(ids):
    pic=data[name][i].copy()
    if name=="throw_imp" and 7<=i<12:
     t=(i-7)/4;ov=Image.new("RGBA",(W*S,H*S));layer(ov,"imp",PIV["imp"],V(328-155*t,140-49*math.sin(t*math.pi)+80*t),.21,-18*t);pic.alpha_composite(ov.resize((W,H),L))
    bg=Image.new("RGBA",(cw,ch),(119,163,89,255));bg.alpha_composite(pic.resize((cw,ch),L))
    im.paste(bg.convert("RGB"),(c*cw,y+30));draw.text((c*cw+8,y+ch+32),f"F{i:02d}",font=tiny,fill=(33,52,38))
  im.save(OUT/f"action_frames_{labelstr}.jpg",quality=94)
 # labeled animation: no music or sound; at stated FPS repeat walk / attacks.
 video=OUT/"video_frames_final_v3";video.mkdir(exist_ok=True)
 titlefont=ImageFont.truetype("/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc",26,index=2)
 subfont=ImageFont.truetype("/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc",17,index=2)
 fr=0
 for name,num,fps,_ in SEQ:
  repeats=2 if name in ("walk","walk_armless","double_slam","double_slam_armless") else 1
  seq=data[name]*repeats; duration=len(seq)/fps
  # play at original timing, modest hold for transitions; imp preview trajectory as separate released entity.
  for k in range(round((duration+.45)*30)):
   index=min(len(seq)-1,int(k/30*fps))
   img=seq[index].copy()
   if name=="throw_imp" and index>=7 and index<12:
    t=(index-7)/4;overlay=Image.new("RGBA",(W*S,H*S))
    layer(overlay,"imp",PIV["imp"],V(328-155*t,140-49*math.sin(t*math.pi)+80*t),.21,-18*t)
    img.alpha_composite(overlay.resize((W,H),L))
   canvas=Image.new("RGB",(1344,859),(24,39,27));ground=Image.new("RGBA",(W,H),(119,163,89,255));ground.alpha_composite(img)
   ImageDraw.Draw(ground).line((0,FLOOR,W,FLOOR),fill=(77,113,52,255),width=1)
   canvas.paste(ground.resize((1344,800),L).convert("RGB"),(0,59))
   d=ImageDraw.Draw(canvas);d.text((18,8),"铁锤暴君 | "+CN[name],font=titlefont,fill=(234,241,224))
   d.text((650,19),f"F{index%num:02d} / {num:02d}   {fps} fps",font=subfont,fill=(234,241,224))
   canvas.save(video/f"{fr:05d}.jpg",quality=92);fr+=1
 print("video frames",fr)
if __name__=="__main__":
 import sys
 render("--death-only" in sys.argv)
