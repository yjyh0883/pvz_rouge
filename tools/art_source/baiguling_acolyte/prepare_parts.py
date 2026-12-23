from pathlib import Path
from PIL import Image,ImageDraw,ImageFont,ImageChops,ImageEnhance
import hashlib,math,base64
O=Path(__file__).resolve().parent
P=O/"parts";P.mkdir(exist_ok=True)
src=O/"acolyte_generated_parts.png"
if not src.exists():
    chunks=sorted(O.glob(".b64_*"));assert len(chunks)>30
    src.write_bytes(base64.b64decode("".join(f.read_text(encoding="ascii") for f in chunks),validate=True))
im=Image.open(src).convert("RGBA")
print("Generated source",im.size,hashlib.sha256(src.read_bytes()).hexdigest(),flush=True)
w,h=im.size
parts={}
order=("head","torso","near_arm","far_arm","hips","near_leg","far_leg","wand","crown","crown_dmg1","crown_dmg2","broken")
def box(q,a=32):return q.getchannel("A").point(lambda x:255 if x>=a else 0).getbbox()
for i,key in enumerate(order):
    row,col=divmod(i,3)
    rect=(w*col//3,h*row//4,w*(col+1)//3,h*(row+1)//4)
    q=im.crop(rect)
    b=box(q)
    assert b and min(b[0],b[1],q.width-b[2],q.height-b[3])>=2,(key,b,q.size,rect)
    p=6
    q=q.crop((max(0,b[0]-p),max(0,b[1]-p),min(q.width,b[2]+p),min(q.height,b[3]+p)))
    if key=="far_leg":
        a=q.getchannel("A");q=ImageEnhance.Brightness(q.convert("RGB")).enhance(.83).convert("RGBA");q.putalpha(a)
    parts[key]=q
arm=parts["near_arm"];w,h=arm.size;a=arm.getchannel("A")
cut=round(h*.47);x0=[x for x in range(w) if a.getpixel((x,cut))>=150]
assert x0
cx=round(sum(x0)/len(x0))
mask=Image.new("L",arm.size)
ImageDraw.Draw(mask).polygon([(0,0),(w,0),(w,cut+3),(round(w*.71),cut+3),(round(w*.66),cut-5),(round(w*.54),cut+5),(round(w*.47),cut-1),(0,cut-5)],fill=255)
s=arm.copy();s.putalpha(ImageChops.multiply(a,mask))
b=Image.new("RGBA",arm.size);d=ImageDraw.Draw(b)
d.ellipse((cx-24,cut-11,cx+24,cut+8),fill=(26,38,40,255))
d.line([(cx+3,cut-12),(cx-8,cut+30)],fill=(42,38,27,255),width=22)
d.line([(cx+3,cut-12),(cx-8,cut+30)],fill=(212,198,155,255),width=14)
for x,y in [(cx-13,cut+32),(cx-2,cut+34)]:
  d.ellipse((x-8,y-8,x+8,y+8),fill=(228,212,172,255),outline=(42,37,31,255),width=2)
b.alpha_composite(s);parts["near_stump"]=b
drop=arm.copy();drop.putalpha(ImageChops.subtract(a,mask));parts["arm_drop"]=drop
for n,v in parts.items():
    print(n,v.size,box(v),flush=True)
    v.save(P/(n+".png"))
def font(n):
    for f in ("C:/Windows/Fonts/msyh.ttc","/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc"):
        if Path(f).exists():return ImageFont.truetype(f,n,index=2 if "NotoSans" in f else 0)
    return ImageFont.load_default(size=n)
labels=("灰紫头和颈","深青法袍与骨扣","左臂","右手持杖臂","下摆和腰绳","左腿与鞋","右腿与鞋","骨环法杖","完好法冠","轻损法冠","重损法冠","掉落碎冠","断袖与小骨","独立落臂")
overview=Image.new("RGBA",(1588,1060),(20,37,50,255))
d=ImageDraw.Draw(overview)
d.text((18,13),"白骨法冠僵尸 · 14 件独立组件",font=font(30),fill=(225,249,242))
d.text((600,21),"三张法冠统一佩戴位 · 无冠保留普通僵尸头 · 右手持杖、左臂断袖",font=font(17),fill=(162,211,199))
for i,n in enumerate(parts):
    x=16+i%7*224;y=60+i//7*496
    bg=Image.new("RGBA",(211,433),(61,96,82,255));q=ImageDraw.Draw(bg)
    for j in range(0,433,17):
        for k in range(0,211,17):
            if (j//17+k//17)%2==0:q.rectangle((k,j,min(210,k+16),min(432,j+16)),fill=(74,109,96))
    v=parts[n].crop(box(parts[n]));v.thumbnail((195,401),Image.Resampling.LANCZOS)
    bg.alpha_composite(v,((211-v.width)//2,(433-v.height)//2));overview.alpha_composite(bg,(x,y))
    d.text((x+3,y+440),labels[i],font=font(18),fill=(228,249,245))
overview.convert("RGB").save(O/"acolyte_components.png")
