from pathlib import Path
from PIL import Image, ImageDraw, ImageChops, ImageOps, ImageEnhance
import argparse, json, math

SOURCES=Path(__file__).resolve().parent
parser=argparse.ArgumentParser(description="Bake the Pansidong Queen V4 runtime sprite atlas and arm debris.")
parser.add_argument("output", type=Path, help="Output directory (separate from the source directory)")
P=parser.parse_args().output.resolve()
if P==SOURCES:
 parser.error("Choose a separate output directory.")
P.mkdir(parents=True,exist_ok=True)
S=3; W=248; H=240; GROUND=214
L=Image.Resampling.LANCZOS;B=Image.Resampling.BICUBIC
R=Image.open(SOURCES/'queen_generated.png').convert('RGBA'); assert R.size==(1254,1254),R.size
parts={}
pdir=P/'parts';pdir.mkdir(exist_ok=True)
spec={
 'torso':((61,35,407,414),(48,52),(.49,.91)),
 'robe':((414,34,884,418),(128,80),(.286,.054)),
 'arm_near':((841,98,1199,402),(57,46),(.899,.156)),
 'abdomen':((56,442,398,819),(52,51),(.542,.572)),
 'silk_veil':((468,433,802,825),(46,57),(.106,.068)),
 'leg_near':((928,432,1108,821),(23,55),(.69,.05)),
 'spider_thigh':((43,958,402,1097),(60,15),(.07,.54)),
 'spider_shin':((434,977,834,1093),(60,13),(.08,.56)),
 'spider_claw':((937,877,1163,1205),(20,28),(.83,.127)),
}
for name,(box,sz,pivot) in spec.items():
 im=R.crop(box)
 if name in ('robe','arm_near'):
  mask=im.getchannel('A');dd=ImageDraw.Draw(mask)
  if name=='robe':dd.rectangle((840-box[0],0,im.width,290-box[1]),fill=0)
  else:dd.rectangle((0,290-box[1],875-box[0],im.height),fill=0)
  im.putalpha(mask)
 bb=im.getchannel('A').point(lambda a:255 if a>29 else 0).getbbox()
 assert bb and bb[0]>0 and bb[1]>0 and bb[2]<im.width and bb[3]<im.height,(name,bb)
 parts[name]=im.crop(bb)
h=Image.open(SOURCES/'queen_head_reference.png').convert('RGBA')
px=h.load()
# Knock out residual white between the original veil's threads, not in the face or eyes.
for y in range(h.height):
 for x in range(h.width):
  if (x>237 and y>286) or (x<58 and 175<y<269):
   r,g,b,a=px[x,y]
   if min(r,g,b)>219 and max(r,g,b)-min(r,g,b)<21:
    aa=round(a*(1-min(1,max(0,(min(r,g,b)-219)/28))))
    px[x,y]=(r,g,b,aa)
parts['head']=h;spec['head']=(None,(59,77),(.350,.895))
def shaded(im,f):
 alpha=im.getchannel('A');im=ImageEnhance.Brightness(im.convert('RGB')).enhance(f).convert('RGBA');im.putalpha(alpha);return im
for dst,src,f,sz in [('arm_far','arm_near',.80,(53,42)),('leg_far','leg_near',.78,(22,54))]:
 parts[dst]=shaded(parts[src],f);spec[dst]=(None,sz,spec[src][2])
# The foreground left arm extends toward screen-left, shoulder at upper-right.
# Split original sleeve on a zig-zag seam; retain shoulder pixels at the exact
# original pivot, and place a stylized ivory double-knob bone across the cut.
arm=parts['arm_near']; aw,ah=arm.size
split=Image.new('L',arm.size);pd=ImageDraw.Draw(split)
tear=[(.73,.02),(.73,.16),(.70,.22),(.74,.28),(.69,.35),(.73,.42),(.67,.48),(.70,.56),(.65,.64),(.69,.71),(.62,.84),(.61,1.)]
pd.polygon([(round(x*aw),round(y*ah)) for x,y in tear]+[(aw,ah),(aw,0)],fill=255)
shoulder=arm.copy();shoulder.putalpha(ImageChops.multiply(arm.getchannel('A'),split))
debris=arm.copy();debris.putalpha(ImageChops.multiply(arm.getchannel('A'),ImageOps.invert(split)))
stump=Image.new('RGBA',arm.size);d=ImageDraw.Draw(stump)
# Draw exposed bone pointing left-down from the shoulder, with a dark cut rim.
def xy(x,y):return (round(x*aw),round(y*ah))
def ellipse(cx,cy,rx,ry,fill,outline=None,width=1):
 d.ellipse([xy(cx-rx,cy-ry),xy(cx+rx,cy+ry)],fill=fill,outline=outline,width=width)
