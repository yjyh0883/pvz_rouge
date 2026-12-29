# 特色扩展内容包（新植物 / 新僵尸 / 新饰品）设计方案 V1

> 状态：待排期内容 Backlog（仅 `tidal_snapper` 已预备贴图与卡面 `assets/plants/tidal_snapper/`、`assets/cards/card_tidal_snapper.png`；全部 5 株植物 / 4 只僵尸 / 6 件饰品尚未创建 `.tres` 入池）  
> 定稿日期：2026-12-21  
> 关联设计：[WORLD_TIME_WEATHER_SPEC.md](../specs/WORLD_TIME_WEATHER_SPEC.md) · [ITEMS_AND_CURSES_SPEC.md](../specs/ITEMS_AND_CURSES_SPEC.md)  
> 约束：严守 `AGENTS.md` 硬红线（脚本 ≤ 300 行、`EventBus` ≤ 15 信号、共享 `.tres` 运行时只读、独立 `--script` 零 Autoload 静态引用）与 `balance_p0_test.gd` 饰品契约

---

## 一、设计定位与系统协同总览

当前版本已拥有 **37 株植物、57 只僵尸、53 件饰品**（含 3 件结局印记饰品）。对照新定稿的「多地图季节抽袋 + 24h 现实时间 + `1♥` 绝境背水」方案，现有内容池存在 4 个明显机制空白：

1. **缺少昼夜双态切换植物**：白昼与黑夜目前主要通过“蘑菇休眠 / 天降阳光间隔”单向影响玩家，缺少随钟点反转职能的核心卡。
2. **护盾壳与水生家族偏薄**：`cell_slot = "shell"` 护盾壳目前仅 `pumpkin` 1 株，`PlantFamilyService` 的 `aquatic` 家族仅 `lily_pad`、`cattail` 2 株。
3. **缺少与 `1♥` 绝境背水及「急放手抖 / 0.45s 稳手」直接互动的构建拼图**。
4. **缺少季节气候驱动的强交互敌我博弈**：需要更多“被火融化 / 被光破雾 / 被磁力废技 / 随季节换效”的直观机制。

本扩展包新增 **5 株特色植物 + 4 只季节机制僵尸 + 6 件高协同饰品**（全部 ID 已与现有资源库核对，零重名）：

```mermaid
flowchart LR
    T["24h 昼夜与四季"] --> P1["日晷向日花 (双态)"]
    T --> P2["潮汐夹壳莲 (雨/水蓄潮)"]
    T --> I1["铜制怀表日晷"]
    T --> I5["季风海螺笛"]
    T --> Z2["暑热冰棒贩 (酷暑易熔)"]
    T --> Z3["巡夜更夫 (夜雾增幅)"]
    T --> Z4["霜炉灶神 (火破蒸汽)"]
    LS["1♥ 绝境背水与稳手"] --> P5["沙漏时菇 (静心场)"]
    LS --> I2["镇定园艺皮套"]
    LS --> I3["绯红残瓣胸针"]
    LS --> I4["折光单片镜"]
    SH["护盾壳与光学折跃"] --> P4["荆棘琥珀壳"]
    SH --> P3["折光棱镜草"]
    SH --> I6["逆时沙漏铃"]
    SH --> Z1["发条钟摆僵尸"]
```

---

## 二、特色新植物设计（5 株）

### 1. 参数总览表

