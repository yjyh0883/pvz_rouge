from pathlib import Path
from PIL import Image,ImageDraw,ImageFont,ImageChops,ImageOps,ImageEnhance
import argparse,json,math
SOURCE=Path(__file__).resolve().parent
parser=argparse.ArgumentParser(description='Bake the living, skill and death atlases for the Bone Marshal boss.')
parser.add_argument('--output-dir', required=True, type=Path)
O=parser.parse_args().output_dir.resolve()
O.mkdir(parents=True,exist_ok=True)
P=O/'parts';P.mkdir(exist_ok=True)
S=3;W,H=250,222;floor=206.;R=Image.Resampling.LANCZOS
im=Image.open(SOURCE/'marshal_generated_parts.png').convert('RGBA')
def bb(x):return x.getchannel('A').point(lambda z:255 if z>=48 else 0).getbbox()
assert im.size==(1254,1254),im.size
raw={
 'head':(0,0,426,419),'torso':(426,0,836,419),'near_arm':(836,0,1254,419),
 'far_arm':(0,419,426,801),'hips':(426,419,836,792),'near_leg':(836,419,1254,809),
 'far_leg':(0,811,426,1254),'banner':(426,793,836,1254),'insignia':(836,817,1254,1254)}
parts={}
for k,c in raw.items():
 q=im.crop(c);b=bb(q);assert b and b[0]>0 and b[1]>=0 and b[2]<q.width and b[3]<=q.height,(k,b)
 q=q.crop((max(0,b[0]-2),max(0,b[1]-2),min(q.width,b[2]+2),min(q.height,b[3]+2)))
 if k=='far_arm':q=ImageOps.mirror(q)
 if k in ['far_arm','far_leg']:a=q.getchannel('A'); q=ImageEnhance.Brightness(q.convert('RGB')).enhance(.86).convert('RGBA');q.putalpha(a)
 parts[k]=q
# Cut the near side only, preserving the bone pauldron and a small ivory tip.
arm=parts['near_arm'];w,h=arm.size;a=arm.getchannel('A')
ycut=round(h*.65); opaque=[x for x in range(w) if a.getpixel((x,ycut))>150];cx=sum(opaque)/len(opaque)
cutline=[(x,ycut+3*math.sin(x*.14)+5*math.cos(x*.06)) for x in range(0,w,3)]
m=Image.new('L',arm.size);d=ImageDraw.Draw(m);d.polygon([(0,0),(w,0),(w,cutline[-1][1]),*reversed(cutline)],fill=255)
s=arm.copy();s.putalpha(ImageChops.multiply(a,m))
bone=Image.new('RGBA',arm.size);d=ImageDraw.Draw(bone)
a1=(round(cx+6),ycut-10);a2=(round(cx-15),ycut+31)
d.line([a1,a2],fill=(53,42,37,255),width=30);d.line([a1,a2],fill=(223,210,179,255),width=21)
for dx,dy in [(-4,5),(9,0)]:
 x,y=a2[0]+dx,a2[1]+dy;d.ellipse((x-11,y-11,x+11,y+11),fill=(229,216,187,255),outline=(53,42,37,255),width=4)
s0=bone.copy();s0.alpha_composite(s);parts['near_stump']=s0
drop=arm.copy();drop.putalpha(ImageChops.subtract(a,m));parts['arm_drop']=drop
for k,q in parts.items():q.save(P/(k+'.png'))
dims={'head':(66,70),'torso':(67,67),'near_arm':(61,66),'near_stump':(61,66),'arm_drop':(61,66),'far_arm':(58,48),'hips':(64,51),'near_leg':(42,62),'far_leg':(39,63),'banner':(101,166),'insignia':(25,23)}
pivs={'head':(.62,.89),'torso':(.5,.84),'near_arm':(.72,.23),'near_stump':(.72,.23),'arm_drop':(.72,.23),'far_arm':(.80,.20),'hips':(.51,.21),'banner':(.211,.699),'insignia':(.50,.50)}
qtex={k:q.resize((round(dims[k][0]*S),round(dims[k][1]*S)),R) for k,q in parts.items()}
grip_uv=(.11,.73); audits=[]; pose_audit=[]
def F(p):return tuple(round(x*S) for x in p)
def tform(tex,p,sz,anchor,ang=0,scale=1):
 a=math.radians(ang);c,s=math.cos(a)/scale,math.sin(a)/scale;x,y=anchor[0]*S,anchor[1]*S
 return tex.transform(sz,Image.Transform.AFFINE,(c,-s,p[0]-c*x+s*y,s,c,p[1]-s*x-c*y),Image.Resampling.BICUBIC)
