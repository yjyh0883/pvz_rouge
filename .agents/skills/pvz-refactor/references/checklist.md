# 重构审查与契约核对清单

## 1. 风险分级标准

| 等级 | 判定依据 |
| --- | --- |
| **低** | 局限于单脚本内部或私有 Helper 拆分，公开方法、Group、信号、`z_index` 与 `.tres` 绑定均不变。 |
| **中** | 跨脚本抽取 `RefCounted` Helper/Service、调整管理器间调用或 Group 消费者，需核对全部调用方与 `--script` 编译链。 |
| **高** | 触及 `SaveService`/`RunSaveService` 序列化键、`.tres` `@export` 名称或默认值、战斗/帧时序、Boss 状态机生命周期、全局 `z_index` 层级或批量移动 `.tscn`/`.tres`。 |

## 2. PowerShell 5.1 全项目检索常用命令

在重命名、删除或搬迁任何符号、Group 或脚本前，联查 `scripts/`、`scenes/`、`resources/` 与 `tools/`：

```powershell
# 搜索脚本、场景、资源与测试中的符号/字符串引用
Select-String -Path "scripts\**\*.gd","scenes\**\*.tscn","resources\**\*.tres","tools\**\*.gd" -Pattern "TARGET_SYMBOL" -SimpleMatch

# 检查近 300 行热点脚本行数
Get-ChildItem "scripts" -Recurse -Filter *.gd |
  ForEach-Object { $c = ((Get-Content $_.FullName -Raw) -split "`n").Count; if ($c -ge 280) { "$c`t$($_.FullName)" } } |
  Sort-Object -Descending
```

## 3. 按改动类型的必查契约

| 重构类型 | 必须逐项核对的契约 |
| --- | --- |
| **拆分逼近 300 行脚本** | 1. 新建 `RefCounted` 类名无冲突；2. 若落在 `validate_data.gd` / `StatPipeline` / `RunSaveService` 可达链上，严禁静态引用任何 Autoload；3. 互相持有引用的 `RefCounted` 需提供 `dispose()` 并在 `_exit_tree()` 调用；4. 拆分后带新 `class_name` 须跑完整 `qa_check.ps1`（不加 `-SkipImport`）。 |
| **整理信号 / Group** | 1. `scripts/core/event_bus.gd` 信号总数 `<= 15`；2. 禁止请求/结果混用同一信号；3. 核对所有 `add_to_group()` 与 `get_nodes_in_group()` / `get_first_node_in_group()`；4. 严禁在 `_process()` 中高频全树扫 Group。 |
| **移动或重命名文件** | 1. 保留配套 `.gd.uid` 并更新 `.tscn`/`.tres` 内 `res://` 与 `uid://` 引用；2. 守住 `scenes/plants/<plant_id>.tscn` 与 `scenes/zombies/<zombie_id>.tscn` 命名约定；3. 同步 `tools/validate_data.gd` 与 `tools/tests/test_runner.gd` 中的路径引用。 |
| **修改视觉 / 倍速 / 格子** | 1. 保持 `TintCompositor` 与自定义 Shader 的 `COLOR` / `v_modulate` 链路；2. 保持 `FactorComposer` 合成；3. 保持 `cell.gd` / `pumpkin.gd` 的全局 `z_index` 顺序及 `_sync_slot_layout()`；4. 跨帧回调/协程前检查 `is_instance_valid()`。 |
| **修改配置 / 存档逻辑** | 1. 保持 `resources/` 下 `.tres` 运行时只读；2. 新增 `@export` 带兼容默认值；3. 保持 `SaveService` 与 `RunSaveService` 的现有键名与旧存档容错。 |

## 4. 重构后验收

统一使用 **godot-headless-qa** Skill 执行 5 阶段无头全量验证（包含 300 行检查、EventBus 信号数检查、`--import`、`validate_data.gd`、场景烟测与 `test_runner.tscn` 全套测试，含 ObjectDB 泄漏检查）：

```powershell
powershell -ExecutionPolicy Bypass -File .agents/skills/godot-headless-qa/scripts/qa_check.ps1
```
