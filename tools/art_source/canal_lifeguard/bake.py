from PIL import Image,ImageOps,ImageDraw,ImageFont,ImageEnhance
from pathlib import Path
import math,json
P=Path(__file__).parent
S=4; W,H=200,180
RES=Image.Resampling.LANCZOS
raw=Image.open(P/'generated_parts.png').convert('RGBA')
boxes={'head':(0,0,510,455),'body_upper':(510,0,920,455),'front_arm':(920,0,1270,455),'rear_arm_whistle':(1270,0,1774,455),'hips_lower':(0,455,475,887),'rear_leg_sandal':(475,455,830,887),'front_leg_sandal':(830,455,1260,887),'life_ring':(1260,455,1774,887)}
parts={}
(P/'parts').mkdir(exist_ok=True)
for k,v in boxes.items():
 im=raw.crop(v); bb=im.getchannel('A').point(lambda a:255 if a>15 else 0).getbbox(); im=im.crop(bb)
 if k=='rear_leg_sandal':
  im=ImageOps.mirror(im); alpha=im.getchannel('A'); im=ImageEnhance.Brightness(im.convert('RGB')).enhance(.84).convert('RGBA');im.putalpha(alpha)
 im.save(P/'parts'/f'{k}.png');parts[k]=im
# life ring is drawn behind the torso and also in front of the waist.
ring=parts['life_ring']; front=ring.copy(); a=front.getchannel('A'); d=ImageDraw.Draw(a); d.rectangle((0,0,ring.width,int(.48*ring.height)), fill=0); front.putalpha(a);front.save(P/'parts'/'life_ring_front.png')
parts['life_ring_front']=front
parts['front_arm_stump']=Image.open(P/'parts/front_arm_stump.png').convert('RGBA')
# Shoulder and torso pivot locations are measured as normalized coordinates within isolated cutouts.
dims={'head':(69,48),'body_upper':(43,47),'front_arm':(21,66),'rear_arm_whistle':(43,33),'hips_lower':(34,24),'rear_leg_sandal':(27,45),'front_leg_sandal':(29,45),'life_ring':(65,35),'life_ring_front':(65,35)}
piv={'head':(.64,.92),'body_upper':(.61,.92),'front_arm':(.65,.13),'rear_arm_whistle':(.86,.17),'hips_lower':(.5,.24),'life_ring':(.5,.54),'life_ring_front':(.5,.54)}
dims['front_arm_stump']=dims['front_arm'];piv['front_arm_stump']=piv['front_arm']
scaled={k:im.resize(tuple(round(n*S) for n in dims[k]),RES) for k,im in parts.items()}

def draw_part(canvas,k,anchor,ang=0,scale_x=1,scale_y=1):
 im=scaled[k]; sx,sy=im.size; px,py=piv[k]; ax,ay=anchor
 # inverse transform of rotation around exact pivot; rendering entire layer ensures no cropped hand, hat or hoop.
 rr=math.radians(ang); ca,sa=math.cos(rr),math.sin(rr)
 # positive ang => counterclockwise in screen
 aa=ca/scale_x; bb=-sa/scale_x; dd=sa/scale_y; ee=ca/scale_y
 cc=sx*px-aa*ax*S-bb*ay*S; ff=sy*py-dd*ax*S-ee*ay*S
 layer=im.transform(canvas.size,Image.Transform.AFFINE,(aa,bb,cc,dd,ee,ff),Image.Resampling.BICUBIC)
 canvas.alpha_composite(layer)

def draw_leg(canvas,k,hip,foot):
 im=scaled[k]; w,h=im.size
 # measured top of both isolated legs. Rear leg includes a shorts cuff hidden under the shorts.
 ptop=.38 if k=='rear_leg_sandal' else .51
 pfoot=.51
 y0=2*S; y1=h-1
 x0=ptop*w; x1=pfoot*w; hx,hy=hip; fx,fy=foot
 sy=max(0.65,(fy-hy)*S/(y1-y0)); q=((fx-hx)*S-(x1-x0))/(y1-y0)
 # forward: x'=x+q*y+tx; y'=sy*y+ty. Anchor hip and sole explicitly.
 tx=hx*S-x0-q*y0; ty=hy*S-sy*y0
 layer=im.transform(canvas.size,Image.Transform.AFFINE,(1,-q/sy,-tx+q*ty/sy,0,1/sy,-ty/sy),Image.Resampling.BICUBIC)
 canvas.alpha_composite(layer)