| `plant_id` | 名称 | 家族 | 费用 / 冷却 | 生命 / 伤害 | 稀有度 / 商店价 | `cell_slot` / `tags` | 核心特色 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `sundial_bloom` | 日晷向日花 | `sun` | `125☀` / `10.0s` | `130` / `42`（夜） | `rare` / `38G` | `base` · `["producer", "attacker", "sun", "anti_fog"]` | 随 24h 昼夜切换产阳辅助 / 破雾月光刃 |
| `tidal_snapper` | 潮汐夹壳莲 | `aquatic` | `150☀` / `12.0s` | `360` / `65` | `rare` / `38G` | `base` · `["aquatic", "defender", "knockback"]` | 水陆两栖免睡莲，受啃或遇雨蓄潮喷击退浪 |
| `prismatic_reed` | 折光棱镜草 | `sun` | `150☀` / `14.0s` | `110` / `28` | `epic` / `48G` | `base` · `["attacker", "pierce", "sun", "elemental"]` | 3 格内同族光束折跃递增，穿火/冰附元素 |
| `thorn_shell` | 荆棘琥珀壳 | `fort` | `125☀` / `20.0s` | `260` / `18`（反伤） | `rare` / `36G` | `shell` · `["carrier", "defender", "thorns", "hardy"]` | 第 2 个护盾壳，反伤 + 碎壳迸刺定身并鼓舞内株 |
| `time_mushroom` | 沙漏时菇 | `mushroom` | `75☀` / `15.0s` | `120` / `0` | `rare` / `36G` | `base` · `["mushroom", "support", "frost"]` | 周期时停微域；`1♥` 背水展开 `3×3` 免手抖静心场 |

### 2. 单体机制、美术与实现要点

#### 2.1 `sundial_bloom` · 日晷向日花
- **核心机制（昼夜双态）**：通过 `RunTimeService.resolve_time_of_day()` 实时判断当前时段（未接入时钟时回退读 `map_node.time_of_day`）：
  - **白昼 / 黎明**：每 `12s` 产出 `35☀`，并为十字邻格（上/下/左/右 4 格）植物提供攻速 **`+12%`** 光环（不与自身叠乘）。
  - **黄昏 / 黑夜**：停止产阳，花盘转为月晷态，每 `2.4s` 向本行发射 1 道 `42` 伤害的穿透月光刃（无视正面铁网/门甲，命中时驱散本行迷雾 `3s`，并对 `fog_bell_ringer` 触发破雾易伤）。
- **构筑协同**：配合休整营地「扎营候时（`+6h`）」可按需切换模式——白天发育攒阳，进 Boss 前调到黑夜全线转穿透主力。
- **美术规范（PvZ1 卡通描边）**：向日葵比例的青铜日晷圆盘花冠，中央镶嵌可旋转指针；白天暖金向阳发光，夜晚指针反转、圆盘转为银蓝月纹光晕。
- **资源落点**：`resources/plants/sundial_bloom.tres`、`scenes/plants/sundial_bloom.tscn`、`scripts/plants/sundial_bloom.gd`；并在 `PlantFamilyService.FAMILY_OF` 注册 `"sundial_bloom": "sun"`。

#### 2.2 `tidal_snapper` · 潮汐夹壳莲
- **核心机制（水陆两栖 + 蓄潮浪涌）**：
  - 允许直接种植于陆地草坪与水格（`terrain_mask` 同时允许陆地与水面，免睡莲占位）；
  - 拥有 `3` 层蓄潮槽（视觉由壳口水面水位表示）：每受到 **`3` 次啃食**或经过 **`6s`**（处于水格、`rain`、`thunderstorm` 或水坑格时缩短至 **`3s`**）自动蓄满；
  - 满潮后向右侧 `2.5` 格喷发高压潮汐浪涌：造成 **`65` 范围伤害 + 击退 `45px`**，并施加 `4s` 潮湿状态（受雷暴/电系伤害额外 `+35%`）。
- **构筑协同**：大幅缓解水生家族（`aquatic`）仅 2 株的短板，与 `anchor_amulet`、`monsoon_conch` 形成强水系/感电联防。
- **美术规范**：敦实的青瓷绿巨蛤莲花瓣前排，双唇合拢时渗出水蓝波纹；喷潮瞬间贝壳大张涌出卡通白沫水柱。
- **资源落点**：`resources/plants/tidal_snapper.tres`、`scenes/plants/tidal_snapper.tscn`、`scripts/plants/tidal_snapper.gd`；注册 `"tidal_snapper": "aquatic"`。

