# 造雾喷洒僵尸（`fog_sprayer`）· Method 4C 美术源

- 画布与布局：`cell 240×180, BASE=176, pos=[-8,-29.6], scale=[0.78,0.78]`
- 动画行：walk/eat × intact/_armless（带轮雾车与雾团）
- 掉落件：`fog_sprayer_head.png, fog_sprayer_arm.png`
- 远侧腿均执行压暗降高光与近大远小收窄（不复制近侧补丁/污渍），破甲贴图均为手绘素材。

## 复烘焙命令
```powershell
python tools/art_source/fog_sprayer/prepare_parts.py
python tools/art_source/fog_sprayer/bake.py tmp/work_previews/fog_sprayer
```
