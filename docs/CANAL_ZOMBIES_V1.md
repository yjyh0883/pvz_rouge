# 运河泳池专属僵尸设计（pool_canal · 5 种）

> 对应地图：`resources/maps/pool_canal_5row.tres`（5 行 × 9 列运河泳池，中路第 3 行为水路，`terrain_preset = "pool_canal"`）
> 阵容图：`docs/images/canal_zombies_lineup.png`

![运河泳池专属僵尸图鉴](images/canal_zombies_lineup.png)

## 1. 设计目标

- 突破普通 / 路障 / 铁桶 / 巨人四类常规模板，每种新僵尸拥有独立剪影、独立立绘与独立机制。
- 美术延续原版 PvZ1 的赛璐璐厚描边、灰绿皮肤、夸张大眼与「一个标志性道具即一眼认出」的辨识度（如铁桶、路障、橄榄球头盔的读图逻辑）。
- 5 种僵尸覆盖 5 个不同战术位：**干扰（撒网封口）/ 护甲反噬（锚碎暴走）/ 群体增益（集合哨）/ 地形特化（水路潜行）/ 中距压制（鱼叉突刺）**，不出现功能重复。

## 2. 阵容一览

| ID | 名称 | 视觉记忆点 | 定位 | HP | 护甲 | 移速 | 啃食伤 | 啃食 CD | 威胁值 | 脑细胞 | 行偏好 | 标签 |
|---|---|---|---|---:|---:|---:|---:|---:|---:|---:|---|---|
| `canal_netter` | 拖网渔夫僵尸 | 亮黄油布雨衣 + 宽檐渔夫帽 + 拖大渔网（网里有海藻/鱼骨/锈罐/橙色浮球） | 干扰：封停植物攻击 | 240 | — | 44 | 12 | 1.0 | 26 | 22 | 水陆两栖 | `aquatic` |
| `canal_sailor` | 船锚水手僵尸 | 蓝白横条纹海魂衫 + 水手帽 + 红领巾 + 扛生锈大船锚 | 重甲前排：碎锚后暴走 | 280 | 360 | 33 | 24 | 1.35 | 46 | 38 | 水陆两栖 | `aquatic` |
| `canal_lifeguard` | 救生哨手僵尸 | 红檐白遮阳帽 + 红色无袖背心 + 白短裤 + 人字拖 + 红白救生圈 + 银哨子 + 白防晒鼻 | 群体辅助：集合哨提速 | 200 | 160 | 56 | 10 | 0.95 | 30 | 24 | 水陆两栖 | `aquatic` |
| `canal_diver` | 铜盔深潜僵尸 | 老式黄铜球形潜水头盔 + 圆窗里的发光绿脸 + 波纹软管 + 背后黄铜气瓶 + 水草铅靴 | 水路特化：抗减速 + 水路加速 | 320 | — | 46 | 16 | 1.1 | 38 | 30 | 仅水路 | `aquatic` |
| `canal_harpooner` | 鱼叉手僵尸 | 深青针织渔夫帽 + 橄榄绿破旧毛衣 + 棕色背带裤胶靴 + 带倒刺长木鱼叉 | 中距压制：越距突刺 | 300 | — | 24 | 50 | 0.5 | 35 | 24 | 水陆两栖 | `aquatic` |

> 共同点：均为 `theme_tags = ["aquatic"]`，只在追加了 `aquatic` 查询标签的水路场景（`pool_canal` 等 `allow_water` 场景）出现，不污染常规刷怪池；除 `canal_diver`（`lane_affinity = "water"`）外均显式声明 `lane_affinity = "both"`。
> 其中 2 种护甲僵尸 `canal_sailor` 与 `canal_lifeguard` 具备独立的无甲态立绘（`walk_alt` / `eat_alt`）。

## 3. 单体设计

### 3.1 拖网渔夫僵尸 `canal_netter` — 撒网束缚 `net_bind`

- **造型**：亮黄色油布雨衣（原版潜水员/雨靴式的亮色块，在一片灰绿里最抓眼）、宽檐渔夫雨帽、微驼背前倾，身后拖一张比身体还大的旧渔网，网中可见海藻、鱼骨、锈罐和一只橙色浮球。整条拖网构成「面朝左、尾巴朝右」的非对称剪影。
- **机制**：每 6 秒向身前 8–150px 内最近的**非陷阱**植物撒网，使其 `attack_timer += 2.0`（植物攻击计时被推迟约 2 秒，相当于封口一轮输出），并伴随土黄色气泡圈与「撒网束缚!」飘字。无目标时 0.8 秒后重试。
- **定位**：低威胁、低血量（240）的节奏破坏者，逼迫玩家在关键火力点前补第二层输出。
- **克制**：高坚果 / 坚果挡网；远程集火；陷阱类植物不受影响。