ink=(44,31,37,255);ivory=(234,225,194,255);shadow=(163,148,125,255);highlight=(255,249,223,255)
ellipse(.733,.29,.07,.106,(47,27,56,255),ink,4)
d.line([xy(.76,.24),xy(.61,.365)],fill=ink,width=25)
d.line([xy(.76,.24),xy(.61,.365)],fill=ivory,width=17)
d.line([xy(.73,.255),xy(.595,.38)],fill=shadow,width=5)
ellipse(.587,.335,.047,.055,ivory,ink,4);ellipse(.617,.398,.048,.057,ivory,ink,4)
d.line([xy(.733,.225),xy(.618,.33)],fill=highlight,width=5)
ellipse(.579,.32,.022,.025,highlight)
stump.alpha_composite(shoulder)
# The original shoulder edges and sleeve are preserved; mark the torn seam.
parts['arm_left_stump']=stump;parts['arm_left_drop']=debris
spec['arm_left_stump']=(None,spec['arm_near'][1],spec['arm_near'][2])
spec['arm_left_drop']=(None,spec['arm_near'][1],spec['arm_near'][2])
for name,im in parts.items():im.save(pdir/(name+'.png'))
scaled={n:im.resize(tuple(dim*S for dim in spec[n][1]),L) for n,im in parts.items()}
def drawpart(c,n,anchor,angle=0,stretch=(1,1),mirror=False,shade=1):
 im=scaled[n];xx,yy=spec[n][2]
 if mirror:im=ImageOps.mirror(im);xx=1-xx
 if shade<1:im=shaded(im,shade)
 co=math.cos(math.radians(angle));si=math.sin(math.radians(angle));sx,sy=stretch
 x,y=[v*S for v in anchor];A=co/sx;B=-si/sx;D=si/sy;E=co/sy
 c.alpha_composite(im.transform(c.size,Image.Transform.AFFINE,(A,B,xx*im.width-A*x-B*y,D,E,yy*im.height-D*x-E*y),Image.Resampling.BICUBIC))
def connect(c,n,first,last,shade=1,mirror=False,thickness=1):
 im=scaled[n]
 if mirror:im=ImageOps.mirror(im)
 if shade<1:im=shaded(im,shade)
 if n=='spider_claw':
  a,b=(.82,.15),(.14,.96)
  if mirror:a,b=(1-a[0],a[1]),(1-b[0],b[1])
 elif n=='spider_thigh':a,b=(.08,.60),(.902,.437)
 else:a,b=(.08,.54),(.906,.51)
 ax,ay=a[0]*im.width,a[1]*im.height;bx,by=b[0]*im.width,b[1]*im.height
 fx,fy=first[0]*S,first[1]*S;lx,ly=last[0]*S,last[1]*S
 du,dv=bx-ax,by-ay; dx,dy=lx-fx,ly-fy
 ls=math.hypot(du,dv);lt=math.hypot(dx,dy)
 if lt<1:return
 # Inverse maps the two bone pins explicitly; perpendicular thickness stays fixed.
 ux,uy=du/ls,dv/ls; tx,ty=dx/lt,dy/lt; p=ls/lt; q=1/thickness
 A=ux*tx*p+uy*ty*q; B=ux*ty*p-uy*tx*q
 D=uy*tx*p-ux*ty*q; E=uy*ty*p+ux*tx*q
 layer=im.transform(c.size,Image.Transform.AFFINE,(A,B,ax-A*fx-B*fy,D,E,ay-D*fx-E*fy),Image.Resampling.BICUBIC)
 c.alpha_composite(layer)
def grounded_leg(c,n,hip,foot):
 im=scaled[n];w,h=im.size
 x0=spec[n][2][0]*w;y0=.07*h
 x1=.43*w;y1=h-1; hx,hy=hip;fx,fy=foot
 m=(fy-hy)*S/(y1-y0);q=((fx-hx)*S-x1+x0)/(y1-y0)
 tx=hx*S-x0-q*y0;ty=hy*S-m*y0
 c.alpha_composite(im.transform(c.size,Image.Transform.AFFINE,(1,-q/m,-tx+q*ty/m,0,1/m,-ty/m),Image.Resampling.BICUBIC))
