from PIL import Image, ImageEnhance, ImageDraw, ImageFilter
from pathlib import Path
import math, json, sys
BASE = Path(__file__).resolve().parent
SRC = BASE / "parts"
OUT = Path(sys.argv[1])
OUT.mkdir(parents=True, exist_ok=True)
parts = {p.stem: Image.open(p).convert("RGBA") for p in SRC.glob("*.png")}
W,H = 270,200
def spin_face(im, box, angle):
    # Rotate just the visible bearing/hub in normalized elliptical coordinates.
    # Never rotate the 3/4 cylinder as a flat disc or move tyre contact patches.
    x0,y0,x1,y1=box; w=x1-x0; h=y1-y0
    patch=im.crop(box).resize((h,h),Image.Resampling.LANCZOS).rotate(angle,Image.Resampling.BICUBIC).resize((w,h),Image.Resampling.LANCZOS)
    mask=Image.new("L",(w,h)); ImageDraw.Draw(mask).ellipse((2,2,w-3,h-3),fill=255)
    mask=mask.filter(ImageFilter.GaussianBlur(1))
    out=im.copy();out.paste(patch,(x0,y0),mask);return out
def render(mode, i, n):
    c = Image.new("RGBA",(1000,740))
    t = i/max(1,n-1); phase=2*math.pi*i/n
    broken = mode in ("damaged2","eat_broken","recover_broken","wheel_break","die")
    breaking = mode=="wheel_break"
    if breaking: broken=i>=2
    dead=mode in ("die","die_intact")
    damaged=mode=="damaged1"
    bob = round(4*math.sin(phase)) if mode in ("walk","damaged1","damaged2") else 0
    wind = (math.sin(math.pi*min(1,t/0.75)) if mode=="roll" else (1-t if mode=="recover" else 0))
    if mode in ("eat","eat_broken"): wind=0.45+0.25*math.sin(phase)
    shake = (1-t)*math.sin(i*2)*8 if breaking else 0
    down=round(bob + 4*wind + 9*shake/8)
    def pl(name,x,y,w,h=None,a=0,bright=1):
        im=parts[name]; h=h or round(im.height*w/im.width)
        if mode in ("walk","damaged1","damaged2","roll"):
            if name=="drum": im=spin_face(im,(269,134,343,231),-60*i/n)
            elif name in ("rear_near","rear_far"): im=spin_face(im,(83,52,152,150),-180*i/n)
        im=im.resize((w,h),Image.Resampling.LANCZOS)
        if bright!=1: im=ImageEnhance.Brightness(im).enhance(bright)
        if a:
            im=im.rotate(a,Image.Resampling.BICUBIC,expand=True)
            x-=(im.width-w)/2;y-=(im.height-h)/2
        if name.startswith("shard"): y=min(y,700-im.height)
        c.alpha_composite(im,(round(x),round(y)))
    # Chassis and driver move as a linked suspension rig, tyres stay on the ground.
    pl("rear_far",755,523,163,177)
    pl("engine",748,234+down,180,250,bright=0.85 if dead else 1)
    pl("chassis",335,345+down,526,326,bright=0.86 if dead else 1)
    lean=wind*7
    if dead: lean=22*t
    pl("driver_body",455-lean*1.6,271+down+18*t*dead,272,157,lean)
    pl("rear_near",607,507,177,193)
    pl("driver_head",474-lean*2.2+shake,135+down+48*t*dead+12*wind,209,171,lean+(4*math.sin(phase) if mode.startswith("walk") else 0))
    if not broken:
        pl("drum",35,275,509,425,bright=0.87 if damaged else (0.83 if dead else 1))
        pl("arm",392,429+down,218,138)
    else:
        pl("rear_far",300,617,76,83)
        pl("broken_hub",314,469+down,298,211,bright=0.84 if dead else 1)
    if breaking and i>=2:
        k=(i-2)/max(1,n-3)
        for j,(nm,x,y,w,angle) in enumerate([("shard_a",220,474,150,-18),("shard_b",270,395,96,22),("shard_c",180,320,75,-15)]):
            pl(nm,x-140*k,y-95*math.sin(k*math.pi)+165*k*k,w,a=angle-80*k)
    # Fixed common ground anchor; preserve actual art alpha and avoid cropping.
    return c.resize((W,H),Image.Resampling.LANCZOS)
groups1=[("walk",16,12,True),("damaged1",16,12,True),("damaged2",16,9.6,True),("eat",8,8,True),("eat_broken",8,8,True)]
groups2=[("roll",12,10,False),("recover",8,10,False),("wheel_break",8,13.333,False),("recover_broken",6,10,False),("die",12,12,False),("die_intact",12,12,False)]
meta={"zombie_id":"frost_ice_roller","cell_w":W,"cell_h":H,"pos":[20,-26.2],"scale":[0.76,0.76],"animations":[]}
for file,groups in [("sheet.png",groups1),("action_sheet.png",groups2)]:
    cols=8; rows=sum(math.ceil(n/cols) for _,n,_,_ in groups)
    sheet=Image.new("RGBA",(cols*W,rows*H)); row=0
    for mode,n,fps,loop in groups:
        m={"name":mode,"row":row,"columns":cols,"count":n,"fps":fps,"loop":loop}
        if file!="sheet.png": m["sheet"]=file
        meta["animations"].append(m)
        for i in range(n):
            f=render(mode,i,n)
            bounds=f.getchannel("A").point(lambda a:255 if a>32 else 0).getbbox()
            assert bounds and bounds[0]>0 and bounds[1]>0 and bounds[2]<W and bounds[3]<H, (mode,i,bounds)
            assert abs(bounds[3]-190)<=2,(mode,i,bounds)
            sheet.alpha_composite(f,((i%cols)*W,(row+i//cols)*H))
        row+=math.ceil(n/cols)
    assert max(sheet.size)<=4096
    sheet.save(OUT/file)
(OUT/"sheet.json").write_text(json.dumps(meta,indent=2),encoding="utf-8",newline="\n")
print("Baked",sum(x["count"] for x in meta["animations"]),"frames, common ground anchored at y=190")