def pivot(k):
 t=qtex[k];p=pivs[k];return (t.width*p[0],t.height*p[1])
def img_part(k,sz,anchor,angle=0,scale=1):
 return tform(qtex[k],pivot(k),sz,anchor,angle,scale)
def part(im,k,pos,ang=0,scale=1):
 im.alpha_composite(img_part(k,im.size,pos,ang,scale))
def locate(v,origin,a):
 c,s=math.cos(math.radians(a)),math.sin(math.radians(a));x,y=v
 return (origin[0]+c*x+s*y,origin[1]-s*x+c*y)
def hold(c,shoulder,grip,flagang,key,idx):
 t=qtex['far_arm'];p=pivot('far_arm');g=(t.width*grip_uv[0],t.height*grip_uv[1])
 sv=((g[0]-p[0])/S,(g[1]-p[1])/S);dv=(grip[0]-shoulder[0],grip[1]-shoulder[1])
 scale=math.hypot(*dv)/math.hypot(*sv)
 assert .4<scale<1.65,(key,idx,scale)
 angle=math.degrees(math.atan2(sv[1],sv[0])-math.atan2(dv[1],dv[0]))
 # A padded flag render proves no edge was lost before body occlusion.
 gap=110*S
 layer=img_part('banner',(c.width+2*gap,c.height+2*gap),(grip[0]+110,grip[1]+110),flagang)
 bounds=bb(layer)
 sides=[(bounds[0]-gap)/S,(bounds[1]-gap)/S,(c.width+gap-bounds[2])/S,(c.height+gap-bounds[3])/S]
 assert min(sides)>=2,(key,idx,[round(z,2) for z in sides])
 e=math.dist(grip,locate((sv[0]*scale,sv[1]*scale),shoulder,angle));assert e<1e-5
 audits.append({'animation':key,'frame':idx,'banner_margin':round(min(sides),2),'grip_error_px':round(e,5)})
 return layer.crop((gap,gap,c.width+gap,c.height+gap)),img_part('far_arm',c.size,shoulder,angle,scale)
def legs(c,k,hip,foot):
 im=qtex[k];w,h=im.size
 x0,y0=(w*(.53 if k=='near_leg' else .63),h*.15)
 x1,y1=(w*.49,h*.965);hx,hy=hip;wx,wy=foot;dy=y1-y0;v=(wy-hy)*S/dy;q=((wx-hx)*S-(x1-x0))/dy
 tx=hx*S-x0-q*y0;ty=hy*S-y0*v
 c.alpha_composite(im.transform(c.size,Image.Transform.AFFINE,(1,-q/v,-tx+q*ty/v,0,1/v,-ty/v),Image.Resampling.BICUBIC))
def gait(c,p):
 p%=1;du=25*(16/11)/.78/4
 if p<.5:return c-du+4*du*p,floor
 t=2*(p-.5);return c+du*math.cos(t*math.pi),floor-7.5*math.sin(t*math.pi)