### 3.2 船锚水手僵尸 `canal_sailor` — 锚碎暴走 `anchor_break`

- **造型**：蓝白横条纹海魂衫、白色水手帽、红领巾，整体比普通僵尸更壮实；肩上扛着一只比人还高的生锈大铁锚（锯齿锚爪、锈迹斑驳），铁链缠在锚杆上。船锚即护甲，也是整张图的第一识别点。
- **机制**：
  - 持锚时为护甲状态（`is_armored = true`, `armor_health = 360`），使用带锚的 `walk/eat` 图集。
  - 护甲破损瞬间触发「锚碎暴走!」：`speed_factors` 写入 `anchor_rage = 1.40`（永久 +40% 移速），并让同排前方 0–150px 内植物 `attack_timer += 1.0`（被落锚震停 1 秒），带震屏与土褐色气泡圈。
  - 破甲后切换为无锚态 `walk_alt / eat_alt`（生成独立无锚立绘）；半血掉臂仍保留无甲动画。
  - 护甲打击音效 `hit_metal`，碎甲片颜色 `Color(0.58, 0.42, 0.28)`（锈铁色），碎甲部件 `canal_sailor_{dmg1,dmg2,broken}.png` 三级递进。
- **定位**：前排重甲，打掉护甲反而「解锁」狂暴，是「要不要先控后打」的决策点。
- **克制**：磁力菇吸锚（`strip_metal_armor`）；寒冰减速拖慢暴走节奏；高坚果挡在前排吸收震停。

### 3.3 救生哨手僵尸 `canal_lifeguard` — 集合哨 `lifeguard_whistle`

- **造型**：红檐白遮阳帽（大帽檐压低）、红色无袖背心、白短裤、人字拖，腰套红白相间救生圈（救生圈即护甲）；右手捏着银色哨子放在嘴边吹哨，鼻尖涂着白色防晒霜、脸颊通红。
- **机制**：
  - 护甲 `armor_health = 160`（塑料救生圈，`hit_plastic`，碎甲片红白塑料色），破甲后切换为无圈态 `walk_alt / eat_alt`。
  - 非啃食且 `x ≤ 1240` 时每 8 秒吹哨：通过 `ZombieSpatialCache.get_near_rows(tree, row, 1)` 找到 240px 内的同行及相邻行同伴（不含自己），写入 `speed_factors.set_factor("whistle_rally", 1.22)` 并设置 `trait_state["whistle_buff_t"] = 3.0`；`ZombieDlcTraits.process_state` 每帧为所有僵尸衰减该计时，到期后把因子清回 1.0。伴随橙黄色大光环与「集合哨!」飘字。
  - 若周围没有同伴则 1.2 秒后重试（不浪费 8 秒冷却）。
- **定位**：高移速（56）、低血量的辅助核心，把整波僵尸的推进节奏拉快，是「优先点杀」目标。
- **克制**：狙击/大喷菇/樱桃炸弹优先点杀；范围伤害清掉被提速的集群。

- **V2 实装更新**：8 部件重烘焙 16 帧足底锁定行走，128 帧图集（3200×2160、每格 200×180）。有甲/破甲及断臂的行走、啃食、吹哨 12 组动作；保留原手绘有甲与破甲啃食。吹哨停步 0.8 秒，第 0.3 秒（F03）触发原先 240px 内同路及相邻行友军 +22% 移速 3 秒，冷却 8 秒。无友军不空吹；死亡中断，眩晕暂停。身上救生圈破裂后不再复现，断臂状态不长回手臂。源部件保存在 tools/art_source/canal_lifeguard，可重复烘焙。

### 3.4 铜盔深潜僵尸 `canal_diver` — 铜盔潜行 `brass_deep`

- **造型**：老式黄铜球形潜水头盔（铆钉、皮质视窗框、顶部泄压阀），正面圆窗里的绿脸是小鬼僵尸（Imp）的大眼咧嘴笑脸，双眼发出幽光；头盔右侧接出波纹软管连到背后的黄铜气瓶；深蓝帆布潜服、厚重铅靴上缠着水草。整体是矮胖的圆润剪影，与细长型僵尸区分明显；无盔裸态为小鬼僵尸（Imp）大头，与矮胖身材的比例相配。
- **机制**：
  - `lane_affinity = "water"`：只走水路（`RowSpawnSelector.resolve_zombie_affinity` 判为 `water`）。
  - `adjust_slow_amount` 返回 `amount * 0.50`：冰系/减速效果减半（铜盔内是循环温水）。
  - `process_state` 中若 `ZombieGadgetHelper.is_on_water_or_puddle(zb)` 为真，则写入 `speed_factors.set_factor("brass_deep", 1.18)`，否则清回 1.0——在水路中额外 +18% 移速。
