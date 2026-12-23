# 僵尸动画与骨骼方案选型对比文档

> 创建日期：2026-12-23
> 验证样本：运河拖网渔夫僵尸（`canal_netter`，覆盖 `walk` / `eat` / `net_cast` / `net_smash` 四套动作）
> **当前定稿标准：方案 4C（8 部件腿靴一体 + 手绘大透视技能 + 离线烘焙，详见第 7 节）**

---

## 1. 背景与问题复盘

在重制 `canal_netter` 动画的早期探索中，先后验证了两种细分骨骼绑定方案：

1. **16 部件 `Skeleton2D` + `Polygon2D` 软蒙皮网格**：
   - 虽然能弯曲雨衣与渔网袋，但顶点/UV/三角剖分/骨骼权重完全手工维护，调试成本极高；
   - `jaw`（下巴）置于 `head_base` 后方时，容易出现嘴张过大、下巴缺失及黄色雨衣从嘴缝透底；
   - `front_arm_upper` 圆头肩帽易形成“贴上去的黄香肠”接缝，腿部曲膝偶见折痕。
2. **18 部件 `Skeleton2D` + `Bone2D` + `RemoteTransform2D` + `Sprite2D` 刚体层级**：
   - 借鉴原版 PvZ1 将脖子（`neck`）独立置于领后、`head_upper` 自带深暗红口腔底、`jaw` 叠于前方，并把雨靴拆为前后两层真穿靴（`boot_back` → `leg_lower` → `boot_front`），虽然视觉上修复了嘴型和穿靴问题，但**拆件多达 18 张、骨骼节点与 `RemoteTransform2D` 耦合繁琐**，每一只新僵尸都要逐像素量取 18 个枢轴并维护大量轨道，不利于运河/DLC 僵尸量产与 Android 端长期维护。

因此，本文结合原版 PvZ1、`PVZ-Godot-Dream-main` 源码与 Godot 4 生态主流实践，系统对比 5 种方案，并用同一只 `canal_netter` 实机渲染对比 **方案 1 / 方案 2 / 方案 3** 的真实效果。

---

## 2. 原版 PvZ1 与 `PVZ-Godot-Dream-main` 实现拆解

对仓库内参考目录 `tmp/素材合集/PVZ-Godot-Dream-main` 的全场景扫描结果如下：

- **`Skeleton2D` / `Bone2D` / `Polygon2D` / `RemoteTransform2D` 使用次数均为 `0`**。
- 原版 PvZ1（PopCap `.reanim.compiled`）本质是 **Flash 逐帧导出的仿射变换关键帧表**：每个部件逐帧记录 `(x, y, kx, ky, sx, sy, f, a, img)`，`PVZ-Godot-Dream-main` 使用 `addons/R2Ga_PVZ` 工具将其展开为 Godot 扁平 `Sprite2D` + `AnimationPlayer` `.tres` 轨道（单条走路动画约 47 个采样帧、上千行轨道数据）。
- **可以借鉴的 3 个工程精华**：
  1. **纯 `Sprite2D` + `AnimationPlayer`**，不依赖重型蒙皮网格；
  2. **利用 `rotation + scale + skew` 表达弹性、呼吸与拖曳感**，避免刚体木偶味；
  3. **外包空 `Node2D` 插槽节点**（如 `FrontArmSlot`）让业务代码单独控制半血掉臂/掉头显隐，不与 `AnimationPlayer` 的 `visible` 轨道冲突。
- **不适合直接照搬之处**：
  - 原版拥有 Flash `.reanim` 源文件可自动化导出 47 帧扁平散件坐标；而本项目的原创僵尸没有 `.reanim`，若靠人工或脚本为 20 个互不嵌套的散件手 K 几十帧坐标，维护与调优成本远高于父子层级结构。

---

## 3. Godot 4 五种主流 2D 动画/骨骼方案横向对比

