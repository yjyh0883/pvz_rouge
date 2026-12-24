# 盘丝纺锤僵尸（pansidong_spinner）· Method 4C 美术源

由 `spinner_parts_source.png`（3×3 纯白底模块化部件拼图，PvZ1 风格锁定）经 `prepare_parts.py` 切分，保留白丝线与眼白不打孔，仅精准镂空木质纺锤背带空隙、底端垂丝小环及松散丝束内环；远侧肢体亮度统一压暗至 `0.85×`，派生断臂残肢 `near_arm_stump.png`（破袖口 + 暗腔 + 双节骨头）。

## 动画行（`sheet.png` + `sheet.json`，`cell 200×180`，`BASE = 176`，`pos = [0.0, -29.6]`，`scale = [0.78, 0.78]`）

- `walk`：16 帧 @ 12 FPS 循环，脚底锁定，步幅匹配 `speed = 22 px/s`，背部纺锤滞后 3 帧摆动，手部携带松散丝束。
- `eat`：12 帧 @ 10 FPS 循环，躯干前扑 + 下颌 `jaw_frame` 形变（`y <= 168` 眼部/额头/头发完全静止）。
- `walk_armless`：16 帧 @ 12 FPS 循环，断臂残肢随步摆动，隐藏近手丝束。
- `eat_armless`：12 帧 @ 10 FPS 循环，断臂前扑啃咬。

## 掉落件

- `pansidong_spinner_head.png`：`56×56` RGBA
- `pansidong_spinner_arm.png`：`36×52` RGBA

## 复烘焙命令

```powershell
py -3 tools/art_source/pansidong_spinner/prepare_parts.py
py -3 tools/art_source/pansidong_spinner/bake.py tmp/work_previews/pansidong_spinner
```
