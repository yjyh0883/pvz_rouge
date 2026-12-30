<div align="center">
  <img src="assets/ui/pvz_tower_logo.png" alt="植物大战僵尸：爬塔版" width="520" />
  <h1>植物大战僵尸 · 爬塔版（PVZ Roguelike）</h1>
  <p><b>当原汁原味的 PvZ 1 经典草坪，遇上《杀戮尖塔》式的爬塔肉鸽构筑！</b></p>
  <p>
    <code>Godot 4.7.2</code> ·
    <code>当前版本 v0.71</code> ·
    <code>PC (Windows) &amp; Android 15 双端共码</code> ·
    <code>个人学习 / 非商用同人</code>
  </p>
</div>

> [!IMPORTANT]
> **非商用学习与同人研究声明**
> 本项目为基于 Godot 4.7 开发的个人学习研究与同人肉鸽项目；部分历史美术、音效与音乐素材源自社区 / 原版归档（完整来源账本见 [assets/SOURCES.md](assets/SOURCES.md)）。**仅供个人学习研究与极小范围非商用同好试玩，严禁商业使用或公开发布含原版版权资产的构建包。** 原版《植物大战僵尸》知识产权归 PopCap Games / Electronic Arts 所有。

---

## 实机画面预览

<table>
  <tr>
    <td align="center" width="33%">
      <img src="docs/images/readme/01_main_menu.jpg" alt="经典墓碑主菜单" width="100%" /><br />
      <sub>经典墓碑主菜单（爬塔 / 无尽 / 挑战 / 我是僵尸）</sub>
    </td>
    <td align="center" width="33%">
      <img src="docs/images/readme/02_brain_select.jpg" alt="十种大脑开局" width="100%" /><br />
      <sub>十种大脑开局（性格迥异的构筑起点）</sub>
    </td>
    <td align="center" width="33%">
      <img src="docs/images/readme/03_tower_map.jpg" alt="四季爬塔路线" width="100%" /><br />
      <sub>四季爬塔路线（分支节点、24h 时钟与羁绊）</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="33%">
      <img src="docs/images/readme/04_battle_lawn.jpg" alt="草坪实战" width="100%" /><br />
      <sub>草坪实战（能量砖、特殊地形与战术工具栏）</sub>
    </td>
    <td align="center" width="33%">
      <img src="docs/images/readme/05_dave_shop.jpg" alt="戴夫整备商店" width="100%" /><br />
      <sub>戴夫整备商店（促销折扣、羁绊激活与营地服务）</sub>
    </td>
    <td align="center" width="33%">
      <img src="docs/images/readme/06_almanac.jpg" alt="郊区图鉴" width="100%" /><br />
      <sub>郊区图鉴（51 植物 · 77 僵尸 · 116 饰品圣物）</sub>
    </td>
  </tr>
</table>

---

## 这版 PvZ 哪里不一样？

### ① 经典草坪 × 三幕 36 层爬塔，还有隐藏终幕等你推开

- **熟悉的味道，全新的冒险节奏**：从**第 I 幕「阳光前院」**出发，穿过**第 II 幕「泳池前院」**，一路打到**第 III 幕「永夜荒墓」**——每幕 12 层分支路线（常规战、精英战、商店、奇遇、宝箱、营地与阶段首领），由你决定是稳扎稳打还是冒险冲精英拿大奖。
- **原版阵容 + 惊喜变数**：默认坚持原版 PvZ 1 刷怪池，并融入了**植物僵尸（Zombotany）**特殊遭遇与机制各异的阶段首领（打断蓄力、破甲降抗、不同弱点反制）。
- **多结局路线与隐藏第 IV 幕**：旅途中若收集到神秘的「结局印记」，既可以改写第 III 幕踏入异界主题终幕，也能在第 III 幕之后推开隐藏的**第 IV 幕「月夜终顶」**，迎战最令人怀念的屋顶终极强敌；集齐多枚印记时，还会触发隐藏真结局。
- **四档难度 + A0–A15 进阶爬塔**：休闲、标准、困难、噩梦任选，通关后还有单轨 A0–A15 结构性进阶挑战等你解锁。

