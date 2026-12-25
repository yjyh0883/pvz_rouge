# 涂鸦刷漆僵尸（`paint_vandal`）· Method 4C 美术源

- 画布与布局：`cell 240×180, BASE=176, pos=[0,-29.6], scale=[0.78,0.78]`
- 动画行：walk/eat/paint × intact/_armless（低姿刷地漆斑）
- 掉落件：`paint_vandal_head.png, paint_vandal_arm.png`
- 远侧腿均执行压暗降高光与近大远小收窄（不复制近侧补丁/污渍），破甲贴图均为手绘素材。

## 复烘焙命令
```powershell
python tools/art_source/paint_vandal/prepare_parts.py
python tools/art_source/paint_vandal/bake.py tmp/work_previews/paint_vandal
```