def sole(u,phase,x):
 u=(u+phase)%1
 step=18*16/12/.78/4
 if u<.5:return x-step+4*step*u,GROUND
 v=2*u-1
 return x+step*math.cos(math.pi*v),GROUND-7*math.sin(math.pi*v)
# Six articulated legs visible in the original (three front-side, three farther).
# Human soles carry the gait, while the bladed legs flex as upper-body appendages.
legs=[
 ('rear_left', (135,123),(83,102),(55,151),(45,173),.70,.62,.37),
 ('rear_right',(148,120),(174,112),(181,164),(165,182),.66,.63,.66),
 ('mid_left', (134,123),(64,104),(30,141),(22,176),.95,.91,.25),
 ('mid_right',(149,126),(188,120),(201,173),(188,193),.94,.92,.56),
 ('high_left',(135,119),(72,81),(29,96),(12,131),1.,1.,0.),
 ('high_right',(148,120),(192,92),(218,138),(212,171),.99,.98,.49),
]
def gait_pose(i,mode):
 if mode=='walk':
  u=i/16;wf=math.sin(math.tau*u)
  if i==0:return u,0.,0.,0.,0.,0.
  return u,1.0*wf,-1.45*abs(wf),1.1*wf,0.,0.
 if mode=='eat':
  dx=[0,2,3,0,-5,-10,-11,-8,-6,-2,0,0]
  dy=[0,0,-1,0,2,3,3,2,1,1,0,0]
  lean=[0,-3,-5,-1,6,10,12,9,6,3,0,0]
  raise_arm=[0,-8,-12,-6,7,17,19,14,10,5,0,0]
  return i/12,dx[i],dy[i],lean[i],raise_arm[i],min(1,max(0,-dx[i]/10))
 if mode=='collapse':
  u=i/11;q=u*u*(3-2*u)
  return u,4*q,4*q,-4*q,-14*q,q
 if mode=='hit':
  dx=[0,5,8,6,4,2,0,0][i]; dy=[0,1,4,2,1,0,0,0][i];lean=[0,-8,-11,-8,-5,-2,0,0][i]
  return i/8,dx,dy,lean,-5*dx/8,0
 q=[0,.10,.30,.58,.81,1,1,.75,.45,.25,.08,0][i]
 if mode=='silk_bind_matrix': return i/12,-4*q,-3*q,4*q,20*q,q
 if mode=='summon_squad':return i/12,1*q,2*q,-4*q,12*q,q
 return i/12,3*q,-4*q,-6*q,25*q,q

def pose(i,mode,armless=False):
 can=Image.new('RGBA',(W*S,H*S));u,dx,dy,t,hand,eff=gait_pose(i,mode)
 wiggle=math.sin(math.tau*u) if mode=='walk' else 0
 move=mode=='walk'
 for name,r,k,a,cl,shade,thick,phase in legs:
  dynamic=math.sin(math.tau*(u+phase))-math.sin(math.tau*phase) if move else 0
  side=-1 if name.endswith('left') else 1
  l=2.1*dynamic
  I=(r[0]+dx,r[1]+dy)
  K=(k[0]+dx*.8+(t*.5 if side>0 else -t*.32),k[1]+dy*.65-l-9*eff*(1 if name.startswith('high') else .55))
  A=(a[0]+dx*.68+3*dynamic,a[1]+dy*.32-1.7*l+2*eff)
  C=(cl[0]+dx*.52+2.7*dynamic,cl[1]+dy*.34-2*l-3*eff)
  if mode=='collapse':
   v=eff*.66
   K=(K[0]*(1-v)+(I[0]+side*18)*v,K[1]*(1-v)+(I[1]-17)*v)
   A=(A[0]*(1-v)+(I[0]+side*32)*v,A[1]*(1-v)+(I[1]+8)*v)
   C=(C[0]*(1-v)+(I[0]+side*36)*v,C[1]*(1-v)+(I[1]+23)*v)
  connect(can,'spider_thigh',I,K,shade,thickness=thick)
  connect(can,'spider_shin',K,A,shade,thickness=thick)
  connect(can,'spider_claw',A,C,shade,mirror=side>0,thickness=thick)
 drawpart(can,'abdomen',(144+dx,127+dy),t*.62+wiggle*.45)
 drawpart(can,'arm_far',(106+dx,117+dy),4.0+hand*.89-2.1*wiggle)
 drawpart(can,'silk_veil',(133+dx,112+dy),iconangle:=t*.72+9*wiggle+5*eff,stretch=(.77,1.02))
 R=Image.new('RGBA',can.size)
 grounded_leg(R,'leg_far',(126+dx,162+dy),sole(u,.5,132) if move and i else (132,GROUND))
 grounded_leg(R,'leg_near',(113+dx,159+dy),sole(u,0,112) if move and i else (112,GROUND))
 # Main gown sweeps behind the near foot, front seam stays unbroken.
 can.alpha_composite(R)
 drawpart(can,'robe',(125+dx,138+dy),-.4*t+.85*wiggle)
 exposed=Image.new('L',can.size);d=ImageDraw.Draw(exposed)
 d.polygon([((x+dx)*S,y*S) for x,y in [(111,162),(120,162),(117,180),(115,198),(119,215),(100,217),(99,208),(106,188)]],fill=255)
 R.putalpha(ImageChops.multiply(R.getchannel('A'),exposed));can.alpha_composite(R)
 drawpart(can,'silk_veil',(104+dx,114+dy),-5+t+3*wiggle,stretch=(.55,.95),mirror=True,shade=.86)
 drawpart(can,'torso',(123+dx,145+dy),t+.7*wiggle)
 drawpart(can,'arm_left_stump' if armless else 'arm_near',(132+dx,118+dy),38+t*.55+2.7*wiggle-hand)
 drawpart(can,'head',(117+dx-.46*t,110+dy),t*.96-.7*wiggle)
 return can.resize((W,H),L)