### ② 十种「大脑」开局，把 PvZ 玩出十种完全不同的游戏

不只是换个初始数值——每一颗「大脑」都会重写你的种花习惯和过关逻辑：

| 大脑 | 定位 | 爽点与取舍（一句话看懂） |
| --- | :---: | --- |
| **强迫症患者** | 对称 | 上下对称种同种植物不断叠层变强；一侧失守或失衡会减伤掉层 |
| **极简主义** | 精英 | 最多上场 12 株，靠空位暴击加成、原地叠种强化与暴击爆裂 AOE 以少胜多 |
| **种族主义** | 同族 | 同一植物系上下左右相邻互相增幅，还可重复选卡；超过 2 系开始减伤 |
| **铁公鸡** | 经济 | 存阳光加伤、关末换金币、波末吃利息；种花会短暂减速，商店贵 5% |
| **多动症** | 连击 | 冷却缩短并自带阳光铲，越种越铲越快还会放追踪弹；停手太久会走神 |
| **战斗狂** | 汲阳 | **禁种产阳植物、不掉天阳**，靠打怪吸阳和速杀爆阳光越战越勇 |
| **M 大脑** | 防御 | 全队高血带反伤，挨打或肉盾阵亡叠层增伤，掉命还能充入血怒过载 |
| **赌狗** | 随机 | 种下的单格植物随机变身且全属性 +15%（含产阳保底与奇迹升档），不能锁商店 |
| **两面派** | 双态 | 按 `R` 切换冰 / 火双态：冰态减速缩冷，切回火态直接引爆减速僵尸 |
| **战术大师** | 微操 | 手套可双株互换触发十字超频，集火破甲残血斩杀，缓时下我方近乎全速压制 |

### ③ 爽到停不下来的构筑深度

- **51 株植物，升阶叠种**：覆盖射手、坚果、菌菇、灰烬、水路、屋顶投手、载具（睡莲 / 花盆 / 南瓜头）与模仿者。多余的同卡不再吃灰——既能**升阶成长**，也能在战场上**同格叠种**叠加分层血条。
- **6 大流派专精 + 10 组跨流派双核共振**：控制流、灰烬流、堡垒流、弹幕流、阳能流、菌潮流各具成形爽感；当两个流派同时成型时，还能解锁**「大蒜漩涡」「棱镜折射」「热胀冷缩」**等 10 组跨流派共振芯片，打法组合直接翻倍。
- **3 条单卡基因铭文**：为心爱的植物刻录专属定位——**前哨**（前排 5–9 列爆发增伤攻速）、**狙击**（后排 1–2 列暴击穿透）、**殉爆**（被啃死时火焰自爆清场）。
- **99 件饰品 + 22 件 Boss 圣物 + 5 道临终诅咒**：
  - 既有**「黄金节拍器」「溢爆光棱镜」「超新星聚阳核」**等爽剧引擎饰品，也有**「破釜沉舟」「过度施肥」「永夜怀表」**等高风险高回报代价圣物；
  - 高难度击败阶段首领还会挂上**临终诅咒**，带着诅咒硬刚并击破下一位 Boss，即可领取双倍金币与稀有保底的**「逆境加冕」**回报。

### ④ 活生生的草坪生态与战内微操

