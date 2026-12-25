# 镜盾魔术僵尸（`mirror_magician`）· Method 4C 美术源

- 画布与布局：`cell 220×180, BASE=176, pos=[0,-29.6], scale=[0.78,0.78]`
- 动画行：walk/eat（原/dmg1/dmg2/alt）+ reflect × intact/_armless（独立手绘无补丁远侧腿 + 1×3 手绘碎镜条）
- 掉落件：`mirror_magician_{head,arm,dmg1,dmg2,broken}.png`
- 远侧腿均执行压暗降高光与近大远小收窄（不复制近侧补丁/污渍），破甲贴图均为手绘素材。

## 复烘焙命令
```powershell
python tools/art_source/mirror_magician/prepare_parts.py
python tools/art_source/mirror_magician/bake.py tmp/work_previews/mirror_magician
```
