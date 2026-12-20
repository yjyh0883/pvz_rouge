# 我是僵尸肉鸽模式（僵王攻城）设计方案 V1

> 状态：V1.1 定稿（Phase 1 MVP 落地中）  
> 约束：严守 `AGENTS.md` 硬红线（脚本 ≤ 300 行、`EventBus` ≤ 15 信号、共享 `.tres` 运行时只读、独立 `--script` 零 Autoload 静态引用）

---

## 一、定位与核心设计原则

基于项目现有 **47 种成品僵尸**与 **35 种成品植物**，以**零新增角色美术**构建差异化的反向肉鸽模式——玩家扮演僵王指挥僵尸突破戴夫防线，吞食最左侧 5 颗脑子。

1. **局外随机 + 局内强确定性**
   - 抽卡、科技遗物与关卡阵型拼装允许随机；
   - **禁用战斗内概率词条**（如“概率双生”），一律改为计数器/条件触发（如“每放置第 3 只普僵必双生”“每行首只僵尸获 150 临时护盾”），兼顾肉鸽膨胀爽感与“算血破阵”掌控感。
2. **双轨经济 + 结转封顶（防死螺旋与滚雪球崩盘）**
   - **局内战术阳光**：每关固定发放底薪 `200–250☀` + 上关余阳结转（**硬封顶 `150☀`**）；
   - **局外僵王币**：超出 `150☀` 的溢出余阳按比例自动折算为「僵王币」，用于战间商店购买遗物、删卡与升星。
3. **精选机制卡池，宁缺毋滥**
   - 核心卡池锁死在 **12–16 种职能迥异的僵尸**，避免塞入白板数值怪稀释三选一构筑效率；其余特色怪留作流派专属卡或事件奖励。

---

## 二、核心规则与局内循环

| 维度 | 规则设计 |
| --- | --- |
| **胜利条件** | 吃掉最左侧全部 **5 颗脑子**（非地下态僵尸抵达 `x <= 115` 触发，显式排除 `ZombieExtendedTraits.is_underground(z)`）。每吞 1 颗脑子直接奖励 **`+30` 僵王币（`+0☀` 局内阳光）**并标记该行通关。 |
| **失败条件** | 剩余阳光低于手牌最低费用，且场上已无存活僵尸。 |
| **局内产阳** | 关闭天降阳光与向日葵定时产阳；僵尸啃食/咬死向日葵（`150☀`）或阳光菇（`100☀`）时按段 **在伤害/击杀帧立即通过 `add_iz_sun()` 入账**，飞向顶栏的阳光图标纯作视觉表现（防止飞行途中的 `0.5s` 误判破产败北）。 |
| **落点交互与已清空行锁死** | 仅允许在白线以右草坪（`col >= 5`）放置；**已吞脑且已无向日葵/阳光菇的行**立即置灰锁死防误放（若脑子被偷但仍留有向日葵，允许继续放怪榨阳）。选中特殊僵尸时绘制半透明交互预览——**撑杆**跃点（红叉提示高坚果）、**矿工**破土格与右行箭头、**舞王**十字伴舞格、**梯子**目标防御植物高亮、**小丑** `3×3` 爆破范围圆、**气球**空路与防空警告。 |
| **倍速与防坐牢** | 标配 `1x / 2x / 3x` 倍速（统一走 `FactorComposer.set_time_scale_factor`）。新增**全局安全态收菜加速**：**仅当所有未通关行均无攻击/陷阱植物，且每条未通关行都已有存活僵尸推进时**，自动切 `3x` 或弹出“一键吞脑结算”。 |

---

## 三、精选僵尸卡池

> 守卫：`ZombieData` `.tres` 运行时严格只读，我是僵尸专属费用、定位与升阶数值统一维护在独立静态表 `IZombieCatalog`。

### 1. Phase 1 首批 12 张核心职能卡

| `zombie_id` | 建议费用 | 职能定位 | 主要克制对象 |
| --- | --- | --- | --- |
| `imp` | `25☀` | 廉价骗雷 / 低成本收阳 | 土豆雷、窝瓜、孤立向日葵 |
| `basic` | `50☀` | 常规炮灰 / 破消化 | 大嘴花、单株弱输出 |
| `cone` | `75☀` | 性价比承伤 | 常规豌豆、小喷菇 |
| `polevault` | `75☀` | 高速越雷 / 跃过前排 | 土豆雷、单层坚果 |
| `screendoor` | `100☀` | 抗直射盾兵（怕穿透） | 豌豆、双发、寒冰射手 |
| `bucket` | `125☀` | 主力重甲突破 | 中低火力混合线 |
| `digger` | `125☀` | 掘地绕后拆阵+榨阳（第 1 列破土右走，**不吞脑**，出屏即毁） | 后排无护背产阳线、坚果阵 |
| `ladder` | `150☀` | 搭梯废防（让后续僵尸翻越） | 坚果、高坚果墙 |
| `football` | `175☀` | 高速重甲强冲 | 压制窝瓜前快速突破、抢吞脑 |
| `balloon` | `175☀` | 空中直通偷脑（注意：`starfruit`/`cattail`/`snow_pea`/火球可打空中） | 无防空（`has_anti_air = false`）的行 |
| `jackinthebox` | `200☀` | 确定性 `3×3` 爆破（触植 `1.2s`/残血 `<= 40%`/点击手爆，伤害 `1800+` 秒杀坚果） | 忧郁菇/磁力菇/高坚果扎堆阵 |
| `dancing` | `250☀` | 十字召唤一打三 | 相邻行薄弱防线与多线产阳 |

