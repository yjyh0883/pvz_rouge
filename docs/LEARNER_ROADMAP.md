# PVZ Roguelike 个人学习版实施路线

> **前提**：本项目定位为**个人学习项目**，目标是「完整跑通一个塔防 + 肉鸽的玩法闭环 + 掌握 Godot 工程能力」，**不追求复刻原版 PvZ1 的内容量与细节**。
> **配套文档**：`docs/PROFESSIONAL_REVIEW.md`（完整技术评审，含缺陷清单与代码补丁）
> **编写日期**：2026-09-02 · 基于 commit `a78bf5f`

---

## 0. 一句话总原则

> **先让 3 种植物 × 2 种僵尸 × 3 个关卡的组合「好玩」，再去加第 4 种植物。**
> 每加一个内容前，先问：它是让玩法变了，还是只是让列表变长了？

---

## 1. 功能取舍

### 1.1 必须保留（缺一项则玩法不成立）

| # | 系统 | 保留理由 | 最小实现 |
|---|---|---|---|
| 1 | **网格种植** | 塔防的空间决策核心 | 5×9 网格已有，只需修 `register_plant/unregister_plant` |
| 2 | **阳光经济** | 唯一的资源约束，没有它就没有取舍 | 单一结算点 + 向日葵产出 + 天空掉落（一个 15s Timer） |
| 3 | **僵尸推进 + 啃食** | 压力来源 | 修 `field` 注入即可，见评审 P0-1 |
| 4 | **子弹命中** | 反馈闭环 | 行索引 + 扫掠检测 |
| 5 | **波次调度** | 塔防的节奏感来源；没有波次 = 只是刷怪 | `WaveDirector` 三状态（备战/进攻/清剿） |
| 6 | **数据驱动配置** | **本项目学习价值最高的部分**，必须保留 | `PlantData` / `ZombieData` `.tres` 已有，保持 |
| 7 | **一局完整闭环** | 主菜单 → 地图 → 战斗 → 奖励 → 结算 → 回主菜单 | `SceneRouter` + 5 层地图 + 3 选 1 奖励 |
| 8 | **Meta 存档** | 让"一局"有意义（解锁/最高关卡/设置） | 一个 `SaveGame.tres`，`ResourceSaver` 存取 |
| 9 | **失败与重开** | Roguelike 的前提 | 生命归零 → GameOver → 回主菜单清空 Run |

### 1.2 可以简化（保留骨架，砍掉细节）

| 系统 | 原计划 | 学习版做法 | 省下的工作量 |
|---|---|---|---|
| **僵尸种类** | 4 种 + 更多 | **先留 2 种**：basic（裸）、cone（护甲，验证两层血条）。flag（加速）作为第 3 个，因为它只改一个 `speed` 字段，成本近零 | bucket 与后续僵尸延后 |
| **植物种类** | 5 种 | **先做 4 种**：peashooter(attacker) / sunflower(producer) / wallnut(defender) / snow_pea(attacker+减速)。**cherry_bomb 延后**——bomber 是唯一需要范围查询 + 延迟触发的分支，与主线不同构 | 省一套范围伤害逻辑 |
| **地图** | N 层随机生成、全连接 | **固定 5 层、每层 2~3 个节点、只连 1~2 条边**。层数写死为常量 `MAP_LAYERS = 5` | 省图布局算法与边生成 |
| **节点类型** | BATTLE/ELITE/SHOP/REST/BOSS | **只做 BATTLE / REST / BOSS**。SHOP 与 ELITE 本质是 BATTLE 的变体，等主线通了再加 | 省两套奖励池 |
| **强化系统** | 属性 + 解锁 + 道具 + 机制改造 | **只做属性强化**（4 种：攻击/攻速/费用/血量），统一走 `StatModifier`。解锁类用"完成第 N 关自动解锁"，不做随机 | 省道具系统与机制改造 |
| **环境效果** | night / low_sun / graves / fog | **只做 low_sun**（`EconomySystem` 里乘一个系数，3 行代码）。night 需要光照系统与免费植物，graves 需要障碍物系统，都延后 | 省两套子系统 |
| **打击感** | 8 项 | **先做 4 项**：受击闪白（改 `modulate`）、伤害飘字、种下弹性缩放（Tween）、命中音效。hit stop / 屏幕震动 / 粒子 / 击退延后 | 省一半时间，但保留 80% 手感提升 |
| **难度曲线** | 级别公式 + 环境组合 | **硬编码一张 5 行的表**（见 2.3），比公式更直观、更好调 | 省调参时间 |
| **UI** | 完整 HUD + 图鉴 + 统计 | **只做战斗 HUD + 奖励界面 + 主菜单**。暂停菜单已有 | 省大量 UI 工时 |

