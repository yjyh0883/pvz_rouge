from pathlib import Path
from PIL import Image, ImageDraw, ImageEnhance
import argparse, json, math

SOURCES=Path(__file__).resolve().parent
parser=argparse.ArgumentParser(description="Bake the Baiguling skull runtime atlas and standalone debris.")
parser.add_argument("output", type=Path, help="Output directory separate from the sources")
P=parser.parse_args().output.resolve()
if P==SOURCES:
 parser.error("Choose a separate output directory.")
P.mkdir(parents=True,exist_ok=True)
L=Image.Resampling.LANCZOS;B=Image.Resampling.BICUBIC
W,H,G,S=216,220,194,3
XBASE=216;YSHIFT=20
pd=SOURCES/'parts'
parts={p.stem:Image.open(p).convert('RGBA') for p in sorted(pd.glob('*.png'))}
dims={'head':(47,53),'torso':(43,54),'hips':(36,25),'arm_near':(25,51),'arm_far':(24,51),'arm_stump':(25,35),'leg_near':(31,48),'leg_far':(30,48),'arm_debris':(31,32),'helmet':(61,55),'helmet_dmg1':(61,55),'helmet_dmg2':(61,55)}
piv={'head':(.61,.91),'torso':(.45,.065),'hips':(.50,.11),'arm_near':(.53,.075),'arm_far':(.47,.08),'arm_stump':(.45,.10),'leg_near':(.59,.055),'leg_far':(.55,.06),'arm_debris':(.73,.10),'helmet':(.60,1.11),'helmet_dmg1':(.60,1.11),'helmet_dmg2':(.60,1.11)}
scaled={n:parts[n].resize((dims[n][0]*S,dims[n][1]*S),L) for n in dims}
# Keep the face exact; blend ONLY the old neck-stub's bottom edge for live poses.
# The detached death head still uses the original complete outline.
head_img=parts['head'].copy()
ww,hh=head_img.size
a=head_img.load()
for yy in range(int(hh*.925),hh):
 for xx in range(int(ww*.49),int(ww*.81)):
  # Feather the pre-existing black horizontal cut line into the long neck.
  t=max(0.,min(1.,(yy/hh-.925)/.055))
  r,g,b,alpha=a[xx,yy]
  a[xx,yy]=(r,g,b,round(alpha*(1-t*t*(3-2*t))))
live=head_img
scaled['head_live']=live.resize((dims['head'][0]*S,dims['head'][1]*S),L)
piv['head_live']=piv['head']

def dark(im,v):
 out=ImageEnhance.Brightness(im.convert('RGB')).enhance(v).convert('RGBA');out.putalpha(im.getchannel('A'));return out
scaled['leg_far']=dark(scaled['leg_far'],.76);scaled['arm_far']=dark(scaled['arm_far'],.77)
def to_px(p):return ((p[0]+(W-XBASE)/2)*S,(p[1]+YSHIFT)*S)
def canvas():return Image.new('RGBA',(W*S,(H+48)*S))
def drawpart(can,n,pos,angle=0,stretch=(1,1)):
 im=scaled[n];xp,yp=piv[n];xx,yy=to_px(pos);co=math.cos(math.radians(angle));si=math.sin(math.radians(angle));sx,sy=stretch
 a=co/sx;b=-si/sx;c=si/sy;d=co/sy
 can.alpha_composite(im.transform(can.size,Image.Transform.AFFINE,(a,b,xp*im.width-a*xx-b*yy,c,d,yp*im.height-c*xx-d*yy),B))
