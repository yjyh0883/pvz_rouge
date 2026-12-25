# 太极僵尸（garden_taiji）· Method 4C 美术源

由 `taiji_parts_source.png`（1024×1024 纯白底 3×3 模块化拼图，PvZ1 风格锁定）经 `prepare_parts.py` 切分，米白太极服全件保留完整闭合黑描边防误抠；包含丸子发髻老人头、双封肩太极唐装、近远推掌臂与云手双臂（远侧压暗 `0.88×`）、黑练功裤、一体功夫布鞋腿（远侧压暗 `0.82×`）、镂空青白太极气劲环及派生断臂残肢 `near_arm_stump.png`。

## 动画行（`cell 200×180`, `BASE = 176`, `pos = [0.0, -29.6]`, `scale = [0.78, 0.78]`）
- `walk` / `walk_armless`：16f @ 12 FPS（脚底锁定，步幅匹配 `speed = 16 px/s`）
- `eat` / `eat_armless`：12f @ 10 FPS（前扑啃咬 + 下颌 `jaw_frame` 形变）
- `taiji_guard` / `taiji_guard_armless`：12f @ 15 FPS（匹配 0.8s 起势，云手画圆 + 气劲环旋转）

## 掉落件
- `garden_taiji_head.png`：`56×56` RGBA
- `garden_taiji_arm.png`：`36×52` RGBA

## 复烘焙命令
```powershell
python tools/art_source/garden_taiji/prepare_parts.py
python tools/art_source/garden_taiji/bake.py tmp/work_previews/garden_taiji
```
