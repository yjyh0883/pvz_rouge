from pathlib import Path
from PIL import Image, ImageDraw, ImageFont, ImageChops, ImageEnhance, ImageOps
import json, math, argparse
P=Path(__file__).resolve().parent
parser=argparse.ArgumentParser(description="Bake the approved canal diver 208-frame animation atlas and matching debris parts.")
parser.add_argument("output_dir",type=Path,help="Output directory for sheet.png, sheet.json, and debris PNGs")
O=parser.parse_args().output_dir.resolve()
if O==P or P in O.parents:
 parser.error("Use a separate output directory to preserve source parts.")
O.mkdir(parents=True,exist_ok=True)
S=4; W=200; H=180; BASE=174
L=Image.Resampling.LANCZOS; B=Image.Resampling.BICUBIC
raw=Image.open(P/'diver_parts_source.png').convert('RGBA')
assert raw.size==(1254,1254),raw.size
spec={
 'brass_helmet':((0,0,434,420),(78,84),(.58,.96)),
 'bare_head':((434,0,832,420),(54,59),(.72,.92)),
 'suit_torso':((832,0,1254,420),(50,48),(.52,.93)),
 'near_arm':((0,421,420,821),(22,44),(.68,.14)),
 'far_arm':((420,421,832,821),(17,37),(.67,.13)),
 'hips':((832,421,1254,821),(47,25),(.50,.24)),
 'near_leg_boot':((0,822,420,1254),(39,42),(.66,.06)),
 'far_leg_boot':((420,822,832,1254),(34,41),(.67,.06)),
 'tank_hose':((832,822,1254,1254),(27,56),(.15,.08)),
}
parts={}
pdir=P/'parts'
for name,(box,size,pivot) in spec.items():
 im=raw.crop(box)
 a=im.getchannel('A').point(lambda x:255 if x>=28 else 0)
 bb=a.getbbox()
 assert bb and bb[0]>0 and bb[1]>0 and bb[2]<im.width and bb[3]<im.height,(name,bb)
 im=im.crop((bb[0]-1,bb[1]-1,bb[2]+1,bb[3]+1))
 if name.startswith('far_'):
  a=im.getchannel('A')
  im=ImageEnhance.Brightness(im.convert('RGB')).enhance(.89).convert('RGBA')
  im.putalpha(a)
 parts[name]=im