- **四季地图袋 × 10 张战场**：前院、半草坪、运河水路、洪水后院、水上乐园、霜裂冰道、夜幕墓园、屋顶、盘丝洞、中华园林按季节加权轮转。
- **24 小时现实时间**：每走一个节点时钟都会真实流转，依次跨越**黎明 / 白昼 / 黄昏 / 黑夜**，影响天降阳光间隔、菌菇苏醒与特定敌人出没；营地里还能「扎营候时」主动挑一个对你有利的时段开战。
- **三大主题专属天气与节日**：盘丝洞（悬丝毒瘴 / 七夕百蛛织夜）、白骨岭（蚀骨阴风 / 中元盂兰焚灯）、中华园林（烟雨桂岚 / 新春爆竹迎春），同节点二选一互斥，看清预告再配卡。
- **草坪魔药（敌我共效）**：4 种草坪魔药同时影响植物与僵尸，是借势反打还是绕开避祸，一念之间扭转战局。
- **`1♥` 重伤背水博弈**：只剩最后 1 命时触发肾上腺素爆发——全队伤害 `+22%`、暴击 `+10%`、全卡冷却 `-15%`、战后收益 `+20%`；代价是急放植物会“手抖”偏格，悬停满 `0.45s` 稳手环转绿才能精准落子，心跳拉满！
- **战内战术工具栏**：随手可用的**子弹时间**、**园艺手套**、**集中火力**、**铲子**，以及禅境**水壶 / 肥料 / 除虫喷雾**，不再只能干瞪眼等 CD。

### ⑤ 一份游戏，三种上头模式

- **主线爬塔**：三幕 36 层策略冒险，含多结局路线与隐藏第 IV 幕。
- **旅行无尽模式**：6 关一轮回、18 轮纯数值封顶与四季循环，支持战前契约与跨关残阵保留，看你的神仙阵容能守多久。
- **「我是僵尸」肉鸽模式（僵王攻城）**：反向扮演僵王突破戴夫防线！采用确定性**算血破阵**与双轨经济，配有**兵营精锐升阶**、**4 大僵王流派**、**16 件确定性遗物**、**6 种邪恶药剂**，还能在僵王实验室开启**「跃垒铁门」「抱桶投掷手」「地裂玩偶矿工」**等合体融合，三幕推进迎战疯狂戴夫 Boss 战与无尽连胜。

---

## 内容规模一览

| 维度 | 规模 | 玩家能体验到什么 |
| --- | ---: | --- |
| **植物** | **51** | 经典阵容 + 载体 / 壳体 / 投手 / 模仿者，支持升阶与叠种 |
| **僵尸** | **77** | 默认原版刷怪池，扩展池含运河 / 盘丝洞 / 白骨岭 / 中华园林与独立 Boss |
| **道具 / 圣物** | **99 + 22** | 99 件道具（含 5 道临终诅咒、3 枚结局印记）+ 22 件 Boss 圣物 |
| **战斗地图** | **10** | 前院、水域、洪水、水上乐园、冰道、墓园、屋顶、盘丝洞、中华园林等 |
| **大脑 / 流派** | **10 / 6** | 10 种规则改写型大脑，6 大流派专精与 10 组双核共振 |
| **玩法模式** | **3** | 主线爬塔 · 旅行无尽 · 「我是僵尸」肉鸽模式 |

---

## 游玩与操作说明

### 支持平台与存档迁移
- **双端共码**：支持 **PC（Windows x86_64）** 与 **Android 15（API 35, arm64-v8a）**。
- **轻松换设备**：内置 **`PVZR1:` 跨端存档码**一键导入导出、**本地 3 槽位备份**以及 **Android 15 SAF** 存档迁移；本地离线对局日志仅保存在设备本机，绝不联网上传。

### 从源码运行
1. 安装 **Godot 4.7.2**。
2. 打开仓库根目录的 `project.godot`。
3. 按 `F5` 直接开玩（主场景为 `scenes/loading_screen.tscn`）。

### 常用战斗快捷键（可在游戏设置页自定义重绑）