#### 2.3 `prismatic_reed` · 折光棱镜草
- **核心机制（光学串联折跃 + 环境附魔）**：
  - 每 `2.0s` 发射 1 道 `28` 伤直线穿透光束（仅作用于本行）；
  - 若光束路径附近 `3` 格（曼哈顿/欧氏半径）内存在其他**未被本束光经过**的 `prismatic_reed`，光束自动折射至最近同族并重新射向该行最近僵尸：最多连续折跃 **`3` 跳**，每跳伤害 **`+35%`**（终跳最高约 **`68` 伤**），完美支持跨行集火与阵型解谜；
  - **环境元素染色**：光束经过火炬树桩或处于 `heatwave` 酷暑时附带 **`3s` 灼烧**（`10/s`）；经过冰系植物相邻格或处于 `snow` / `blizzard` 时附带 **`30%` 减速 `2s`**。
- **构筑协同**：与新饰品 `prism_monocle`（穿透/弹射每跳增伤）及 `sun` 家族相邻共振产生极强化学反应。
- **美术规范**：细高半透明水晶芦苇茎，顶端托着三棱镜花苞；常规发射白金色光束，折跃时绽放七彩棱边辉光。
- **资源落点**：`resources/plants/prismatic_reed.tres`、`scenes/plants/prismatic_reed.tscn`、`scripts/plants/prismatic_reed.gd`；注册 `"prismatic_reed": "sun"`。

#### 2.4 `thorn_shell` · 荆棘琥珀壳
- **核心机制（第 2 个护盾壳：反伤 + 碎壳爆发）**：
  - `cell_slot = "shell"`，可直接套在任意基础植物外圈（与 `pumpkin` 互斥同格，可与 `lotus_cradle` / `hourglass_bell` 联动）；
  - 基础耐久 `260`（略低于南瓜头），每次被僵尸啃食反弹 **`18` 点穿刺伤害**（无视正面门甲）；
  - **碎壳殉爆**：耐久归零瞬间对周围 `3×3` 迸射琥珀碎刺，造成 **`90` 伤 + 定身 `1.5s`**，并令壳内原本被保护的植物获得 **`4s` 攻速 `+40%`**（死里逃生反打）。
- **构筑协同**：填补护盾壳玩法单一空白，配合 `fort` 堡垒流、`hourglass_bell`（破壳局部回溯 + 返阳）能把“主动卖壳”打成核心输出循环。
- **美术规范**：半透明暖琥珀色多面晶壳环抱槽位，棱角伸出深棕卡通木刺；半血出现金色裂纹，碎裂时迸发琥珀晶屑。
- **资源落点**：`resources/plants/thorn_shell.tres`、`scenes/plants/thorn_shell.tscn`、`scripts/plants/thorn_shell.gd`；注册 `"thorn_shell": "fort"`。

#### 2.5 `time_mushroom` · 沙漏时菇
- **核心机制（局部时停 + `1♥` 绝境静心场）**：
  - 菌菇属性（夜间活跃；白昼如无咖啡豆唤醒则效率减半），每 **`8s`** 翻转顶部沙漏，展开半径 `1.5` 格的青金色「时停微域」持续 **`3s`**：域内僵尸移速 **`-40%`**、己方植物攻击冷却 **`-20%`**（不直接改写 `Engine.time_scale`，通过僵尸 `speed_factors` 与植物有效攻冷汇总实现）；
  - **绝境背水联动**：当 `LastStandService.is_active(RunData)`（`run_lives == 1`）时，沙漏时菇周围 **`3×3` 格**常驻淡金色「静心场」——落点位于该区域内时**豁免 `0.45s` 稳手等待**，直接精准落子。
- **构筑协同**：兼顾 `mushroom` 菌潮流与 `1♥` 高难控局需求，把「紧张手抖」变成可通过构筑解掉的趣味博弈。
- **美术规范**：紫蓝色瘦高菌柄托起一枚玻璃沙漏状菌盖，内部流淌发光金沙；释放微域时地面浮现极简时钟刻度光圈。
- **资源落点**：`resources/plants/time_mushroom.tres`、`scenes/plants/time_mushroom.tscn`、`scripts/plants/time_mushroom.gd`；注册 `"time_mushroom": "mushroom"`。