### 1.3 自制等价替代（不追求原版复刻）

| 原版内容 | 不做 | 自制替代 | 代码量 |
|---|---|---|---|
| **割草机 / 小推车** | 每路一台推车 | **保留 `lives = 5`**（已有），僵尸推家扣 1 点 | 0（已有） |
| **铲子** | 铲子道具 + 动画 | 右键点击格子 → `remove_plant()`，返还 50% 阳光 | ~15 行 |
| **卡片冷却可视化** | 灰化 + 上升遮罩 | `PlantCard` 里挂一个 `ProgressBar`，`value = 1 - 剩余/总冷却` | ~20 行 |
| **天空掉落阳光** | 独立的天降系统 | 一个 `Timer`（15s）+ 随机 x 生成 Sun 实例 | ~12 行 |
| **多种地形（泳池/屋顶）** | 独立场景与种植限制 | `terrain_blocked: Array[Vector2i]` + 现有 `Cell.set_available(false)` | ~10 行 |
| **角色动画（无素材时）** | 逐帧动画 | `Sprite2D` + Tween 做呼吸（scale 0.98↔1.02）、攻击时旋转 5°、受击时闪白。**没有素材也能看出反馈** | ~25 行 |
| **BGM** | 授权音乐 | 先静音，或用 Audacity 自制 3 音循环 | 0 |
| **BOSS** | 多阶段技能 BOSS | **"精英波"替代**：第 5 关最后一波刷 15 只僵尸 + 1 只血量 ×5 的"巨人"（复用 basic 场景，只改 `max_health` 与 `scale`） | ~8 行 |

### 1.4 明确不做（写了就是浪费）

- ❌ 联网 / 排行榜 / 成就云同步
- ❌ 多语言（只做中文，但**文案集中在一个 `strings.gd` 常量表里**，成本为零且方便后加）
- ❌ 手柄支持、触屏适配
- ❌ 移动端导出
- ❌ 编辑器插件、自定义 Inspector、配置热重载
- ❌ 通用 ECS / 组件系统 / 事件溯源
- ❌ 存档版本迁移框架（只要一个 `version: int`，不匹配就丢弃重建）

---

## 2. 实现顺序与里程碑

### 2.1 模块拆分原则

**按「变化频率」拆，不按「技术分层」拆。**

```
scripts/
├── core/          # 几乎不变（Autoload 基础设施）
│   ├── event_bus.gd
│   ├── data_registry.gd
│   ├── run_data.gd
│   ├── scene_router.gd      ← 新增（解决场景叠加泄漏）
│   └── audio_service.gd     ← S4 再做
├── systems/       # 偶尔变（规则裁决者）
│   ├── battle_director.gd   ← 由 game_manager.gd 改名重构
│   ├── wave_director.gd     ← 新增，从 level_manager 拆出
│   └── economy_system.gd    ← 新增，阳光单一结算点
├── entities/      # 经常变（内容与玩法）
│   ├── plant_base.gd
│   ├── zombie_base.gd
│   └── projectile_base.gd
├── grid/          # 很少变
├── roguelike/     # 经常变
├── ui/            # 经常变
└── debug/         # ← 新增，只有调试用，导出时排除
    ├── debug_hud.gd
    └── cheat_panel.gd
```

**关键：新增 `debug/` 目录并在导出时排除。** 个人项目里调试工具是最高 ROI 的投入，但绝不能进正式包。

