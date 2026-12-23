from pathlib import Path
from PIL import Image,ImageEnhance
import json,sys,importlib.util
P=Path(__file__).resolve().parent
spec=importlib.util.spec_from_file_location('lifeguard_rig',P/'bake.py')
rig=importlib.util.module_from_spec(spec);spec.loader.exec_module(rig)
outdir=Path(sys.argv[1]) if len(sys.argv)>1 else P
outdir.mkdir(parents=True,exist_ok=True)
old=Image.open(P/'eat_source.png').convert('RGBA')
rows=[('walk',16,12,True,True,False),('eat',8,10,True,True,False),('whistle',8,10,False,True,False),('walk_alt',16,12,True,False,False),('eat_alt',8,10,True,False,False),('whistle_alt',8,10,False,False,False),('walk_armless',16,12,True,True,True),('walk_alt_armless',16,12,True,False,True),('eat_armless',8,10,True,True,True),('eat_alt_armless',8,10,True,False,True),('whistle_armless',8,10,False,True,True),('whistle_alt_armless',8,10,False,False,True)]
sheet=Image.new('RGBA',(3200,180*len(rows)))
for r,(name,n,f,loop,armored,armless) in enumerate(rows):
 for i in range(n):
  mode=name.split('_')[0]
  if mode=='eat' and not armless:
   fr=old.crop((i*200,0 if armored else 180,(i+1)*200,180 if armored else 360))
   # Old hand-drawn attack feet rest at 176 rather than 174. Preserve the entire pose.
   fr=Image.frombytes('RGBA',(200,180),fr.tobytes())
   shifted=Image.new('RGBA',(200,180));shifted.alpha_composite(fr,(0,-2));fr=shifted
  else:
   fr=rig.frame(i,mode,armored,armless)
  bb=fr.getchannel('A').point(lambda a:255 if a>=64 else 0).getbbox()
  assert bb and bb[0]>0 and bb[1]>0 and bb[2]<200 and bb[3]<180,(name,i,bb)
  sheet.alpha_composite(fr,(i*200,r*180))
sheet.save(outdir/'sheet.png')
meta={'cell_w':200,'cell_h':180,'pos':[0,-29.6],'scale':[.78,.78],'animations':[dict(name=name,row=r,count=n,fps=f,loop=loop) for r,(name,n,f,loop,_,_) in enumerate(rows)]}
(outdir/'sheet.json').write_text(json.dumps(meta,indent=2)+'\n',encoding='utf-8')
print('atlas',sheet.size,'frames',sum(a['count'] for a in meta['animations']))