| 按键 | 功能 | 分类 |
| --- | --- | --- |
| `1–9` / `0` / `-` / `=` | 选中卡槽 1–12 | 选卡 |
| `Q` / `E` / `F` / `S` | 子弹时间 / 园艺手套 / 集中火力 / 铲子 | 战术工具 |
| `Z` / `X` / `C` | 园艺水壶 / 强效肥料 / 除虫喷雾 | 禅境道具 |
| `R` | 切换「两面派」寒冰 / 烈焰姿态 | 大脑专属 |
| `Space` / `Tab` | 暂停与恢复 / 切换战斗倍速 | 系统控制 |
| 空手悬停（PC）/ 长按 `0.35s`（双端） | 查看植物详情卡、特殊地形或草坪魔药说明 | 战内查看 |

---

<details>
<summary><b>开发者指南、工程架构与双端构建（点击展开）</b></summary>

### 工程规模与核心架构指标
- **脚本规模**：`scripts/**/*.gd` 共 **660** 个强类型脚本，硬性约束单文件 `≤ 300` 行。
- **事件总线**：`EventBus` 全局信号上限 `≤ 15`（当前 **11 / 15**）。
- **场景与渲染**：**158** 个 `.tscn` 场景、**12** 份自定义 `.gdshader`；基准视口 `1280×720`（`canvas_items` + `expand`），桌面端 `Forward Plus`，移动端 `gl_compatibility` + `ETC2/ASTC`。
- **自动化测试**：`tools/tests/test_runner.gd` 注册 **152** 项测试套件，含 **109** 个独立 `*_suite.gd` / `*_test.gd` 测试文件。
- **数据只读与统一入口**：共享 `.tres` 运行时严格只读；多源染色统一经 `TintCompositor`，暂停/倍速/移速经 `FactorComposer`，震屏委托 `"battle_camera"` 组；独立校验脚本 `tools/validate_data.gd` 运行于无 Autoload 编译边界。

### 环境变量与 Godot CLI
命令行工具优先读取 `$env:GODOT_BIN`，使用前请将其指向本机的 **Godot 4.7.2 控制台可执行文件**（`Godot_v4.7.2-stable_win64_console.exe`）。

### 无头自动化 QA（[tools/tests/README.md](tools/tests/README.md)）
```powershell
# 增量回归（按 git diff 自动映射最小套件；公共核心改动回退 -Mode fast）
powershell -ExecutionPolicy Bypass -File .agents/skills/godot-headless-qa/scripts/qa_check.ps1 -Changed

# 日常快速回归（跳过 slow 套件，内置 scene_smoke）
powershell -ExecutionPolicy Bypass -File .agents/skills/godot-headless-qa/scripts/qa_check.ps1 -Mode fast

# 按套件名子串或标签精准筛选
powershell -ExecutionPolicy Bypass -File .agents/skills/godot-headless-qa/scripts/qa_check.ps1 -Suite ui,map

# 里程碑全量 5 步门禁（静态红线 + 智能导入 + validate_data + 独立冷启冒烟 + 全部套件）
powershell -ExecutionPolicy Bypass -File .agents/skills/godot-headless-qa/scripts/qa_check.ps1 -Mode full
```

### Android 离线设备画板
免导出 APK，使用 Godot 4.7 离屏 `SubViewport` 模拟真机分辨率并生成 `tmp/android_board/board.html` 体检报告：
```powershell
powershell -ExecutionPolicy Bypass -File .agents/skills/pvz-android-artboard/scripts/run_android_board.ps1 -Open
powershell -ExecutionPolicy Bypass -File .agents/skills/pvz-android-artboard/scripts/run_android_board.ps1 -FromScreenshot "path/to/phone.jpg" -Open
```

### 双端打包
```powershell
# Windows 发布打包（读取 build_config.json）
powershell -NoProfile -ExecutionPolicy Bypass -File .\tools\build_release.ps1 -RunQA -CreateZip

# Android 15 APK 打包（也可直接双击根目录 打包APK.cmd）
powershell -NoProfile -ExecutionPolicy Bypass -File .\tools\build_apk.ps1 -Mode debug -Install -Launch
```

