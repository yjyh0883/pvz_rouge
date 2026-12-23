from pathlib import Path
from PIL import Image,ImageDraw,ImageFont,ImageChops,ImageEnhance
import base64,hashlib,json
O=Path(__file__).resolve().parent
P=O/"parts";P.mkdir(exist_ok=True)
raw=O/"banner_generated_parts.png"
if not raw.exists():
    chunks=sorted(O.glob(".b64_*"));assert len(chunks)==30,len(chunks)
    raw.write_bytes(base64.b64decode("".join(f.read_text(encoding="ascii") for f in chunks),validate=True))
im=Image.open(raw).convert("RGBA")
print("Source",im.size,hashlib.sha256(raw.read_bytes()).hexdigest())
w,h=im.size
labels=[("head","灰紫色头"),("torso","深灰蓝破外套"),("near_arm","左臂"),("far_arm","右手握拳"),("hips","腰胯与衣摆"),("near_leg","左腿与鞋"),("far_leg","右腿与鞋"),("banner","完整魂旗"),("hem_patch","破衫布片")]
def ab(q): return q.getchannel("A").point(lambda v:255 if v>40 else 0).getbbox()
parts={}
for i,(key,label) in enumerate(labels):
    boxes=[(0,0,438,410),(438,0,875,410),(875,0,1312,410),(0,430,438,760),(438,450,875,747),(875,425,1312,760),(0,760,438,1199),(438,747,875,1199),(875,760,1312,1199)]
    assert im.size==(1312,1199)
    g=im.crop(boxes[i])
    b=ab(g);assert b and min(b[0],b[1],g.width-b[2],g.height-b[3])>=3,(key,b,g.size)
    q=g.crop((b[0]-2,b[1]-2,b[2]+2,b[3]+2))
    print(key,q.size)
    if key=="far_leg":
        a=q.getchannel("A");q=ImageEnhance.Brightness(q.convert("RGB")).enhance(.84).convert("RGBA");q.putalpha(a)
    parts[key]=q
arm=parts["near_arm"];w,h=arm.size;a=arm.getchannel("A");ycut=round(h*.43)
row=[x for x in range(w) if a.getpixel((x,ycut))>180]
cut=[(0,ycut),(int(w*.42),ycut+4),(int(w*.58),ycut-5),(int(w*.72),ycut+3),(w,ycut-2)]
m=Image.new("L",arm.size);d=ImageDraw.Draw(m);d.polygon([(0,0),(w,0),*reversed(cut)],fill=255)
s=arm.copy();s.putalpha(ImageChops.multiply(a,m))
bone=Image.new("RGBA",arm.size);d=ImageDraw.Draw(bone)
cx=round(sum(row)/len(row))
d.ellipse((cx-27,ycut-11,cx+26,ycut+9),fill=(32,28,40,255))
d.line([(cx+2,ycut-10),(cx-5,ycut+33)],fill=(35,29,28,255),width=21)
d.line([(cx+2,ycut-10),(cx-5,ycut+33)],fill=(216,194,154,255),width=14)
for x,y in [(cx-11,ycut+33),(cx,ycut+34)]:
    d.ellipse((x-9,y-9,x+9,y+9),fill=(227,211,177,255),outline=(45,35,31,255),width=2)
bone.alpha_composite(s)
drop=arm.copy();drop.putalpha(ImageChops.subtract(a,m))
parts["near_stump"]=bone
parts["arm_drop"]=drop
for k,q in parts.items(): q.save(P/(k+".png"))
labels.extend([("near_stump","断袖与外露小骨"),("arm_drop","落地左前臂")])
def font(n):
    for f in ("C:/Windows/Fonts/msyh.ttc","/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc"):
        if Path(f).exists(): return ImageFont.truetype(f,n,index=2 if f.endswith("NotoSansCJK-Regular.ttc") else 0)
    return ImageFont.load_default(size=n)
bg=Image.new("RGBA",(1470,804),(20,37,50,255))
d=ImageDraw.Draw(bg);d.text((19,13),"白骨旗手 · 组件拆分",font=font(28),fill=(235,249,248));d.text((369,21),"原普通旗手 / 非 Boss · 右手握旗，左臂受损",font=font(17),fill=(148,197,205))
for j,(k,label) in enumerate(labels):
    cx,cy=17+(j%6)*242,57+(j//6)*369
    bg.alpha_composite(Image.new("RGBA",(230,321),(55,86,79,255)),(cx,cy))
    d=ImageDraw.Draw(bg)
    for yy in range(0,321,18):
        for xx in range(0,230,18):
            if (xx//18+yy//18)%2==0: d.rectangle((cx+xx,cy+yy,cx+min(229,xx+17),cy+min(320,yy+17)),fill=(63,95,87,255))
    q=parts[k].copy()
    q=q.crop(ab(q))
    q.thumbnail((203,279),Image.Resampling.LANCZOS)
    bg.alpha_composite(q,(cx+(230-q.width)//2,cy+(321-q.height)//2))
    d.text((cx+5,cy+326),label,font=font(18),fill=(228,242,241))
bg.convert("RGB").save(O/"banner_components.png")
print("components rendered")
