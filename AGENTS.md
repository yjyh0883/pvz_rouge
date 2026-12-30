# pvz_rouge Agent 开发规范

本文件为 `e:\workspace\pvz_rouge` 的常驻开发规则，仅约束项目特有红线与多系统协同约定。

## 1. 环境与命令行约定

- **Godot 引擎**：优先读取 `$env:GODOT_BIN`，默认回退 `D:\dev_sofeware\tools\godot4.7\Godot_v4.7.2-stable_win64_console.exe`（无控制台后缀 `.exe` 易丢失 stdout/stderr）。
- **Shell**：Windows PowerShell 5.1。使用 `;` 分隔命令并检查 `$LASTEXITCODE`，禁止 `&&`/`||` 及 POSIX 专有工具参数。

## 2. 硬性架构与静态约束（自动化测试强校验）

1. **脚本行数上限（≤ 300 行）**：`scripts/**/*.gd` 任一脚本按 `\n` 分割不得超过 300 行。`hud.gd`、`game_manager.gd`、`shop_ui.gd`、`tactical_controller.gd`、`brain_trait_runtime.gd` 等核心控制器已逼近上限，新增逻辑必须拆入独立的 `RefCounted` Helper 或 Service，禁止继续往主控脚本塞代码。
2. **事件总线上限（≤ 15 信号）**：`scripts/core/event_bus.gd` 中 `signal ` 声明总数不得超过 15 个（当前 11 个）。严禁将「请求」与「结果」混用同一信号触发自回环。
3. **Resource 只读与向后兼容契约**：`PlantData`、`ZombieData`、`ThemeData`、`ItemData`、`BattleMapData`、`BossSkillConfig` 等共享 `.tres` 在运行时严格只读，禁止原地修改字段（会污染同类型全部实例或写脏磁盘）；新增 `@export` 必须提供向后兼容默认值。
4. **独立 `--script` 无 Autoload 编译边界**：`tools/validate_data.gd` 以独立 `SceneTree` 运行，执行时 Autoload 尚未就绪。任何会被 `PlantData` / `ZombieData` / `StatPipeline` 间接引用的工具类，**禁止静态引用** `GameManager` 或直接依赖 `DataRegistry`、`RunData`、`EventBus`、`AudioManager` 等全局单例的脚本；改用 `node.is_in_group(...)` 或动态解耦。
5. **强类型与场景树解耦**：
   - 函数参数、返回值与集合（如 `Array[String]`）使用显式类型；避免对缺少目标方法的基类（如 `CanvasItem` 调用 `to_local()` 前应明确为 `Node2D`）使用 `:=` 类型推断。
   - 严禁通过向上遍历 `get_parent()` 查找兄弟管理器，跨模块优先使用 Group（如 `"game_manager"`、`"grid_manager"`、`"battle_camera"`、`"zombie_spawner"`）或信号。

## 3. 核心运行系统统一入口（禁止直接覆盖底层状态）

- **多源染色与受击闪白**：通过实体的 `TintCompositor`（`tint_comp`）按因子键叠加，禁止直接覆盖 `modulate`。
- **暂停 / 全局倍速 / 实体移速**：通过 `FactorComposer`（`set_pause_factor`、`set_time_scale_factor`、实体 `speed_factors`）聚合，禁止直接写入 `get_tree().paused` 或 `Engine.time_scale`。
- **震屏与相机平移**：统一委托 `"battle_camera"` 组（`BattleCamera` / `FeedbackFX.shake_node()`），防止多处震屏互相叠加偏移。
- **2D Shader 与性能纪律**：
  - 自定义 `.gdshader` 需保留 `COLOR` / `v_modulate` 乘法链路，兼容 `TintCompositor` 染色。
  - 运行时缓存 `Shader` 资源；空闲逻辑及时 `set_process(false)`；禁止在 `_process` 中高频全树扫描 `get_nodes_in_group()`。
- **生命周期与帧时序**：
  - 访问延迟或跨帧节点前检查 `is_instance_valid()`；有 `RefCounted` 互相引用（如 `BossStateMachine`）必须在 `_exit_tree()` 中调用 `dispose()` 断开引用环，防止退出泄漏 ObjectDB 实例。
  - `await get_tree().process_frame` 会在当帧 `_process()` **之前**恢复执行；测试中若要观测 `_process()` 产生的状态变化，需等待至少两帧 `process_frame`。