### 调试快捷键（仅开发版生效，发布版自动隔离）
| 按键 | 功能 |
| --- | --- |
| `F9` | 打开 / 收起调试控制台（`CheatPanel`） |
| `F8` | 刷怪池切换与战斗调试指令控制台 |
| `F1` / `F2` / `F3` / `F4` / `F5` / `F6` / `Esc` | `+1000☀` / 秒杀僵尸 / 暂停出怪 / 跳小波 / 暂停进度 / 重载场景 / 清除笔刷 |

### 核心目录与 Autoload 单例
```text
pvz_rouge/
├── project.godot          # Godot 项目配置（v0.71, Autoload, 渲染与视口）
├── build_config.json      # Windows 打包配置
├── export_presets.cfg     # Windows / Android 15 导出预设
├── 打包APK.cmd             # Android APK 一键打包入口
├── AGENTS.md              # 常驻开发规范与硬性架构红线
├── assets/                # 图片、音频、字体、12 份 Shader（来源见 SOURCES.md）
├── data/                  # 静态 JSON 数据（如 izombie_row_modules.json）
├── docs/                  # 结构化文档中心（见 docs/README.md）
├── resources/             # 只读 .tres（plants/zombies/items/maps/themes/heroes/boss）
├── scenes/                # 158 个 .tscn 场景
├── scripts/               # 660 个强类型 .gd 脚本（core/roguelike/maps/boss/grid/izombie/ui 等）
├── tools/                 # 数据校验、打包脚本、安卓画板与自动化测试套件
└── .agents/skills/        # 项目专属开发、内容、重构、美术、画板与 QA Skills
```

- **5 个 Autoload 单例**：`EventBus`、`DataRegistry`、`RunData`、`CheatPanel`、`AudioManager`。
- **本地离线遥测**：仅写入本机 `user://telemetry/*.jsonl`，不联网上传。
- **延伸阅读**：
  - [docs/README.md](docs/README.md) — 文档中心总索引
  - [AGENTS.md](AGENTS.md) — 常驻开发规范与硬性红线
  - [tools/tests/README.md](tools/tests/README.md) — 无头自动化测试套件与扩展约定
  - [assets/SOURCES.md](assets/SOURCES.md) — 全量美术、音频与字体来源账本
  - [docs/specs/BRAIN_BALANCE_CURRENT.md](docs/specs/BRAIN_BALANCE_CURRENT.md) — 十个大脑平衡审计与设计基线
  - [docs/specs/WORLD_TIME_WEATHER_SPEC.md](docs/specs/WORLD_TIME_WEATHER_SPEC.md) — 四季抽袋、24h 时间、天气节日与重伤机制
  - [docs/specs/ITEMS_AND_CURSES_SPEC.md](docs/specs/ITEMS_AND_CURSES_SPEC.md) — 特色饰品、稀世引擎与 Boss 临终诅咒
  - [docs/specs/IZOMBIE_SPEC.md](docs/specs/IZOMBIE_SPEC.md) — 「我是僵尸」肉鸽模式统一规格
  - [docs/specs/ZOMBIE_SPAWN_AND_BOSSES.md](docs/specs/ZOMBIE_SPAWN_AND_BOSSES.md) — 默认原版刷怪池、五档出怪与关底规格
  - [docs/specs/UI_AND_MOBILE_SPEC.md](docs/specs/UI_AND_MOBILE_SPEC.md) — Android 15 适配与 PvZ1 UI 统一规范

</details>

---

## 版权与合规说明

- 本仓库为**个人学习研究与非商用同人项目**，无任何商业化意图。
- 部分历史美术、音频与字体素材源自社区 / 反编译归档，完整出处与开源许可清单详见 [assets/SOURCES.md](assets/SOURCES.md)；**请勿将本项目或包含原版版权资产的构建包用于商业发行或公开分发**。
- `tmp/`、`素材/`、`*.zip`、`assets/generated_raw/` 与 `docs/images/readme/` 已做好隔离（前者不纳入 Git 追踪，后者含 `.gdignore` 不参与 Godot 导入与游戏打包）。