```gdscript
# debug/cheat_panel.gd —— 个人项目最值得写的 60 行代码
extends CanvasLayer

func _unhandled_input(e: InputEvent) -> void:
    if not OS.is_debug_build():
        return
    if e is InputEventKey and e.pressed and not e.echo:
        match e.keycode:
            KEY_F1: RunData.current_sun += 1000        # 加阳光
            KEY_F2: _kill_all_zombies()                # 秒杀全场（测波次推进）
            KEY_F3: _toggle_debug_hud()                # 性能面板
            KEY_F4: _skip_to_next_wave()               # 跳波（测后期关卡）
            KEY_F5: _spawn_zombie_at_random_row()      # 造压力（测性能）
            KEY_F6: get_tree().reload_current_scene()  # 快速重启
```

### 2.2 里程碑表

| 阶段 | 内容 | 学习目标 | **可验证成果**（跑一遍就能确认） | 节奏 |
|---|---|---|---|---|
| **S0 地基修复** | 评审中的 P0-1 / P0-2 / P0-3 + P1-2 / P1-3 | Godot 节点树与依赖方向；信号语义分层；状态机 | ① 僵尸走到植物前**停下啃食**，血条下降<br>② 打死植物后该格**能重新种植**<br>③ 第 1 波清空 → 提示备战 → 第 2 波开始，波次数与配置一致<br>④ 种向日葵 10s 掉 1 颗阳光，**点了只加一次**<br>⑤ 拿"费用-10"强化后，豌豆射手是 **90** 不是负数 | 2~3 天 |
| **S1 战斗可玩** | 铲子、卡片冷却、生命/失败、天空阳光、low_sun 环境 | 输入处理；UI 数据绑定；状态驱动 UI | ① 放 8 株向日葵 + 6 株豌豆能守住 3 波<br>② 完全不放植物 → 5 只僵尸推家 → GameOver<br>③ 卡片变灰 + 冷却条走完才能再放<br>④ 右键能铲除并返还阳光 | 2~3 天 |
| **S2 一局闭环** | `SceneRouter`、5 层地图、3 选 1 奖励、结算、Meta 存档、环境效果接线 | 场景生命周期；资源型存档；随机与种子 | ① 主菜单 → 打完 5 关（含精英波）→ 回主菜单，**节点数没有增长**（无泄漏）<br>② 每关结束弹 3 个强化，选完立即在下一关生效<br>③ 关掉游戏重开，解锁进度还在<br>④ 用同一个 seed 跑两次，地图与奖励完全一致 | 3~5 天 |
| **S3 性能与手感** | 行索引、对象池、碰撞层、4 项打击感、渲染后端切换 | 复杂度分析；对象生命周期；渲染管线 | ① 压力场景 80 僵尸 + 100 子弹稳定 60fps（F3 面板确认）<br>② `RENDER_TOTAL_DRAW_CALLS_IN_FRAME` < 150<br>③ 关掉 HUD 数字，纯看画面也能看出"打中了" | 2~3 天 |
| **S4 合规与素材** | 素材替换、内嵌字体、音频接入、`filter` 切换 | 纹理导入管线；字体子集化；音频总线 | ① `git clone` 后**无需任何额外素材**即可运行<br>② 仓库中不存在任何原版拆包资源<br>③ 中文在非中文系统上正常显示 | 5~10 天（素材采购/自制耗时） |
| **S5 内容扩展** | 加到 8~10 植物 / 6 僵尸 / 2 环境 / 机制改造类强化 | 数据驱动的扩展成本验证 | ① 新增一种植物**只改 `.tres` + 1 个场景**，不改任何系统代码<br>② 平衡性：任何单一流派都不能无脑通关 | 持续 |

**每阶段结束打一个 Git tag**：`v0.1-playable` / `v0.2-loop` / `v0.3-feel`。个人项目最大的风险是"改着改着回不去了"，tag 是最省事的保险。

### 2.3 难度表（硬编码，替代公式）

```gdscript
# systems/wave_director.gd 或 resources/levels/level_1..5.tres
# 学习阶段不要写公式，直接写表——调参时一眼能看懂，改一个数就知道会发生什么
const LEVEL_TABLE := [
    # 关卡, 波数, 总僵尸, HP倍率, 速度倍率, 类型权重,              环境
    {lv=1, waves=2, count=8,  hp=1.00, spd=1.00, w={"basic":100},              env=[]},
    {lv=2, waves=3, count=14, hp=1.15, spd=1.05, w={"basic":80,"flag":20},      env=[]},
    {lv=3, waves=3, count=20, hp=1.32, spd=1.10, w={"basic":65,"flag":15,"cone":20}, env=["low_sun"]},
    {lv=4, waves=4, count=28, hp=1.52, spd=1.15, w={"basic":55,"flag":15,"cone":30}, env=["low_sun"]},
    {lv=5, waves=4, count=40, hp=1.80, spd=1.20, w={"basic":45,"flag":15,"cone":40}, env=["low_sun"]},  # 最后一波精英波
]
```

