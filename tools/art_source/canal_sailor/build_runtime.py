from pathlib import Path
import json,math,random,shutil,zipfile,sys
from PIL import Image,ImageDraw,ImageFont,ImageEnhance,ImageChops
SRC=Path(__file__).resolve().parent
O=Path(sys.argv[1]).resolve() if len(sys.argv)>1 else SRC/'generated'
O.mkdir(parents=True,exist_ok=True)
P=SRC/'parts'; S=3;RES=Image.Resampling.LANCZOS
W,H=250,180
def bbox(im):return im.getchannel('A').point(lambda p:255 if p>=48 else 0).getbbox()
names=['head','body_upper','front_arm','rear_arm','hips_lower','front_leg_barefoot','rear_leg_barefoot','front_arm_grip','front_arm_stump']
old_manifest=SRC/'source_pivots.json'
md=json.loads(old_manifest.read_text(encoding='utf-8'))
parts={}
for k in names:
 p=P/f'{k}.png'
 parts[k]=Image.open(p).convert('RGBA')
anchor_src=SRC/'sailor_anchor_full.png'
anchor0=Image.open(anchor_src).convert('RGBA'); assert anchor0.width==anchor0.height and anchor0.width>=1200,anchor0.size
assert anchor0.getpixel((625,171))[3] < 8
ab=bbox(anchor0); assert ab and ab[0]>30 and ab[1]>20 and ab[2]<1250 and ab[3]<1260,ab
anchor=anchor0.crop(ab)
parts['anchor']=anchor
masks=[]; check=[]
PIV=md['pivots_original_crop']; BB=md['crop_bounds']
sx,sy=.126,.124
def B(x,y):return (67+(x-344)*sx,174+(y-1333)*sy)
orig={k:B(*PIV[k]) for k in names}
orig['rear_arm']=(96,105)
orig['front_arm_grip']=(orig['front_arm'][0]-2,orig['front_arm'][1]+1)
images={}
for k in names:
 im=parts[k];px,py=PIV[k];bx,by=BB[k][:2]
 images[k]=(im.resize((round(im.width*sx*S),round(im.height*sy*S)),RES),((px-bx)*sx*S,(py-by)*sy*S))
tex=anchor.resize((102*S,121*S),RES)
def apoint(x,y):return ((x-ab[0])*tex.width/anchor.width,(y-ab[1])*tex.height/anchor.height)
eye=apoint(625,171); shaft=apoint(630,543); crown=apoint(638,1153)
anchorpoints=[apoint(625,171),apoint(630,543),apoint(267,575),apoint(985,575),apoint(640,1152)]
assert all(0<=x<tex.width and 0<=y<tex.height for x,y in anchorpoints)
images['anchor']=(tex,eye)
g,g_piv=images['front_arm_grip'];ga=g.getchannel('A')
g_dark=ImageEnhance.Brightness(g.convert('RGB')).enhance(.80).convert('RGBA');g_dark.putalpha(ga)
images['rear_grip']=(g_dark,g_piv)
parts['rear_grip']=g_dark
def xy(x,y):return (round(x*S),round(y*S))
def angle_parts(angle):r=math.radians(angle);return math.cos(r),math.sin(r)
def place(tex,p,canvas,at,ang=0,sz=1.):
 x,y=at;x*=S;y*=S;co,si=angle_parts(ang);a,b,d,e=co/sz,-si/sz,si/sz,co/sz
 return tex.transform(canvas,Image.Transform.AFFINE,(a,b,p[0]-a*x-b*y,d,e,p[1]-d*x-e*y),Image.Resampling.BICUBIC)
def world(p,piv,at,ang,sz=1.):
 co,si=angle_parts(ang);u=(p[0]-piv[0])*sz/S;v=(p[1]-piv[1])*sz/S
 return at[0]+co*u+si*v,at[1]-si*u+co*v
def part(c,k,at,angle=0,sz=1.):
 t,p=images[k];c.alpha_composite(place(t,p,c.size,at,angle,sz))
