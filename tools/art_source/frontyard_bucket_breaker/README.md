# 铁桶破阵手（`frontyard_bucket_breaker`）· 防盗门重装 Boss · Method 4C 美术源

- 画布与布局：`双图集 cell 240×200, BASE=194, pos=[-4.0,-34.0], scale=[0.76,0.76]`
- 部件构成：12 件标准骨骼分件（`frontyard_bucket_breaker_parts_source.png`，`1152×864` 4×3）——含右手重型破阵防盗门盾（`breach_door`）、超大工程护肩（`pauldron_near`）、完好/二阶破损双层铆钉重桶盔、远近区分双腿靴与断臂骨桩；`prepare_parts.py` 自动从新版重桶盔派生同尺寸一阶裂凹（`helmet_dmg1`）与碎裂飞溅碎片（`helmet_broken`），并绘制左手战术防暴警棍（`riot_baton`）。
- 动画行：`sheet.png`: walk(16f@12) / eat(12f@10) × 8 变体；`action_sheet.png`: slam(10f@10 防盗门重砸) / recover(8f@10) × 8 变体 + die(12f@10 先掉头后前扑倒地)。
- 掉落件：`frontyard_bucket_breaker_{head,arm,dmg1,dmg2,broken}.png`

## 复烘焙命令
```powershell
python tools/art_source/frontyard_bucket_breaker/prepare_parts.py
python tools/art_source/frontyard_bucket_breaker/bake.py tmp/work_previews/frontyard_bucket_breaker
```
