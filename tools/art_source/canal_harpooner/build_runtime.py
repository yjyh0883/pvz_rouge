from pathlib import Path
from PIL import Image
from math import sin,cos,pi,radians,hypot,atan2
import json,sys
P=Path(__file__).resolve().parent
if len(sys.argv)!=2:
 raise SystemExit("Usage: python build_runtime.py OUTPUT_DIRECTORY")
OUT=Path(sys.argv[1]).resolve(); OUT.mkdir(parents=True,exist_ok=True)
W,H=216,180;S=3;GROUND=174;L=Image.Resampling.LANCZOS;B=Image.Resampling.BICUBIC
old=Image.open(P/'old_sheet.png').convert('RGBA')
C={p.stem:Image.open(p).convert('RGBA') for p in (P/'parts').glob('*.png')}
def affine(can,im,src,dst,A):
 # Compose each art layer via a canvas-sized inverse affine transform.
 a,b,c,d=A;det=a*d-b*c
 ia,ib,ic,id=d/det,-b/det,-c/det,a/det
 tx,ty=dst[0]*S,dst[1]*S;sx,sy=src
 can.alpha_composite(im.transform(can.size,Image.Transform.AFFINE,(ia/S,ib/S,sx-(ia*tx+ib*ty)/S,ic/S,id/S,sy-(ic*tx+id*ty)/S),B))

def pose_layer(can,k,src_frac,dst,size,deg=0):
 im=C[k];r=radians(deg);cs,sn=cos(r),sin(r);sx,sy=size[0]/im.width,size[1]/im.height
 affine(can,im,(im.width*src_frac[0],im.height*src_frac[1]),dst,(cs*sx,-sn*sy,sn*sx,cs*sy))

def reach(can,k,s0,s1,t0,t1,width_mul=1):
 im=C[k];q0=(s0[0]*im.width,s0[1]*im.height);q1=(s1[0]*im.width,s1[1]*im.height)
 vx,vy=q1[0]-q0[0],q1[1]-q0[1];ux,uy=t1[0]-t0[0],t1[1]-t0[1]
 l,m=hypot(vx,vy),hypot(ux,uy);v0,v1=vx/l,vy/l;u0,u1=ux/m,uy/m
 # Preserve true anatomical shoulder and keep the cuff pinned to the same prop grip.
 q=m/l; n=(m/l)*width_mul
 A=(q*u0*v0+n*u1*v1,q*u0*v1-n*u1*v0,q*u1*v0-n*u0*v1,q*u1*v1+n*u0*v0)
 affine(can,im,q0,t0,A)

def foot(p,cx):
 if p<.5:return cx+(-.25+p)*24/.78*16/12,GROUND
 t=(p-.5)*2
 return cx+cos(t*pi)*24/.78*16/12/4,GROUND-7.0*sin(t*pi)

def leg(can,k,hip,toe):
 im=C[k]
 # Near and far top attachment points and actual sole centers use separate artwork coordinates.
 px0=(.64 if k=='front_leg_boot' else .43)*im.width;py0=6
 px1=(.48 if k=='front_leg_boot' else .46)*im.width;py1=im.height-1
 x0,y0=hip;x1,y1=toe
 sx=(28 if k=='front_leg_boot' else 26)/im.width
 sy=(y1-y0)/(py1-py0);sk=((x1-x0)-sx*(px1-px0))/(py1-py0)
 affine(can,im,(px0,py0),hip,(sx,sk,0,sy))