def crossed_anchor(c,at,pivot,angle,key,sequence_i):
 # Geometry verification is measured on the uncomposited prop, before body occlusion.
 valid=bbox(tex)
 corners=[world(v,pivot,at,angle) for v in [(valid[0],valid[1]),(valid[2],valid[1]),(valid[2],valid[3]),(valid[0],valid[3])]]
 # A rotated rectangle can overhang on a transparent corner; check an enlarged render to confirm true alpha.
 pad=150*S
 big=(c.width+2*pad,c.height+2*pad)
 layer=place(tex,pivot,big,(at[0]+150,at[1]+150),angle)
 bounds=bbox(layer)
 assert bounds and bounds[0]>=pad+3*S and bounds[1]>=pad+3*S and bounds[2]<=c.width+pad-3*S and bounds[3]<=c.height+pad-3*S,(key,sequence_i,[round((k-pad)/S,1) for k in bounds] if bounds else None)
 exact=layer.crop((pad,pad,c.width+pad,c.height+pad))
 check.append(dict(action=key,frame=sequence_i,visible_prop_aabb=[round((v-pad)/S,2) for v in bounds],padded_alpha_matches=bool(bbox(exact)),audited_against_floor=round(174+(c.height/S-H)/2,2)))
 return exact
def chain(c,pt1,pt2,bend=0):
 d=ImageDraw.Draw(c);dist=math.dist(pt1,pt2);n=max(2,round(dist/4.2))
 for j in range(n+1):
  t=j/n;x=(1-t)*pt1[0]+t*pt2[0]+bend*math.sin(math.pi*t);y=(1-t)*pt1[1]+t*pt2[1]+4*math.sin(math.pi*t)
  w=1.35+(j%2)*1.4;h=2.55;b=(*xy(x-w,y-h),*xy(x+w,y+h))
  d.ellipse(b,outline=(40,39,34,255),width=2*S); d.ellipse(b,outline=(113,104,89,255),width=S);d.arc(b,110,220,fill=(166,157,140,255),width=1)
g_hand=(353,936)
s_arm=(PIV['front_arm_grip'][0],PIV['front_arm_grip'][1]); restvec=((g_hand[0]-s_arm[0])*sx,(g_hand[1]-s_arm[1])*sy)
def grip(c,sh,hand,key,seq,far=False):
 dx=hand[0]-sh[0];dy=hand[1]-sh[1];size=math.hypot(dx,dy)/math.hypot(*restvec)
 assert .30 < size < 1.7,(key,seq,size)
 ang=math.degrees(math.atan2(restvec[1],restvec[0])-math.atan2(dy,dx))
 part(c,'rear_grip' if far else 'front_arm_grip',sh,ang,size)
 # Verify exact coincidence at the palm and then evaluate placement visually in the contact sheet.
 t,p=images['front_arm_grip'];check[-1]['grip_target_error_px']=round(math.dist(hand,world((p[0]+restvec[0]*S,p[1]+restvec[1]*S),p,sh,ang,size)),4)
footp={'rear_leg_barefoot':(720,1276),'front_leg_barefoot':(980,1332)}
def leg(c,k,hip,foot):
 im,(x0,y0)=images[k];bx,by=BB[k][:2];fx,fy=footp[k];x1,y1=(fx-bx)*sx*S,(fy-by)*sy*S
 hx,hy=hip;wx,wy=foot;dy=max(1,y1-y0);v=(wy-hy)*S/dy;q=((wx-hx)*S-(x1-x0))/dy
 tx=hx*S-x0-q*y0;ty=hy*S-v*y0
 c.alpha_composite(im.transform(c.size,Image.Transform.AFFINE,(1,-q/v,-tx+q*ty/v,0,1/v,-ty/v),Image.Resampling.BICUBIC))
def gait(t,ph,c):
 t=(t+ph)%1;stride=22*(16/12)/.78/4
 if t<.5:return c-stride+4*stride*t,174.
 t=2*(t-.5);return c+stride*math.cos(t*math.pi),174-6.4*math.sin(t*math.pi)