def draw_live(mode,armless,i,n,cell,key,hide_head=False,hide_flag=False,append_audit=True):
 w,h=cell;c=Image.new('RGBA',(w*S,h*S));x0=(w-W)/2;y0=(h-H)/2
 is_walk=mode=='walk';t=i/n;s=math.sin(t*2*math.pi);q=0;x=0;y=0;tilt=0;flag_y=0;flag_ang=-3
 if is_walk:
  x=.42*s;y=-1.6*(1-math.cos(4*math.pi*t))*.5;tilt=2*s;flag_ang=-2+3.0*s
 elif mode in ('eat','loss'):
  q=[0,.15,.5,1,.95,.55,.27,0][i];x=-(7 if mode=='eat' else -3)*q;y=(4 if mode=='eat' else -2)*q;tilt=(10 if mode=='eat' else -6)*q;flag_ang=(-7 if mode=='eat' else 4)*q
 elif mode in ['rally','summon','grave']:
  q=[0,.27,.7,1,1,.68,.31,0][i]
  val={'rally':(-1,-3,-20,-9),'summon':(-3,0,-9,9),'grave':(-5,1,-12,-15)}[mode]
  x=val[0]*q;y=val[1]*q;flag_y=val[2]*q;flag_ang=val[3]*q;tilt=(-5 if mode=='rally' else 5)*q
 def at(px,py,dx=0,dy=0):return (x0+px+x+dx,y0+py+y+dy)
 should=at(151,112)
 hand=at(111,136,(-5*q if mode in ('eat','grave') else 0),flag_y)
 fl,al=hold(c,should,hand,flag_ang,key,i)
 if not append_audit:audits.pop()
 c.alpha_composite(al)
 for k,p,sx in [('far_leg',.5,138),('near_leg',0,162)]:
  ft=gait(sx,t+p) if is_walk else (sx-3*q if p else sx+1*q,floor)
  legs(c,k,at(sx,152),((w-W)/2+ft[0],(h-H)/2+ft[1]))
 part(c,'hips',at(151,151),tilt*.45)
 part(c,'torso',at(151,146),tilt)
 if not hide_flag:
  c.alpha_composite(fl)
  # Foreground glove only from the same transformed limb, so the pole appears between fingers.
  keep=Image.new('L',c.size);dd=ImageDraw.Draw(keep);xx,yy=hand;r=12
  dd.ellipse((*F((xx-r,yy-r)),*F((xx+r,yy+r))),fill=255)
  al.putalpha(ImageChops.multiply(al.getchannel('A'),keep));c.alpha_composite(al)
 active_stump=armless or (mode=='loss' and i>=2)
 part(c,'near_stump' if active_stump else 'near_arm',at(173,108),(-4*s if is_walk else -13*q))
 if not hide_head:part(c,'head',at(143,110,-3*q if mode=='eat' else 0),tilt*.8)
 if mode=='loss' and i>=2 and i<=6:
  age=i-2;xx=x0+170-10*age;yy=y0+113+17*age-6*math.sin(age*1.5)
  d=img_part('arm_drop',c.size,(xx,yy),30*age)
  b=bb(d)
  if b and b[3]>(floor+y0)*S:d=img_part('arm_drop',c.size,(xx,yy-(b[3]/S-floor-y0)),30*age)
  if i==6:d.putalpha(d.getchannel('A').point(lambda z:round(z*.53)))
  c.alpha_composite(d)
 if append_audit:
  pose_audit.append(dict(animation=key,frame=i,near_arm='stump' if active_stump else 'full',right_arm='banner_grip'))
 return c
def ground(c,lo,force=True):
 b=bb(c)
 if b and (force or b[3]>lo*S):
  shift=int(round(lo*S-b[3]));new=Image.new('RGBA',c.size);new.alpha_composite(c,(0,shift));return new
 return c
def die(i,cell):
 w,h=cell;x0=(w-W)/2;y0=(h-H)/2;fw=floor+y0;c=Image.new('RGBA',(w*S,h*S))
 # Same static half-HP pose starts the death row exactly. Right hand bears the banner.
 if i<2:return draw_live('loss',True,0,8,cell,'death',append_audit=True)
 a=[0,0,5,13,25,42,60,77,87,94,94,94][i]
 pos=(x0+156-(max(0,i-3)*2.1),fw); local=(x0+156,fw)
 body=draw_live('loss',True,0,8,cell,'death_body',hide_head=True,hide_flag=i>=5,append_audit=False)
 origbody=tform(body,(local[0]*S,local[1]*S),c.size,pos,a)
 origbody=ground(origbody,fw)
 if i>=5:
  # Fallen banner goes behind the body. Keep the whole staff and cloth; direct it along the floor.
  age=i-5; sq=math.sin(math.pi*min(1,age/4)/2);ang=min(90,42+12*age)
  fl=img_part('banner',c.size,(x0+145-8*sq,fw),ang)
  fl=ground(fl,fw)
  c.alpha_composite(fl)
 c.alpha_composite(origbody)
 # Early visible separation and an explicitly forward-left landing, in front of the residual body.
 q=i-2; xx=x0+141-(11+11.1*q);yy=y0+97-7*q+3.6*q*q
 turn=min(51,10+9*q)
 hd=img_part('head',c.size,(xx,yy),turn)
 if bb(hd) is None or bb(hd)[3]>(fw-2)*S:
  hd=img_part('head',c.size,(xx,fw-19),turn)
  hd=ground(hd,fw-1)
 c.alpha_composite(hd)
 b=bb(origbody); pose_audit.append(dict(animation='death',frame=i,near_arm='stump',right_arm='released_banner' if i>=5 else 'banner_grip',head='separate',fall_left_angle=a,body_y_bottom=round(b[3]/S,2),ground=fw))
 return c
