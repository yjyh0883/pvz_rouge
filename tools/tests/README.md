# 自动化测试（无窗口）

Godot 无头（headless）测试套件，不弹游戏窗口，全部在后台运行。

## 运行

```powershell
# 方式一（推荐）：完整 5 步无头 QA（含 <=300 行检查、EventBus 上限、--import、validate_data 与全套回归）
powershell -ExecutionPolicy Bypass -File .agents/skills/godot-headless-qa/scripts/qa_check.ps1

# 方式二：仅运行测试脚本
.\tools\tests\run_tests.cmd

# 方式三：直接调用
godot_console --headless --path . --fixed-fps 60 res://tools/tests/test_runner.tscn
```

- `--headless`：不创建窗口，纯命令行运行
- `--fixed-fps 60`：固定 60 帧步长并以最快速度推进，30 秒游戏时间实测约 3 秒跑完
- 退出码：`0` 全部通过，`1` 存在失败

## 覆盖范围

| 段 | 内容 | 说明 |
|---|---|---|
| A. 数据层 | .tres 解析、场景引用、数值合法性、静态约束 | 植物/僵尸/流派/饰品/主题/地图；.gd ≤300 行、EventBus 信号 ≤15 |
| B. 肉鸽层 | 卡组合成与上限、脑币升级、难度表单调性、路线图连通、商店词条与商品、星级与羁绊 | 纯数据逻辑，不依赖场景 |
| H. 流派×主题矩阵 | 6 流派初始卡组/阳光加成/经验倍率/六维修正；3 主题地图尺寸与地形长度；地形规则；分主题 BOSS / 精英 / 黄金僵尸；墓碑/水面/冰面/能量砖规则 | 纯数据 + 生成器队列 |
| C. 战斗层 | 网格 5×9、出怪、僵尸推进、种植扣费、占位拒绝、铲除返还、豌豆命中、僵尸啃食、樱桃爆炸、阳光收集、脑币掉落 | 实例化 `game.tscn` 真实跑 |
| D. 关卡流程 | 波次清空进商店、生命归零进结算并暂停 | 验证 `change_scene` 链路 |
| I. 商店与成长 | 4 货位、购买扣币、刷新计费、卡槽回收返现与保底、升级 4 选 1 生效 | 直接驱动 `shop_ui` 逻辑 |
| J. 边界与异常 | 墓碑禁种不扣费、铲空格、同格连点只扣一次、空卡组安全忽略、空爆樱桃炸弹、连续破防结算 | 异常路径不崩 |
| L. 词条与地形落地 | 能量涌动 +2 能量砖、墓碑突袭 +2 墓碑、能量砖经管线增伤、冰面僵尸真实位移更快 | 词条实际生效 |
| M. 植物行为 | 向日葵产阳光、寒冰射手减速、地刺持续扎伤且不被啃食、坚果墙高血量无攻击 | 行为差异 |
| N. 局外存档 | 主题最高波次、通关次数累加、流派通关记录、低波次不覆盖高记录 | 自动备份还原存档 |
| E. UI 场景 | 主菜单 / 流派选择 / 路线选择 / 奖励选择可实例化 | 冒烟级 |
| G. 三主题通关 | 逐波战斗 → 商店 → 下一波 → 最终 BOSS → 胜利结算 | 三个主题各跑一遍 |
| K. 压力与泄漏 | 15 植物 + 40 僵尸同屏跑 5 秒；反复进出战斗场景节点数 | 性能与泄漏 |
| F. 自动战斗压测 | 30 秒游戏时间自动收集阳光、自动布阵 | 捕捉长时间运行的隐性报错 |

## 注意

- 测试会触发 `SaveService` 写入 `user://pvz_brotato_save.cfg`，运行器在开始前备份、结束后还原，不会污染你的局外进度。
- 项目仅将 `tmp/` 与 `assets/generated_raw/` 排除在 Git 追踪外；`assets/` 中已入库资源随仓库分发，测试运行不依赖 `tmp/`。
- 若出现 `[FAIL]`，stderr 中通常伴随具体脚本报错，可据此定位。

## 扩展（Phase 1 W2 测试拆分约定）

- 新增植物/僵尸基础校验：在 `_suite_data()` 与 `tools/validate_data.gd` 的循环中自动覆盖，无需额外手写样板测试。
- **禁止继续往 `test_runner.gd`（已超 5,700 行）追加大段新测试函数**：
  - 新增玩法系统、平衡补丁或 DLC 专项测试时，统一在 `tools/tests/` 下新建独立脚本 `*_suite.gd` 或 `*_test.gd`（`extends RefCounted`，提供 `static func run(r: Node) -> void`，可参考 `p4_test_suite.gd`、`balance_v2_p0_test.gd`）。
  - 在 `test_runner.gd` 中仅保留 1 行 `const XxxSuite = preload(...)` 与 1 行 `await XxxSuite.run(self)` 注册。
  - `test_runner.gd` 内既有用例遵循“改到哪拆到哪”渐进迁出，不做无收益的一刀切重写。

## Phase 1 W4 遥测回归

- `run_telemetry_test.gd` 已注册到全量运行器，覆盖候选关联、实际芯片应用、重复结算、主线与旅行存读档、旧档和路径校验。
- 测试使用独立的 `user://telemetry_test_*/` 目录，完成后清理。其他全量回归期间关闭对局日志，避免混入试玩数据。
- 日志字段及分析边界见 [RUN_TELEMETRY.md](../../docs/RUN_TELEMETRY.md)。

## 第三批 P2 构筑与事件

- `balance_v2_p2_test.gd` 已注册到全量运行器，覆盖四用途抽取、通用紫曝光、机制圣物流派分布、返阳与首领追伤、大嘴花及事件结算。
- 调参口径见 [P2 实施记录](../../docs/BALANCE_V2_P2_IMPLEMENTATION.md)。

## Phase 2 Batch A / B / C / D

- `phase2_pacing_events_suite.gd` 验证主线波次啃伤平滑、F17–20 压缩与 10s 威胁峰值护栏、F14/F21 首领安全护栏及三幕事件类别权重（全量 QA **1,479/1,479** 通过）。
- `phase2_synergy_inscription_suite.gd` 验证 10 组共振、3 条原版铭文序列化与单行弹窗遥测（铭文扩容已取消并于 `d4ac4f2` 退回 3 条，全量 QA **1,492/1,492** 通过）。
- `phase2_travel_cap_suite.gd` 验证旅行无尽 18 轮纯数值封顶、普补 `2.2×` / Boss 本体 `1.4×` 隔离、`iron_will` 战斗时钟与 R24 存档往返（全量 QA **1,498/1,498** 通过）。
- `phase2_difficulty_ascension_suite.gd` 验证四档难度单调性与标准档冻结、开局经济无双扣、A0–A5 边界与单源休整回血一致性（最终全量 QA **1,503/1,503** 通过，零失败、零错误与泄漏）。