### 2. Phase 2–3 扩展卡（流派专属 / 特殊奖励）

- 重型终局：`gargantuar`（`300☀`）、`zomboni`（`250☀`）
- 特色机制 / 水路：`pansidong_rappler`（悬丝空降越前排）、`dolphin_rider`（泳池高速跃入）、`canal_harpooner` / `canal_sailor`（水路突破）

---

## 四、单行模块化拼接阵型生成器（Row-Module Assembly）

- **植物池事实核对**：仓库实际拥有 **35 种植物**，**不含魅惑菇（`hypno_shroom`）与裂荚射手（`split_pea`）**。
  - 跨行/护背威胁统一由 `starfruit`（杨桃）、`threepeater`（三线）、`gloom_shroom`（忧郁菇）、`cattail`（香蒲）承担；
  - 无需实现高风险的魅惑菇僵尸阵营反转互殴逻辑。
- **数据与逻辑分离（防 300 行红线）**：模块配置存放于 `data/izombie_row_modules.json`（Phase 1 预置 **25 个**纯陆地手工校验模块，列 `0..4`），拼装与校验算法独立于 `scripts/izombie/izombie_row_assembler.gd`。
- **乐高块结构化元数据**：每块标注：
  - `sun_yield`：理论可榨取阳光总量
  - `clear_cost`：理论最低破局阳光成本
  - `weaknesses`：克制弱点标签（`polevault` / `digger` / `ladder` / `jackinthebox` / `balloon` 等）
  - `cross_row_threat`：跨行威胁权重（`0–3`）
  - `has_anti_air`：是否具备防空能力（`starfruit`/`cattail`/`snow_pea`/`torchwood`/`winter_melon`）
  - `hard_counters_required`：重度依赖的破局卡（手牌未解锁时过滤）
  - `min_stage` / `max_stage`：出现关卡范围
- **拼装 4 条硬校验**：
  1. **经济闭环**：全图 5 行向日葵（或阳光菇）总数 **≥ 4 株**，且理论产阳 + 本关底薪 ≥ 理论总破局成本；
  2. **跨行防叠爆**：相邻两行 `cross_row_threat` 之和不得超过难度阈值（Stage 1–2 `≤ 2`，3–4 `≤ 3`，5 `≤ 4`）；
  3. **手牌可解校验**：玩家当前手牌尚未解锁 `digger` / `ladder` / `jackinthebox` 时，过滤掉重度依赖它们破局的硬核模块；
  4. **高难防空校验**：`clear_cost >= 175` 的高危防线模块必须满足 `has_anti_air == true`，防止 `175☀` 气球无解逃课。

---

## 五、肉鸽构筑扩展（Phase 2–3）

1. **僵王流派（3–4 套，纯计数器/条件触发）**
   - **尸海增殖**：每放置第 3 只 `basic` 必定双生；低费怪阳光消耗降低；
   - **奇兵绕后**：`digger` / `polevault` / `pansidong_rappler` 移速与首击伤害强化；
   - **重甲推进**：`bucket` / `football` / `ladder` 护甲提升，每关每行首只僵尸获 `150` 临时护盾；
   - **亡语异变**：`jackinthebox` / 召唤类单位死亡后触发确定性留场效应（溅射/短晕植物）。
2. **僵王科技遗物（15–20 件）与主动技能**
   - 遗物例：啃向日葵额外 `+25☀`、掉臂后攻速 `+40%`、减速抗性 `50%`、每关首只炮灰免费；
   - 冷却制主动技：**狂暴号角**（全行移速 `+35%` 持续 `4s`）、**空降墓碑**（空位召炮灰骗雷/骗大嘴花）。
3. **关卡长度演进**
   - Phase 1：**5 关迷你连战**（验证核心循环与手感）；
   - Phase 2–3：**10–12 关精简塔** + **戴夫终极防线 Boss 关**（定时补种植物、残血触发灰烬/窝瓜反击）+ 无尽连胜榜。

---

## 六、工程架构与源码隔离清单