def alpha_box(im):
 return im.getchannel('A').point(lambda a:255 if a>=52 else 0).getbbox()
def align_ground(frame,baseline=GROUND):
 bb=alpha_box(frame)
 if bb is None:return frame
 shift=baseline-bb[3]
 if shift==0:return frame
 c=Image.new('RGBA',frame.size);c.alpha_composite(frame,(0,shift));return c
def die_pose(i):
 # Original PvZ: the head drops separately, then the remaining body
 # loses support, stretches its arm forward and falls face-first (left).
 if i==0:return align_ground(pose(0,'eat',True))
 c=Image.new('RGBA',(W*S,H*S))
 q=[0,0,.02,.06,.14,.29,.49,.70,.88,1,.97,1][i]
 f=[0,.05,.23,.47,.73,.92,1,1,1,1,1,1][i]
 angle=78*q
 rad=math.radians(angle);co=math.cos(rad);si=math.sin(rad)
 hip=(123+15*q,145+60*q)
 def rig(p):
  x,y=p[0]-123,p[1]-145
  return hip[0]+co*x+si*y,hip[1]-si*x+co*y
 def mix(a,b,t):return (a[0]+(b[0]-a[0])*t,a[1]+(b[1]-a[1])*t)
 def settle(p,ymin=5):return (p[0],min(GROUND-ymin,p[1]))
 # Each spider knee buckles and each claw settles onto the lawn.
 # Their attachments follow the torso but the feet are independent.
 final_legs=[
  ((96,198),(54,204),(48,210)),
  ((155,197),(194,203),(213,210)),
  ((72,198),(30,204),(16,209)),
  ((170,199),(210,204),(228,210)),
  ((68,191),(23,201),(12,207)),
  ((163,191),(207,201),(224,208))]
 for j,(name,r,k,a,cl,shade,thick,phase) in enumerate(legs):
  I=settle(rig(r),12)
  K=settle(mix(k,final_legs[j][0],q),8)
  A=settle(mix(a,final_legs[j][1],q),5)
  C=settle(mix(cl,final_legs[j][2],q),4)
  connect(c,'spider_thigh',I,K,shade,thickness=thick)
  connect(c,'spider_shin',K,A,shade,thickness=thick)
  connect(c,'spider_claw',A,C,shade,mirror=name.endswith('right'),thickness=thick)
 drawpart(c,'abdomen',settle(rig((144,127)),20),angle*.76)
 drawpart(c,'arm_far',settle(rig((106,117)),16),4+angle*.72)
 drawpart(c,'silk_veil',settle(rig((133,112)),8),angle*.8,stretch=(.77,1.02))
 # Legs slide behind the falling torso instead of rotating with a solid sprite.
 R=Image.new('RGBA',c.size)
 for n,start,end,af in [('leg_far',(126,162),(172,203),74),('leg_near',(113,159),(161,205),78)]:
  if q<.14:
   grounded_leg(R,n,mix(start,end,q),((132 if n=='leg_far' else 112),GROUND))
  else:
   drawpart(R,n,mix(start,end,q),af*q,stretch=(1,1-.12*q))
 c.alpha_composite(R)
 cloth=max(0.,(q-.35)/.65)
 drawpart(c,'robe',mix(settle(rig((125,138)),24),(132,190),cloth),angle*.94*(1-cloth)-8*cloth,stretch=(1,1-.62*cloth))
 drawpart(c,'silk_veil',settle(rig((104,114)),11),-5+angle*.86,stretch=(.55,.95),mirror=True,shade=.86)
 drawpart(c,'torso',hip,angle)
 drawpart(c,'arm_left_stump',settle(rig((132,118)),15),38+angle*.78)
 # Same head, independent fall with ground contact, no body flip.
 # Initial crown dips away from the neckline and drops ahead of the body.
 head_x=[117,110,101,94,90,86,84,83,83,83,83,83][i]
 head_y=[110,113,125,144,168,192,201,205,204,204,204,204][i]
 head_ang=[0,8,18,32,50,72,84,86,79,78,78,78][i]
 head_layer=Image.new('RGBA',c.size)
 drawpart(head_layer,'head',(head_x,head_y),head_ang)
 frame=align_ground(c.resize((W,H),L))
 head_img=head_layer.resize((W,H),L)
 if i>=6:head_img=align_ground(head_img)
 frame.alpha_composite(head_img)
 return align_ground(frame)