> 等这张表调到手感对了，再考虑提炼成公式。**先有数据，后有公式**，反过来做就是过度设计。

---

## 3. 技术方案（够用即可）

### 3.1 数据结构

| 用途 | 方案 | 为什么不用更高级的 |
|---|---|---|
| **网格** | `cells: Array[Cell]` 一维数组，`idx = row * COLS + col` | 二维 `Array[Array]` 在 GDScript 里类型标注麻烦（`Array[Array[Cell]]` 不支持嵌套静态类型），一维 + 索引计算既省事又不容易错 |
| **行索引** | `var _zombies_by_row: Array = []`，长度 5，每项是 `Array[ZombieBase]` | 不需要八叉树/空间哈希——5 行是固定维度，一维分桶就是最优解 |
| **实体查找** | 显式注册/注销（`register_zombie` / `unregister_zombie`） | 不用 `get_nodes_in_group` 全树扫描（O(n²)） |
| **数值强化** | `Dictionary[String, Dictionary[String, StatModifier]]` | 不上数据库、不上 ECS。3 层字典已经能表达"某植物某属性的修正" |
| **运行时状态** | 一律实例变量，**Resource 只读** | 见评审 P1-1：写入 Resource 会污染所有同类实例 |
| **波次配置** | `Array[Dictionary]`（先）→ `.tres`（内容多时再升级） | 5 关用常量表最快；等关卡超过 10 关再搬进 `.tres` |
| **事件** | `EventBus` 只放**跨系统**信号（≥2 个消费者，或跨场景生命周期） | 相邻两个对象之间（如 `GridManager` ↔ `Plant`）直接持有引用，**不要走总线** |

```gdscript
# 判定"要不要加信号"的三问：
# 1. 发送方和接收方能直接拿到对方引用吗？能 → 直接调用，不加信号
# 2. 接收方数量会变吗（0 个、1 个、多个都可能）？会 → 加信号
# 3. 接收方的生命周期比发送方短吗（UI 反复创建销毁）？是 → 加信号
```

### 3.2 资源组织

**保持现有目录，只做 4 处调整**：

```
pvz_rouge/
├── scripts/
│   ├── core/  systems/  entities/  grid/  roguelike/  ui/  data/  debug/
│   └── （按 2.1 重新归置，scripts/resources_data/ 改名为 scripts/data/）
├── scenes/
│   ├── dev/              # ← 新增：压力测试场景、数据预览场景
│   └── （其余保持）
├── resources/
│   ├── plants/  zombies/  upgrades/  levels/    # levels/ 目前是空的，先放常量表，S5 再搬
├── assets/
│   ├── sprites/atlas/    # 打包后的图集（入库）
│   ├── sprites/source/   # 原始帧（.gitignore）
│   ├── fonts/            # 子集化字体（入库，是必需的）
│   ├── audio/bgm/ sfx/ ui/
│   └── README.md         # ← 素材来源 URL + 协议 + 下载脚本（代替把二进制入库）
└── tools/
    ├── check.sh          # 三层自动化验证
    ├── validate_data.gd  # 数据完整性校验
    └── extract_chars.py  # 中文字体子集化
```

**命名约定（现在就定，后面改代价很高）**：

```
文件：全小写 snake_case，无中文无空格
  scripts/systems/wave_director.gd
  assets/audio/sfx/sfx_pea_hit_01.ogg

场景与数据 id 必须一一对应：
  resources/plants/snow_pea.tres  中的 plant_id = "snow_pea"
  scenes/plants/snow_pea.tscn                        ← 同名
  （DataRegistry 与 ZombieSpawner 都靠这个约定自动加载）

信号：事实用过去式，请求用 _requested
  plant_placed / plant_place_requested / plant_place_rejected

常量：全大写 + 下划线；枚举用 enum，不用字符串
```