---

## 三、特色新僵尸设计（4 只）

### 1. 参数总览表

| `zombie_id` | 名称 | 主血 / 护甲 | 移速 | `threat_cost` | `min_difficulty` | `lane_affinity` | `theme_tags` | `trait_id` | 核心克制手段 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `clockwork_pendulum` | 发条钟摆僵尸 | `260` / `320` | `26` | `42` | `2` | `land` | `["common", "mist_night"]` | `pendulum_halt` | 磁力菇吸帽破技、冰减速拉长间隔 |
| `heat_mirage_vendor` | 暑热冰棒贩僵尸 | `220` / `340` | `30` | `36` | `2` | `land` | `["common"]` | `popsicle_cart` | 酷暑减甲 `-20%`、火系 `×1.4` 防甩怪 |
| `fog_bell_ringer` | 巡夜更夫僵尸 | `240` / `140` | `28` | `34` | `2` | `land` | `["common", "mist_night"]` | `night_watch_fog` | 灯笼/三叶草/月光刃破雾触发硬直易伤 |
| `frost_breather_chef` | 霜炉灶神僵尸 | `300` / `400` | `22` | `45` | `3` | `land` | `["frostbite_cave"]` | `frost_wok_steam` | 火系/岩浆爆裂锅甲并融化冰道 |

### 2. 单体机制、克制正反馈与美术特征

#### 3.1 `clockwork_pendulum` · 发条钟摆僵尸
- **行为机制**：头戴金属闹钟盔、背负黄铜大摆钟。行进中每 **`4.0s`** 敲响报时摆一次：令**本行最靠右 1 株活性植物**陷入停摆 **`2.5s`**（暂缓攻击与产阳，不影响承伤），并令周围 `1.5` 格内僵尸获得 **`+20%` 移速持续 `2s`**。
- **清晰克制**：
  - **磁力菇**可吸走其金属闹钟盔与黄铜钟摆（直接剥离 `320` 护甲并永久废除报时技能）；
  - 处于寒冰减速状态时，报时间隔自动拉长至 **`6.5s`**。
- **美术规范**：西装破袖的老派钟表匠僵尸，头顶双铃金属闹钟、胸前悬摇摆钟摆；失去护甲后露出发条旋钮呆头与错愕表情。

#### 3.2 `heat_mirage_vendor` · 暑热冰棒贩僵尸
- **行为机制**：夏季 / 白昼主题特色怪。推着装满彩冰的复古保温小推车前进，沿途每走 `1.2` 格滴落一滩融冰糖水（踩上的后续僵尸**免疫首次灼烧状态**）；小推车被常规伤害打碎时，向**上/下相邻行各甩出 `1` 只冰棒小鬼**（无邻行时留在同行）。
- **清晰克制**：
  - 在 **`heatwave` 酷暑**天气下，小推车护甲自动 **`-20%`**；
  - 由**火系伤害**（火炬豌豆、火爆辣椒、岩浆块）击毁小推车时伤害倍率 **`×1.4`**，且融毁车体**阻止甩出小鬼**。
- **美术规范**：戴条纹遮阳帽、穿汗衫的矮胖小贩僵尸，推着滴水的蓝白卡通冰柜车；车破态留有散落木棍与化水彩冰。

#### 3.3 `fog_bell_ringer` · 巡夜更夫僵尸
- **行为机制**：秋季 / 黑夜 / 迷雾主题特色怪。提着幽绿雾灯与铜锣，自带 **`2` 格随身浓雾光环**（雾内僵尸承受非穿透直射伤害 **`-25%`**）；每 **`7.0s`** 敲响铜锣一次，促发本行所有暗夜怪短距加速 `1.5s`，若本行存在空墓碑则概率唤醒 `1` 只 `basic` 僵尸。
- **清晰克制**：
  - 随身浓雾可被**路灯花**、**三叶草**或**日晷向日花（夜态月光刃）**直接驱散；破雾瞬间更夫陷入 **`1.5s` 惊慌硬直**并承受 **`+30%` 易伤**持续 `4s`。
