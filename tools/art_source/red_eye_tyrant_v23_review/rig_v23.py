from pathlib import Path
from PIL import Image,ImageDraw,ImageFont,ImageFilter
import numpy as np
from scipy.ndimage import label
import math, json
ROOT=Path(__file__).parent
PART=ROOT.parent/'red_eye_tyrant_v2'/'parts'
OUT=ROOT; OUT.mkdir(exist_ok=True)
(OUT/'parts').mkdir(exist_ok=True)
src=Image.open(ROOT/'arms.png').convert('RGBA')
# isolate true opaque connected component per generated arm, drop low-alpha speckles.
a=np.asarray(src).copy(); alpha=a[:,:,3]; lab,n=label(alpha>18)
sizes=np.bincount(lab.ravel()); sizes[0]=0
idx=np.argsort(sizes)[-2:]; print('components',[(int(i),int(sizes[i])) for i in idx])
for i in idx:
 ys,xs=np.where(lab==i); print(xs.min(),ys.min(),xs.max(),ys.max())
# Independent rig layers: hands have handle contact pixels, intersect weapon shaft.
# Strip temporary artist grip guide extensions outside the held section.
m=Image.new('L',src.size,0); d=ImageDraw.Draw(m)
d.polygon([(275,0),(890,0),(890,650),(550,650),(550,830),(276,830),(276,740),(294,684),(275,670)],fill=255)
# keep all upper arm, wrist + finger silhouette; remove exposed temporary cap ends
m2=Image.new('L',src.size,0); d2=ImageDraw.Draw(m2)
d2.polygon([(900,0),(1315,0),(1315,425),(1640,425),(1640,710),(1280,710),(1280,665),(900,665)],fill=255)
for name,mask in [('rear_arm_grip',m),('front_arm_grip',m2)]:
 b=a.copy(); b[:,:,3]=np.where(np.array(mask)>0, np.where(np.isin(lab,idx),alpha,0),0)
 im=Image.fromarray(b); box=im.getbbox(); im=im.crop(box); im.save(OUT/'parts'/f'{name}.png')
 print(name,box,im.size)
# Source pivot coordinates, before cropping
# The far arm slopes down and left; the near arm bends forward naturally.
ARM_CONFIG={
 'rear_arm_grip': {'mask':m,'source_shoulder':(714,230),'source_grip':(433,702)},
 'front_arm_grip': {'mask':m2,'source_shoulder':(1095,223),'source_grip':(1457,564)}
}
W,H=520,520
def existing(name): return Image.open(PART/f'{name}.png').convert('RGBA')
def paste(canvas,im,pos,scale=.45):
 sx,sy=scale if isinstance(scale,tuple) else (scale,scale)
 im=im.resize((round(im.width*sx),round(im.height*sy)),Image.Resampling.LANCZOS)
 canvas.alpha_composite(im,(round(pos[0]),round(pos[1])))
def affine(canvas,im,src_pt,dst_pt,scale,angle):
 # forward transform around named joint; rotate mathematical angle in screen coordinates
 c=math.cos(math.radians(angle));s=math.sin(math.radians(angle)); A=c/scale; B=s/scale; D=-s/scale; E=c/scale
 C=src_pt[0]-A*dst_pt[0]-B*dst_pt[1]; F=src_pt[1]-D*dst_pt[0]-E*dst_pt[1]
 lay=im.transform(canvas.size,Image.Transform.AFFINE,(A,B,C,D,E,F),Image.Resampling.BICUBIC);canvas.alpha_composite(lay)
def source_arm(name):
 cfg=ARM_CONFIG[name]; b=a.copy(); b[:,:,3]=np.where(np.array(cfg['mask'])>0,np.where(np.isin(lab,idx),alpha,0),0)
 return Image.fromarray(b)
def arm_config(name,shoulder,grip):
 cfg=ARM_CONFIG[name]; x,y=cfg['source_shoulder']; xx,yy=cfg['source_grip']
 dx,dy=grip[0]-shoulder[0],grip[1]-shoulder[1]; scale=math.hypot(dx,dy)/math.hypot(xx-x,yy-y)
 angle=math.degrees(math.atan2(dy,dx)-math.atan2(yy-y,xx-x))
 return scale,angle
