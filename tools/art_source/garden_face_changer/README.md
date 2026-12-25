# 川剧变脸僵尸（garden_face_changer）· Method 4C 美术源

由 `face_changer_parts_source.png`（1024×1024 纯白底 3×3 模块化拼图，PvZ1 风格锁定）经 `prepare_parts.py` 切分，包含红/白/黑三张等比例川剧脸谱整头（白脸采用冷浅灰描边防误抠）、带木质脸谱箱的双封肩戏服躯干、金边裙甲、近远戏袖（远侧压暗 `0.86×`）、一体白底戏靴腿（远侧压暗 `0.82×`）、红金折扇及派生断臂残肢 `near_arm_stump.png`。

## 动画行（`cell 200×180`, `BASE = 176`, `pos = [0.0, -29.6]`, `scale = [0.78, 0.78]`）
- 红脸默认：`walk` / `walk_armless` (16f @ 12), `eat` / `eat_armless` (12f @ 10)
- 白脸扇挡：`walk_white` / `walk_white_armless` (16f @ 12), `eat_white` / `eat_white_armless` (12f @ 10)
- 黑脸铁骨：`walk_black` / `walk_black_armless` (16f @ 12), `eat_black` / `eat_black_armless` (12f @ 10)
- 变脸甩扇：`face_swap` / `face_swap_armless` (8f @ 20, `loop = false`)

## 掉落件
- `garden_face_changer_head.png`：`56×56` RGBA
- `garden_face_changer_arm.png`：`36×52` RGBA

## 复烘焙命令
```powershell
python tools/art_source/garden_face_changer/prepare_parts.py
python tools/art_source/garden_face_changer/bake.py tmp/work_previews/garden_face_changer
```