def gait(u,phase,cx):
 p=(u+phase)%1
 if p<.5:
  return cx-9.8+39.2*p,174.0
 t=(p-.5)*2; ease=(1-math.cos(math.pi*t))*.5
 return cx+9.8-19.6*ease,174-8*math.sin(math.pi*t)

def frame(i,mode,armored=True,armless=False):
 can=Image.new('RGBA',(W*S,H*S))
 u=i/(16 if mode=='walk' else 8)
 if mode=='walk':
  b=-1.6*(1-math.cos(4*math.pi*u))/2
  sway=math.sin(2*math.pi*u)
  hip=(112+.6*sway,120+b); hrot=2*sway
  backfoot=gait(u,.5,103); forefoot=gait(u,0,120)
  arm_rot=6*sway; rearrot=9+3*sway
  headrot=-2*sway
 elif mode=='whistle':
  # Raised whistle, inhale, blow, release. Foot stance unchanged.
  pulse=[0,.35,.8,1,1,.7,.3,0][i]
  hip=(112,120-1.7*pulse); hrot=0
  backfoot=(101,174); forefoot=(122,174)
  arm_rot=-3*pulse; rearrot=9-9*pulse; headrot=1.5*pulse
 else:
  pulse=[0,.18,.8,1,.55,.9,.6,0][i]
  hip=(112-5*pulse,120+1.5*pulse); hrot=0
  backfoot=(101,174); forefoot=(122,174); arm_rot=-30*pulse; rearrot=9-25*pulse; headrot=9*pulse
 x,y=hip
 draw_leg(can,'rear_leg_sandal',(x-7,y+13),backfoot)
 draw_leg(can,'front_leg_sandal',(x+7,y+13),forefoot)
 raise_whistle=4.5*pulse if mode=='whistle' else 0.0
 draw_part(can,'rear_arm_whistle',(x-18,y-34-raise_whistle),rearrot)
 draw_part(can,'hips_lower',hip,hrot)
 if armored: draw_part(can,'life_ring',(x-3,y-13),hrot)
 draw_part(can,'body_upper',(x,y-1),hrot,1,1)
 # Lanyard stays anchored at the neck and near the held whistle.
 cord=ImageDraw.Draw(can)
 a=(x-11,y-36); b=(x-35,y-31-raise_whistle); c=(x-24,y-13)
 pts=[]
 for t in range(21):
  q=t/20
  pts.append((round(((1-q)**2*a[0]+2*q*(1-q)*c[0]+q*q*b[0])*S),round(((1-q)**2*a[1]+2*q*(1-q)*c[1]+q*q*b[1])*S)))
 cord.line(pts,fill=(37,37,31,255),width=2*S)
 cord.line(pts,fill=(194,192,180,255),width=S)
 if armored: draw_part(can,'life_ring_front',(x-3,y-13),hrot)
 # Compact continuous neck into shirt. Shoulder cap covers the torso shoulder field.
 draw_part(can,'head',(x-16,y-32),headrot)
 draw_part(can,'front_arm_stump' if armless else 'front_arm',(x-1,y-36),arm_rot)
 # narrow yellow sound arcs diverge from the mouth only while blowing.
 if mode=='whistle' and i in (3,4,5):
  d=ImageDraw.Draw(can); strength=[0,0,0,1,2,3,0,0][i]
  for k in range(2):
   r=9+6*k+2*strength; xx=x-43-3*strength; yy=y-40
   box=tuple(round(z*S) for z in (xx-r,yy-r,xx+r,yy+r))
   d.arc(box,140,220,fill=(255,222,112,220-35*k),width=2*S)
 return can.resize((W,H),RES)

