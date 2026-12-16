---
name: pvz-refactor
description: >-
  Use when 在 pvz_rouge 项目审查重构机会、将逼近 300 行上限的脚本拆分为 RefCounted
  Helper/Service、整理场景/Autoload/Group 依赖，或对 GDScript、场景、资源与战斗/Boss
  模块实施保留行为的重构。普通新功能开发、数值平衡调参或内容扩展不适用。
---

# pvz_rouge 项目重构

在严格守住玩法行为、存档兼容、`--script` 校验边界与 300 行脚本上限的前提下，降低维护耦合、拆分超重控制器并统一运行时入口。

## 1. 按请求选择模式

| 用户意图 | 行为与交付 |
| --- | --- |
| 审查、分析、排查耦合 | 只读检查，输出源码证据（文件/函数/行数）、风险等级与优先排序，不修改文件。 |
| 设计方案、规划拆分 | 明确模块归属、公开方法、受影响调用方、保持契约与分批顺序，不直接改代码。 |
| 明确要求重构、拆分、整理 | 按小批次实施保留行为的改动，每批核查契约并运行 `godot-headless-qa` 验收。 |

## 2. 开始前基线

1. 读取项目根目录 [AGENTS.md](../../../AGENTS.md)，确认当前硬性红线。
2. 运行 `git status --short` 掌握工作区现状；严禁覆盖、重置或清理与本批无关的未提交修改。
3. 按需查阅 [references/project-map.md](./references/project-map.md) 与 [references/checklist.md](./references/checklist.md) 中对应模块，具体契约以当前源码和 `.tscn`/`.tres` 实际绑定为准。

## 3. 适用重构的触发信号

- **逼近或触及 300 行硬上限**：热点脚本（详见 [project-map.md](./references/project-map.md) 观察清单）新增职责前，先将可独立单元抽入专注的 `RefCounted` Helper 或 Service。
- **跨脚本重复规则**：战斗判定、地形/天气加成、UI 渲染或预览逻辑在多处重复实现时，收敛到单一权威 Helper。
- **破坏架构统一入口**：出现直接覆盖 `modulate`、直接写 `get_tree().paused` / `Engine.time_scale`、通过 `get_parent()` 向上找兄弟节点，或在 `validate_data.gd` 可达链路中静态引用 Autoload 的情况。

> 禁止仅为了“代码风格更好看”做无收益改名、全文件重排格式化，或在行为保留的重构中顺手修改玩法数值、概率或触发时机。

## 4. 实施规则

1. **先搜全调用点再动实现**：修改符号、信号、Group 名、`@export` 或路径前，联动检索 `scripts/`、`scenes/`、`resources/`、`tools/`，覆盖字符串 `call()`/`has_method()`、场景绑定及 `<plant_id>.tscn` / `<zombie_id>.tscn` 命名约定。
2. **守住 `AGENTS.md` 硬约束**：
   - 任一 `scripts/**/*.gd` 严格 `<= 300` 行；
   - `scripts/core/event_bus.gd` 信号总数严格 `<= 15`（当前 11 个），禁止请求与结果共用同一信号自回环；
   - 函数签名与集合使用显式类型，避免对 `Variant` 返回值使用 `:=` 类型推断；
   - 共享 `.tres` 运行时只读，不原地改写字段；新增 `@export` 必须带向后兼容默认值；
   - 访问跨帧节点先判 `is_instance_valid()`；存在 `RefCounted` 循环引用（如 `BossStateMachine`）必须在 `_exit_tree()` 调用 `dispose()`。
3. **精炼注释**：类与公开函数保留简洁 `##` 文档注释，行内仅用 `#` 说明非显而易见的“为什么/不变量”；不要给每个局部变量、循环变量逐行堆砌模板注释，以免无谓消耗 300 行额度。
4. **高风险先讨论**：涉及破坏 `SaveService` / `RunSaveService` 旧存档字段、更改 `.tres` 的 `@export` 名称或默认值、改变战斗/动画/天气/帧序行为，或批量迁移已追踪资产前，先向用户确认。

## 5. 必跑验证与汇报

- 任何 `.gd`、`.tscn`、`.tres` 或 `.gdshader` 重构完成后，按 **godot-headless-qa** Skill 运行验收：
  ```powershell
  powershell -ExecutionPolicy Bypass -File .agents/skills/godot-headless-qa/scripts/qa_check.ps1
  ```
  - 仅在纯修改既有 `.gd`（未新增 `class_name`、`.tscn`、`.tres`、`.uid` 或素材）时可使用 `-SkipImport`；凡新增或移动带 `class_name` 的 Helper 脚本，**禁止**传 `-SkipImport`，以确保 `.godot/global_script_class_cache.cfg` 刷新。
- 最终汇报需明确列出：修改文件、抽离职责与保留契约、实际执行的命令与通过情况（不夸大未跑的检查）。