base=(250,222); high=(300,262); death=(330,244)
rows=[
 ('walk','行走',16,11,True,'walk',False,base),('walk_armless','断臂行走',16,11,True,'walk',True,base),
 ('eat','近身攻击',8,10,True,'eat',False,base),('eat_armless','断臂攻击',8,10,True,'eat',True,base),
 ('bone_barricade','白骨拒马',8,10,False,'rally',False,high),('bone_barricade_armless','断臂·白骨拒马',8,10,False,'rally',True,high),
 ('bone_salvage','残阵固守',8,10,False,'summon',False,high),('bone_salvage_armless','断臂·残阵固守',8,10,False,'summon',True,high),
 ('bone_shatter','碎骨破城',8,10,False,'grave',False,high),('bone_shatter_armless','断臂·碎骨破城',8,10,False,'grave',True,high),
 ('left_arm_loss','半血左臂脱落',8,10,False,'loss',False,high),('die','掉头向左扑地',12,12,False,'death',True,death)]
meta={'zombie_id':'baiguling_marshal','base_reference':'baiguling_banner is unchanged','cell_w':W,'cell_h':H,'pos':[-21.8,-36.1],'scale':[.78,.78],'animations':[]}
frames={}
for cell,sheet in [(base,'sheet.png'),(high,'boss_skills_sheet.png'),(death,'boss_death_sheet.png')]:
 r=[v for v in rows if v[-1]==cell];atlas=Image.new('RGBA',(cell[0]*max(k[2] for k in r),cell[1]*len(r)))
 assert max(atlas.size)<=4096
 for j,(key,label,n,fps,loop,mode,armless,_) in enumerate(r):
  frames[key]=[]
  for i in range(n):
   if mode=='death':c=die(i,cell)
   else:
    c=draw_live(mode,armless,i,n,cell,key)
   fin=c.resize(cell,R);b=bb(fin);assert b and b[0]>=2 and b[1]>=2 and b[2]<=cell[0]-2 and b[3]<=cell[1]-2,(key,i,b,cell)
   frames[key].append(fin);atlas.alpha_composite(fin,(i*cell[0],j*cell[1]))
  v=dict(name=key,count=n,row=j,fps=fps,loop=loop)
  if mode in ['rally','summon','grave']:v['impact_frame']=3
  if cell!=base:v.update(sheet=sheet,cell_w=cell[0],cell_h=cell[1])
  meta['animations'].append(v)
 atlas.save(O/sheet);print(sheet,atlas.size,flush=True)
meta['foot_center_offset_px']=round(floor-H/2,1)
(O/'sheet.json').write_text(json.dumps(meta,indent=2),encoding='utf-8')
(O/'motion_audit.json').write_text(json.dumps({'flags':audits,'poses':pose_audit,'source_config':'resources/boss/a3_baiguling_marshal.tres','asset_preview_only':False,'half_hp_near_left_arm_lost':True,'death_from_armless':True,'base_default_pool_unchanged':True},indent=2),encoding='utf-8')

# Same distal arm component and scale as the body rig, trimmed for the debris pivot.
arm_native=parts['arm_drop'].resize(dims['arm_drop'],R)
arm_native.crop(arm_native.getbbox()).save(O/'baiguling_marshal_arm.png')