def save_sheet():
 seq=[('walk',16,12,True,True),('eat',8,10,True,True),('whistle',8,10,False,True),('walk_alt',16,12,True,False),('eat_alt',8,10,True,False),('whistle_alt',8,10,False,False)]
 rows=[]; atlas=Image.new('RGBA',(W*16,H*len(seq)))
 for r,(name,c,f,loop,armored) in enumerate(seq):
  ty=name.removesuffix('_alt'); frames=[frame(i,ty,armored) for i in range(c)]; rows.append(frames)
  for j,fr in enumerate(frames):atlas.alpha_composite(fr,(j*W,r*H))
 atlas.save(P/'sheet.png')
 (P/'sheet.json').write_text(json.dumps({'cell_w':W,'cell_h':H,'pos':[0,-29.6],'scale':[.78,.78],'animations':[dict(name=name,row=r,count=c,fps=f,loop=loop) for r,(name,c,f,loop,_) in enumerate(seq)]},indent=2),encoding='utf-8')
 return rows,seq
def gridbg(sz,step=16):
 im=Image.new('RGBA',sz,(220,225,220,255));d=ImageDraw.Draw(im)
 for y in range(0,sz[1],step):
  for x in range(0,sz[0],step):
   if (x//step+y//step)%2: d.rectangle((x,y,x+step-1,y+step-1),fill=(195,204,196,255))
 return im
def font(size):
 try:return ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',size)
 except:return ImageFont.load_default()
def parts_preview():
 out=gridbg((1260,710),28);d=ImageDraw.Draw(out);d.rectangle((0,0,1260,60),fill=(30,55,48,255));d.text((25,12),'LIFEGUARD ZOMBIE  |  8 CUTOUT PARTS',font=font(29),fill='white')
 names=list(boxes)
 for i,k in enumerate(names):
  x=i%4*315;y=i//4*325+60;im=parts[k].copy();im.thumbnail((270,250),RES);out.alpha_composite(im,(x+(315-im.width)//2,y+(280-im.height)//2));d.text((x+15,y+278),k,font=font(22),fill=(24,53,43))
 out.convert('RGB').save(P/'components_preview.png')
def review(rows,seq):
 # zoomed frames on grass, fixed sole baseline
 out=Image.new('RGB',(1540,1040),(24,50,42));d=ImageDraw.Draw(out);d.text((20,12),'LIFEGUARD  |  MOTION CHECK  |  ZOOM',font=font(27),fill='white')
 for r,(idxs,rowidx,title) in enumerate([([0,4,8,12],0,'WALK / ARMORED'),([0,2,3,5],2,'WHISTLE / ARMORED'),([0,4,8,12],3,'WALK / ARMOR BROKEN')]):
  y=60+r*325; d.text((20,y),title,font=font(20),fill='white')
  for j,i in enumerate(idxs):
   bg=Image.new('RGBA',(360,285),(118,171,102,255));gd=ImageDraw.Draw(bg);gd.line((0,273,360,273),fill=(65,107,62),width=2);im=rows[rowidx][i].resize((320,288),RES);bg.alpha_composite(im,(20,-4));out.paste(bg.convert('RGB'),(20+j*380,y+29));d.text((26+j*380,y+35),f'F{i:02d}',font=font(15),fill='white')
 out.save(P/'motion_review.png')
 def clip(frames,name,durations):
  gif=[]
  for i,fr in enumerate(frames):
   bg=Image.new('RGBA',(400,360),(111,169,98,255));dd=ImageDraw.Draw(bg);dd.line((0,348,400,348),fill=(54,99,50),width=2);bg.alpha_composite(fr.resize((400,360),RES));gif.append(bg.convert('RGB'))
  gif[0].save(P/name,save_all=True,append_images=gif[1:],duration=durations,loop=0,disposal=2)
 clip(rows[0],'walk.gif',83)
 clip(rows[0]+rows[2]+rows[0],'walk_whistle_walk.gif',[83]*16+[100]*8+[83]*16)