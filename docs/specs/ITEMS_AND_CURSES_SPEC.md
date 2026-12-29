# 特色饰品、稀世爽剧引擎与 Boss 临终诅咒规格

> **状态**：已实装基线（合并自 `DLC_ITEMS_V1.md` 与 `POWER_AND_CURSE_ITEMS_V1.md`；现行饰品总数已进一步扩展，最新数据以 `resources/items/*.tres` 与 `validate_data.gd` 为准）  
> **约束**：严格遵守 [AGENTS.md](../../AGENTS.md)（脚本 `≤ 300` 行、`EventBus` 信号 `≤ 15`、共享 `.tres` 只读、零 Autoload 静态依赖）。

---

## 1. 高协同 DLC 饰品（6 件 · `DlcItemEffects`）

> 资源：`resources/items/{anchor_amulet,spore_bell,lotus_cradle,amber_lure,lucky_dice,hail_anvil}.tres`  
> 实现：[dlc_item_effects.gd](../../scripts/roguelike/dlc_item_effects.gd)（严格遵循「1 正 + 1 负 + 1 机制 + `synergy_tags == 2`」契约）

| ID | 名称 | 稀有度 / 价 | `synergy_tags` | 属性修正 | 核心局内机制与抠图策略 |
| --- | --- | --- | --- | --- | --- |
| `anchor_amulet` | 镇海船锚符 | `common` / 28G | `aquatic`, `defender` | 血 `+18%` / 速 `-5%` | 水格/水坑僵易伤 `×1.18`（接 `WeatherTrinketHelper`）；撒网/震停/骨寒等 `attack_timer` 延迟减半（`×0.5`）。`punch_ring_holes=True` |
| `spore_bell` | 唤菌铜铃 | `common` / 28G | `mushroom`, `support` | 收获 `+12` / 血 `-6%` | 每战首株菌菇返 `+25☀`；每 3 株在场菌菇全队暴击 `+3%`（封顶 `+18%`）。`False` |
| `lotus_cradle` | 浮翠莲座 | `rare` / 36G | `carrier`, `producer` | 产阳 `+14%` / 血 `-8%` | 载体/南瓜壳内植物伤 `×1.20`、攻冷 `×(1/1.12)`；种下载体返 `+10☀`。`False` |
| `amber_lure` | 琥珀诱蜂哨 | `rare` / 36G | `homing`, `shooter` | 暴击 `+10%` / 血 `-8%` | 追踪/杨桃弹对最左目标（`min_x + 24px`）伤 `×1.22`；暴击 `20%` 追加 `30` 穿刺伤（`"fume"`）。`True` |
| `lucky_dice` | 戴夫的灌铅骰子 | `epic` / 46G | `support`, `producer` | 暴击 `+12%` / 收获 `+15` / 血 `-10%` | 战后确定性掷 1–6 点：`1-2` `+25☀`、`3-4` `+18G`、`5` 本幕攻速 `+4%`（上限 `24%`）、`6` 大吉（`+50☀/+25G/随机卡+1EXP`）。`False` |
| `hail_anvil` | 寒霜锻铁砧 | `epic` / 46G | `frost`, `hardy` | 血 `+25%` / 伤 `+10%` / 阳 `-10%` | 全队免疫随机冰雹砸伤；累计承伤满 `250` 在最近活僵头顶召冰雹（`35` 冰伤 + `35%` 减速 `1.5s`）。`False` |

---

## 2. 稀世爽剧引擎饰品（6 件 · `PowerCurseItemEffects`）

> 实现：[power_curse_item_effects.gd](../../scripts/roguelike/power_curse_item_effects.gd)；全部带高上限软封顶，支持通过高价商店池、精英/秘藏大奖、逆境加冕保底刷新及黑市恶魔契约获取。