- **美术规范**：深蓝旧式更夫大褂、破旧毡帽，左手提冒紫绿雾气的提灯、右手拎缺口铜锣；惊慌态灯火熄灭、铜锣遮脸。

#### 3.4 `frost_breather_chef` · 霜炉灶神僵尸
- **行为机制**：冬季 / 冰原主题重装怪。双手端着覆盖厚冰壳的铸铁炒锅挡在身前（盾甲 `400`），受冰系伤害 **`-50%`** 且免疫冰冻定身；行进途中每隔一段时间往脚下吹出冷气微幅延长冰道滑行。
- **清晰克制（高爽感反杀）**：
  - 铁锅甲被**火系伤害或岩浆块**命中时，立刻触发「**蒸汽爆裂**」：铁锅直接碎裂、对周围 `1.5` 格内僵尸造成 **`1.2s` 震停 + `60` 蒸汽伤**，并瞬间融化本行 `1` 格冰道！鼓励玩家带 1 张火系对策卡打出连锁清场。
- **美术规范**：系白围裙、戴高耸厨师帽的壮实僵尸，身前横举冒寒气的厚霜铸铁锅；破锅态锅沿缺裂、周身喷射卡通白蒸汽云。

---

## 四、特色新饰品设计（6 件：2 白 / 2 蓝 / 2 紫）

### 1. 参数总览表

> 严格满足平衡与自动化测试契约：每件具备 **1 正面 + 1 负面代价 + 1 局内强反馈机制**，`synergy_tags` **严格为 2 个**，定价梯度为 `common 28G / rare 36G / epic 46G`。

| `item_id` | 名称 | 稀有度 | 价格 | `theme_tags` | `synergy_tags` | `stat_mods` | 游戏内精简描述 |
| --- | --- | --- | ---: | --- | --- | --- | --- |
| `pocket_sundial` | 铜制怀表日晷 | `common` | 28 | `["common"]` | `["producer", "support"]` | `{"sun_efficiency": 0.12, "plant_hp_pct": -0.06}` | 产阳+12% / 生命-6% · 白昼/黎明初阳+35☀；黄昏/黑夜全卡初冷-25%；扎营候时额外+20G |
| `steady_gloves` | 镇定园艺皮套 | `common` | 28 | `["common"]` | `["defender", "support"]` | `{"attack_speed_pct": 0.08, "sun_efficiency": -0.06}` | 攻速+8% / 产阳-6% · 背水稳手时间0.45s→0.18s；每战首铲返100%阳、首移回满血并加速3s |
| `blood_petal_brooch` | 绯红残瓣胸针 | `rare` | 36 | `["common"]` | `["bomber", "shooter"]` | `{"damage_pct": 0.14, "plant_hp_pct": -0.08}` | 伤害+14% / 生命-8% · 每缺1♥全队暴击+4%/暴伤+8%；1♥下每幕首漏前爆击最左3僵120伤并击退 |
| `prism_monocle` | 折光单片镜 | `rare` | 36 | `["common"]` | `["shooter", "homing"]` | `{"crit_chance": 0.10, "attack_speed_pct": -0.05}` | 暴击+10% / 攻速-5% · 穿透/弹射每跳伤+15%(上限+45%)；1♥稳手精准种植本战暴击+15% |
| `monsoon_conch` | 季风海螺笛 | `epic` | 46 | `["common"]` | `["aquatic", "frost"]` | `{"attack_speed_pct": 0.15, "damage_pct": 0.10, "plant_hp_pct": -0.10}` | 攻速+15% / 伤害+10% / 生命-10% · 随季节换效：春费-15☀、夏感电+35%、秋雾穿透暴击+12%、冬每10s冻结1僵 |
| `hourglass_bell` | 逆时沙漏铃 | `epic` | 46 | `["common", "mist_night"]` | `["mushroom", "carrier"]` | `{"harvesting": 18.0, "damage_pct": 0.12, "sun_efficiency": -0.10}` | 脑收益+18 / 伤害+12% / 产阳-10% · 开局可免费刷1次手牌CD；护盾壳/载体破损回推1.5格僵70px并返35☀(冷20s) |