### 3.3 调试与验证手段

**按成本从低到高，全部建议在 S0 就配上**：

| 手段 | 成本 | 检出的问题 |
|---|---|---|
| **`--headless --check-only`** | 5 秒 | 脚本/场景语法与解析错误。项目 git 历史里有 3 个 commit 是修解析错误，说明很需要 |
| **`debug/cheat_panel.gd`**（F1~F6） | 60 行 | 手动构造任意战斗状态，比反复试玩快 10 倍 |
| **`debug/debug_hud.gd`**（F3） | 40 行 | FPS / 脚本耗时 / DrawCall / 节点数 / 存活实体数 |
| **`tools/validate_data.gd`** | 80 行 | `.tres` 与 `.tscn` 配对、字段非法值、强化项引用了不存在的植物 |
| **`push_warning` 当断言用** | 0 | 每个 `get_xxx()` 返回 null 时告警，配合 `--headless` 一眼看到 |
| **Git tag 打点** | 0 | 阶段回退保险 |

```bash
# tools/check.sh —— 提交前跑，30 秒
#!/usr/bin/env bash
set -euo pipefail
GODOT="D:/dev/godot/Godot_v4.7-stable_win64.exe"

echo "[1/3] 解析检查..."
"$GODOT" --headless --path . --check-only --quit 2>&1 | tee /tmp/p.txt
grep -qE "SCRIPT ERROR|Parse Error" /tmp/p.txt && { echo "[FAIL]"; exit 1; }

echo "[2/3] 数据校验..."
"$GODOT" --headless --path . --script res://tools/validate_data.gd 2>&1 | tee /tmp/d.txt
grep -q "FAIL" /tmp/d.txt && { echo "[FAIL]"; exit 1; }

echo "[3/3] 运行时冒烟（8 秒）..."
"$GODOT" --headless --path . --quit-after 480 2>&1 | tee /tmp/r.txt
grep -qE "SCRIPT ERROR|ERROR:" /tmp/r.txt && { echo "[FAIL]"; exit 1; }

echo "[OK] 全部通过"
```

**把第 1 步挂到 `.git/hooks/pre-commit`**，这是个人项目里性价比最高的自动化。

**调试场景（S3 建）**：`scenes/dev/stress_test.tscn`，一键生成 80 僵尸 + 45 植物，用来验证性能改动有没有真的生效。没有它，性能优化全是"感觉快了"。

---

## 4. 风险与注意事项

### 4.1 素材与版权：边界在哪

**当前 `素材/` 与 `植物大战僵尸素材包.zip` 是 PopCap/EA《植物大战僵尸2》国服拆包资源**（证据：疯狂戴夫语音 MP3、埃及世界 BGM、PVZ2 国服特有植物 luobo/Zhusun/eggplant/Litchi/lanmei）。

| 场景 | 是否可行 | 说明 |
|---|---|---|
| 本地跑、自己看、截图存本地 | ✅ 可以 | 个人学习，不传播 |
| 提交到 **私有** 仓库（自己一个人看） | ⚠️ 灰色 | 技术上无风险，但仓库一旦转公开就是证据 |
| 提交到 **公开** GitHub 仓库 | ❌ 不行 | DMCA 会直接封仓库 |
| 发演示视频（B站/抖音/小红书） | ❌ 不行 | 平台会下架，且留下记录 |
| 参加 Game Jam / 比赛 | ❌ 不行 | 国内已有因此被取消资格的案例 |
| 商业发布 | ❌ 绝对不行 | — |

**判断红线的一句话标准**：

> **能不能一眼看出这是某个商业游戏的资产？能，就不能用。**
> 豌豆射手、铁桶僵尸的造型辨识度极高——就算你自己重绘，只要"一眼像"，就有风险。**换设定**（比如"豆荚炮台""铁锅僵尸"）比"重绘得更像"安全得多。

**具体处置**：

```bash
# 1. 移出工作区（保留本地参考，但不进项目）
mkdir -p D:/_reference/pvz_ref
move 素材 D:/_reference/pvz_ref/
move 植物大战僵尸素材包.zip D:/_reference/pvz_ref/

# 2. .gitignore 加护栏
echo -e "\n# 版权素材（禁止入库）\n素材/\n_reference/\n*.zip\n*.mp4" >> .gitignore

# 3. 若此前已提交过，清历史（会用新的 commit hash，个人项目无所谓）
git filter-repo --path 素材 --path "植物大战僵尸素材包.zip" --invert-paths
```