# Derived shoulder stump: keep rounded sleeve shoulder intact, add a short cartoon bone behind jagged tear.
arm=parts['near_arm']; aw,ah=arm.size; cut=int(ah*.40); stump=Image.new('RGBA',arm.size)
d=ImageDraw.Draw(stump);cx=int(aw*.54); r=max(4,int(aw*.067)); bx=cx-int(aw*.09); by=cut+int(ah*.10)
d.line((cx,cut-7,bx,by),fill=(35,29,23),width=2*r+7)
d.line((cx,cut-7,bx,by),fill=(224,212,167),width=2*r)
for dx in (-r*.58,r*.58):
 d.ellipse((bx+dx-r,by-r,bx+dx+r,by+r),fill=(224,212,167),outline=(35,29,23),width=max(2,r//3))
mask=Image.new('L',arm.size);md=ImageDraw.Draw(mask)
zig=[(x,cut+int(ah*.013)*(1 if i%2 else -1)) for i,x in enumerate(range(0,aw+1,max(1,aw//10)))]
md.polygon([(0,0),(aw,0),(aw,cut),*zig[::-1]],fill=255)
top=arm.copy();top.putalpha(ImageChops.multiply(top.getchannel('A'),mask));stump.alpha_composite(top)
parts['near_arm_stump']=stump
spec['near_arm_stump']=(None,*spec['near_arm'][1:])

# V3: the very same bare face is seen through the closed copper helmet window.
# Replace the mouth, eyes and silhouette painted in the source glass by the shared face layer.
def ringloop(points,sub=8):
 out=[]
 for i,p1 in enumerate(points):
  p0=points[(i-1)%len(points)];p2=points[(i+1)%len(points)];p3=points[(i+2)%len(points)]
  for j in range(sub):
   t=j/sub; t2=t*t;t3=t2*t
   out.append(tuple(.5*((2*p1[k])+(-p0[k]+p2[k])*t+(2*p0[k]-5*p1[k]+4*p2[k]-p3[k])*t2+(-p0[k]+3*p1[k]-3*p2[k]+p3[k])*t3) for k in (0,1)))
 return out
def same_face_in_helmet(helmet,base):
 w,h=helmet.size
 assert (w,h)==(383,384),(w,h)
 aperture=[(55,145),(76,129),(101,119),(127,119),(154,125),(179,138),(200,161),(214,187),(222,218),(218,245),(209,267),(192,285),(170,295),(144,299),(118,294),(92,284),(69,272),(51,254),(39,232),(33,205),(35,178),(44,160)]
 mask_hi=Image.new('L',(w*3,h*3));ImageDraw.Draw(mask_hi).polygon([(round(x*3),round(y*3)) for x,y in ringloop(aperture)],fill=255)
 mask=mask_hi.resize((w,h),L)
 glass=Image.new('RGBA',(w,h),(21,43,37,255))
 g=ImageDraw.Draw(glass)
 for y in range(110,306):
  q=(y-110)/196
  g.line((0,y,w-1,y),fill=(round(20+14*q),round(40+25*q),round(34+12*q),255))
 # Same source raster, uniformly scaled. Face position inside aperture is an optical crop.
 if base is not None:
  face=base.resize((214,207),L)
  glass.alpha_composite(face,(22,117))
 tint=Image.new('RGBA',(w,h),(31,95,74,38));glass.alpha_composite(tint)
 pane=Image.new('RGBA',(w,h));d=ImageDraw.Draw(pane)
 d.line([(47,159),(64,140),(80,136)],fill=(185,230,222,105),width=7,joint='curve')
 d.line([(38,175),(32,201),(38,230),(48,249)],fill=(142,222,197,75),width=3,joint='curve')
 d.line([(204,242),(192,266),(175,280),(160,286)],fill=(87,177,138,78),width=4,joint='curve')
 glass.alpha_composite(pane)
 # Rigid bars never move, including under impact.
 bars=[[(74,128),(82,165),(89,202),(96,242),(104,289)],[(159,121),(158,164),(158,203),(156,243),(159,298)],[(31,183),(72,178),(117,173),(166,174),(211,178)],[(31,244),(78,245),(123,244),(170,243),(223,239)]]
 d=ImageDraw.Draw(glass)
 for pts in bars:
  d.line(pts,fill=(41,31,19,255),width=12,joint='curve')
  d.line([(x-1,y-1) for x,y in pts],fill=(113,86,49,255),width=7,joint='curve')
  d.line([(x-2,y-2) for x,y in pts],fill=(176,143,87,255),width=2,joint='curve')
 out=helmet.copy()
 out.paste(glass,(0,0),mask)
 return out
base_head=parts['bare_head']
# Deterministic jaw deformation. All pixels above the mouth region and the back of
# the head never move. The same head underlies all poses and armor changes.
def jaw_frame(base,delta):
 w,h=base.size
 if delta==0:return base.copy()
 def inv(x,Y):
  y=float(Y)
  wx=max(0.0,1-abs(x-100)/110)**.50
  for z in range(9):
   wy=math.sin(math.pi*min(1,max(0,(y-209)/71)))**1.25
   y=Y-delta*wx*wy
  return x,y
 mesh=[]
 for y in range(0,h,6):
  for x in range(0,w,8):
   xx=min(w,x+8); yy=min(h,y+6)
   mesh.append(((x,y,xx,yy),[*inv(x,y),*inv(x,yy),*inv(xx,yy),*inv(xx,y)]))
 out=base.transform(base.size,Image.Transform.MESH,mesh,B)
 # Confirm identity at forehead, eye line, nose, and upper cheek.
 assert ImageChops.difference(base.crop((0,0,w,200)),out.crop((0,0,w,200))).getbbox() is None
 return out
helmet_shell=same_face_in_helmet(parts['brass_helmet'],None)
parts['brass_helmet']=same_face_in_helmet(parts['brass_helmet'],base_head)
JAWS=(-9,-13,4,17,23,-13,-17,-12,5,17,-13,-9)
for i,op in enumerate(JAWS):
 k=f'bare_bite_{i:02d}';parts[k]=jaw_frame(base_head,op);spec[k]=(None,*spec['bare_head'][1:])
sprites={n:im.resize(tuple(S*x for x in spec[n][1]),L) for n,im in parts.items()}

def paint(c,n,anchor,angle=0):
 src=sprites[n]; px,py=spec[n][2]; ax,ay=anchor; a=math.radians(angle)
 co,si=math.cos(a),math.sin(a); x=src.width*px; y=src.height*py
 c.alpha_composite(src.transform(c.size,Image.Transform.AFFINE,(co,-si,x-(co*ax-si*ay)*S,si,co,y-(si*ax+co*ay)*S),B))

def point_world(name,anchor,angle,uv):
 w,h=spec[name][1];px,py=spec[name][2];x=(uv[0]-px)*w;y=(uv[1]-py)*h
 a=math.radians(angle);co,si=math.cos(a),math.sin(a)
 return anchor[0]+co*x+si*y,anchor[1]-si*x+co*y
def paint_tank(c, anchor, angle, helmet_anchor, helmet_angle, armored):
 layer=Image.new('RGBA',c.size)
 paint(layer,'tank_hose',anchor,angle)
 if not armored:
  c.alpha_composite(layer);return
 nozzle=point_world('brass_helmet',helmet_anchor,helmet_angle,(.972,.560))
 start=point_world('tank_hose',anchor,angle,(.045,.084))
 dx=(nozzle[0]-2.1-start[0])*S
 y0=start[1]*S;join=(anchor[1]+21)*S
 top=max(1,min(round(join)-2,round((nozzle[1]-start[1])*S+y0)))
 end=max(top+1,round(join)); w,h=layer.size
 def inv(x,y):
  if y<=top:return x-dx,y+(y0-top)
  if y>=end:return x,y
  v=(y-top)/(end-top)
  return x-dx*(1-v),y0+(end-y0)*v
 mesh=[]
 for u,v in [(0,top),(top,end),(end,h)]:
  if 0<=u<v<=h:
   mesh.append(((0,u,w,v),[*inv(0,u),*inv(0,v),*inv(w,v),*inv(w,u)]))
 c.alpha_composite(layer.transform(layer.size,Image.Transform.MESH,mesh,B))
def footlock(c,n,hip,foot):
 im=sprites[n]; w,h=im.size
 x0=w*spec[n][2][0]; y0=h*.06; x1=w*.46; y1=h-2
 hx,hy=hip; fx,fy=foot
 dy=(fy-hy)*S/(y1-y0); q=((fx-hx)*S-(x1-x0))/(y1-y0)
 tx=hx*S-x0-q*y0; ty=hy*S-dy*y0
 c.alpha_composite(im.transform(c.size,Image.Transform.AFFINE,(1,-q/dy,-tx+q*ty/dy,0,1/dy,-ty/dy),B))

def step(u,phase,cx):
 q=(u+phase)%1.
 # World motion is 30px/s at 0.78x render scale, 16f/12fps across loop.
 dx=30*(16/12)/.78/4
 if q<.5:return cx-dx+4*dx*q,BASE
 t=2*q-1
 return cx+dx*math.cos(math.pi*t),BASE-8*math.sin(math.pi*t)**1.15

def smooth(x):return x*x*(3-2*x)
def assemble(i,mode,armor,armless=False):
 c=Image.new('RGBA',(W*S,H*S)); strike=0; extra_head=0; jaw='bare_head'
 if mode=='walk':
  u=i/16; sw=math.sin(math.tau*u); lift=-1.4*abs(math.sin(math.tau*u)); pitch=1.4*sw
  x,y=111+.60*sw,141+lift
  f=step(u,0,118); r=step(u,.5,94)
  pitch_a=11*sw; pitch_b=-9*sw; sink=0
 elif mode in ('headbutt','bite'):
  sink=0
  if mode=='headbutt':
   # Shoulder load -> whole closed helmet hits -> recover; arms never jab.
   dx=[0,3,6,5,0,-9,-12,-10,-5,-2,0,0][i]
   pitch=[0,-6,-12,-10,3,13,17,12,6,1,0,0][i]
   extra_head=[0,-3,-6,-4,1,8,13,9,4,1,0,0][i]
   dy=[0,0,-1,0,1,3,4,3,1,0,0,0][i]
   strike=max(0,-dx/12)
   pitch_a=-3*strike;pitch_b=3*strike
  else:
   dx=[0,2,0,-3,-7,-9,-8,-5,-5,-7,-3,0][i]
   pitch=[0,-4,-4,2,8,10,9,6,6,9,3,0][i]
   dy=[0,0,-1,0,1,2,2,1,1,2,1,0][i]
   extra_head=[0,-1,-1,0,2,3,3,1,1,2,0,0][i]
   strike=max(0,-dx/9);pitch_a=-21*strike;pitch_b=-13*strike
   jaw=f'bare_bite_{i:02d}'
  x,y=111+dx,141+dy
  f=(118,BASE);r=(94,BASE)
 else:
  u=i/7;sw=math.sin(math.tau*u)
  sink={'dive_enter':lambda:13*smooth(u),'dive_loop':lambda:13+1.7*math.sin(i*math.tau/8),'dive_exit':lambda:13*(1-smooth(u))}[mode]()
  x,y=111-4*(sink/13),141+sink
  f=(118,BASE+sink);r=(94,BASE+sink)
  pitch=5*sink/13;pitch_a=-12*sink/13+2*sw;pitch_b=8*sink/13
 head_anchor=(x-(11 if armor else 9)-2.5*strike,y-23)
 head_angle=pitch+extra_head
 paint_tank(c,(125+(x-111)-(1.8*strike), (89 if armor else 96)+(y-141)-6*strike),pitch*.5,head_anchor,head_angle,armor)
 paint(c,'far_arm',(91+(x-111),120+(y-141)),pitch_b)
 footlock(c,'far_leg_boot',(x-11,y+5),r)
 footlock(c,'near_leg_boot',(x+11,y+6),f)
 paint(c,'hips',(x,y),pitch*.40)
 paint(c,'suit_torso',(x,y-1),pitch*.60)
 paint(c,'brass_helmet' if armor else jaw,head_anchor,head_angle)
 paint(c,'near_arm_stump' if armless else 'near_arm',(x+13,y-21),pitch_a)
 fr=c.resize((W,H),L)
 if sink>0:
  a=fr.getchannel('A');fade=Image.new('L',(W,H),255); dr=ImageDraw.Draw(fade)
  for yy in range(160,H):
   strength=max(0,min(1,(yy-(183-sink*1.75))/8))
   dr.line((0,yy,W,yy),fill=round(255*(1-strength)))
  fr.putalpha(ImageChops.multiply(a,fade))
 return fr

rows=[
 ('walk',16,12,True,True,False),('eat',12,10,True,True,False),
 ('walk_alt',16,12,True,False,False),('eat_alt',12,10,True,False,False),
 ('walk_armless',16,12,True,True,True),('walk_alt_armless',16,12,True,False,True),
 ('eat_armless',12,10,True,True,True),('eat_alt_armless',12,10,True,False,True),
]
for armor,am,tag in [(True,False,''),(False,False,'_alt'),(True,True,'_armless'),(False,True,'_alt_armless')]:
 for mode,fps,loop in [('dive_enter',12,False),('dive_loop',10,True),('dive_exit',12,False)]:
  rows.append((mode+tag,8,fps,loop,armor,am))
all_rows={}
atlas=Image.new('RGBA',(16*W,len(rows)*H))
checks=[]
for r,(n,ct,fps,loop,armor,armless) in enumerate(rows):
 mode='walk' if n.startswith('walk') else (('headbutt' if armor else 'bite') if n.startswith('eat') else '_'.join(n.split('_')[:2]))
 fs=[assemble(i,mode,armor,armless) for i in range(ct)]
 all_rows[n]=fs
 for i,fr in enumerate(fs):
  bb=fr.getchannel('A').point(lambda a:255 if a>56 else 0).getbbox()
  assert bb and bb[0]>0 and bb[1]>0 and bb[2]<W and bb[3]<H,(n,i,bb)
  if mode in ('walk','headbutt','bite'):assert abs(bb[3]-BASE)<=1,(n,i,bb)
  atlas.alpha_composite(fr,(i*W,r*H))
 checks.append(dict(name=n,row=r,count=ct,fps=fps,loop=loop,visual=mode))
atlas.save(O/'sheet.png',optimize=True)
meta=dict(zombie_id='canal_diver',cell_w=W,cell_h=H,pos=[0,-29.6],scale=[.78,.78],animations=checks)
(O/'sheet.json').write_text(json.dumps(meta,indent=2)+'\n',encoding='utf-8')

def padded(source,size):
    out=Image.new('RGBA',size)
    inner=ImageOps.contain(source,(size[0]-2,size[1]-2),L)
    out.alpha_composite(inner,((size[0]-inner.width)//2,(size[1]-inner.height)//2))
    return out
for name,icon,size in [('head',parts['bare_head'],(56,56)),('arm',parts['near_arm'],(28,52)),('broken',helmet_shell,(76,78))]:
    padded(icon,size).save(O/('canal_diver_'+name+'.png'),optimize=True)
print('Baked',len(rows),'rows,',sum(a['count'] for a in checks),'frames')