- **独立场景与脚本**（不侵入已 249 行的 `scripts/core/game_manager.gd`）：
  - `scenes/izombie_game.tscn`
  - `data/izombie_row_modules.json`（25 个纯陆地单行乐高块纯数据表）
  - `scripts/izombie/izombie_mode.gd`（静态开关、关卡倍率与双轨经济结算，零 Autoload 引用）
  - `scripts/izombie/izombie_catalog.gd`（12 张核心卡专属费用与预览元数据，零 Autoload 引用）
  - `scripts/izombie/izombie_combat_hooks.gd`（植物纯数据倍率、向日葵即时爆阳、小丑确定性引爆与安全收菜判定，零静态 Autoload 引用）
  - `scripts/izombie/izombie_row_assembler.gd`（单行拼接与 4 条硬校验器）
  - `scripts/izombie/izombie_game_manager.gd`（胜负判定、双轨经济、`1x/2x/3x` 倍速与全局收菜加速）
  - `scripts/izombie/izombie_placement_helper.gd`（白线右侧落怪、已清空行锁死与特殊僵尸预览）
  - `scripts/izombie/izombie_hud.gd`（顶部 12 卡栏、视觉飞阳、倍速/一键收菜与结算弹窗）
  - `scripts/izombie/izombie_save_service.gd`（Phase 2 独立存档，仿 `TravelSaveService`）
- **硬约束**：每脚本 ≤ 300 行；**`EventBus` 零新增信号**（保持 `11 / 15`）。

### 必须提前处理的 4 个源码耦合点

1. **阵营与局外词条隔离（[plant_base.gd](file:///d:/workspace/Godot/pvz_rouge/scripts/plants/plant_base.gd#L199-L212)、[L262-L269](file:///d:/workspace/Godot/pvz_rouge/scripts/plants/plant_base.gd#L262-L269)）**
   - `IZombieMode.is_active()` 时，屏蔽植物对玩家大脑/饰品/铭文/4 阶分支的加成与亡语钩子，改吃敌方防线关卡倍率。
2. **敌方植物返阳隔离**
   - `IZombieGameManager` **不订阅 `EventBus.sun_collected`**，改走独立 `add_iz_sun()`（仅由向日葵受击/死亡与吞脑触发）；
   - 屏蔽 [magnet_shroom.gd](file:///d:/workspace/Godot/pvz_rouge/scripts/plants/magnet_shroom.gd#L81-L82)、[potato_mine.gd](file:///d:/workspace/Godot/pvz_rouge/scripts/plants/potato_mine.gd#L72-L74) 及 `chomper` / `squash` / `cherry_bomb` 在 `IZombieMode` 下的 `sun_collected` 与 `BuildCombatEngine` / `BrainTraitService` 触发。
3. **特殊植物开局态统一接口 `setup_for_izombie()`**
   - [potato_mine.gd](file:///d:/workspace/Godot/pvz_rouge/scripts/plants/potato_mine.gd#L6-L12)：跳过 6.5s 埋地，开局直接 `is_armed = true` 并播 `idle`；
   - [sunflower.gd](file:///d:/workspace/Godot/pvz_rouge/scripts/plants/sunflower.gd#L36-L40)：暂停定时产阳，改为受击/死亡分段爆阳；
   - [magnet_shroom.gd](file:///d:/workspace/Godot/pvz_rouge/scripts/plants/magnet_shroom.gd#L79-L80)：从 `max(450, 55%护甲)` 改为**全额剥离金属护甲**，还原原版压迫感。
4. **主菜单入口前先稳定 [main_menu.tscn](file:///d:/workspace/Godot/pvz_rouge/scenes/main_menu.tscn)**
   - 先核对并清理既有并发改动导致的场景差异，再独立挂载「我是僵尸」入口按钮，避免 `.tscn` 节点 ID 冲突。

---

## 七、分期里程碑与验收标准

| 阶段 | 核心交付 | 验收标准 |
| --- | --- | --- |
| **Phase 1（MVP）** | 5 关迷你连战、12 张核心卡（无星级无流派）、20–25 个单行乐高块拼接器、结转封顶经济、`1x/2x/3x` 倍速 + 全局安全态收菜、特殊僵尸预览、主菜单入口 | 独立无头测试套件覆盖 5 脑胜利、破产败北、向日葵爆阳、土豆雷预武装、磁力菇全额吸甲、拼接器 3 条校验；`qa_check.ps1 -Mode full` 0 failed / 0 leak；不影响主线 1566+ 用例 |
| **Phase 2（肉鸽闭环）** | 僵王流派、战后三选一解锁/升星、15–20 件科技遗物、2 个冷却主动技能、僵王币商店、独立存档 | 完整 10–12 关连战闭环与存档往返兼容验证 |
| **Phase 3（内容扩容）** | 水路泳池阵型与水路僵尸卡、DLC 特色僵尸卡、戴夫动态补种 Boss 关、无尽连胜榜 | 泳池亲和与 Boss 补种稳定性校验，长局性能无泄漏 |
