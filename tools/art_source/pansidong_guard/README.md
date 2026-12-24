# 盘丝蛛甲盾卫（pansidong_guard）· Method 4C 美术源

由 `guard_parts_source.png`（3×3 纯白底模块化拼图）经 `prepare_parts.py` 切分，包含头盔/裸头、重甲/背心双封肩躯干、近远缠布手臂、深色短裤、一体缠布腿鞋（远侧压暗 `0.84×`）、鸢形蛛盾及派生断臂残肢 `near_arm_stump.png`。

## 动画行（`cell 200×180`, `BASE = 176`, `pos = [0.0, -29.6]`, `scale = [0.78, 0.78]`）
- `walk` / `walk_armless`：16f @ 12 FPS（持盾行进，匹配 `speed = 19 px/s`）
- `eat` / `eat_armless`：12f @ 10 FPS（顶盾前扑 + 下颌形变）
- `walk_alt` / `walk_alt_armless`：16f @ 12 FPS（卸甲裸头）
- `eat_alt` / `eat_alt_armless`：12f @ 10 FPS（卸甲啃咬）

## 复烘焙命令
```powershell
py -3 tools/art_source/pansidong_guard/prepare_parts.py
py -3 tools/art_source/pansidong_guard/bake.py tmp/work_previews/pansidong_guard
```
