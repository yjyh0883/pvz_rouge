from pathlib import Path
import sys
from PIL import Image,ImageDraw,ImageEnhance,ImageChops
S=Path(__file__).resolve().parent
P=S/'parts'
O=Path(sys.argv[1]) if len(sys.argv)>1 else S/'generated_fx'
O.mkdir(parents=True,exist_ok=True)
R=Image.Resampling.LANCZOS
def load(n):
 im=Image.open(P/(n+'.png')).convert('RGBA')
 return im.crop(im.getbbox())
def centered(im,size,margin=2):
 im=im.copy();im.thumbnail((size[0]-2*margin,size[1]-2*margin),R)
 out=Image.new('RGBA',size);out.alpha_composite(im,((size[0]-im.width)//2,(size[1]-im.height)//2));return out
centered(load('head'),(56,56),1).save(O/'canal_sailor_head.png')
centered(load('front_arm'),(28,52),1).save(O/'canal_sailor_arm.png')
a=load('anchor')
def damage(level):
 im=a.copy();w,h=im.size
 cuts=Image.new('RGBA',im.size); d=ImageDraw.Draw(cuts)
 def path(points,width,fill):d.line([(round(u*w),round(v*h)) for u,v in points],fill=fill,width=width,joint='curve')
 path([(.47,.38),(.52,.43),(.50,.49),(.56,.54),(.48,.59)],max(4,w//70),(41,33,28,255))
 if level==2:
  path([(.28,.76),(.33,.72),(.37,.76),(.39,.83),(.46,.85)],max(4,w//62),(36,29,24,255))
  path([(.56,.54),(.55,.61),(.60,.68)],max(4,w//65),(39,33,27,246))
 cuts.putalpha(ImageChops.multiply(cuts.getchannel('A'),im.getchannel('A')))
 im.alpha_composite(cuts)
 al=im.getchannel('A');im=ImageEnhance.Brightness(im.convert('RGB')).enhance(0.94 if level==1 else 0.85).convert('RGBA');im.putalpha(al)
 return centered(im.rotate(36,Image.Resampling.BICUBIC,expand=True),(68,82),2)
for i in (1,2):
 damage(i).save(O/f'canal_sailor_dmg{i}.png')
# Two distinct metal chunks from the same anchor, only in the broken debris texture.
w,h=a.size; piece=Image.new('RGBA',(w,h))
for verts,offset,rot in [
 ([(.33,0),(.65,0),(.64,.34),(.55,.44),(.51,.42),(.46,.46),(.33,.35)],(-.10,.07),-28),
 ([(.41,.68),(.5,.61),(.55,.64),(.57,.70),(.76,.73),(.92,.37),(1,.38),(1,1),(.45,1)],(.08,.03),12)]:
 mask=Image.new('L',a.size);ImageDraw.Draw(mask).polygon([(round(u*w),round(v*h)) for u,v in verts],fill=255)
 fragment=a.copy();fragment.putalpha(ImageChops.multiply(mask,fragment.getchannel('A'))); bb=fragment.getbbox();fragment=fragment.crop(bb).rotate(rot,Image.Resampling.BICUBIC,expand=True)
 piece.alpha_composite(fragment,(round(bb[0]+offset[0]*w),round(bb[1]+offset[1]*h)))
centered(piece.crop(piece.getbbox()),(68,82),2).save(O/'canal_sailor_broken.png')
