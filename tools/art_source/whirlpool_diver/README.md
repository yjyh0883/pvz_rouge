# 旋涡潜水僵尸（`whirlpool_diver`）· Method 4C 美术源

- 画布与布局：`cell 220×180, BASE=176, pos=[0,-29.6], scale=[0.78,0.78]`
- 动画行：walk/eat/dive_enter/dive_loop/dive_exit × intact/_armless（前后分片救生圈）
- 掉落件：`whirlpool_diver_head.png, whirlpool_diver_arm.png`
- 远侧腿均执行压暗降高光与近大远小收窄（不复制近侧补丁/污渍），破甲贴图均为手绘素材。

## 复烘焙命令
```powershell
python tools/art_source/whirlpool_diver/prepare_parts.py
python tools/art_source/whirlpool_diver/bake.py tmp/work_previews/whirlpool_diver
```