strike_src=Image.open(ROOT/'near_strike.png').convert('RGBA')
arr=np.asarray(strike_src).copy(); ll,nn=label(arr[:,:,3]>18); cnt=np.bincount(ll.ravel());cnt[0]=0
# Remove the temporary shaft cap protruding left of the actual fist, retain fingers.
yy,xx=np.indices(ll.shape); keep=(ll==np.argmax(cnt)) & (xx>=245)
arr[:,:,3]=np.where(keep,arr[:,:,3],0)
strike_src=Image.fromarray(arr); strike_box=strike_src.getbbox(); strike_src.crop(strike_box).save(OUT/'parts'/'front_arm_strike.png')
print('strike bbox',strike_box)
def pose(state='armored',far_delta=(0,0),near_delta=(0,0),strike=False):
 canvas=Image.new('RGBA',(W,H)); far_sh=(240,270); near_sh=(337,264)
 # Extend front fist from body in single tapered arm, elbow visible below pauldron.
 far_gr=(178+far_delta[0],373+far_delta[1]); near_gr=(428+near_delta[0],337+near_delta[1])
 paste(canvas,existing('cape_back'),(280,226),.53)
 paste(canvas,existing('rear_leg_boot_dark'),(222,363),.52)
 paste(canvas,existing('front_leg_boot'),(294,363),.52)
 # far assembly behind chest; weapon behind its fingers
 fs,fa=arm_config('rear_arm_grip',far_sh,far_gr)
 # shaft source slopes slightly upward right; generated handle axis ~-4 deg, similar.
 affine(canvas,existing('weapon_dark'),(300,77),far_gr,.54,fa)
 affine(canvas,source_arm('rear_arm_grip'),ARM_CONFIG['rear_arm_grip']['source_shoulder'],far_sh,fs,fa)
 paste(canvas,existing('hips_lower'),(224,327),.54)
 paste(canvas,existing('body_upper'),(219,224),.56)
 if state!='armless' and strike:
  # Dedicated left-arm key pose: elbow held under the shoulder plate, fist extends left.
  sh=(337,264); grip=(239,345); ss=(1170,195); sg=(440,846)
  scale=math.hypot(grip[0]-sh[0],grip[1]-sh[1])/math.hypot(sg[0]-ss[0],sg[1]-ss[1])
  ang=math.degrees(math.atan2(grip[1]-sh[1],grip[0]-sh[0])-math.atan2(sg[1]-ss[1],sg[0]-ss[0]))
  affine(canvas,existing('weapon'),(302,77),grip,.57,ang-20)
  affine(canvas,strike_src,ss,sh,scale,ang)
 elif state!='armless':
  ns,na=arm_config('front_arm_grip',near_sh,near_gr)
  # mace round head above fist; source shaft angles from left to right; near shaft down-left from head.
  affine(canvas,existing('weapon'),(302,77),near_gr,.57,na+106)
  affine(canvas,source_arm('front_arm_grip'),ARM_CONFIG['front_arm_grip']['source_shoulder'],near_sh,ns,na)
 else: paste(canvas,existing('front_arm_stump'),(332,281),.48)
 if state!='broken': paste(canvas,existing('shoulder_armor'),(297,225),.46)
 paste(canvas,existing('head_armored' if state!='broken' else 'head'),(178,167),.53)
 if state!='broken':paste(canvas,existing('helmet'),(175,124),(.68,.53))
 return canvas
for state in ('armored','broken','armless'):
 pose(state).save(OUT/f'{state}.png')
sheet=Image.new('RGB',(1560,560),'#6f9b4b')
font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',22); d=ImageDraw.Draw(sheet)
for j,(state,title) in enumerate([('armored','FULL ARMOR / DUAL MACE'),('broken','ARMOR BROKEN / DUAL MACE'),('armless','NEAR ARM LOST / SINGLE MACE')]):
 p=pose(state);sheet.paste(p,(j*520,25),p);d.text((j*520+16,12),title,font=font,fill='#fff3c4');d.line([(j*520,512),((j+1)*520,512)], fill='#cb5b43',width=2)
sheet.save(OUT/'red_eye_tyrant_v23_assembly.png')
# Mechanical joint test: each arm rotates about its shoulder, and the mace uses
# exactly the same rotation and fist pivot. No independent weapon drift.
old_paste,old_affine=paste,affine
shift=(90,30)
def paste(canvas,im,pos,scale=.45):
 return old_paste(canvas,im,(pos[0]+shift[0],pos[1]+shift[1]),scale)
def affine(canvas,im,src_pt,dst_pt,scale,angle):
 return old_affine(canvas,im,src_pt,(dst_pt[0]+shift[0],dst_pt[1]+shift[1]),scale,angle)
W,H=700,560
def delta(sh,gr,ang):
 x,y=gr[0]-sh[0],gr[1]-sh[1];c=math.cos(math.radians(ang));s=math.sin(math.radians(ang))
 return (sh[0]+x*c-y*s-gr[0],sh[1]+x*s+y*c-gr[1])
tests=[('REST','armored',0,0),('FAR ARM RAISE','armored',42,0),('FAR ARM STRIKE','armored',-22,0),
 ('NEAR ARM RAISE','armored',0,-30),('NEAR ARM STRIKE','armored',57,999),('ARM LOSS','armless',0,0)]
board=Image.new('RGB',(1500,840),'#6f9b4b');draw=ImageDraw.Draw(board)
for i,(title,state,f,n) in enumerate(tests):
 img=pose(state,delta((240,270),(178,373),f),delta((337,264),(428,337),n if n!=999 else 0),strike=n==999)
 box=img.getbbox(); assert box[0]>0 and box[1]>0 and box[2]<W and box[3]<H,(title,box)
 img.save(OUT/f'joint_test_{i:02}.png')
 img=img.resize((500,400),Image.Resampling.LANCZOS)
 x=i%3*500;y=i//3*420;board.paste(img,(x,y+18),img);draw.text((x+12,y+5),title,font=font,fill='#fff3c4')
board.save(OUT/'red_eye_tyrant_v23_joint_test.png')
