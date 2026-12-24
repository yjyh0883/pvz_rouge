from pathlib import Path
from PIL import Image, ImageDraw
import argparse, json, shutil, sys, tempfile, math
ROOT=Path(__file__).resolve().parents[1]
W,H,GROUND=408,240,204
N,FPS=10,10
L=Image.Resampling.LANCZOS
IDS=("canal_lifeguard","canal_sailor","canal_diver")

def bba(im):
    return im.getchannel("A").point(lambda a: 255 if a>=48 else 0).getbbox()

def load_rig(src,dst,id):
    # Evaluate only the existing rig definitions, never the full production atlas
    # generator. All prep writes (e.g. derived parts) occur in a disposable copy.
    shutil.copytree(src,dst)
    script=dst/("build_runtime.py" if id=="canal_sailor" else "bake.py")
    code=script.read_text(encoding="utf8")
    if id=="canal_lifeguard":
        code=code.split("\ndef save_sheet():",1)[0]
        code=code.replace("armless=False):","armless=False,include_head=True):",1)
        code=code.replace(" draw_part(can,'head',(x-16,y-32),headrot)"," if include_head: draw_part(can,'head',(x-16,y-32),headrot)",1)
    elif id=="canal_sailor":
        code=code.split("\nbase=(250,180)",1)[0]
        code=code.replace("cell=(250,180)):","cell=(250,180),include_head=True):",1)
        code=code.replace(" part(c,'head',at('head',-3*q,-1*q),-2*s+8*q)"," if include_head: part(c,'head',at('head',-3*q,-1*q),-2*s+8*q)",1)
    else:
        code=code.split("\nrows=[",1)[0]
        code=code.replace("armor,armless=False):","armor,armless=False,include_head=True):",1)
        # Leave the tank on the back but don't keep its hose attached to a fallen helmet.
        code=code.replace("pitch*.5,head_anchor,head_angle,armor)","pitch*.5,head_anchor,head_angle,armor and include_head)",1)
        code=code.replace(" paint(c,'brass_helmet' if armor else jaw,head_anchor,head_angle)"," if include_head: paint(c,'brass_helmet' if armor else jaw,head_anchor,head_angle)",1)
    assert "include_head=True" in code and "if include_head:" in code,id
    ns={"__file__":str(script),"__name__":"canal_death_rig"}
    old=sys.argv
    sys.argv=[str(script),str(dst.parent/(id+"_scratch_output"))]
    try: exec(compile(code,str(script),"exec"),ns)
    finally: sys.argv=old
    return ns

