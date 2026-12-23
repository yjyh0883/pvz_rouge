from PIL import Image,ImageOps,ImageDraw,ImageFont,ImageEnhance
from pathlib import Path
from math import sin,cos,pi,radians,hypot,atan2
import json,zipfile,statistics
from zombie_rig_tools import build_arm_stump
P=Path(__file__).resolve().parent; PART=P/'parts';PART.mkdir(exist_ok=True)
W,H=216,180;S=3;GROUND=174; L=Image.Resampling.LANCZOS;B=Image.Resampling.BICUBIC
raw=Image.open(P/'generated.png').convert('RGBA')
old=Image.open(P/'old_sheet.png').convert('RGBA')
bxs={'head':(20,55,400,440),'body_upper':(450,80,800,420),'front_arm':(905,72,1170,444),'rear_arm':(50,490,400,750),'hips_lower':(452,490,765,799),'front_leg_boot':(885,447,1150,829),'rear_leg_boot':(68,831,328,1215),'fist_far':(425,950,597,1122),'fist_near':(598,950,770,1122),'harpoon':(786,968,1245,1090)}
C={}
for k,bx in bxs.items():
 im=raw.crop(bx)
 bb=im.getchannel('A').point(lambda x:255 if x>48 else 0).getbbox()
 im=im.crop(bb)
 if k=='rear_leg_boot':
  im=ImageOps.mirror(im)
 if k.startswith('rear_'):
  a=im.getchannel('A');im=ImageEnhance.Brightness(im.convert('RGB')).enhance(.83).convert('RGBA');im.putalpha(a)
 C[k]=im;im.save(PART/(k+'.png'))
C['arm_stump']=build_arm_stump(C['front_arm'],cut_ratio=.35);C['arm_stump'].save(PART/'arm_stump.png')
# Grip layers: the complete fist remains behind the shaft; knuckles are composited in front.
for k in ('fist_far','fist_near'):
 im=C[k];a=im.getchannel('A').copy()
 frontmask=Image.new('L',im.size);d=ImageDraw.Draw(frontmask)
 # Expose a short shaft segment at the top and beneath the curled fingers.
 d.polygon([(0,im.height*.43),(im.width*.35,im.height*.36),(im.width,im.height*.48),(im.width,im.height),(0,im.height)],fill=255)
 import PIL.ImageChops
 fore=im.copy();fore.putalpha(PIL.ImageChops.multiply(a,frontmask))
 C[k+'_front']=fore;fore.save(PART/(k+'_front.png'))
 # The rear portion is retained for reproducible assembly.
 im.save(PART/(k+'_back.png'))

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
atlas.save(P/'harpooner_sheet.png')
json.dump({'cell_w':W,'cell_h':H,'pos':[0,-29.6],'scale':[.78,.78],'animations':[dict(name=k,row=row,count=len(v),fps=12 if k.startswith('walk') else 10,loop=not k.startswith('harpoon')) for row,(k,v) in enumerate(seq.items())]},open(P/'sheet.json','w'),indent=2)

def font(n,b=False):
 return ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans'+('-Bold' if b else '')+'.ttf',n)
def bg_grid(w,h,u=16):
 im=Image.new('RGBA',(w,h),(214,220,212));dr=ImageDraw.Draw(im)
 for j in range(0,h,u):
  for i in range(0,w,u):
   if (i//u+j//u)%2:dr.rectangle((i,j,i+u-1,j+u-1),fill=(183,196,182))
 return im
def head(im,title,sub):
 d=ImageDraw.Draw(im);d.text((22,13),title,font=font(27,True),fill=(241,247,232));d.text((24,50),sub,font=font(16),fill=(183,205,183))
overview=Image.new('RGBA',(1450,720),(22,48,40));head(overview,'Canal Harpooner  /  isolated components','7 body cutouts, two fist grips, separate spear and a derived stump')
items=list(bxs)+['arm_stump','fist_near_front','fist_far_front']
for i,k in enumerate(items):
 x=i%7*202+18;y=i//7*320+83
 board=bg_grid(190,270);im=C[k].copy();im.thumbnail((169,228),L);board.alpha_composite(im,((190-im.width)//2,(250-im.height)//2))
 ImageDraw.Draw(board).text((7,247),k,font=font(12),fill=(19,52,41))
 overview.alpha_composite(board,(x,y))
overview.convert('RGB').save(P/'harpooner_components_preview.png')
board=Image.new('RGBA',(1770,1070),(22,48,40));head(board,'Canal Harpooner  /  candidate atlas','64 frames   •   216 × 180 cells   •   left-facing   •   174 px ground line')
for row,(k,frames) in enumerate(seq.items()):
 y=100+row*161;ImageDraw.Draw(board).text((16,y+10),k.replace('harpoon_thrust','thrust'),font=font(16,True),fill=(225,240,219))
 for i,fr in enumerate(frames):
  tile=Image.new('RGBA',(94,130),(105,158,88));ImageDraw.Draw(tile).line((0,112,94,112),fill=(63,107,58),width=1)
  tile.alpha_composite(fr.resize((109,91),L),(-5,24));board.alpha_composite(tile,(203+i*97,y))
  ImageDraw.Draw(board).text((207+i*97,y+132),f'{i:02}',font=font(13),fill=(228,239,222))
board.convert('RGB').save(P/'harpooner_sprite_review.png')
def scene(fr,r=2,last=0):
 im=Image.new('RGBA',(W*r,H*r+54),(126,174,103));d=ImageDraw.Draw(im)
 for x in range(-40+last%24,W*r,24):d.line((x,174*r+9,x+12,174*r+9),fill=(80,126,72),width=3)
 im.alpha_composite(fr.resize((W*r,H*r),L),(0,9))
 return im
r=2
panel=Image.new('RGBA',(1326,515),(22,48,40));head(panel,'Rest pose to attack frame 00','Original hand-painted bite on the same baseline  /  reference overlay at 50%')
for n,(k,fr) in enumerate([('Walk F00',seq['walk'][0]),('Eat F00',seq['eat'][0]),('Overlay',Image.blend(seq['walk'][0],seq['eat'][0],.5))]):
 im=scene(fr);panel.alpha_composite(im,(10+n*438,83));ImageDraw.Draw(panel).text((17+n*438,468),k,font=font(19),fill='white')
panel.convert('RGB').save(P/'harpooner_alignment.png')
order=[(k,i) for k in ('walk','eat','harpoon_thrust','walk_armless','eat_armless','harpoon_thrust_armless') for i in range(len(seq[k]))]
frames=[];advance=0
for k,i in order:
 fr=seq[k][i]
 if k.startswith('walk'):advance+=5
 tile=scene(fr,last=advance);ImageDraw.Draw(tile).text((10,12),k,font=font(19,True),fill=(24,55,32))
 frames.append(tile.convert('RGB'))
frames[0].save(P/'harpooner_motion.gif',save_all=True,append_images=frames[1:],duration=[83 if k.startswith('walk') else (117 if k.startswith('harpoon') and i<3 else 80 if k.startswith('harpoon') else 100) for k,i in order],loop=0,disposal=2)
print('atlas',atlas.size,'frames',sum(map(len,seq.values())))
print('bbox walk/eat',seq['walk'][0].getchannel('A').getbbox(),seq['eat'][0].getchannel('A').getbbox())