# Wide/tall rows retain alignment with walking atlas. Angle uses positive clockwise screen-left at high values.
angles={'swing':[36,64,110,154,243,282,323,36],'smash':[36,72,112,157,271,281,322,36]}
handles={'swing':[(87,115),(128,115),(154,57),(123,46),(92,100),(86,124),(91,116),(87,115)],'smash':[(87,115),(135,111),(147,51),(113,49),(84,125),(86,128),(95,110),(87,115)]}
def frame(key,seq,n,wear=True,missing=False,mode='walk',cell=(250,180)):
 w,h=cell; sx0=(w-W)/2;sy0=(h-H)/2
 c=Image.new('RGBA',(w*S,h*S));walk=(mode=='walk');breaks=(mode=='break');move=(mode in angles and seq not in (0,n-1));t=seq/n;s=math.sin(2*math.pi*t)
 if walk:q=0;xa=.48*s;yb=-1.4*(1-math.cos(4*math.pi*t))*.5
 elif breaks:
  q=[0,.23,.54,.94,1,.61,.21,0][seq];xa=-4*q;yb=-2*q if seq<4 else 2*q
 elif move:
  q=[0,.2,.5,.88,1,.77,.3,0][seq];xa=(-8*q if seq>=4 else 3*q);yb=(7*q if mode=='smash' and seq in (4,5) else -4*q)
 else:
  q=[0,.2,.58,1,.88,.52,.25,0][seq];xa=-8*q;yb=1.4*q
 def offset(p,ax=0,ay=0):return (p[0]+sx0+ax,p[1]+sy0+ay)
 def at(k,ax=0,ay=0):return offset(orig[k],xa+ax,yb+ay)
 for k,ph,cx in [('rear_leg_barefoot',.5,115),('front_leg_barefoot',0,151)]:
  ft=gait(t,ph,cx) if walk else (cx+(4*q if ph else -3*q),174.)
  leg(c,k,at(k),offset(ft))
 wear=wear and (not breaks or seq<4)
 carried=wear and not move
 hand=None
 if carried:
  e=offset((138,35),xa+1.1*s,yb-2*q);ang=36+2.5*s-9*q
  c.alpha_composite(crossed_anchor(c,e,eye,ang,key,seq))
  hand=offset((87,115),xa+.3*s,yb)
 if not wore_far(wear,missing,move):
  part(c,'rear_arm',at('rear_arm'),-3*s+(-8*q if not wear else 4*q))
 part(c,'hips_lower',at('hips_lower'),1.2*s)
 part(c,'body_upper',at('body_upper'),1.4*s+3*q)
 if carried:
  sh=at('front_arm_grip')
  if missing:
   # With the near arm absent, the same chain is supported by the far side and shoulder.
   hand=at('rear_arm',-10,28); sh=at('rear_arm',7,-7)
   part(c,'front_arm_stump',at('front_arm'),1.6*s)
  chain(c,e,hand,-10);chain(c,at('front_arm',22,-6),hand,5)
  grip(c,sh,hand,key,seq,missing)
 elif wear:
  ang=angles[mode][seq]
  hand=offset(handles[mode][seq],xa,yb)
  # Bind the metal shaft and fist to a single grip point.
  # Contact uses the actual transformed alpha, including both whole flukes.
  measured=place(tex,shaft,(400*S,400*S),(200,200),ang)
  reach=bbox(measured)[3]/S-200
  floor=174+sy0; strike=mode=='smash' and seq in (4,5)
  hand=(hand[0], min(hand[1],floor-reach-(0 if strike else 1.4)))
  if strike:
   d=ImageDraw.Draw(c);p0=offset((45,170));d.ellipse((*xy(p0[0]-16,p0[1]-4),*xy(p0[0]+30,p0[1]+3)),outline=(218,149,68,210),width=S)
  c.alpha_composite(crossed_anchor(c,hand,shaft,ang,key,seq))
  e=world(eye,shaft,hand,ang)
  chain(c,e,hand,-2)
  if missing:part(c,'front_arm_stump',at('front_arm'),-6*q)
  grip(c,at('body_upper',-4,-40) if missing else at('front_arm_grip'),hand,key,seq,missing)
 else:
  part(c,'front_arm_stump' if missing else 'front_arm',at('front_arm'),-6*s-23*q)
 part(c,'head',at('head',-3*q,-1*q),-2*s+8*q)
 if breaks and seq in (4,5,6):
  # Detaching sparks and rust fragments are present only after the intentionally broken state.
  d=ImageDraw.Draw(c);seed=random.Random(820);age=seq-4
  for j in range(14):
   theta=seed.uniform(-.3,math.pi+.3);r=(age+1)*seed.uniform(8,16);x,y=offset((162+math.cos(theta)*r,104-math.sin(theta)*r+age*7))
   k=seed.uniform(1.1,3.5)
   d.polygon([xy(x-k,y),xy(x+.1,y-k),xy(x+k,y+1),xy(x-1,y+k)],fill=(151+seed.randrange(65),91+seed.randrange(45),56,238-54*age))
  x,y=offset((153,167));d.ellipse((*xy(x-age*7-25,y-5),*xy(x+age*7+24,y+4)),outline=(219,143,63,220-age*46),width=2*S)
 im=c.resize((w,h),RES);bb=bbox(im)
 assert bb and bb[0]>=2 and bb[1]>=2 and bb[2]<w-1 and bb[3]<h-1,(key,seq,bb)
 return im
