# 避雷伞僵尸（`lightning_rod`）· Method 4C 美术源

- 画布与布局：`cell 220×220, BASE=212, pos=[0,-42.1], scale=[0.78,0.78]`
- 动画行：walk/eat（原/dmg1/dmg2/alt）+ absorb × intact/_armless（三层拳指握柄、净空直立伞、方案A断远臂保留持伞、避雷针尖放电、无伞自然摆臂）
- 掉落件：`lightning_rod_{head,arm,dmg1,dmg2,broken}.png`
- 远侧腿均执行压暗降高光与近大远小收窄（不复制近侧补丁/污渍），破甲贴图均为手绘素材。

## 复烘焙命令
```powershell
python tools/art_source/lightning_rod/prepare_parts.py
python tools/art_source/lightning_rod/bake.py tmp/work_previews/lightning_rod
```