def draw_neck(can,start,end,action=0.0,fallen=False):
 # Organic continuous skin, rather than a segmented, rigid tube. Both joints
 # flare gently; the narrow top matches the actual head-stub silhouette.
 x0,y0=start;x3,y3=end;span=abs(x3-x0)
 if fallen:
  p1=(x0-5,y0-5);p2=(x3+6,y3-7)
 elif span>30:
  p1=(x0-16,y0-62*action-9);p2=(x3+span*.30,y3-38*action-6)
 else:
  p1=(x0-2,y0-12);p2=(x3+4,y3+9)
 def bez(t):
  a=(1-t)**3;b=3*(1-t)**2*t;c=3*(1-t)*t*t;d=t**3
  return (a*x0+b*p1[0]+c*p2[0]+d*x3,a*y0+b*p1[1]+c*p2[1]+d*y3)
 section=[]
 for i in range(81):
  t=i/80;x,y=bez(t);a=bez(max(0,t-.006));b=bez(min(1,t+.006));dx=b[0]-a[0];dy=b[1]-a[1];l=max(.01,math.hypot(dx,dy));nx=-dy/l;ny=dx/l
  # A fleshy taper, subtle swelling, not equal-width rings.
  radius=5.75-1.05*t+.52*math.sin(math.pi*t)+.18*math.sin(t*math.tau*1.7)
  section.append((x,y,nx,ny,radius))
 d=ImageDraw.Draw(can)
 def band(left,right,col):
  a=[to_px((x+nx*r*left,y+ny*r*left)) for x,y,nx,ny,r in section]
  b=[to_px((x+nx*r*right,y+ny*r*right)) for x,y,nx,ny,r in reversed(section)]
  d.polygon(a+b,fill=col)
 # Hand-painted palette sampled from the original purple-grey neck stub.
 band(-1.0,1.0,(25,22,30,255))
 band(-.81,.81,(83,74,94,255))
 band(-.67,.56,(110,101,118,255))
 band(-.53,.17,(133,123,143,255))
 band(-.40,-.19,(149,138,157,255))
 # A few irregular, partial creases at actual flexion points, never repeated rings.
 folds=[(.29,.86)] if span<35 else [(.16,.55),(.48,.38),(.81,.58)]
 for t,extent in folds:
  j=min(79,max(1,round(t*80)));x,y,nx,ny,r=section[j]
  px,py,_,_,_=section[j-1];dx=x-px;dy=y-py;l=max(.01,math.hypot(dx,dy))
  points=[(x+nx*r*.65,y+ny*r*.65),(x+nx*r*.25+dx/l*.8,y+ny*r*.25+dy/l*.8),(x-nx*r*extent+dx/l*.2,y-ny*r*extent+dy/l*.2)]
  d.line([to_px(p) for p in points],fill=(84,74,92,255),width=max(1,round(S*.65)),joint='curve')
 if fallen:
  x,y,nx,ny,r=section[-1];cx,cy=to_px((x,y))
  d.ellipse((cx-r*S,cy-r*S,cx+r*S,cy+r*S),fill=(25,22,30,255))
  d.ellipse((cx-(r-1)*S,cy-(r-1)*S,cx+(r-1)*S,cy+(r-1)*S),fill=(105,94,115,255))
def sole(u,phase,x):
 u=(u+phase)%1;step=12
 if u<.5:return (x-step+4*step*u,174)
 v=(u-.5)*2
 return (x+step*math.cos(math.pi*v),174-7*math.sin(math.pi*v))
def grounded_leg(can,n,hip,foot):
 im=scaled[n];w,h=im.size;x0=piv[n][0]*w;y0=piv[n][1]*h;x1=.47*w;y1=h-1
 hx,hy=to_px(hip);fx,fy=to_px(foot);m=(fy-hy)/(y1-y0);q=(fx-hx-x1+x0)/(y1-y0)
 tx=hx-x0-q*y0;ty=hy-m*y0
 can.alpha_composite(im.transform(can.size,Image.Transform.AFFINE,(1,-q/m,-tx+q*ty/m,0,1/m,-ty/m),B))
def box(im):return im.getchannel('A').point(lambda a:255 if a>=25 else 0).getbbox()
def align(im):
 bb=box(im);out=Image.new('RGBA',(W,H));out.alpha_composite(im,(0,G-bb[3]));return out
def head(can,x,y,angle,stage,connected=True):
 drawpart(can,'head_live' if connected else 'head',(x,y),angle)
 if stage>=0:drawpart(can,['helmet','helmet_dmg1','helmet_dmg2'][stage],(x-1,y),angle)
def pose(i,mode,stage,armless):
 can=canvas();u=i/16 if mode=='walk' else i/8
 if mode=='walk':
  v=math.sin(math.tau*u);dx=1.8*v;dy=-1.5*abs(v);tilt=v*3;arm=12*v;q=0
 else:
  q=[0,.15,.45,.80,1,.65,.22,0][i]
  dx=-1.8*q;dy=.8*q;tilt=2*q;arm=-8*q
 f1=sole(u,.5,103) if mode=='walk' and i>0 else (103,174)
 f2=sole(u,0,119) if mode=='walk' and i>0 else (119,174)
 drawpart(can,'arm_far',(101+dx,80+dy),-arm*.65)
 grounded_leg(can,'leg_far',(102+dx*.3,128+dy),f1);grounded_leg(can,'leg_near',(119+dx*.3,128+dy),f2)
 drawpart(can,'hips',(111+dx,119+dy),tilt*.3)
 # Head and neck retain exactly the same head/helmet, while the shoulders stay put.
 max_ext=195 if mode=='bite' else (78 if mode=='blocked' else 0)
 hx=100+dx-tilt*.32-max_ext*q
 hy=51+dy+(45 if mode=="bite" else 15)*q
 draw_neck(can,(108+dx,82+dy),(hx+.3,hy-2),q)
 drawpart(can,'torso',(108+dx,76+dy),tilt)
 drawpart(can,'arm_stump' if armless else 'arm_near',(117+dx,82+dy),arm+8+tilt*.32)
 head(can,hx,hy,tilt+(2*q if mode=='bite' else 0),stage)
 return align(can.resize((W,H+48),L))