def neutral_layers(ns,id,armor):
    S=ns["S"]
    if id=="canal_lifeguard":
        w,h=200,180
        body=ns["frame"](0,"walk",armor,True,False)
        head=Image.new("RGBA",(w*S,h*S))
        ns["draw_part"](head,"head",(96,88),0)
        pivot=(112,174)
    elif id=="canal_sailor":
        w,h=250,180
        body=ns["frame"]("death",0,16,armor,True,"walk",(w,h),False)
        head=Image.new("RGBA",(w*S,h*S))
        ns["part"](head,"head",ns["orig"]["head"],0)
        pivot=(133,174)
    else:
        w,h=200,180
        body=ns["assemble"](0,"walk",armor,True,False)
        head=Image.new("RGBA",(w*S,h*S))
        ns["paint"](head,"brass_helmet" if armor else "bare_head",(100 if armor else 102,118),0)
        pivot=(106,174)
    head=head.resize((w,h),L)
    assert bba(body) and bba(head)
    offset=((W-w)//2,(H-h)//2)
    fullbody=Image.new("RGBA",(W,H));fullbody.alpha_composite(body,offset)
    fullhead=Image.new("RGBA",(W,H));fullhead.alpha_composite(head,offset)
    return fullbody,fullhead,(pivot[0]+offset[0],GROUND)

def move(im,dx,dy):
    out=Image.new("RGBA",im.size);out.alpha_composite(im,(round(dx),round(dy)));return out

def generate(ns,id,armor):
    body,head,pivot=neutral_layers(ns,id,armor)
    # Left-facing sprites: positive PIL angles are counterclockwise, top moves left.
    # Delay torso collapse for the initial head detachment / stagger.
    angles=[0,0,0,8,24,45,65,82,90,90]
    shift=[0,0,-1,-2,-3,-5,-8,-11,-14,-14]
    hx=[0,-12,-27,-45,-64,-84,-101,-119,-135,-140]
    hy=[0,-9,-13,-8,8,29,55,85,118,146]
    hrot=[0,14,28,43,60,76,90,106,122,140]
    headbox=bba(head)
    hcenter=((headbox[0]+headbox[2])/2,(headbox[1]+headbox[3])/2)
    frames=[]; checks=[]
    for i in range(N):
        b=body.rotate(angles[i],resample=Image.Resampling.BICUBIC,center=pivot,expand=False)
        bb=bba(b); b=move(b,shift[i],GROUND-bb[3])
        h=head.rotate(hrot[i],resample=Image.Resampling.BICUBIC,center=hcenter,expand=False)
        hbb=bba(h)
        dx=max(hx[i],4-hbb[0])
        dy=min(hy[i],GROUND-hbb[3])
        h=move(h,dx,dy)
        fr=b.copy();fr.alpha_composite(h)
        bb=bba(fr);bodybb=bba(b);headbb=bba(h)
        assert bb and bb[0]>=2 and bb[1]>=2 and bb[2]<W-1 and bb[3]<=GROUND+1,(id,armor,i,bb)
        assert abs(bodybb[3]-GROUND)<=1,(id,armor,i,bodybb)
        checks.append(dict(frame=i,body_bbox=list(bodybb),head_bbox=list(headbb),angle=angles[i],head_dx=dx))
        frames.append(fr)
    assert checks[9]["body_bbox"][0] < checks[0]["body_bbox"][0]-35,(id,armor,checks)
    assert checks[9]["head_bbox"][2] < checks[0]["head_bbox"][2]-25
    return frames,checks

def main():
    ap=argparse.ArgumentParser()
    ap.add_argument("--out",type=Path,required=True)
    args=ap.parse_args()
    out=args.out.resolve();out.mkdir(parents=True,exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="canal_death_rig_") as td:
        for id in IDS:
            ns=load_rig(ROOT/"tools/art_source"/id,Path(td)/id,id)
            atlas=Image.new("RGBA",(W*N,H*2));report={}
            for row,armor in enumerate([True,False]):
                fs,metrics=generate(ns,id,armor)
                for i,fr in enumerate(fs):atlas.alpha_composite(fr,(i*W,row*H))
                report["equipped" if armor else "broken"]=metrics
            d=out/id;d.mkdir(exist_ok=True)
            atlas.save(d/"forward_death.png",optimize=True)
            meta=dict(cell_w=W,cell_h=H,count=N,fps=FPS,pos=[0,-29.6],scale=[.78,.78],states=["death_forward","death_forward_alt"])
            (d/"forward_death_meta.json").write_text(json.dumps(meta,indent=2)+"\n",encoding="utf-8")
            (d/"forward_death_qa.json").write_text(json.dumps(report,indent=2)+"\n",encoding="utf8")
            # Contact sheet: visible ground line, gear states and key frames.
            pv=Image.new("RGBA",(W*6,H*2),(112,160,100,255)); draw=ImageDraw.Draw(pv)
            for row in range(2):
                for col,i in enumerate([0,1,2,4,6,9]):
                    pv.alpha_composite(atlas.crop((i*W,row*H,(i+1)*W,(row+1)*H)),(col*W,row*H))
                    draw.line((col*W,row*H+GROUND,(col+1)*W-1,row*H+GROUND),fill=(65,110,60,255),width=1)
            pv.convert("RGB").save(d/"contact.jpg",quality=92)
            print(id,atlas.size,"20 frames, armor variants and leftward fall verified",flush=True)

if __name__=="__main__":main()