> 本批 6 件饰品对 11 个 `synergy_tags` 的补充分布：`support +2`、`shooter +2`、`producer +1`、`defender +1`、`bomber +1`、`homing +1`、`aquatic +1`、`frost +1`、`mushroom +1`、`carrier +1`，全面衔接时间、背水、护盾壳与季节流派。

### 2. 单体机制、接线钩子与抠图内孔预判

| 饰品 ID | 核心触发与代码钩子 | 美术造型与 `punch_ring_holes` 预判 |
| --- | --- | --- |
| `pocket_sundial` | 入战读取 `RunTimeService.resolve_time_of_day()` 发放初阳或缩减首轮卡冷；`MapEventService` 的 `camp_wait` 分支检测持有后 `+20G` | 复古翻盖黄铜怀表嵌迷你三角日晷针 · `punch_ring_holes = True`（抠透顶部表环内孔） |
| `steady_gloves` | `LastStandService.get_steady_duration(rd)` 缩短至 `0.18s`；`BattlePlacementHelper.shovel_plant_at()` 首铲返 `100%`；禅境手套首次移位回满血并挂 `3s` 加速 factor | 缝线厚实橄榄棕园艺皮手套配金属腕扣 · `punch_ring_holes = False`（实心皮套） |
| `blood_petal_brooch` | `StatPipeline.get_total_stats()` 按 `maxi(0, max_lives - run_lives)` 叠加暴击与暴伤；漏怪判定前若 `is_active` 且本幕未触发（记于 `run_modifiers["brooch_saved_act"]`），爆击最左 3 僵 `120` 伤并击退 `90px` | 暗金底座嵌三片半透明绯红发光花瓣胸针 · `punch_ring_holes = False`（保护高光晶面） |
| `prism_monocle` | `ProjectileBase._hit_zombie()` 追踪 `pierce_hops` 元数据叠加 `minf(0.45, hops * 0.15)` 增伤；`BattlePlacementHelper` 判定 `1♥` 且稳手精准落子时给新植物挂 `prism_focus_crit = 0.15` 元数据 | 细黄铜链条连接的水晶单片镜 · `punch_ring_holes = True`（抠透细链弯曲环孔，保护镜片高光） |
| `monsoon_conch` | 按 `RunTimeService.get_state(rd)["season_index"]` 分支：春减水生/向阳卡费 `15☀`；夏放大潮湿/水坑/雷击伤害 `×1.35`；秋雾中全弹穿透且暴击 `+12%`；冬减速延长 `+1.2s` 且每 `10s` 冻结最前 1 僵 `1.5s` | 螺旋状珍珠青蓝海螺缠绕金线与小冰晶 · `punch_ring_holes = False`（保护壳面珍珠反光） |
| `hourglass_bell` | 波次重置标志 `wave_hourglass_reset_ready = true` 与 `wave_hourglass_icd = 0.0`；`BuildCombatEngine` / 壳破钩子检测 `shell` 或 `carrier` 死亡时触发局部回推 `70px`、`+35☀` 并置 `20s` 冷却 | 青铜铃身中间嵌迷你发光金沙漏 · `punch_ring_holes = True`（抠透顶部悬环孔洞） |

---

## 五、工程落地边界、美术管线与验收计划

### 1. 架构隔离与红线守卫
- **新增纯静态 `RefCounted` 服务**（均严守 ≤ 300 行、零 Autoload 静态引用，兼容 `tools/validate_data.gd`）：
  - `scripts/roguelike/feature_item_effects.gd`（`FeatureItemEffects`）：集中承载本批 6 件饰品的钩子计算，风格对齐 [dlc_item_effects.gd](../../scripts/roguelike/dlc_item_effects.gd)；
  - `scripts/zombies/zombie_season_traits.gd`（`ZombieSeasonTraits`）：集中承载 4 只新僵尸的报时、冰棒车、随身雾、蒸汽爆裂逻辑。
