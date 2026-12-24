# 盘丝背卵僵尸（pansidong_cocoon）· Method 4C 美术源

由 `cocoon_parts_source.png`（3×3 纯白底模块化拼图）经 `prepare_parts.py` 切分，远侧肢体压暗（`far_arm 0.85×`, `far_leg_boot 0.84×`），卵囊含 5 只蛛影与独立绳带、垂丝。

## 动画行（`cell 200×188`, `BASE = 184`, `pos = [0.0, -32.7]`, `scale = [0.78, 0.78]`）
- `walk` / `walk_armless`：16f @ 12 FPS（背卵前倾 10°，卵囊滞后 3 帧，匹配 `speed = 18 px/s`）
- `eat` / `eat_armless`：12f @ 10 FPS（背卵啃咬）
- `walk_alt` / `walk_alt_armless`：16f @ 12 FPS（破茧卸囊）
- `eat_alt` / `eat_alt_armless`：12f @ 10 FPS（破茧啃咬）

## 复烘焙命令
```powershell
py -3 tools/art_source/pansidong_cocoon/prepare_parts.py
py -3 tools/art_source/pansidong_cocoon/bake.py tmp/work_previews/pansidong_cocoon
```