**替代素材路线（按推荐度）**：

1. **Kenney.nl（CC0，无限制商用）** → 塔防与 UI 包打底，零法律风险
2. **自绘几何风** → Aseprite / Piskel 画简单形状（圆形炮台、方块僵尸），**风格统一比精美重要**。个人项目里"所有东西都是同色系的简单几何体"看起来比"东拼西凑的精美素材"专业得多
3. **统一调色** → 一个全局 `CanvasModulate` 或后期 shader，让来源不同的素材视觉统一
4. **约稿 / 付费素材包** → 真要好看再考虑

> 补充：项目当前用的是 PVZ1 经典植物，而素材包是 **PVZ2 国服**植物，**内容根本对不上**。所以这个包即使不考虑版权也用不上——早删早轻松。

### 4.2 已出现的过度设计苗头（本项目实证）

| # | 现象（代码里真实存在） | 为什么是过度设计 | 修正 |
|---|---|---|---|
| 1 | `basic_zombie.gd` / `cone_zombie.gd` / `bucket_zombie.gd` / `flag_zombie.gd` **四个文件都是空壳**（只有注释，无代码） | 4 种僵尸的差异只是 `.tres` 里的数值。为"将来可能需要不同行为"提前建子类 = 现在多 4 个文件要维护 | **删掉 4 个空子类**，全部用 `ZombieBase` + 不同 `.tres`。等某种僵尸真的需要特殊行为（`_process_movement` 不一样）时再加 |
| 2 | `RunData` / `UpgradeSystem` / `DataRegistry` **三处都能管强化** | 三套状态必然不同步 | 只留 `RunData`，删 `upgrade_system.gd` |
| 3 | `RunData.unlocked_plants` 与 `DataRegistry._available_plants` **两套解锁表** | 同上 | 只留 `RunData.unlocked_plants` |
| 4 | `difficulty_level` 与 `current_level_index` **两套关卡计数** | 同上 | 合并为 `run_depth` |
| 5 | `upgrade_system.gd` / `difficulty_scaler.gd` **全局零引用** | 死代码比缺失更贵：会让人误以为系统已存在 | 删除 |
| 6 | `LevelManager` 生成 `night_mode` / `reduced_sun_production` / `grave_spawn`，**无任何消费者** | 空壳配置 | 只保留要实现的；其余删除 |
| 7 | `EventBus` 已定义 20+ 信号，其中多个从未被 emit 或 connect | 信号不是文档，没人用就是噪音 | 每次 `git commit` 前 grep 一遍：有 emit 无 connect、或有 connect 无 emit 的，删 |
| 8 | `PlantData` 里 `rows` / `cols` / `score_value` 等**预留字段** | "将来可能用" = 现在要解释为什么是 1 | 用到再加 |

**过度设计的三个预警信号**（出现任意一个就停下来想想）：

```
① 我写了一个类/函数/字段，但注释里要写"目前未使用，为将来预留"
② 我为了让 A 和 B 解耦，引入了 C（接口/中间层/注册表）
③ 我在为"如果以后有 100 种植物"做设计 —— 而你现在只有 5 种
```

### 4.3 保持规模可控的硬约束

给项目设**数字上限**，超了就说明该重构或该砍需求：

| 指标 | 上限 | 超了怎么办 |
|---|---|---|
| 植物种类 | 12 | 超过说明该做"内容管理系统"而不是一个个加 |
| 僵尸种类 | 8 | 同上 |
| `.gd` 文件数 | 45 | 超过说明拆分过细，合并 |
| 单个 `.gd` 行数 | 300 | 超过就拆（按职责，不按行数硬切） |
| 总代码行数 | 4500 | 超过说明该砍需求而不是加功能 |
| `EventBus` 信号数 | 15 | 超过说明该改用直接引用 |
| 单局时长 | 15 分钟 | 超过说明关卡数太多，砍到 5 关 |
| 仓库体积（不含 `.godot`） | 50 MB | 超过说明有二进制入库了 |

