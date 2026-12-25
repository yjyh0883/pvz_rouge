# 吐火杂耍僵尸（garden_fire_breather）· Method 4C 美术源

由 `fire_breather_parts_source.png`（1024×1024 纯白底 3×3 模块化拼图，PvZ1 风格锁定）经 `prepare_parts.py` 切分，包含僵尸整头、双封肩红金马甲躯干、近远裸臂（远侧压暗 `0.86×`）、深灰武术裤胯、一体布鞋腿（远侧压暗 `0.82×`）、木火把、腰挂油葫芦、喷火火锥及派生断臂残肢 `near_arm_stump.png`。

## 动画行（`cell 240×180`, `BASE = 176`, `pos = [0.0, -29.6]`, `scale = [0.78, 0.78]`）
- `walk` / `walk_armless`：16f @ 12 FPS（脚底锁定，步幅匹配 `speed = 21 px/s`）
- `eat` / `eat_armless`：12f @ 10 FPS（前扑啃咬 + 下颌 `jaw_frame` 形变，眼部以上冻结）
- `fire_breath` / `fire_breath_armless`：12f @ 12 FPS（`loop = false`，仰头蓄气 → 喷射火锥 → 收势）
- `oil_panic` / `oil_panic_armless`：8f @ 12 FPS（油葫芦燃火慌乱踏步）

## 掉落件
- `garden_fire_breather_head.png`：`56×56` RGBA
- `garden_fire_breather_arm.png`：`36×52` RGBA

## 复烘焙命令
```powershell
python tools/art_source/garden_fire_breather/prepare_parts.py
python tools/art_source/garden_fire_breather/bake.py tmp/work_previews/garden_fire_breather
```