def wore_far(wear,missing,move):return wear and missing
base=(250,180);tall=(304,244)
config=[
 ('walk','有甲走路',16,12,True,True,False,'walk',base),
 ('walk_alt','无甲走路',16,12,True,False,False,'walk',base),
 ('walk_armless','断臂持锚',16,12,True,True,True,'walk',base),
 ('walk_alt_armless','断臂无甲走路',16,12,True,False,True,'walk',base),
 ('eat_alt','无甲啃食',8,10,True,False,False,'bite',base),
 ('eat_alt_armless','断臂无甲啃食',8,10,True,False,True,'bite',base),
 ('eat','挥锚',8,10,True,True,False,'swing',tall),
 ('eat_armless','断臂挥锚',8,10,True,True,True,'swing',tall),
 ('anchor_smash','砸锚',8,10,False,True,False,'smash',tall),
 ('anchor_smash_armless','断臂砸锚',8,10,False,True,True,'smash',tall),
 ('anchor_break','锚碎暴走',8,10,False,True,False,'break',tall),
 ('anchor_break_armless','断臂锚碎',8,10,False,True,True,'break',tall)]
frames={};mast={'zombie_id':'canal_sailor','cell_w':250,'cell_h':180,'pos':[0,-29.6],'scale':[.78,.78],'animations':[]}
for cell in (base,tall):
 group=[q for q in config if q[-1]==cell];sheetname='sheet.png' if cell==base else 'anchor_actions_sheet.png'
 atlas=Image.new('RGBA',(cell[0]*max(q[2] for q in group),cell[1]*len(group)))
 assert max(atlas.size)<=4096,atlas.size
 for ri,(key,lab,n,fps,loop,wear,missing,mode,cell) in enumerate(group):
  frames[key]=[]
  for i in range(n):
   im=frame(key,i,n,wear,missing,mode,cell);frames[key].append(im);atlas.alpha_composite(im,(i*cell[0],ri*cell[1]))
  d={'name':key,'row':ri,'count':n,'fps':fps,'loop':loop}
  if cell==tall:d.update(sheet=sheetname,cell_w=cell[0],cell_h=cell[1])
  mast['animations'].append(d)
 atlas.save(O/sheetname)
 print(sheetname,atlas.size)
(O/'sheet.json').write_text(json.dumps(mast,indent=2),encoding='utf-8')
(O/'anchor_qa.json').write_text(json.dumps({'intact_anchor_placements':len(check),'anchor_source_alpha_bbox':ab,'body_frame_count':sum(q[2] for q in config),'min_cell_alpha_margin':3,'floor_centers':[174-90,206-122],'placements':check},indent=2),encoding='utf-8')
