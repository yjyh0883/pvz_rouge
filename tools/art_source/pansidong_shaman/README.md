# 盘丝灯巫僵尸（pansidong_shaman）· Method 4C 美术源

由 `shaman_parts_source.png`（3×3 纯白底模块化拼图）经 `prepare_parts.py` 切分，精准镂空蛛腿头冠、灯笼弯钩蛛网与布袋拉绳孔洞；`near_arm_stump.png` 仅由上臂袖口派生以避免横向拳头干扰骨头尺寸。

## 动画行（`cell 200×180`, `BASE = 176`, `pos = [0.0, -29.6]`, `scale = [0.78, 0.78]`）
- `walk` / `walk_armless`：16f @ 12 FPS（拳握弯木灯笼杖，匹配 `speed = 20 px/s`）
- `eat` / `eat_armless`：12f @ 10 FPS（前扑啃咬，留足左侧边距无裁切）

## 复烘焙命令
```powershell
py -3 tools/art_source/pansidong_shaman/prepare_parts.py
py -3 tools/art_source/pansidong_shaman/bake.py tmp/work_previews/pansidong_shaman
```
