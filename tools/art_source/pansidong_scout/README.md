# 盘丝斥候（`pansidong_scout`）独立古风重制美术源

替换旧版紫西装举旗僵尸换皮，采用 **Method 4C** 4× 超采样锁脚骨骼烘焙，打造独立古风轻装蜘蛛斥候造型（暗紫兜帽金蛛徽、银白蛛丝胸带、远近异形腿靴、后飘蛛网丝巾、经典 PvZ1 骨茬断臂）。

## 目录内容
- `scout_parts_source.png`：3×3 纯白底原图（PvZ1 风格锁定，参考 `pansidong_rappler` 与 `pansidong_spinner`）。
- `prepare_parts.py`：白底抠图、防误抠白洞、远侧肢体压暗与组件总览生成。
- `parts/`：9 件独立透明组件（`head`、`torso`、`near_arm`、`far_arm`、`hips`、`near_leg_boot`、`far_leg_boot`、`silk_scarf`、`near_arm_stump`）。
- `scout_components.png`：9 件组件验收总览图。
- `bake.py`：烘焙 `sheet.png` + `sheet.json`（`200×180`，`BASE=176`，`pos=[0, -29.6]`，`scale=[0.78, 0.78]`）、10 帧关节倒地 `die/`（`280×220`，`DIE_BASE=196`，中心至脚底偏移与行走完全一致为 `+86px`）及碎片贴图（`pansidong_scout_head.png`、`pansidong_scout_arm.png`）。

## 重建与部署命令
```powershell
python tools/art_source/pansidong_scout/prepare_parts.py
python tools/art_source/pansidong_scout/bake.py tmp/work_previews/pansidong_scout
```
