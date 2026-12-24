# 盘丝蛛腿小鬼（pansidong_spiderling）· Method 4C 美术源

由 `spiderling_parts_source.png`（3×3 纯白底模块化拼图）经 `prepare_parts.py` 切分，修复旧图左眼彩虹色块闪烁与裁切破损的掉落臂；包含干净淡黄双眼头、封肩短衫、真左手臂（露手背指节）、压暗 `0.84×` 远侧肢体、光脚小鬼腿及两组 3 爪蛛腿，并派生断臂残肢 `near_arm_stump.png`。

## 动画行（`cell 200×140`, `BASE = 136`, `pos = [0.0, -14.0]`, `scale = [0.78, 0.78]`）
- `walk` / `walk_armless`：16f @ 14 FPS 循环（高频摆动 6 根背部蛛腿，脚底锁死 `BASE=136`）
- `eat` / `eat_armless`：12f @ 12 FPS 循环（前扑啃咬 + 下颌形变，眼部/额头静止）

## 掉落件
- `pansidong_spiderling_head.png`：`48×48` RGBA
- `pansidong_spiderling_arm.png`：`32×44` RGBA

## 复烘焙命令
```powershell
py -3 tools/art_source/pansidong_spiderling/prepare_parts.py
py -3 tools/art_source/pansidong_spiderling/bake.py tmp/work_previews/pansidong_spiderling
```