| 方案 | 节点/工具结构 | 复杂度与易错度 | 画面与透视表现 | 与 `pvz_rouge` 契合度 |
|---|---|---|---|---|
| **方案 1：极简 7~8 部件纯 `Node2D`/`Sprite2D` 层级 Cutout** | `CanvasGroup` + 纯父子 `Node2D`/`Sprite2D` + `AnimationPlayer`（**零 `Skeleton2D`/`Bone2D`/`RemoteTransform2D`/`Polygon2D`**）。整头 2 态换图（`head_idle`/`head_bite`）、腿靴合一、整臂、大道具独立。 | **极低（最不易出问题）**<br>部件砍半，彻底消除嘴缝透底与脱靴穿帮；Godot 编辑器打开 `.tscn` 即可拖拽调关键帧。 | **稳健自然**<br>经典 Flash /《饥荒》Cutout 手感，靠 `scale/skew` 做呼吸与砸地挤压；天然支持真掉臂与换表情。 | **★★★★★ 强推**（如需 Godot 实时部件驱动） |
| **方案 2：多帧手绘序列帧精灵表（`sheet.png + sheet.json`）** | 项目现有 `AnimatedSprite2D` 管线。通过 `image-generator` 或外部美术产出横向多帧条，切图对齐后烘焙为精灵表。 | **运行时零风险**<br>0 骨骼代码改造、0 关节穿帮、0 平台兼容风险；仅需注意全条统一缩放基准防止角色忽大忽小。 | **透视与张力最强**<br>可自由表现大幅度挥臂、甩网、转身、水花、透视压缩等 2D 纸片难表现的动作。 | **★★★★★ 强推**（最省心且全项目统一） |
| **方案 3：18 部件细分 `Skeleton2D + Bone2D`（刚体 `RemoteTransform2D` / `Polygon2D` 软蒙皮）** | `CanvasGroup` + `Skeleton2D` + 18 个 `Bone2D` + `RemoteTransform2D`（或 `Polygon2D` 顶点权重网格）+ `AnimationPlayer`。 | **高（易出错、难量产）**<br>拆件过细、关节耦合强（嘴/颈/膝/前后靴口都要像素级对齐）；Godot 4 原生 `Polygon2D` 缺乏顺手权重刷。 | **关节细分度高**<br>单独转手肘、曲膝、张下巴与软变形表现好，但调校耗时长。 | **★★☆☆☆**（仅建议用于极少数特型 Boss） |
| **方案 4：Spine2D（商业软件）+ Godot 4 官方 GDExtension** | 专业软件内刷权重、配 IK / Path / 物理约束，导出后通过官方 C++ GDExtension 在 Godot 4 运行。 | **制作体验最佳，但工程门槛高**<br>需付费授权（专业版含网格与 IK/物理），且需维护第三方 GDExtension 与 Android 15 `.so` 编译。 | **商业天花板级**<br>丝滑网格变形与布料/绳索物理随动。 | **★★☆☆☆**（当前独立项目偏重） |
| **方案 5：DragonBones** | 免费旧版骨骼编辑器 + 社区 Godot 4 插件。 | **高风险**<br>上游已基本停更，Godot 4 社区插件易随引擎小版本升级损坏。 | 中等 | **★☆☆☆☆ 不推荐** |

---

## 4. 与 `pvz_rouge` 现有系统的兼容性清单