rows=[
 ('walk',16,12,True),('eat',12,10,True),
 ('silk_bind_matrix',12,12,False),('summon_squad',12,12,False),('elemental_barrage',12,12,False),
 ('hit',8,12,False),('die',12,10,False),
]
base_rows=list(rows)
rows += [(n+'_armless',ct,fps,loop) for n,ct,fps,loop in base_rows if n!='die']
# The 200px legacy walk cell had a y196 sole (center +96).
# The V4 art uses y214 (center +94), so offset final frames only.
PRODUCTION_SHIFT_Y=2
atlas=Image.new('RGBA',(16*W,len(rows)*H)); all_rows={}; info=[]
for y,(name,count,fps,loop) in enumerate(rows):
 armless=name.endswith('_armless');base=name.removesuffix('_armless')
 fs=[die_pose(i) if name=='die' else align_ground(pose(i,base,armless)) for i in range(count)]
 for i,f in enumerate(fs):
  bb=alpha_box(f)
  assert bb and bb[0]>0 and bb[1]>0 and bb[2]<W and bb[3]<H,(name,i,bb)
  assert bb[3]==GROUND,(name,i,bb)
  assert f.getchannel("A").getbbox()[3]+PRODUCTION_SHIFT_Y<H,(name,i)
  atlas.alpha_composite(f,(i*W,y*H+PRODUCTION_SHIFT_Y))
 all_rows[name]=fs
 meta=dict(name=name,row=y,count=count,fps=fps,loop=loop)
 if base in ('silk_bind_matrix','summon_squad','elemental_barrage'):meta['preview_cast_frame']=5
 info.append(meta)
assert atlas.width<=4096 and atlas.height<=4096
atlas.save(P/'sheet.png',optimize=True)
(P/'sheet.json').write_text(json.dumps(dict(zombie_id='pansidong_queen',cell_w=W,cell_h=H,pos=[0,-37.4],scale=[.78,.78],animations=info),indent=2)+'\n',encoding='utf-8')

# Use the exact severed left arm and initial rotation of the approved V4
# preview. Crop to its independent silhouette, not the shoulder/stump.
debris_canvas=Image.new("RGBA",(W*S,H*S))
drawpart(debris_canvas,"arm_left_drop",(132,118+PRODUCTION_SHIFT_Y),38)
debris=debris_canvas.resize((W,H),L)
x1,y1,x2,y2=debris.getchannel("A").getbbox()
padding=1
debris=debris.crop((x1-padding,y1-padding,x2+padding,y2+padding))
debris.save(P/"pansidong_queen_arm.png",optimize=True)
print(f"Atlas: {atlas.size}, {len(info)} animations, {sum(a['count'] for a in info)} active frames; sole y{GROUND+PRODUCTION_SHIFT_Y}.")
cx=(x1+x2)/2; cy=(y1+y2)/2
print(f"Debris {debris.size}; canonical first-frame center: {(cx,cy)}, nominal node offset {((cx-W/2)*.78,(cy-H/2)*.78-37.4)}.")
