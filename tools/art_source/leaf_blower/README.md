# 鼓风吹叶僵尸（`leaf_blower`）· Method 4C 美术源

- 画布与布局：`cell 240×180, BASE=176, pos=[0,-29.6], scale=[0.78,0.78]`
- 动画行：walk/eat/walk_alt/eat_alt/detonate × intact/_armless
- 掉落件：`leaf_blower_head.png, leaf_blower_arm.png`
- 远侧腿均执行压暗降高光与近大远小收窄（不复制近侧补丁/污渍），破甲贴图均为手绘素材。

## 复烘焙命令
```powershell
python tools/art_source/leaf_blower/prepare_parts.py
python tools/art_source/leaf_blower/bake.py tmp/work_previews/leaf_blower
```