## 4. 素材隔离与合规红线

- 保持 `tmp/.gdignore` 完整有效；严禁将 `tmp/`、`素材/`、`*.zip`、`assets/generated_raw/` 纳入 Git 追踪。
- 外部非商用参考仓库（如 `PVZ-Godot-Dream`）仅作架构思路借鉴，禁止复制其代码或非授权资源，所有实现必须 Clean-room 原创编写；新增第三方字体与音频需选用宽松许可（SIL OFL / CC0）并记录来源。

- **全局机制美术约束**：严禁依赖为所有僵尸逐帧手工校准的外挂穿戴贴图。状态表现优先使用 `TintCompositor` 染色、通用状态图标、脚底光环、全局滤镜或独立粒子；仅对少数专属单位/Boss 制作独立完整序列帧。

## 5. 改动后验收与技能导航

- 修改 `.gd`、`.tscn`、`.tres`、`.gdshader` 或导入资源后，必须执行无头全量验收脚本：
  `powershell -ExecutionPolicy Bypass -File .agents/skills/godot-headless-qa/scripts/qa_check.ps1`
  （排查报错或运行分步检查请使用 **`godot-headless-qa`** Skill）。
- 新增或扩展植物、僵尸、饰品、地图、Boss 技能配置或世界 DLC 扩展包时，请先加载 **`pvz-content-authoring`** Skill。
- 使用 Gemini 网页端按分组参考图批量生成、白底抠图与入库饰品/圣物/僵尸/背景贴图时，请先加载 **`pvz-gemini-art-pipeline`** Skill。
- 进行保留行为的代码重构、拆分逼近 300 行上限的脚本或整理模块依赖时，请先加载 **`pvz-refactor`** Skill。
- 需要按真机分辨率（默认 2000×909，或通过 `-FromScreenshot` 自动匹配）离线批量模拟安卓常用画面截图、生成可视化设备画板并排查移动端布局错位、安全区遮挡、对比度与字号问题时，请先加载 **`pvz-android-artboard`** Skill。
- 制作、重做或排查 2D 僵尸精灵表与动画（Method 4C 8 件套锁脚烘焙、手绘技能条、双层武器握持、断臂骨茬、Zombotany 换头等）时，请先加载 **`pvz-zombie-animation`** Skill。


## 6. 开发者与技术决策

- 开发者无游戏开发经验；游戏技术层面的所有判断与决策（架构、实现、资源、调试与验收）均由 Agent 自主负责，无需征询技术意见。
- 开发者只定玩法、内容与体验目标，并授权高风险操作（推送、删档、发布）；Agent 用简洁直白的语言汇报操作与结果，遇技术问题自行查证解决并完成 QA，不把实现选择抛回开发者。

## 7. 控制设计范围与移动端体验（方案评审、实现和验收均适用）

- **优先解决当前问题**：先明确玩家要做什么、哪里不便。能通过删减、合并、调整布局或复用现有组件解决，就不新增系统、配置项或抽象层。未经明确要求，不借界面优化改动数值、刷怪、随机序列或存档规则。
- **精简首屏**：只常驻当前决策必需的信息和高频操作。同一信息只强调一次，详细数值、成长说明和历史记录按需展开。保留关键风险提示和必要的操作引导，不为填满留白添加装饰、徽章或面板。
- **战斗少打扰**：优先复用现有提示栏，合并重复提醒。只有需要玩家立即应对的威胁才使用强提示。常驻界面不得遮挡可操作格子、僵尸入场和进屋等关键区域，纯展示元素不得拦截触控。
- **触控优先**：高频按钮位置稳定、便于拇指触达。关键功能不得仅靠鼠标悬停、右键或快捷键访问。区分轻点、长按、滚动与拖拽，滚动或长按结束不得误触点击。返回键优先关闭最上层浮窗或取消当前操作。
- **空间不足先做减法**：按逻辑视口和安全区布局，兼顾窄屏、宽屏、挖孔、手势区和大字号。优先收起次要内容或调整排列，不靠缩小关键文字、压缩点击热区或隐藏必要状态来硬塞内容。
- **按改动验收**：涉及界面布局时，用 `pvz-android-artboard` 复核受影响页面的常规与窄屏大字号场景，覆盖相关的满卡槽、工具展开或长文本状态。涉及手势时，另测实际输入流程，检查误触、穿透与取消。未验证的场景须如实说明。