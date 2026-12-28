from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
import numpy as np, math, json
ROOT=Path(__file__).parent
P=ROOT.parent/'red_eye_tyrant_v2'/'parts'; V=ROOT.parent/'red_eye_tyrant_v23_review'/'parts'
OUT=ROOT; OUT.mkdir(exist_ok=True); (OUT/'parts').mkdir(exist_ok=True)
W,H=720,600; SHIFT=np.array([100.,70.]); GROUND=557
FONTPATH='/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'
def load(path): return Image.open(path).convert('RGBA')
def part(n): return load(P/(n+'.png'))
def vec(x):return np.array(x,dtype=float)
def rot(v, a):
 c,s=math.cos(math.radians(a)),math.sin(math.radians(a)); x,y=v
 return np.array([x*c-y*s,x*s+y*c])
def point(p,anchor,angle,dest):return vec(dest)+rot(vec(p)-vec(anchor),angle)
def affine(im, src, dst, scale, angle=0):
 sx,sy=(scale,scale) if isinstance(scale,(int,float,np.float64)) else scale
 c,s=math.cos(math.radians(angle)),math.sin(math.radians(angle))
 mat=np.array([[c*sx,-s*sy],[s*sx,c*sy]]); inv=np.linalg.inv(mat)
 dst=vec(dst)+SHIFT; off=vec(src)-inv@dst
 return im.transform((W,H),Image.Transform.AFFINE,(inv[0,0],inv[0,1],off[0],inv[1,0],inv[1,1],off[1]),Image.Resampling.BICUBIC)
def combine(canvas,*layers):
 for im in layers:canvas.alpha_composite(im)
def angle(v):return math.degrees(math.atan2(v[1],v[0]))
def arm(src,sp,gp,shoulder,grip,weapon,wp,ws,woff):
 sv=vec(gp)-vec(sp); dv=vec(grip)-vec(shoulder)
 scale=np.linalg.norm(dv)/np.linalg.norm(sv); a=angle(dv)-angle(sv)
 return affine(weapon,wp,grip,ws,a+woff),affine(src,sp,shoulder,scale,a),a,scale
FAR=load(V/'rear_arm_grip.png'); NEAR=load(V/'front_arm_grip.png'); HIT=load(V/'front_arm_strike.png')
WF=part('weapon_dark'); WN=part('weapon')
FAR_SP=(438,87); FAR_GP=(157,559); NEAR_SP=(131,77); NEAR_GP=(493,418); HIT_SP=(925,139); HIT_GP=(195,790)
FR=vec((-62,103)); NR=vec((91,73)); STUMP=load(ROOT/'stump_warm.png')
STUMP.save(OUT/'parts'/'front_arm_stump_warm.png')
# Split the existing feather crest at the original metal socket, keeping cap/face registration.
helmet=part('helmet'); mask=Image.new('L',helmet.size,0); d=ImageDraw.Draw(mask)
d.polygon([(0,0),(305,0),(305,135),(170,135),(158,121),(145,117),(134,108),(124,96),(113,88),(106,83),(96,78),(81,78),(74,78),(0,78)],fill=255)
arr=np.asarray(helmet).copy(); m=np.asarray(mask)>0
a1=arr.copy(); a1[:,:,3]=np.where(m,a1[:,:,3],0); CREST=Image.fromarray(a1)
a2=arr.copy();a2[:,:,3]=np.where(m,0,a2[:,:,3]); CAP=Image.fromarray(a2)
CREST.save(OUT/'parts'/'helmet_crest.png');CAP.save(OUT/'parts'/'helmet_cap.png')
def bbox(im):return im.getbbox()
def terrain_leg(name,footx,scale_y,tilt):
 im=part(name); im=im.resize((round(im.width*.52),round(im.height*scale_y)),Image.Resampling.LANCZOS)
 im=im.rotate(-tilt,Image.Resampling.BICUBIC,expand=True); b=im.getbbox()
 out=Image.new('RGBA',(W,H)); x=round(footx+SHIFT[0]-(b[0]+b[2])/2); y=GROUND-b[3];out.alpha_composite(im,(x,y))
 assert out.getbbox()[3]==GROUND
 return out
