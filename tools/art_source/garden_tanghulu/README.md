# 冰糖葫芦僵尸（garden_tanghulu）· Method 4C 美术源

由 `tanghulu_parts_source.png`（1024×1024 纯白底 3×3 模块化拼图，PvZ1 风格锁定）经 `prepare_parts.py` 切分，包含雷锋帽僵尸头、双封肩靛蓝棉袄、近远棉袖（远侧压暗 `0.86×`）、深灰冬裤、一体棉布鞋腿（远侧压暗 `0.82×`）、满串稻草靶、空稻草靶、单根冰糖葫芦标枪及派生断臂残肢 `near_arm_stump.png`。

## 动画行（`cell 240×180`, `BASE = 176`, `pos = [0.0, -29.6]`, `scale = [0.78, 0.78]`）
- 满靶行走：`walk` / `walk_armless` (16f @ 12)
- 空靶行走：`walk_empty` / `walk_empty_armless` (16f @ 12)
- 烧靶/缴械行走：`walk_alt` / `walk_alt_armless` (16f @ 12)
- 投掷标枪：`throw` / `throw_armless` (10f @ 16, `loop = false`)
- 空靶重敲：`eat` / `eat_armless` (12f @ 10)
- 徒手啃咬：`eat_alt` / `eat_alt_armless` (12f @ 10)

## 掉落件
- `garden_tanghulu_head.png`：`56×56` RGBA
- `garden_tanghulu_arm.png`：`36×52` RGBA

## 复烘焙命令
```powershell
python tools/art_source/garden_tanghulu/prepare_parts.py
python tools/art_source/garden_tanghulu/bake.py tmp/work_previews/garden_tanghulu
```