**三条日常纪律**：

1. **最小可用优先**：每个系统先写"能跑通的最短版本"，跑通了再考虑扩展。
   > 例：对象池先只池化子弹（数量最多、创建最频繁），跑通有效果了再池化僵尸。**不要一上来就做"通用对象池框架"。**

2. **每周一个"删除日"**（30 分钟）：
   ```
   - grep 出所有没有被 emit/connect 的信号 → 删
   - grep 出所有没有被引用的 .gd 文件 → 删
   - grep 出所有"预留"字段 → 删
   - 检查 .tres 里有没有填了但代码从不读的字段 → 删
   ```
   个人项目里，**删代码的收益高于写新代码**。

3. **新功能先问三句**：
   ```
   ① 它让玩法变了吗？（只是让列表变长 → 不做）
   ② 不加它，游戏还成立吗？（成立 → 延后）
   ③ 有没有 20 行以内的等价做法？（有 → 用简单的）
   ```

### 4.4 Godot 特有的两个坑（提前规避）

| 坑 | 现象 | 规避 |
|---|---|---|
| **场景叠加泄漏** | 用 `get_tree().root.add_child()` 切界面，旧场景不释放，信号连接不断开 → 多跑几关后出现"一次点击触发多次" | 一律走 `SceneRouter.change_scene_to_file()`；确需叠加的 UI，在 `_exit_tree` 里批量断连 |
| **Resource 写入** | 运行时改 `.tres` 的字段 → 同类型所有实例一起变，且在编辑器里会**写脏磁盘文件** | Resource 只存静态配置；运行时状态放实例变量。在 `PlantData/ZombieData` 头部写明这条契约 |

---

## 5. 立即可执行的 10 件事（按先后顺序）

```
1. 把 素材/ 和 .zip 移出工作区到 D:/_reference/，加 .gitignore 护栏
2. 修 _get_grid_manager()：GridManager.register_plant/zombie 注入 field，删掉遍历查找
3. 建立 Plants / Zombies / Projectiles 三个容器节点，实体按类型挂载
4. 拆信号：plant_place_requested（请求） 与 plant_placed（事实）
5. 删向日葵里的 EventBus.sun_collected.emit()，阳光只在 Sun.collect() 结算
6. 引入 StatModifier（flat/inc/more），修 sun_cost 变负数的 bug
7. 写 debug/cheat_panel.gd（F1 加阳光 / F2 秒杀 / F4 跳波 / F6 重载）
8. 删掉 4 个空僵尸子类 + upgrade_system.gd + difficulty_scaler.gd
9. 写 tools/check.sh 并挂到 pre-commit（解析检查 + 数据校验 + 冒烟）
10. git tag v0.0-baseline，作为回退保险
```

> 第 1 条**今天就该做**——它不是优化，是风险处置。

---

## 附录：与完整版评审的取舍对照

| 维度 | `PROFESSIONAL_REVIEW.md`（完整版） | 本文档（学习版） |
|---|---|---|
| 目标 | 商业级质量、可扩展性、性能上限 | 跑通闭环、掌握工程能力、可持续迭代 |
| 植物/僵尸 | 15 / 8 | 4 / 2~3（S5 再扩） |
| 环境效果 | night + low_sun + graves + fog | low_sun |
| 强化类型 | 属性 + 解锁 + 道具 + 机制改造 + 诅咒 | 属性 |
| 对象池 | 全部实体池化 + 预热 | 先只池化子弹 |
| 打击感 | 8 项 | 4 项 |
| 存档 | Meta + Run 双存档 + 版本迁移 | Meta 单存档 + 一个 `version: int` |
| 难度 | 公式 + 环境组合 | 5 行硬编码表 |
| 架构 | 三层（表现/系统/数据）+ 完整依赖倒置 | 同构，但允许 UI 直接持有系统引用 |
| 性能预算 | 80 僵尸 + 120 子弹 60fps | 40 僵尸 + 60 子弹 60fps（够用即可） |

**两套方案不冲突**：本文档是完整版的**子集与执行顺序**。等 S5 阶段觉得"内容加不动了"，再回头看完整版里的架构建议，那时的重构会更有针对性。

---

*编写日期：2026-09-02 · 基于 commit `a78bf5f`*
