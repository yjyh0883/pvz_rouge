from pathlib import Path
from PIL import Image,ImageDraw,ImageChops,ImageEnhance,ImageFont
import json,base64,hashlib
O=Path(__file__).resolve().parent;P=O/"parts";P.mkdir(exist_ok=True)
F=O/"lord_generated_parts.png"
if not F.exists():
    xs=sorted(O.glob(".b64_*"));assert len(xs)>20
    F.write_bytes(base64.b64decode("".join(f.read_text(encoding="ascii") for f in xs),validate=True))
ref=Image.open(F).convert("RGBA");w,h=ref.size
# Strip the unused generated circlet entirely. There is only one skull helmet in V2.
unused=(0,1018,315,1247)
if ref.getchannel("A").crop(unused).getbbox():
    ref.paste((0,0,0,0),unused)
    ref.save(F)
print(ref.size,hashlib.sha256(F.read_bytes()).hexdigest(),flush=True)
names=("head","helmet","near_guard","far_guard","torso","near_arm","far_arm","hips","near_leg","far_leg","blade","hem","helmet_cracked","guard_cracked","bone_debris","guard_debris")
def bb(f,t=36):
    return f.getchannel("A").point(lambda v:255 if v>=t else 0).getbbox()
parts={}
assert ref.size==(1261,1247)
bounds=[(0,300),(0,300),(0,302),(0,300),(300,607),(300,602),(300,586),(300,607),(607,1009),(607,1009),(586,1033),(607,1018),(1018,1247),(1018,1247),(1033,1247),(1018,1247)]
X=(0,315,630,945,1261)
B=[(X[i%4],lo,X[i%4+1],hi) for i,(lo,hi) in enumerate(bounds)]
for k,b in zip(names,B):
    if k=="helmet_cracked": continue
    q=ref.crop(b);v=bb(q);assert v,(k,b)
    print(k, v, q.size,flush=True)
    assert min(v[0],v[1],q.width-v[2],q.height-v[3])>=2,(k,v,q.size)
    q=q.crop((max(0,v[0]-4),max(0,v[1]-4),min(q.width,v[2]+4),min(q.height,v[3]+4)))
    if k in ("far_leg","far_guard"):
        a=q.getchannel("A");q=ImageEnhance.Brightness(q.convert("RGB")).enhance(.86).convert("RGBA");q.putalpha(a)
    parts[k]=q
# Nose/ridge chip from the same sole beast-bone helmet; never a second headpiece.
helm=parts["helmet"];w,h=helm.size
mm=Image.new("L",helm.size);dd=ImageDraw.Draw(mm)
def points(pts):return [(round(x*w),round(y*h)) for x,y in pts]
dd.polygon(points([(0,.25),(.4,.28),(.48,.43),(.39,.48),(.42,.56),(.28,.58),(.29,.68),(.14,.66),(.08,.82),(0,.82)]),fill=255)
chip=helm.copy();chip.putalpha(ImageChops.multiply(helm.getchannel("A"),mm))
chip=chip.crop(bb(chip));parts["helmet_cracked"]=chip
# Skin knuckles cut from the original hand: palm and cuff stay behind the hilt.
g=parts["far_arm"];w,h=g.size
ms=Image.new("L",g.size);d=ImageDraw.Draw(ms)
d.polygon(points([(.00,.51),(.044,.488),(.114,.463),(.197,.465),(.256,.505),(.263,.589),(.257,.657),(.224,.727),(.159,.789),(.077,.817),(.026,.772),(0,.696)]),fill=255)
hand=g.copy();hand.putalpha(ImageChops.multiply(g.getchannel("A"),ms))
# Raw sword material is preserved, but its assembled scale and handle are tuned below.
k=parts["blade"];w,h=k.size
weapon=Image.new("RGBA",(180,440))
cap_stop=round(h*.068);guard_start=round(h*.201)
for y,a,b,hh in [(0,0,cap_stop,29),(29,cap_stop,guard_start,96),(125,guard_start,h,315)]:
    weapon.alpha_composite(k.crop((0,a,w,b)).resize((180,hh),Image.Resampling.LANCZOS),(0,y))
parts["blade"]=weapon
left_path=O/"relaxed_left_arm_source.png"
if not left_path.exists():
    source_chunks=sorted(O.glob(".arm_b64_*"))
    assert len(source_chunks)>30
    left_path.write_bytes(base64.b64decode("".join(f.read_text(encoding="ascii") for f in source_chunks),validate=True))
left=Image.open(left_path).convert("RGBA")
# Remove the generated outer haze, preserving the outline and alpha edge of the arm.
la=left.getchannel("A")
assert max(la.getpixel(pt) for pt in ((0,0),(left.width-1,0),(0,left.height-1),(left.width-1,left.height-1)))<40
a0=la.point(lambda v: 0 if v<54 else min(255,round((v-54)*255/151)))
left.putalpha(a0)
r=bb(left,48)
assert r and min(r[0],r[1],left.width-r[2],left.height-r[3])>5
left=left.crop((r[0]-6,r[1]-6,r[2]+6,r[3]+6))
alpha=left.getchannel("A")
left=ImageEnhance.Brightness(left.convert("RGB")).enhance(.89).convert("RGBA")
left.putalpha(alpha)
parts["near_arm"]=left
arm=parts["near_arm"];w,h=arm.size;a=arm.getchannel("A");yc=round(h*.46)
xs=[x for x in range(w) if a.getpixel((x,yc))>=135]
assert xs
cx=round(sum(xs)/len(xs))
mask=Image.new("L",arm.size)
ImageDraw.Draw(mask).polygon([(0,0),(w,0),(w,yc+1),(round(w*.72),yc+4),(round(w*.64),yc-6),(round(w*.52),yc+3),(round(w*.44),yc-2),(0,yc-3)],fill=255)
cut=arm.copy();cut.putalpha(ImageChops.multiply(a,mask))
b=Image.new("RGBA",arm.size);d=ImageDraw.Draw(b)
d.ellipse((cx-28,yc-11,cx+28,yc+11),fill=(27,31,37,255))
d.line([(cx+2,yc-9),(cx-7,yc+30)],fill=(46,40,33,255),width=23)
d.line([(cx+2,yc-9),(cx-7,yc+30)],fill=(220,201,160,255),width=15)
for x,y in [(cx-13,yc+32),(cx-1,yc+32)]:
    d.ellipse((x-9,y-9,x+9,y+9),fill=(235,220,189,255),outline=(50,41,34,255),width=3)
b.alpha_composite(cut);parts["near_stump"]=b
drop=arm.copy();drop.putalpha(ImageChops.subtract(a,mask));parts["arm_drop"]=drop
parts["grip_fingers"]=hand
# Display in original rig order; proof crop separates the forefinger layer.
parts={n:parts[n] for n in (*names,"near_stump","arm_drop","grip_fingers")}
for k,q in parts.items():q.save(P/(k+".png"))