依据仓库 [AGENTS.md](file:///e:/workspace/pvz_rouge/AGENTS.md) 与现有核心模块：

1. **多源染色与受击闪白（`TintCompositor`）**：
   - 方案 1 / 方案 3 必须使用 `CanvasGroup` 包裹所有子部件，统一挂载 `modulate`（或 `self_modulate`），避免关节重叠区域出现双倍半透明或闪白叠亮；方案 2 直接作用于 `AnimatedSprite2D`，天然零缝隙。
2. **水下潜入与出土裁切（`BodyShaderHelper`）**：
   - `body_clip.gdshader` 作用于 `CanvasGroup.material`（方案 1/3）或 `AnimatedSprite2D.material`（方案 2），需保留 `COLOR` / `v_modulate` 乘法链路。
3. **冰冻/黄油暂停与倍速（`FactorComposer` / `ZombieCCVisuals`）**：
   - 方案 1/3 通过 `AnimationPlayer.speed_scale = 0.0` 暂停、联动 `speed_factors`；方案 2 通过既有 `AnimatedSprite2D.speed_scale`。
4. **半血掉臂与死亡特效（`ZombieDeathFX`）**：
   - 方案 1 使用外包空节点 `FrontArmSlot.visible = false` 实现真掉臂（借鉴 `PVZ-Godot-Dream-main` 约定）；方案 2 使用 `_armless` 动画或布片碎屑回退。
5. **图鉴肖像与无头 QA**：
   - 即使选用方案 1/3，也建议保留一张静态立绘/预览图供图鉴与选卡使用，并确保 `scripts/**/*.gd` 遵守 **≤ 300 行** 上限与无头回归脚本 `qa_check.ps1` 通过。

---

## 5. 实机同角色对比结果（`canal_netter`）

> 以下对比均在相同画幅（`460×400`）、相同草地背景（`RGB(74, 133, 56)`）、相同黄色地面基准线（`y = 342`）与近似等高比例下完成，预览文件位于本会话 `scratch/compare_methods/`，未改动任何游戏正式资产。

| 实测维度 | 方案 1：极简 8 部件纯 `Sprite2D` Cutout | 方案 2：多帧手绘序列帧精灵表 | 方案 3：18 部件细分 `Skeleton2D` |
|---|---|---|---|
| **核心节点类型** | `CanvasGroup` + `Node2D` + `Sprite2D` + `AnimationPlayer` | `AnimatedSprite2D`（`sheet.png` + `sheet.json`） | `CanvasGroup` + `Skeleton2D` + `Bone2D` + `RemoteTransform2D` + `Sprite2D` |
| **独立部件/资源数** | 10 张 PNG（8 核心件 + `head_bite` 换图 + `cast_rope`） | 1 张图集 PNG + 1 份 `sheet.json`（每动作 8~12 帧） | 18 张独立 PNG（含前后靴口分层与两段腿） |
| **动画节点 / 骨骼数** | 14 个普通 `Node2D`/`Sprite2D`（**0 骨骼节点**） | 1 个 `AnimatedSprite2D` | 19 个 `Bone2D` + 19 个 `RemoteTransform2D` + 19 个 `Sprite2D` |
| **动画轨道数（4 套）** | **62 条**（比方案 3 减少约 41%） | **0 条**（纯帧序列播放） | **106 条**（大量下巴/膝/脚踝反补轨道） |
| **原型脚本行数** | 386 行（含 Preview 截帧逻辑） | 现有管线直接切片烘焙（零新增节点代码） | 494 行（含 Preview 截帧逻辑） |
| **嘴部 & 穿靴稳定性** | **极高**（整头换图 + 腿靴合一，零穿帮） | **极高**（无拆件接缝，仅需注意封闭白孔清理） | 中（需拆 `neck`/`head_upper`/`jaw` + 前后靴口分层并对齐枢轴） |
| **透视 & 动作张力** | 中~良好（受 2D 纸片限制，挥网转身略平） | **最强**（侧身蓄力、瞄准、高抛、砸地水花全到位） | 中~良好（多出屈膝与下巴细微过渡，但仍受 2D 纸片限制） |
| **后续量产维护成本** | **低**（一套 `.tscn` 模板直接复用，编辑器可直拖调帧） | **极低**（与项目现有 `canal_diver`/`sailor`/杂技僵尸管线完全统一） | **高**（每只怪都要重调 18+ 枢轴与上百条轨道） |

### 实测观察与选型建议

基于 `canal_netter` 四套动作同屏对比结果（预览位于会话 `scratch/compare_methods/canal_netter_3methods_compare.png` 与 4 组 `compare_*.gif`）：

1. **`walk` / `eat`（循环动作）**：方案 1 与方案 3 肉眼差距极小（方案 3 仅多了微弱屈膝与脚踝反补），方案 1 以约一半的部件数和更少的 41% 轨道数达到几乎相同的实时动态效果；而方案 2 的手绘 `eat`（后仰绷绳 → 前扑啃咬）张力明显强于两套纸片方案。
2. **`net_cast` / `net_smash`（大透视技能动作）**：**方案 2（多帧手绘序列帧）呈现断层式优势**——侧身拧腰蓄力、指瞄越盾、高抛湿网、砸地溅水花均无法通过 2D 刚体旋转自然表达；方案 1 在 `net_smash f4` 过顶过渡略显僵硬，方案 3 略顺但仍不及手绘帧生动。
3. **最终推荐**：
   - **追求最好画面张力、零维护负担、全项目统一**：优先选 **方案 2（多帧手绘序列帧精灵表 `sheet.png + sheet.json`）**——而且 `canal_netter` 的 `eat` / `net_cast` / `net_smash` 三条 8 帧手绘原图已经就绪，只需清净白孔并统一缩放对齐即可入库。
   - **如果必须保留「实时换装 / 真·半血掉臂 / 程序化部件微调」**：优先选 **方案 1（极简 8 部件纯 `Node2D`/`Sprite2D` Cutout）**，彻底弃用方案 3 的 18 部件 `Skeleton2D` 与 `Polygon2D` 蒙皮。
   - **混用策略（性价比最高）**：常规战斗僵尸统一走 **方案 2**，仅未来需要实时物理/多部位换装的核心 Boss 或特殊角色考虑 **方案 1**。

### 选型落地与 `walk` 流畅度修复记录（2026-12-23）

- **结论确认**：用户确认采用 **方案 2（多帧手绘序列帧精灵表 `sheet.png + sheet.json`）** 作为 `canal_netter` 的正式重制方案。
- **旧版 `walk` 不流畅根因**：原 `assets/zombies/canal_netter/sheet.png` 第 0 行 12 帧实为 4 帧小幅度微摆重复 3 次，且早期对比脚本按 `[0,1,3,4,6,7,9,10]` 不均匀抽帧并受渔网袋质心偏移影响。
- **重制结果（待用户最终确认实装）**：
  - 使用 `image-generator` 重新生成 8×1 流畅手绘 `walk` 序列（`netter_walk_8f_v3_1797992312108.jpg`），保留已获认可的 `eat` / `net_cast` / `net_smash` 三条 8 帧手绘条；
  - 统一锚点策略：`walk` 以黄色雨衣躯干质心居中（消除抬脚帧 `f3`/`f7` 横向抖动，最大偏移 ≤ 0.6px），`eat` / `net_cast` / `net_smash` 以深蓝雨靴质心锚定（保证发力与挥砸时双脚稳固踩地），并将四行 `f0` 站立躯干对齐至同一水平基准；
  - 预览图集规格调整为 **`1920×864`**（`cell=240×216`, `foot_y=210`, 站立高 `134px`，与同批运河僵尸一致且为 `net_smash f2~f4` 过顶动作留足安全余量，32 帧全量 `clamped=0`）。

---

## 6. 方案四（混合离线烘焙管线）深度工程评估与落地修正

> 评估日期：2026-12-23
> 评估对象：手绘关键帧（`eat` / `net_cast` / `net_smash`）+ 局部部件驱动（`walk` / `walk_armless`）+ 离线烘焙序列帧（`sheet.png + sheet.json`）

### 6.1 总体评估结论

- **定性**：**大方向高度可行，推荐采纳并升级为「修正版方案 4B」**。
- 该思路用纯 `Node2D`/`Sprite2D` 局部部件驱动精准解决 AI 单条手绘走路「步态重复、前后腿难交替、重心与步幅失配」的根本痛点，同时完整保留手绘关键帧在 `eat` / `net_cast` / `net_smash` 大透视动作上的张力；最终离线烘焙为标准 `sheet.png + sheet.json` 复用现有 `AnimatedSprite2D` 运行时，兼顾画面上限、工程稳定性与移动端性能。
- **但原提案中有 6 项细节与 `pvz_rouge` 现有代码、Android 图集约束及实测素材存在直接冲突或过度设计**，必须在实施前按 6.3 节修正。

### 6.2 经代码与素材验证完全成立的判断

1. **AI 走路重复步态诊断准确**：结合 [motion_review_walk.png](file:///e:/workspace/pvz_rouge/tmp/motion_review_walk.png)、旧版 [sheet.png](file:///e:/workspace/pvz_rouge/assets/zombies/canal_netter/sheet.png)（12 帧实为 4 帧循环 3 次）以及新版 `netter_walk_8f_v3`（`f0≈f4 / f1≈f5 / f2≈f6 / f3≈f7`，前后腿遮挡区分较弱），仅靠单条 AI 手绘横图、调整 FPS 或重新对齐脚底，确实难以稳定做出真双步交替的走路观感。
2. **手绘攻击动作优势准确**：在 `eat`、`net_cast`、`net_smash` 中，手绘帧的躯干扭转、手臂透视缩短、举网伸展、砸地水花与面部表情均明显优于纯 2D 纸片方案。
3. **离线烘焙混合架构与项目 100% 契合**：
   - [zombie_visual_assets.gd](file:///e:/workspace/pvz_rouge/scripts/zombies/zombie_visual_assets.gd) 的 `_load_sheet_frames()` 原生支持每行独立的 `count` / `fps` / `loop`；
   - 仓库已有 [bake_zombie_sheets_godot.gd](file:///e:/workspace/pvz_rouge/tools/bake_zombie_sheets_godot.gd) 离线烘焙先例；
   - 运行时保持纯 `AnimatedSprite2D`，对 `TintCompositor`、`BodyShaderHelper`（水下裁切）、`ZombieCCVisuals`、`ZombieDeathFX` 与 Android 运行开销零额外负担。
4. **移速步幅与伤害帧同步问题客观存在**：已核对 [canal_netter.tres](file:///e:/workspace/pvz_rouge/resources/zombies/canal_netter.tres)（`speed = 22.0`、`attack_cooldown = 0.5`）及 [zombie_canal_netter.gd](file:///e:/workspace/pvz_rouge/scripts/zombies/zombie_canal_netter.gd)（每 3 咬触发一次甩网兜砸）。

### 6.3 结合 `pvz_rouge` 实测发现的 6 项核心风险与必须修正点

| 风险项 | 现状实测证据 | 必须修正点（方案 4B） |
|---|---|---|
| **1. 跨画源风格与轮廓割裂（最高视觉风险）** | 方案 1 部件（基于 `canal_netter.png` + Parts A/B/C）在对比画布站立包围盒为 `302×243`（`hat_w = 256`，宽高比 **`1.24`**，巨大后拖暗调渔网袋）；方案 2 手绘攻击条（`netter_eat_8f` 等）站立包围盒为 `184×219`（`hat_w = 121`，宽高比 **`0.84`**，紧凑赛璐珞风网袋与更简洁帽檐）。这是结构比例与画风的本质差异，**无法仅靠「≤3% 缩放」消除**。 | **锁定单一美术母版**。性价比最高的做法是以已定稿的 `netter_eat_8f` / `netter_walk_8f_v3` `f0` 为母版，重拆一套风格 100% 一致的紧凑部件专供 `walk` / `walk_armless` 驱动（避免重画全部 3 条手绘攻击条）。 |
| **2. Android 纹理上限与显存膨胀** | `ZombieVisualAssets._load_sheet_frames()` 按「每动作一横行」切片，全仓库最宽现有图集为 `dancing`（`4431×1464`），多数 DLC 图集控制在 `2400~3504px`。原提案 8 行动作（含 `Idle 16f` / `Walk 24f` / `Walk Alt 24f` / `Hit` / `Die`）在 `240×216` 单元格下将膨胀为 **`5760×1728`**（未压缩 RGBA 显存约 39.8 MB，短行空白浪费超 50%，存在中低端 Android GPU 越界风险）。 | ① `walk` / `walk_armless` 控制为 **12 帧 @ 10 FPS**（`2880px` 宽）或 **16 帧 @ 12 FPS**（`3840px` 宽），严格 **`≤ 4096px`**，在 `scale=0.78`、`22 px/s` 下与 24 帧观感基本无差；<br>② **删减引擎不消费的动作行**：`ZombieBase` 出生即进 `walk` 无 `Idle` 态；受击已有 `TintCompositor.play_hit_flash` + `_play_sprite_nudge` 无需 `Hit` 行；DLC 死亡已有 `ZombieCustomDeathFX.spawn_self_collapse_death` 无需手绘 12 帧 `Die` 行。 |
| **3. 程序化律动双重叠加与强行改速** | [zombie_mechanic_anim_helper.gd](file:///e:/workspace/pvz_rouge/scripts/zombies/zombie_mechanic_anim_helper.gd) 将 `"canal_netter"` 列入 `PROCEDURAL_GAIT_DLC_IDS`；运行时不仅会额外叠加 `hop_y / sway / skew / lurch_x / squash` 和啃咬前扑，还会按 `cadence_frames = 12.0 if count >= 12 else 4.0` 强行覆写 `anim_sprite.speed_scale`（若 `walk` 为 8 帧会被压速至 `3.38 FPS`，若为 24 帧仍会被按 12 帧节奏压速至 `10.15 FPS`）。 | 烘焙版 `canal_netter` 实装时，**必须将 `"canal_netter"` 移出 `PROCEDURAL_GAIT_DLC_IDS`**，消除双重律动并统一由 `ZombieBase._sync_anim_speed()` 响应冰冻/减速/狂暴倍速。 |
| **4. 步幅反滑需计入 `scale = 0.78`** | `speed = 22.0 px/s`，以 `1.26s` 完整双步循环计，世界位移为 `27.8 px`（单步 `13.9 px`）。除以 `anim_sprite.scale = 0.78` 后，在 `240×216` 精灵格子空间对应 **单周期 `35.6 px`（单步约 `17.8 px`）**；若在 `240px` 站立高制作画布调试，对应单步约 **`31.9 px`**。 | 脚底锁定反滑距离按上述换算值约束，避免步幅过大导致 `22 px/s` 低移速下出现“太空步”。 |
| **5. 部件数量与制作成本过度设计** | 因为 `eat` / `net_cast` / `net_smash` 均走手绘帧，部件 Rig 仅负责 `walk` / `walk_armless`；继续保留 3 套嘴型头部和独立 `Float`（浮球）会平白增加对齐工作量。 | 从 11~12 件精简为 **10 件纯 `Node2D`/`Sprite2D`**（零 `Skeleton2D`/`Bone2D`/`Polygon2D`/`RemoteTransform2D`）：保留 **1 张 `Head`**（无需 3 嘴型）、将浮球并入 `NetBag` 整体做 3~4 帧错峰旋转 + `skew/scale`；重点保留原提案最有价值的 3 项升级——**独立 `CoatLower`（雨衣下摆）**、**靴腿脚踝重叠连接（`RearBoot`/`FrontBoot`）**、**错峰延迟与微挤压**。 |
| **6. 伤害帧同步 & 脚本 300 行红线** | [zombie_canal_netter.gd](file:///e:/workspace/pvz_rouge/scripts/zombies/zombie_canal_netter.gd) 已 **296/300 行**、[zombie_base.gd](file:///e:/workspace/pvz_rouge/scripts/zombies/zombie_base.gd) 已 **299/300 行**，严禁继续直接往这两份脚本塞动画逻辑；同时 [zombie_damage_visuals.gd](file:///e:/workspace/pvz_rouge/scripts/zombies/zombie_damage_visuals.gd) 的 `TRANSIENT_ANIMS` 尚未注册 `"net_cast"`、`"net_smash"`。 | **天然精准同步窗口**：`zombie_canal_netter.gd` 第 263 行在第 2 咬结束即置位 `net_smash_primed = true`，恰好**提前第 3 咬砸地结算整整 `0.50s`（1 个 `attack_cooldown`）**；而现有 8 帧 `net_smash` 的触地溅水花帧恰好在 **`f5`**。在第 2 咬置位时以 **`10 FPS`**（0.10s/帧）起播 `net_smash`，则 `f5` 落在 `t = 0.50s` 与第 3 咬伤害+溅射+水洼毫秒级同步，`f6~f7`（0.20s）自然收招，**零 DPS 改动**。架构上拆出独立 `RefCounted` Helper（如 `scripts/zombies/zombie_canal_netter_anim.gd`）并向 `TRANSIENT_ANIMS` 补录 `"net_cast"`、`"net_smash"`。 |

### 6.4 修正版方案 4B 推荐规格与实施顺序

| 动作名 | 行号 | 制作方式 | 帧数 | FPS | 循环 | 说明 |
|---|---:|---|---:|---:|:---:|---|
| `walk` | 0 | 10 件纯 `Node2D`/`Sprite2D` 部件驱动离线烘焙 | 12（或 16） | 10（或 12） | 是 | 真双步交替 + 脚底锁定（精灵格单步 ~17.8px）+ 错峰摆动 + 轻微挤压 |
| `eat` | 1 | 现有手绘序列帧（`netter_eat_8f`） | 8 | 10~12 | 是 | 拽绳蓄力与前扑啃咬 |
| `net_cast` | 2 | 现有手绘序列帧（`netter_cast_8f`） | 8 | 10~11 | 否 | 越盾撒网（需补录 `TRANSIENT_ANIMS`） |
| `net_smash` | 3 | 现有手绘序列帧（`netter_smash_8f_v3`） | 8 | 10 | 否 | 第 2 咬起播，`f5` 精准对齐 `t = 0.50s` 第 3 咬砸地结算（需补录 `TRANSIENT_ANIMS`） |
| `walk_armless`（可选） | 4 | 同一部件 Rig 隐藏 `FrontArm` 同批烘焙 | 12（或 16） | 10（或 12） | 是 | 半血断臂行走零额外美术成本 |

- **推荐图集尺寸**：`240×216` 单元格，5 行 × 12 列 = **`2880×1080`**（或 5 行 × 16 列 = **`3840×1080`**），全量 **`≤ 4096px`**，`foot_y = 210`，保留 `pos_y ≈ -42.1` 对齐脚底世界坐标。
- **推荐实施顺序（共 5 步）**：
  1. 以已定稿手绘母版（`netter_eat_8f` / `netter_walk_8f_v3` `f0`）锁定单一画风，拆出 10 件风格一致的紧凑部件（含独立 `CoatLower` 与脚踝重叠雨靴）。
  2. 在离线脚本中搭建纯 `Node2D`/`Sprite2D` 步态并烘焙 12/16 帧真双步 `walk` + `walk_armless`，导出预览 GIF 供人工确认流畅度与无穿帮。
  3. 与现有手绘 `eat` / `net_cast` / `net_smash` 统一站立高度、脚底基准线及 `f0` 躯干水平基准，合成预览图集提交审核。
  4. 用户审核通过后，写入 `assets/zombies/canal_netter/sheet.{png,json}`，将 `"canal_netter"` 移出 `PROCEDURAL_GAIT_DLC_IDS`，新增独立 `RefCounted` 动画协调脚本并在 `TRANSIENT_ANIMS` 补录 `"net_cast"`、`"net_smash"`（守住 300 行红线）。
  5. 运行 `qa_check.ps1` 全量无头验收，并将该模板复用到其他需重制的运河僵尸。

### 6.5 方案 4B → 方案 4C 实测优化（8 部件腿靴一体 + PvZ1 `skew` 锁底）

在方案 4B 第一版 10 部件实测中暴露出两个典型问题：
1. **拆出独立雨靴是负优化**：3/4 透视雨靴顶部自带深色靴筒口椭圆；当靴子作为独立节点盖在腿前时，稍有角度或偏移误差就会出现“空靴口 / 鞋子没穿在脚上”的穿帮，还额外增加了 2 套脚踝关节与反向补偿轨道。
2. **前臂摆动暴露空袖洞**：母版 `body_upper` 右侧留有深棕袖洞，摆臂离肩时易露黑斑。

因此正式将标准升级为 **方案 4C（8 部件腿靴一体管线）**：
- **精简为 8 个核心部件**（零 `Skeleton2D` / `Bone2D` / `Polygon2D` / 独立雨靴关节）：
  `head`、`body_upper`（补平右侧袖洞，另留 `body_upper_armless` 供半血断臂换图）、`coat_lower`、`net_bag`、`front_arm`、`rear_arm`、**`front_leg_boot`**、**`rear_leg_boot`**（直接按“穿好鞋子的整条腿”出图，或离线按靴口前唇曲线预合成 `boot_back → leg → boot_front`）。
- **PvZ1 式鞋底锚点 + `Sprite2D.skew` 锁底**：
  将 `front_leg_boot` / `rear_leg_boot` 的锚点直接设在鞋底中心，支撑期鞋底贴死地面 `y = 0`（`rotation ≈ 0°`），通过 `skew = atan2(hip_x - foot_x, foot_y - hip_y) - rotation` 让大腿顶部自动追踪胯部、鞋底全程保持水平贴地——彻底免除脚踝绑定，16 帧全量零空靴口、零脱脚、零滑步。
- **后续其他运河僵尸制图约定**：出拆件图时**直接要求 AI 生成「穿好鞋子的整条前/后腿」与「无空袖洞的封闭躯干侧边」**，无需再单独拆靴子或脚踝。

---

## 7. 最终定型标准：方案 4C 标准化制作与量产 SOP

> 定型日期：2026-12-23（基于 `canal_netter` 四轮实机渲染与逐帧审校沉淀）

### 7.1 核心定型架构

将动画按运动特征一分为二，**最终统一离线烘焙为标准 `sheet.png + sheet.json`** 交由既有 `AnimatedSprite2D` 播放：

- **循环 / 连续位移类**（`walk`、`walk_armless`）：**8 部件纯 `Node2D`/`Sprite2D` 层级**（零 `Skeleton2D` / `Bone2D` / `Polygon2D` / `RemoteTransform2D`），采用 PvZ1 式鞋底锚点 `Sprite2D.skew` 锁底，离线烘焙为 **16 帧 @ 12 FPS**；
- **大透视 / 高冲击技能类**（`eat`、`net_cast`、`net_smash` 等）：保留 **8 帧手绘关键帧序列条**，统一站立高度、脚底基线与 `f0` 躯干水平对齐；
- **运行时零改造**：单怪输出 `sheet.png`（严格 `≤ 4096px` 宽）+ `sheet.json`，天然兼容 `TintCompositor`、`BodyShaderHelper`（水下裁切）、`ZombieCCVisuals`、`ZombieDeathFX` 与 Android 端低开销要求。

### 7.2 标准 8 部件清单、Z-Order 与防穿帮硬规范

| 部件 / 节点名 | `z_index` | 枢轴位置 | 防穿帮硬规范（实测踩坑总结） |
|---|---:|---|---|
| `NetBag` | `1` | 肩后绳结处 | **必须与手绘母版保持同一紧凑体量**，禁止拿原大图立绘部件与紧凑手绘条混拼。 |
| `RearArm` | `2` | 远侧肩窝 | 挂在胸侧后方（`canal_netter` 基准 `y ≈ -38`），避免过高显得从喉咙伸出。 |
| `RearLegBoot` | `3` | **鞋底中心** | 远侧暗调「**穿好鞋子的整条腿**」，**严禁将鞋拆为独立节点**。 |
| `FrontLegBoot` | `5` | **鞋底中心** | 近侧「**穿好鞋子的整条腿**」；若旧素材已拆腿/靴，必须离线按靴口前唇曲线预合成 `boot_back → leg → boot_front`。 |
| `CoatLower` | `7` | 腰线处 | 独立下摆，遮挡双腿大腿根部并随步伐做延迟摆动与微 `skew`。 |
| `BodyUpper` | `8` | 腰带处 | **必须为无空心袖洞的封闭侧面躯干**；另保留 `body_upper_armless` 供半血断臂换图。 |
| `FrontArmSlot` / `FrontArm` | `9` | **肩帽中心** | 精确对齐躯干肩窝（如 `(9, -33)` 贴合袖口顶边 `-42.1`）；肩帽内侧左缘 4px 硬黑线柔化为衣身暖黄并**保持主体不透明**（防止后方渔网透底）。空槽位 `FrontArmSlot` 供 `walk_armless` 一键隐藏。 |
| `Head` | `10` | 颈部底座 | **严格高于 `FrontArm`（`z=10 > z=9`）**，整头含帽单一贴图，杜绝摆臂遮挡绿色脖子或下巴。 |

### 7.3 脚底锁定（PvZ1 `skew` 锁底）与 16 帧错峰步态参数

1. **步幅换算公式（防滑步核心）**：
   - 以 `canal_netter` 为例：`speed = 22.0 px/s`，16 帧 @ 12 FPS（`1.333s` 完整双步），世界单周期位移 `29.3 px`；
   - 除以 `anim_sprite.scale = 0.78` 得精灵格单周期 `37.6 px`（单步 `~18.8 px`）；
   - 等比换算至 `220px` 制作画布：单步约 **`31.0 px`**（即半步幅 **`STRIDE_HALF = 15.5 px`**）。
2. **鞋底锚点解析解（无脚踝关节）**：
   - **支撑期（`p ∈ [0, 0.5)`）**：`s = p / 0.5`，`foot_y = 0`（鞋底贴死地面），`foot_x` 严格线性右移 `lerpf(-STRIDE_HALF, +STRIDE_HALF, s)`；仅在起落端微倾 `rotation`（`-8° → 0° → +11°`），核心公式：
     ```gdscript
     skew = clampf(atan2(hip_w.x - foot_x, foot_y - hip_w.y) - rot_rad, deg_to_rad(-20.0), deg_to_rad(20.0))
     sy_fit = clampf(dy / rest_leg_h, 0.88, 1.09)
     ```
     大腿顶部自动追踪胯部且始终藏于 `CoatLower` 下，鞋底全程水平贴地；
   - **摆动期（`p ∈ [0.5, 1.0)`）**：`s = (p - 0.5) / 0.5`，`foot_x` 余弦缓动回摆、`foot_y = -16.5 * sin(s * PI)` 明显抬脚通过。
3. **错峰运动延迟（`1 frame = 1/16 周期`）**：
   - **胯部（0 帧）**：8 关键点不对称僵尸跛行起伏 `[0, +4.5, +1.0, -3.0, 0, +5.2, +1.8, -2.2]`；
   - **躯干（1 帧）**：倾角 `-7°` 波动，仅 `BodyUpper` 施加 `±2.5%` 轻微挤压（**头部不挤压**）；
   - **头部 & 双臂（2 帧）**：头部反向微点；双臂反相位摆动（`FrontArm 10° ± 9.5°`、`RearArm 6° ± 11°`）；
   - **雨衣下摆 `CoatLower`（2.5 帧）**：`±4.5°` 旋转 + `±2.5° skew`；
   - **渔网袋 `NetBag`（3.5 帧）**：沉重延迟摆动 `±6.5°` + `±3.8° skew` + 随起伏轻微弹跳。

### 7.4 图集输出、实装前审核四件套与代码接入清单

- **标准图集规格**（`canal_netter` 实测值）：`cell = 240×216`，`foot_y = 210`，站立高 `134px`（实装 `pos_y ≈ -42.1` 对齐脚底世界坐标），5 行 × 16 列 = **`3840×1080`（≤ `4096px` Android 安全上限）**，全量 56 帧 `clamped = 0`。
- **实装前必审四件套（缺一不可）**：
  1. **8 部件总览图**（检查抠图干净、无白孔残留、眼睛/水滴/鱼骨完好）；
  2. **与手绘 `eat f0` 的 50% 叠影校准图**（站立高、帽宽、网袋体量误差 ≤ 3%）；
  3. **2 倍肩部 / 靴口放大抽检**（`f00` / `f04` / `f08` / `f12`，严查不压脖子、不露袖洞、不空靴口）；
  4. **防滑跑步机 GIF（`treadmill`）+ 混合切换连播 GIF**（`walk → eat → net_smash → walk`）。
- **游戏代码接入清单（遵守 [AGENTS.md](file:///e:/workspace/pvz_rouge/AGENTS.md) 红线）**：
  1. 写入 `assets/zombies/<id>/sheet.{png,json}`，并更新 `assets/SOURCES.md`；
  2. 将 `<id>` 移出 [zombie_mechanic_anim_helper.gd](file:///e:/workspace/pvz_rouge/scripts/zombies/zombie_mechanic_anim_helper.gd) 的 `PROCEDURAL_GAIT_DLC_IDS`，防止双重律动与强行覆写 `speed_scale`；
  3. 在 [zombie_damage_visuals.gd](file:///e:/workspace/pvz_rouge/scripts/zombies/zombie_damage_visuals.gd) 的 `TRANSIENT_ANIMS` 补录专属技能名（如 `"net_cast"`、`"net_smash"`）；
  4. 新建独立 `RefCounted` 动画同步 Helper（确保所有脚本 **≤ 300 行**）；例如 `canal_netter` 在第 2 咬置位 `net_smash_primed` 时以 `10 FPS` 起播 `net_smash`，让 `f5` 毫秒级对齐 `t = 0.50s` 第 3 咬砸地结算；
  5. 执行无头全量验收：`powershell -ExecutionPolicy Bypass -File .agents/skills/godot-headless-qa/scripts/qa_check.ps1`。
- **后续运河 / DLC 僵尸复用生图模板要点**：先定稿 1 条手绘攻击条作为单一画风母版，再按 2 张 16:9 纯白底拆件表直接生成 8 件（明确要求 AI 绘制「**穿好鞋子的整条前/后腿**」、「**无空袖洞封闭躯干**」和「**整头含帽单一贴图**」）。