- **定位**：水路专属精英型肉盾（HP 320），威胁值 38（仅次于船锚水手），专门惩罚「水路只放一排荷叶豌豆」的偷懒布防。
- **克制**：猫尾草（跨行追击点杀）、荷叶 + 高坚果拦停 + 地面火力、或樱桃炸弹等爆破植物瞬杀。

### 3.5 鱼叉手僵尸 `canal_harpooner` — 中距突刺 `harpoon_reach`

- **造型**：深青色针织渔夫帽（压到眉毛）、橄榄绿破旧高领毛衣、棕色背带裤配高筒胶靴，双手横握一杆比人还高的长木鱼叉，叉头是带倒刺的锈铁尖。横置长杆让其剪影在 5 种中最宽、最具攻击指向性。
- **机制（实装 V2）**：非啃食状态下每 2.8 秒寻找前方 52–132px 内最近的非陷阱植物；停步蓄力 0.35 秒，再突刺造成 `90.0 × custom_dmg_mult` 伤害，收杆 0.40 秒后继续移动。突刺按真实命中时的同路外层目标重判，南瓜头和前方坚果拦截，不绕过贴身前排；地刺等陷阱不作为目标。无目标时 0.5 秒重试。
- **定位**：T2 强敌，水陆两栖。当前平衡资源为 300 HP、24 移速、50/0.5 秒近战、威胁 35；保留已有运河刷新池和强度预算，不新增免费生成。
- **克制**：高坚果/南瓜头吃下正面突刺；地刺和远程集火仍可伤害鱼叉手。眩晕暂停蓄力，击杀直接终止突刺；击退至有效距离外可使突刺落空。
- **动画**：现有 8 帧持叉动作独立注册为非循环技能序列，蓄力、命中、收杆随战斗时间推进；步行和近战动画仍独立。

## 4. 刷怪与接入点

| 接入点 | 说明 |
|---|---|
| `resources/zombies/canal_*.tres` | 5 份 `ZombieData` 资源（`uid://zombie_canal_*`），包含上表数值、`trait_id`、`lane_affinity`、`theme_tags` |
| `scenes/zombies/canal_*.tscn` | 5 个场景（基名 = `zombie_id`，`uid://canal_*_scene`） |
| `scripts/zombies/zombie_dlc_traits.gd` | 新增 `on_spawn / process_state / on_armor_broken` 分支与 `_process_net_bind / _process_lifeguard_whistle / _process_harpoon_reach / _find_plant_ahead` |
| `scripts/zombies/zombie_extended_traits.gd` | `on_spawn` 末尾接入 `ZombieDlcTraits.on_spawn`；`process_state` 末尾在 `ZombieSiegeTraits` 之前接入 `ZombieDlcTraits.process_state` |
| `scripts/zombies/zombie_dlc_catalog.gd` | `DEATH_BASE_ALIAS`、`NO_HEAD_DROP`、`ARMOR_STYLE`、`PART_FILE_MAP`（护甲部件）、`get_layout` 5 个 case |
| `scripts/zombies/zombie_visual_assets.gd` | `skip_lh` 追加 5 个 id（死亡走 `assets/zombies/<id>/die/`，不回退 basic 无头走路） |
| `scripts/roguelike/map_encounter_builder.gd` | `_get_zombie_trait_label` 新增 5 条词条标签（撒网封口 / 锚甲·碎锚暴走 / 集合哨加速 / 水路·铜盔抗减速 / 中距鱼叉突刺） |
| `scripts/roguelike/deck_advisor.gd` | 新增 5 条弱点提示 |
| `scripts/roguelike/travel/travel_round_director.gd` | `_fill_entries` 对 `pool_canal` 追加 `aquatic` 查询标签；`_build_preview` 的词条标签改为调用 `MapEncounterBuilder._get_zombie_trait_label` |
| 刷怪方式 | 不新增 squad（保持 `EncounterSquadCatalog.SQUADS.size() == 8` 断言）；通过 `fill_themed_budget` 的 `disrupt_pool`（约 15% 预算）自然进入运河泳池波次 |

## 5. 美术与图集管线

