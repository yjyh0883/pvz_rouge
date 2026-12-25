# 冰甲守卫（`frost_rime_guard`）· 维京双角号角 Boss（Method 4C）

- 造型重塑：彻底告别铁门/铁桶重装模板，重构为 **极寒双角冰甲维京号角守卫**（半透明青蓝冰晶胸甲与双角维京盔、蓬松雪白熊皮护肩披领+青铜符文扣、巨型象牙寒霜号角 `frost_horn`、左臂冰晶重拳护手）。
- 画布与布局：`双图集 cell 240×200, BASE=194, pos=[-4.0,-34.0], scale=[0.76,0.76]`
- 动画行：
  - `sheet.png` (`3840×3200`)：`walk*` (16f@12) / `eat*` (12f@10) × 8 变体
  - `action_sheet.png` (`2880×3400`)：`frost*` (10f@12，举起象牙寒霜号角吹出左向旋风霜息；破甲 `alt` 态直接口吐霜息) / `recover*` (8f@10) × 8 变体 + `die` (12f@10，经典 PvZ1 两拍：**先掉头后向前倒下** + 落地微霜烟尘)
- 4 阶头盔：`helmet_intact`（新版维京双角冰盔，内腔已镂空透出黄色双眼）→ `helmet_dmg1`（派生冰裂与青铜凹痕）→ `helmet_dmg2`（左角断折二阶重损）→ `helmet_broken`（三块碎冰飞溅）
- 掉落件：`frost_rime_guard_{head,arm,dmg1,dmg2,broken}.png`
- 远侧肢体独立建模并执行压暗降高光（`far_arm` 0.86/0.94，`far_leg_boot` 0.82/0.92）；`fur_mantle` 覆盖双肩完全封死肩孔。

## 复烘焙命令
```powershell
python tools/art_source/frost_rime_guard/prepare_parts.py
python tools/art_source/frost_rime_guard/bake.py tmp/work_previews/frost_rime_guard
```