| `item_id` | 名称 | 稀有度 / 价 | `synergy_tags` | 核心缩放上限 | 机制摘要 |
| --- | --- | --- | --- | --- | --- |
| `gilded_metronome` | 黄金节拍器 | `legend` / 64G | `producer`, `shooter` | 攻速 `+140%` | 每 10G 攻速 `+3.5%`；`≥150G` 每第 5 发必爆 `1.5×` 黄金弹掉 `+1G`（战限 `30G`） |
| `botanist_codex` | 植物学全书 | `legend` / 66G | `support`, `producer` | 伤 `+72%` / CD `-36%` | 每带 1 种不同卡伤 `+6%`；总星阶每 3 阶 CD `-4%`；`≥3` 张 4 阶全卡 `-15☀`（保底 `25☀`） |
| `overdrive_prism` | 溢爆光棱镜 | `legend` / 62G | `shooter`, `homing` | 按暴击溢出 | 暴击 `+25%`；超 `100%` 每 `1%` 转 `+2.5%` 暴伤并触发超级红暴（`1.2` 格 `40%` 溅射） |
| `reaper_sickle` | 狂宴收割镰 | `epic` / 56G | `bomber`, `shooter` | 永久伤 `+90%` | 每累计击杀 20 僵伤 `+2%`；`1.5s` 连杀 3 僵触发 `4s` 攻速 `+35%` 并 `+15☀`（冷 `6s`） |
| `collector_crown` | 万宝博物冠 | `legend` / 68G | `support`, `defender` | 伤`+80%`/速`+60%`/血`+100%` | 每件其他饰品/圣物伤 `+4%`/速 `+3%`/血 `+5%`（计 20 件）；**每件诅咒按 2 件计** |
| `sun_supernova` | 超新星聚阳核 | `epic` / 58G | `producer`, `bomber` | 每 `50☀` 1 发 | `≥300☀` 时每收 `50☀`（满阳亦计），在最高血僵头顶降 `220` 真伤耀斑 + `3s` 灼烧 + 微震屏 |

---

## 3. Boss 临终诅咒系统（5 道诅咒 · `BossCurseService`）

> 实现：[boss_curse_service.gd](../../scripts/roguelike/boss_curse_service.gd)；资源均标记 `is_curse = true`，**严格隔离出普通商店、宝箱与常规精英随机池**，`synergy_tags` 留空。

### 3.1 五道高压诅咒

| `item_id` | 名称 | 核心诅咒规则 |
| --- | --- | --- |
| `curse_iron_carapace` | 铁壁冥甲咒 | 无甲僵额外获 `120` 临时骨甲；有甲僵护甲 `×1.50`；非穿透直射对甲伤 `-15%` |
| `curse_warlord_horn` | 血战号角咒 | 下一幕大地图精英节点 `+3`；普通战旗帜波 `60%` 概率额外空降 1 只精英头领 |
| `curse_tax_collector` | 贪婪税吏契 | 每战初阳 `-50☀`（保底 `50☀`）；商店与刷新涨价 `+25%`；战后扣缴金币 `12%` |
| `curse_frost_shackle` | 寒枷滞冷咒 | 全卡冷却 `+25%`、首波准备 `-2.5s`；植物阵亡时对应卡槽额外冰封 `4s` |
| `curse_chaos_eclipse` | 蚀月狂潮咒 | 僵尸移速 `+15%`；取消晴朗天气，必进高危气象且加速切换 |

### 3.2 获取、Boss 专属映射、净化与逆境加冕

- **获取双通道**：① 黑市/恶魔契约奇遇事件（免费选稀世爽剧饰品 + 挂载 1 道随机未持有诅咒）；② 高难度击败阶段 Boss 触发临终诅咒：
  - `casual` / `normal`：**不触发**；
  - `hard`：必触发 1 道专属临终诅咒（可商店 `60G` 或营地净化）；
  - `nightmare` / `Ascension ≥ 5`：强化触发，**禁商店买断净化**（仅休整营地可净化），逆境加冕金币翻倍。
- **9 位阶段 Boss → 专属诅咒映射**（已持有则用 `RunRngService` 从未持有池去重补抽）：
  - Act I：`a1_football_captain` → `curse_warlord_horn`；`a1_catapult_siege` → `curse_tax_collector`；`a1_disco_duke` → `curse_chaos_eclipse`
  - Act II：`a2_zomboni_emperor` → `curse_frost_shackle`；`a2_spider_queen` → `curse_iron_carapace`；`a2_jack_overlord` → `curse_chaos_eclipse`
  - Act III：`a3_gargantuar_king` → `curse_iron_carapace`；`a3_baiguling_marshal` → `curse_warlord_horn`；`a3_dancing_duke` → `curse_frost_shackle`
- **逆境加冕**：每带 1 道诅咒击破阶段 Boss，立即奖励 `+60G`（`nightmare`/`Asc≥5` 为 `+120G`）、本幕脑细胞倍率 `+25%`，下一幕首个商店或秘藏宝箱保底刷 1 件未拥有稀世爽剧饰品。
- **UI 与数据契约**：诅咒在持有栏与图鉴统一用暗紫裂纹框；净化按钮禁括号说明。`ItemData` 新增向后兼容 `@export var is_curse: bool = false`；瞬态计数存 `RunData.run_modifiers`；`EventBus` 零新增信号。
- **专项回归**：[power_curse_items_suite.gd](../../tools/tests/power_curse_items_suite.gd)（`PC-1 ~ PC-8`）。
