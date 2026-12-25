# 踩高跷僵尸（garden_stilt_walker）· Method 4C 美术源

由 `stilt_walker_parts_source.png`（1024×1024 纯白底 3×3 模块化拼图，PvZ1 风格锁定）经 `prepare_parts.py` 切分，包含红抹额头、独立随动红飘带、双封肩翠绿杂耍短褂、近远平衡手臂（远侧压暗 `0.86×`）、大红灯笼裤、一体木高跷腿（远侧压暗 `0.82×`）、一体断跷绑腿布鞋（远侧压暗 `0.82×`）、断跷碎片及派生断臂残肢 `near_arm_stump.png`。

## 动画行（`cell 216×200`, `BASE = 194`, `pos = [0.0, -35.8]`, `scale = [0.78, 0.78]`）
- 踩高跷：`walk` / `walk_armless` (16f @ 12), `eat` / `eat_armless` (12f @ 10)
- 断跷常态：`walk_alt` / `walk_alt_armless` (16f @ 12), `eat_alt` / `eat_alt_armless` (12f @ 10)

## 掉落件
- `garden_stilt_walker_head.png`：`56×56` RGBA
- `garden_stilt_walker_arm.png`：`36×52` RGBA

## 复烘焙命令
```powershell
python tools/art_source/garden_stilt_walker/prepare_parts.py
python tools/art_source/garden_stilt_walker/bake.py tmp/work_previews/garden_stilt_walker
```