- **风格参考**：原版 PvZ1 白底贴图（路障僵尸、旗帜僵尸、铁桶僵尸）作为 `image_edit` 参考图，统一灰绿皮肤、粗黑描边、高饱和道具配色的原版质感。
- **生成**：逐张生成 1536² 白底立绘 7 张——5 个主态 + `canal_sailor_bare.png`（无锚态）与 `canal_lifeguard_bare.png`（无圈态）。
- **批处理**：`tools/process_canal_zombies.py` 复用 `.agents/skills/pvz-gemini-art-pipeline/scripts/ingest_gemini_batch.py` 的 `remove_white_background(max_work_dim=800, punch_ring_holes=True)` 做白底与封闭内孔抠图；按各僵尸身高基准 `target_h` 统一缩放（`CELL_H = 180`、`pos = [0.0, -29.6]`、脚底对齐 `y = 37.5`），护甲僵尸的 `bare` 态锁定本体高度并对齐锚点；用 4 帧轻微位移/旋转生成 `walk` / `eat` 行（护甲僵尸另加 `walk_alt` / `eat_alt`）；`die/` 使用无甲态并对画布做对称外扩避免旋转裁切，输出 8 帧旋转渐隐倒地序列（12fps，约 0.67s）。
- **部件**：`assets/zombies/parts/canal_{netter,sailor,lifeguard,diver,harpooner}_{head,arm}.png`（56×56 头、28×52 臂），护甲僵尸另有 `canal_{sailor,lifeguard}_{dmg1,dmg2,broken}.png`（68×82，按受损程度压暗降饱和）。
- **图集文件**：`assets/zombies/<id>/{sheet.png, sheet.json, die/frame_00..07.png}`；`sheet.json` 的 `pos = [0.0, -29.6]`、`scale = [0.78, 0.78]`。

## 6. 测试与验收

- `tools/tests/test_runner.gd` `_suite_new_zombies()` 第 11 节新增运河僵尸回归：
  - 5 个僵尸注册、场景存在、`aquatic` 标签、不在常规池（`base_pool_ids`）；
  - `walk / eat` 行与倒地 `die` 序列、专属 `head_part / arm_part`；
  - `canal_sailor` / `canal_lifeguard` 的 `walk_alt / eat_alt` 与碎甲部件；
  - `canal_diver` 判定为 `water`、`canal_netter` 判定为 `both`；
  - 撒网（`attack_timer` 被推迟且进入 6 秒冷却）、锚碎暴走（`walk_alt` + 提速 ≥1.35 + 砸停植物）、半血断臂保留无甲动画；
  - 集合哨（同伴提速 ≥1.15，3 秒后回落 ≤1.02）、铜盔水路提速 / 上岸恢复 / 减速抗性 50%；
  - 鱼叉中距突刺（100px 外戳掉 >15 HP）。
- 验收状态：
  - `validate_data.gd`：PASS（35 植物、36 僵尸、6 流派、41 饰品、3 主题、4 地图）。
  - `qa_check.ps1`：静态约束 / 导入 / 数据校验 / 场景冒烟 4 步通过；全量测试 1261 通过，唯一失败项为工作区既有事件扩充改动导致的旧断言（`P3-5` 期望事件 18 个，实际 21 个），与本次运河僵尸无关。

## 7. 已知局限与后续可选

- 5 个运河僵尸暂无 `*_armless` 断臂图集行；半血掉臂会飞出专属 `canal_*_arm.png` 部件，身体动画沿用当前 `walk / walk_alt`。
- 图集 `pos / scale` 按躯干比例估算，未在游戏窗口内做逐帧对齐微调；如需精修可运行时截图对照后调整 `sheet.json` 或 `ZombieDlcCatalog.get_layout`。
- 未新增专属 squad / Boss；后续如需强化存在感可在 `EncounterSquadCatalog` 补运河专属编队。
## V3 正式图集与动作联动（2026-12-23）

- 拖网渔夫：保留经审核的 56 帧成熟图集；8 件新候选部件和断臂保存在独立源目录，不将其误称为现图集的原始部件。
- 船锚水手：128 帧，完整双爪锚，250×180 基础帧与 304×244 高格持锚攻击/砸锚/锚碎帧的中心到脚均为 84px；第三次攻击呈现砸锚动画但伤害不变，锚碎当帧掉出部件，原破甲暴走及破阵效果保留。
- 铜盔深潜：208 帧，戴盔头槌在 F06 触发原近战伤害并播放金属撞击；脱盔后用同一张脸啃咬，入潜/潜泳/浮出仅为显示状态，保留水路加速/护甲/抗减速，无潜水免疫。断臂各姿态一致。
- 鱼叉手：64 帧，16 帧步态、手绘啃食和 8 帧突刺，断臂切换单手握叉；突刺既有伤害、距离和前排判定不变。新三只图集全部源文件保存在 tools/art_source，足底锁定行走不叠加程序摆动。
- 新铜盔/水手/鱼叉/吹哨的死亡使用死亡时的当前帧塌陷，避免旧死亡图恢复头盔/手臂/船锚；保留旧 die 资源供兼容，但不用于实际新图死亡。