- **共享资源只读契约**：植物、僵尸、饰品的全部 `.tres` 仅保存基础配置，运行期动态状态（如蓄潮层数、折跃跳数、本幕是否救场）统一置于实例字段、`meta` 或 `run_modifiers`。
- **防爆行与零多余信号**：不向已达 300 行的 `run_save_service.gd`、`298` 行的 `placement_preview.gd` 或 `295` 行的 `weather_catalog.gd` 塞业务逻辑；`EventBus` 维持 `11/15` 信号（`0` 新增）。
- **植物家族注册**：在 [plant_family_service.gd](../../scripts/roguelike/plant_family_service.gd#L6-L22) 的 `FAMILY_OF` 中补入 5 株新植物的映射。

### 2. 美术管线对接（`pvz-gemini-art-pipeline`）
- **批次 A（6 件饰品图标）**：参考 `ref_item_style` 纯白底 `1536×1536` 生成，经 `ingest_gemini_batch.py` 抠图缩放至 `128×128`（`pad=8`），按上表设定 `punch_ring_holes`，归档至 `assets/items/generated/<item_id>.png`。
- **批次 B（5 株新植物立绘/动画帧）**：统一粗黑卡通描边与亮暖色调，单独为 `sundial_bloom` 准备昼/夜两套贴图，`thorn_shell` 准备完整/裂纹两套壳态。
- **批次 C（4 只新僵尸立绘与破甲态）**：统一面朝左 3/4 侧面、全身不裁边，重点验收 `clockwork_pendulum`（戴闹钟帽 vs 脱帽）、`heat_mirage_vendor`（完整推车 vs 破车）、`fog_bell_ringer`（提灯 vs 惊慌）、`frost_breather_chef`（完整霜锅 vs 裂锅喷汽）。

### 3. 渐进实装排期
- **Batch 1（先行落地 · 收益最高）**：6 件特色饰品（`FeatureItemEffects`）+ `sundial_bloom`（日晷向日花）+ `thorn_shell`（荆棘琥珀壳）。
- **Batch 2（阵地与背水扩展）**：`tidal_snapper`（潮汐夹壳莲）+ `prismatic_reed`（折光棱镜草）+ `time_mushroom`（沙漏时菇，深度联动 `LastStandService`）。
- **Batch 3（季节敌军闭环）**：`clockwork_pendulum`、`heat_mirage_vendor`、`fog_bell_ringer`、`frost_breather_chef` 4 只特色僵尸及 `EncounterSquadCatalog` 编队入池。

### 4. 验收测试标准
- **静态与数据校验**：`tools/validate_data.gd` 通过，全部 `.tres` 字段齐全、图标路径有效；`balance_p0_test.gd` 校验 6 件新饰品满足 `synergy_tags.size() == 2` 及稀有度定价区间。
- **专项逻辑测试**：
  - `sundial_bloom` 昼产阳+光环 / 夜穿透破雾切换正确；
  - `tidal_snapper` 陆水皆可种、雨/水格蓄潮速度翻倍并正确击退；
  - `prismatic_reed` 最多 3 跳且伤害递增不死循环；
  - `thorn_shell` 套壳互斥、反伤穿甲、碎壳 `3×3` 迸刺与内株攻速加成；
  - `time_mushroom` 在 `1♥` 背水下 `3×3` 区域免 `0.45s` 稳手；
  - 4 只新僵尸克制触发正确（磁力吸钟、火融冰棒车不甩怪、破雾惊慌易伤、火炸霜锅融冰道）；
  - `blood_petal_brooch` 救场每幕仅 1 次、`hourglass_bell` 回溯受 `20s` 内置冷却保护。
- **无头全量门禁**：
```powershell
powershell -ExecutionPolicy Bypass -File .agents/skills/godot-headless-qa/scripts/qa_check.ps1
```