def pose(name, p):
 a,dx,dy=p['torso'],p['pelvis'][0],p['pelvis'][1]; pelvis=vec((295,352)); dest=pelvis+vec((dx,dy))
 T=lambda x:point(x,pelvis,a,dest)
 def layer(im,pos,scale,anchor=None,extra=0):
  anchor=pos if anchor is None else anchor
  sx,sy=(scale,scale) if isinstance(scale,(int,float)) else scale
  sp=(vec(anchor)-vec(pos))/vec((sx,sy))
  return affine(im,sp,T(anchor),scale,a+extra)
 canvas=Image.new('RGBA',(W,H))
 # Cape dragged behind the center of mass during windup, follows the torso with lag.
 cape=layer(part('cape_back'),(280+(10 if a else 0),226),.53,(315,249),p['cape'])
 combine(canvas,cape)
 # Feet are exact floor contacts; adjustable leg compression represents bent knees.
 leg0=terrain_leg('rear_leg_boot_dark',p['feet'][0],p['legscale'],p['legs'][0])
 leg1=terrain_leg('front_leg_boot',p['feet'][1],p['legscale'],p['legs'][1])
 combine(canvas,leg0,leg1)
 fs=T((240,270)); ns=T((346,249) if name=='NEAR ARM RAISE' else (337,264))
 # Far right arm remains behind torso. For its striking pose solve the grounded hammer bottom.
 def far_at(delta,length=1.0):
  fg=fs+rot(FR,delta)*length
  return arm(FAR,FAR_SP,FAR_GP,fs,fg,WF,(300,77),.54,0),fg
 if name=='FAR ARM STRIKE':
  choices=[]
  for deg in np.linspace(-48,-5,87):
   (wm,ar,ang,sc),fg=far_at(float(deg))
   b=wm.getbbox()
   if b and b[3]<=GROUND and b[0]>0:
    choices.append((abs(GROUND-b[3]),abs(deg+25),deg,wm,ar,fg,ang,sc))
  if not choices: raise RuntimeError('no valid far ground pose')
  _,_,far_deg,fw,fa,fg,far_a,far_sc=min(choices,key=lambda x:(x[0],x[1]))
 elif name=='NEAR ARM STRIKE':
  # Retract far hand behind pelvis, weight of its hanging hammer counterbalances the strike.
  fg=fs+rot(FR,-117)*1.15
  fw,fa,far_a,far_sc=arm(FAR,FAR_SP,FAR_GP,fs,fg,WF,(300,77),.54,0);far_deg=-117
 else:
  (fw,fa,far_a,far_sc),fg=far_at(p['far_rot'],p.get('far_len',1.0));far_deg=p['far_rot']
 combine(canvas,fw,fa)
 # Pelvis and torso rotate separately so the layered waist does not split.
 hips=affine(part('hips_lower'),(71/.54,25/.54),dest,.54,p['hip'])
 torso=layer(part('body_upper'),(219,224),.56)
 combine(canvas,hips,torso)
 near_w=None
 if name=='ARM LOSS':
  # Short stump under lion shoulder armour, red torn cloth and bone remain visible.
  stump_pivot=(336,292); sm=affine(STUMP,(STUMP.width*.35,STUMP.height*.30),T(stump_pivot),.083,a+3)
  combine(canvas,sm)
  ng=None; near_a=0; near_sc=0
 elif name=='NEAR ARM STRIKE':
  # The near forearm crosses the front of the chest. Search geometric grip solutions
  # preserving the hand/shaft axis and ensuring head touches the floor without clipping.
  cand=[]
  for length in np.linspace(126,161,15):
   for deg in np.linspace(129,152,24):
    ng=ns+rot((length,0),float(deg)); w,ar,ng_a,ng_sc=arm(HIT,HIT_SP,HIT_GP,ns,ng,WN,(302,77),.57,-20)
    bb=w.getbbox()
    if bb is None or bb[0]<3 or bb[3]>GROUND:continue
    centroid=(bb[0]+bb[2])/2
    score=abs(GROUND-bb[3])*10+abs(ng[0]-207)*.07+abs(ng[1]-376)*.09+abs(centroid-200)*.025+abs(ng_sc-.14)*70
    cand.append((score,ng,w,ar,ng_a,ng_sc))
  if not cand:raise RuntimeError('no near strike contact')
  _,ng,near_w,near_arm,near_a,near_sc=min(cand,key=lambda x:x[0])
  combine(canvas,near_w,near_arm)
 else:
  # Near idle grip carries the muzzle-heavy mace at an 18-degree rearward tilt;
  # raised pose changes the whole shoulder/upper arm axis with its shaft.
  base_angle=angle(vec(NEAR_GP)-vec(NEAR_SP))
  idle_a=7.2
  na=idle_a+p['near_rot']; 
  ng=ns+rot((p.get('near_len',117),0),base_angle+na)
  near_w,near_arm,near_a,near_sc=arm(NEAR,NEAR_SP,NEAR_GP,ns,ng,WN,(302,77),.57,106)
  combine(canvas,near_w,near_arm)
 # Lion plate follows animated shoulder; near raise opens up the elbow, strike rolls it forward.
 armor=layer(part('shoulder_armor'),(306,210) if name=='NEAR ARM RAISE' else (297,225),.46,(346,249) if name=='NEAR ARM RAISE' else (337,264),p['plate'])
 combine(canvas,armor)
 # Head and helmet share the same mount and lean; crest has an independent secondary follow pivot.
 head_anchor=(250,270); head_extra=p['head']; hd=T(head_anchor)
 def head_layer(im,pos,scale,add=0,anchor=head_anchor):
  sx,sy=(scale,scale) if isinstance(scale,(int,float)) else scale
  dest1=point(anchor,head_anchor,a+head_extra,hd)
  return affine(im,(vec(anchor)-vec(pos))/vec((sx,sy)),dest1,scale,a+head_extra+add)
 combine(canvas,head_layer(part('head_armored'),(178,167),.53))
 # Render plume behind helmet cap, with the exact same crest root position.
 crest_anchor=(175+92*.68,124+79*.53)
 combine(canvas,head_layer(CREST,(175,124),(.68,.53),p['crest'],crest_anchor),
         head_layer(CAP,(175,124),(.68,.53)))
 b=bbox(canvas); assert b[0]>0 and b[1]>0 and b[2]<W and b[3]<=GROUND,(name,b)
 rep={'name':name,'torso_deg':a,'pelvis_shift_px':[dx,dy], 'head_relative_deg':head_extra,'plate_relative_deg':p['plate'],'cape_relative_deg':p['cape'],'crest_relative_deg':p['crest'],
 'feet_ground': [leg0.getbbox()[3],leg1.getbbox()[3]],'far_grip':list(fg+SHIFT),'near_grip':list(ng+SHIFT) if ng is not None else None,
 'far_mace_bbox':fw.getbbox(),'near_mace_bbox':near_w.getbbox() if near_w else None,'far_arm_angle_deg':far_a,'near_arm_angle_deg':near_a,
 'far_arm_scale':far_sc,'near_arm_scale':near_sc,'bounds':b}
 return canvas,rep