def frame(i,kind):
 can=Image.new('RGBA',(W*S,H*S))
 walk=kind.startswith('walk');broken=kind.endswith('armless')
 if walk:
  phase=((i+3)%16)/16;sv=sin(2*pi*phase);lift=-1.4*(1-cos(4*pi*phase))/2
  thrust=0;curl=0;shaft=15+1.1*sin(2*pi*phase+.35)
  feet=(foot((phase+.5)%1,110),foot(phase,138))
 elif kind=='eat_armless':
  phase=0;sv=0;lift=[0,1,2.3,3,1.3,2.4,1,0][i]
  thrust=[0,-1,2,5,3,4,1,0][i];curl=[0,-1,2,6,4,5,2,0][i]
  shaft=[15,18,21,25,23,25,18,15][i]
  feet=((109,GROUND),(137,GROUND))
 else:
  phase=0;sv=0;lift=[0,1.7,1.4,-.6,-.3,0,.5,0][i]
  thrust=[0,-3,-5,10,8,4,-1,0][i];curl=[0,-2,-4,5,4,2,0,0][i]
  shaft=[15,13,10,4,5,8,12,15][i]
  feet=((113,GROUND),(134,GROUND))
 torsoX=124+sv*.7-thrust*.55;torsoY=117+lift
 shoulder=(torsoX+13,torsoY-20);far_shoulder=(torsoX-11,torsoY-17)
 tip=(17+sv*.8-thrust*1.1,91+lift+curl)
 # The shaft's shaft-center row is measured at 30/63 on this isolated cutout.
 theta=radians(shaft+(3 if broken else 0));cs,sn=cos(theta),sin(theta)
 def grip(fr):return tip[0]+150*fr*cs,tip[1]+150*fr*sn
 far,near=grip(.40),grip(.79)
 leg(can,'rear_leg_boot',(torsoX-4,torsoY+16),feet[0])
 leg(can,'front_leg_boot',(torsoX+10,torsoY+17),feet[1])
 pose_layer(can,'hips_lower',(.48,.30),(torsoX+4,torsoY+7),(40,33),sv*.6)
 reach(can,'rear_arm',(.83,.20),(.11,.75),far_shoulder,(far[0]+5,far[1]+1),.92)
 pose_layer(can,'body_upper',(.46,.74),(torsoX,torsoY),(47,48),curl*.65)
 pose_layer(can,'head',(.69,.88),(torsoX-11,torsoY-21),(55,55),-1.2*sv+curl)
 pose_layer(can,'fist_far',(.52,.52),far,(16,17),shaft-15)
 if not broken:
  pose_layer(can,'fist_near',(.49,.55),near,(17,17),shaft-15)
 pose_layer(can,'harpoon',(0,.475),tip,(150,24),shaft+(3 if broken else 0))
 if broken:
  pose_layer(can,'arm_stump',(.20,.14),shoulder,(29,43),8+2*sv)
 else:
  reach(can,'front_arm',(.22,.13),(.64,.83),shoulder,(near[0],near[1]-4),.99)
 pose_layer(can,'fist_far_front',(.52,.52),far,(16,17),shaft-15)
 if not broken:pose_layer(can,'fist_near_front',(.49,.55),near,(17,17),shaft-15)
 return can.resize((W,H),L)

def attack(i):
 fr=old.crop((i*216,180,(i+1)*216,360))
 im=Image.new('RGBA',(W,H));im.alpha_composite(fr,(0,-2));return im

seq={'walk':[frame(i,'walk') for i in range(16)],'eat':[attack(i) for i in range(8)],'harpoon_thrust':[frame(i,'harpoon_thrust') for i in range(8)],'walk_armless':[frame(i,'walk_armless') for i in range(16)],'eat_armless':[frame(i,'eat_armless') for i in range(8)],'harpoon_thrust_armless':[frame(i,'harpoon_thrust_armless') for i in range(8)]}
atlas=Image.new('RGBA',(W*16,H*len(seq)))
for row,(name,frames) in enumerate(seq.items()):
 for i,fr in enumerate(frames):
  bb=fr.getchannel('A').point(lambda x:255 if x>48 else 0).getbbox()
  assert bb and bb[0]>1 and bb[1]>1 and bb[2]<W and bb[3]<H,(name,i,bb)
  atlas.alpha_composite(fr,(i*W,row*H))
atlas.save(OUT/'sheet.png')
json.dump({'cell_w':W,'cell_h':H,'pos':[0,-29.6],'scale':[.78,.78],'animations':[dict(name=k,row=row,count=len(v),fps=12 if k.startswith('walk') else 10,loop=not k.startswith('harpoon')) for row,(k,v) in enumerate(seq.items())]},open(OUT/'sheet.json','w',encoding='utf-8'),indent=2)


def fit_rgba(im,dims,pad):
 im=im.crop(im.getchannel('A').point(lambda a:255 if a>=24 else 0).getbbox())
 im.thumbnail((dims[0]-2*pad,dims[1]-2*pad),L)
 canvas=Image.new('RGBA',dims)
 canvas.alpha_composite(im,((dims[0]-im.width)//2,(dims[1]-im.height)//2))
 return canvas
fit_rgba(C['head'],(56,56),2).save(OUT/'canal_harpooner_head.png')
arm=C['front_arm']
drop=Image.new('RGBA',(arm.width+64,arm.height+68))
drop.alpha_composite(arm,(24,0))
fist=C['fist_near'].resize((94,87),L)
drop.alpha_composite(fist,(round(arm.width*.66)+24-fist.width//2,arm.height-30))
fit_rgba(drop,(28,52),1).save(OUT/'canal_harpooner_arm.png')