def die(i,stage):
 if i==0:return pose(0,'idle',stage,True)
 can=canvas();q=[0,0,.02,.07,.18,.32,.52,.72,.89,1,.98,1][i]
 angle=81*q;rad=math.radians(angle);co=math.cos(rad);si=math.sin(rad);hip=(111+20*q,119+35*q)
 def tr(pt):
  x,y=pt[0]-111,pt[1]-119;return hip[0]+co*x+si*y,hip[1]-si*x+co*y
 def mix(a,b,t):return (a[0]+(b[0]-a[0])*t,a[1]+(b[1]-a[1])*t)
 drawpart(can,'arm_far',tr((101,80)),-67*q+angle*.2)
 if q<.30:
  grounded_leg(can,'leg_far',mix((102,128),(143,151),q),(103+20*q,174))
  grounded_leg(can,'leg_near',mix((119,128),(154,152),q),(119+20*q,174))
 else:
  drawpart(can,'leg_far',mix((102,128),(139,154),q),angle*.92)
  drawpart(can,'leg_near',mix((119,128),(151,155),q),angle*.9)
 drawpart(can,'hips',hip,angle*.7)
 draw_neck(can,tr((108,80)),tr((101,58+9*q)),fallen=True)
 drawpart(can,'torso',tr((108,76)),angle)
 drawpart(can,'arm_stump',tr((117,82)),angle*.6+8)
 body=align(can.resize((W,H+48),L))
 hc=canvas();hx=[100,92,82,72,65,61,58,56,56,56,56,56][i]+(16*min(1,i/5) if stage>=0 else 0)
 hy=[51,54,72,99,128,151,165,171,171,171,171,171][i];ang=[0,9,20,34,44,58,72,85,80,78,78,78][i]
 head(hc,hx,hy,ang,stage,False);hh=hc.resize((W,H+48),L)
 if i>=5:hh=align(hh)
 else:hh=hh.crop((0,0,W,H))
 body.alpha_composite(hh);return align(body)
def helmet_break(i,armless):
 base=pose(0,'idle',-1,armless);c=canvas();q=i/7
 drawpart(c,'helmet_dmg2',(99-18*q,51-5*math.sin(math.pi*q)+118*q*q),-50*q)
 f=c.resize((W,H+48),L);f=align(f) if i>=6 else f.crop((0,0,W,H))
 base.alpha_composite(f);return align(base)
metadata=[]
def build_atlas(width,entries,filename):
 global W
 W=width;cols=max(x[1] for x in entries);atlas=Image.new('RGBA',(W*cols,H*len(entries)))
 for row,(key,count,fps,loop,mode,stage,armless) in enumerate(entries):
  fs=[die(i,stage) if mode=='die' else helmet_break(i,armless) if mode=='break' else pose(i,mode,stage,armless) for i in range(count)]
  for i,f in enumerate(fs):
   bb=box(f);edge=f.getchannel('A').point(lambda z:255 if z>=3 else 0).getbbox()
   assert bb and bb[3]==G and 0<edge[0]<edge[2]<W and 0<edge[1]<edge[3]<H,(key,i,bb,edge)
   atlas.alpha_composite(f,(i*W,row*H))
  m=dict(name=key,row=row,count=count,fps=fps,loop=loop)
  if filename!='sheet.png':m.update(sheet=filename,cell_w=W,cell_h=H,impact_frame=4)
  metadata.append(m)
 assert max(atlas.size)<=4096
 atlas.save(P/filename,optimize=True)
 return atlas.size
primary=[];attacks=[]
for arm in (False,True):
 for stage in (0,1,2,-1):
  suffix={0:'',1:'_dmg1',2:'_dmg2',-1:'_alt'}[stage]+('_armless' if arm else '')
  primary.append(('walk'+suffix,16,12,True,'walk',stage,arm))
  attacks.extend([('eat'+suffix,8,10,True,'bite',stage,arm),('eat_near'+suffix,8,10,False,'blocked',stage,arm)])
for stage in (-1,0,1,2):primary.append(({ -1:'die',0:'die_helmet',1:'die_dmg1',2:'die_dmg2'}[stage],12,10,False,'die',stage,True))
for arm in (False,True):primary.append(('helmet_break'+('_armless' if arm else ''),8,12,False,'break',-1,arm))
dims_primary=build_atlas(216,primary,'sheet.png');dims_attack=build_atlas(500,attacks,'neck_attack_sheet.png')
meta=dict(zombie_id='baiguling_skull',name='长脖骨盔僵尸',cell_w=216,cell_h=220,pos=[-10.6,-30.68],scale=[.78,.78],foot_center_offset_px=84,animations=metadata)
(P/'sheet.json').write_text(json.dumps(meta,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
# Match the live rig's exact cuts and native visual sizes. Include a clean
# alpha border so a detached piece can rotate/filter independently.
def export_part(source, suffix):
 v=parts[source].resize(dims[source],L)
 image=Image.new("RGBA",(v.width+2,v.height+2))
 image.alpha_composite(v,(1,1))
 image.save(P/f"baiguling_skull_{suffix}.png",optimize=True)
for source,suffix in (
 ("arm_debris","arm"),("head","head"),("helmet","helmet"),
 ("helmet_dmg1","dmg1"),("helmet_dmg2","dmg2"),("helmet_dmg2","broken"),
):
 export_part(source,suffix)
print(dims_primary,dims_attack,len(metadata),sum(x["count"] for x in metadata))