# All posture offsets refer to V2.3 review pixel coordinates, not runtime pixels.
POSES={
 'REST':dict(torso=0,pelvis=(0,0),hip=0,head=0,plate=0,cape=0,crest=0,feet=(262,344),legs=(0,0),legscale=.52,far_rot=0,near_rot=0),
 'FAR ARM RAISE':dict(torso=10,pelvis=(4,4),hip=3,head=5,plate=-6,cape=-15,crest=-8,feet=(254,348),legs=(-3,3),legscale=.49,far_rot=72,near_rot=0),
 'FAR ARM STRIKE':dict(torso=-15,pelvis=(-14,5),hip=-5,head=-5,plate=7,cape=-19,crest=9,feet=(247,342),legs=(-4,3),legscale=.50,far_rot=-25,near_rot=0),
 'NEAR ARM RAISE':dict(torso=11,pelvis=(5,4),hip=3,head=5,plate=-26,cape=-20,crest=5,feet=(255,350),legs=(-3,3),legscale=.49,far_rot=-4,near_rot=-48,near_len=142),
 'NEAR ARM STRIKE':dict(torso=-17,pelvis=(-17,5),hip=-6,head=-6,plate=8,cape=-22,crest=12,feet=(244,347),legs=(-4,4),legscale=.50,far_rot=-100,near_rot=0),
 'ARM LOSS':dict(torso=-8,pelvis=(-6,5),hip=-3,head=-8,plate=5,cape=-6,crest=5,feet=(257,344),legs=(-2,2),legscale=.50,far_rot=-10,near_rot=0)
}
# render consistent-floor contact board, no pose-specific fit/or arbitrary scaling.
board=Image.new('RGB',(1800,1040),'#729c4d'); draw=ImageDraw.Draw(board)
font=ImageFont.truetype(FONTPATH,23); small=ImageFont.truetype(FONTPATH,15)
reports=[]
for i,(name,p) in enumerate(POSES.items()):
 im,report=pose(name,p); reports.append(report)
 im.save(OUT/f'pose_{i+1:02d}.png')
 # same 0.82x scale, ground same baseline; each 600x520 tile.
 scale=.82; tile=im.resize((round(W*scale),round(H*scale)),Image.Resampling.LANCZOS)
 x=(i%3)*600; y=(i//3)*520
 board.paste(tile,(x+5,y+17),tile)
 ground=y+17+round(GROUND*scale); draw.line((x,ground,x+600,ground),fill='#e9dfa0',width=2)
 draw.text((x+12,y+10),f'{i+1:02d}  {name}',font=font,fill='#fff0c0')
 draw.text((x+12,ground+7),f'TORSO {p["torso"]:+d}°  |  PELVIS {p["pelvis"][1]:+d}px',font=small,fill='#f9e7b6')
 if i%3==2:draw.text((x+475,ground+7),'GROUND LINE',font=small,fill='#f9e7b6')
for c in (600,1200):draw.line((c,0,c,1040),fill='#56783b',width=2)
draw.line((0,520,1800,520),fill='#56783b',width=3)
board.save(OUT/'red_eye_tyrant_v24_six_poses.png')
(OUT/'pose_qa.json').write_text(json.dumps(reports,indent=2,ensure_ascii=False))
for r in reports: print(r['name'],r['bounds'],'far',r['far_mace_bbox'],'near',r['near_mace_bbox'])
