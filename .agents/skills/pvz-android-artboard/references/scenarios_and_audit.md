# 18 画面目录、安全区换算与 UI 体检规则

本参考文档配合 [SKILL.md](../SKILL.md) 使用，记录 `tools/android_board/` 当前支持的全部仿真场景、扩展步骤、真机参数标定方法与体检判定规则。

## 1. 18 个常用画面目录

| 画面 ID | 分类 | 画面名称 | 等待帧 | 特殊处理说明 |
| --- | --- | --- | ---: | --- |
| `01_main_menu` | 核心主流程 | 主菜单 | 28 | 等待 `_play_intro_animation()` 淡入完成 |
| `02_hero_step1_brain` | 核心主流程 | 战前筹备 · 一、选大脑 | 6 | `set_step(1)` |
| `03_hero_difficulty` | 核心主流程 | 战前筹备 · 难度选择弹窗 | 6 | `open_difficulty_select()` |
| `04_hero_step2_plants` | 核心主流程 | 战前筹备 · 二、选植物 *(对照真机截图)* | 6 | `set_step(2)` 并预览 `sunflower` |
| `05_map_overview` | 路线与选卡 | 远征路线图 · 全览 | 8 | 标准 6 卡 + `45G` |
| `06_map_inspector` | 路线与选卡 | 远征路线图 · 节点情报侧栏 | 6 | 自动点击首个可用战斗节点 |
| `07_map_settings` | 路线与选卡 | 路线图 · 设置弹窗 *(对照真机截图)* | 6 | `MobileUiInspectHelper.open_map_settings()` |
| `08_seed_chooser` | 路线与选卡 | 战前出战选卡弹窗 | 6 | 打开首个可用战斗节点的 `SeedChooserOverlay` |
| `09_battle_midgame` | 战斗与弹窗 | 实战战斗画面（中局 6 卡 + 工具） | 6 | `skip_world=true`；移除开局横幅，冻结刷怪，布置向日葵/豌豆/寒冰/坚果/窝瓜与 3 只僵尸 |
| `10_battle_settings` | 战斗与弹窗 | 战斗中 · 设置弹窗 *(对照真机截图)* | 5 | `skip_world=true`；将 `hud.settings_menu` 重挂进 `SubViewport` 并重新居中 |
| `11_battle_boss_hud` | 战斗与弹窗 | 战斗中 · Boss 血条与 10 卡竖槽 | 10 | `skip_world=true`；`card_slots=10`，生成 `frontyard_bucket_breaker` Boss |
| `12_settlement` | 商店与事件 | 战后结算与战利品三选一 | 36 | 等待入场缩放与金币/脑细胞滚数完成 |
| `13_shop_main` | 商店与事件 | 整备商店主界面 | 8 | `180G`、`4/5` 生命、1 台受损推车 |
| `14_shop_detail` | 商店与事件 | 商店 · 商品详情大字弹层 | 6 | 展示第 1 件商品详情浮层 |
| `15_map_event` | 商店与事件 | 路线奇遇事件弹窗 | 6 | `MapEventService.get_rest_event()` |
| `16_almanac_plant` | 图鉴与系统 | 植物图鉴 | 6 | 默认选中 `peashooter` |
| `17_display_adapt` | 图鉴与系统 | 画面与 UI 适配弹窗 | 6 | `DisplayAdaptOverlay.open(sub_vp)` |
| `18_game_over` | 图鉴与系统 | 胜利结局结算画面 | 34 | 等待淡入与 KPI 数值滚动动画完成 |

## 2. 如何新增自定义仿真画面

在 `tools/android_board/android_scene_scenarios.gd` 中操作（注意保持文件 `<= 300` 行）：

1. 在 `SCENARIOS` 常量数组追加字典：`{"id": "19_xxx", "category": "...", "title": "...", "ref_note": ""}`。
2. 在 `run_scenario(...)` 的 `match sid:` 中添加分支：
   - 准备 `RunData` 状态（必要时先 `rd.call("reset_run")`）；
   - 实例化场景并 `sub_vp.add_child(...)`；
   - 若为战斗场景（含世界坐标草坪/背景），设 `skip_world = true` 以避免把世界节点误计为 UI 越界；
   - 若被测接口把弹窗挂到了 `get_tree().root`，需手动 `reparent(sub_vp, false)` 后再触发居中刷新；
   - 等待足够的 `process_frame` 让 Tween 落定再返回。
3. 清理统一由 `cleanup_subvp(sub_vp, tree)` 负责（自动 dispose `BossFsmController`、清理暂停/倍速因子与返回键状态）。
4. 用 `-Only "19_xxx"` 单独测试并 `read_file` 审图。

## 3. 真机分辨率与安全区标定公式

`pvz_rouge` 的 `project.godot` 使用 `window/stretch/mode="canvas_items"` + `aspect="expand"`，设计基准为 `1280 × 720`。

- 物理分辨率 `W × H` → 逻辑视口：`logical_w = round(W * 720 / H)`，`logical_h = 720`
- 物理像素缩放比：`scale = H / 720`
  - 示例：`2000 × 909` → `logical_w = 1584`、`scale = 1.2625`、`ratio = 2.2002:1`
- 从真机截图中反推左侧挖孔安全区 `SafeLeft`（逻辑 px）：
  - **战斗画面**：量取左上角阳光胶囊左侧木框物理 x 坐标 `sun_x_px`，则 `SafeLeft ≈ sun_x_px / scale - 8`（`2000×909` 实测约 `112 / 1.2625 - 8 ≈ 80`）。
  - **居中页面（如路线图）**：居中偏移 `ox = sl + max(0, (max(1280, logical_w - sl - sr) - 1280) * 0.5)`，可核对 `HeaderPanel` 左边物理像素 `(ox + 20) * scale`。

## 4. UI 体检器判定规则 (`android_ui_auditor.gd`)

体检器在逻辑视口坐标系（如 `1584 × 720`）中扫描可见 `Control`：

| 指标键 | 告警类型 | 严重度 | 判定条件 |
| --- | --- | --- | --- |
| `Small` | `font_small` | `error(<15)` / `warn(15..17)` | 可见非空 `Label`/`Button`/`RichTextLabel`（排除 1~2 字微图标字形）字号 `< 18px` |
| `Ovrlp` | `overlap` | `error` | `HBox`/`VBox`/`Grid` 子项间重叠 `> 3×3px`，或非布局容器同级文字/按钮（至少一方为 `Label`）重叠 `> 3×3px` |
| `OOB` | `out_of_bounds` | `error` | 非滚动容器内可见交互/文本控件超出 `[0, logical_w] × [0, logical_h]` 超过 `2.5px` |
| `Safe` | `safe_area` | `warn` | 非全宽（`w <= 0.9 * logical_w`）可见交互/文本控件左边缘 `< safe_left - 2px` |
| `Clip` | `text_clip` | `warn` | 单行不换行 `Label`/`Button`（长度 `>= 2`）满足 `get_combined_minimum_size().x > size.x + 6px` |

跳过扫描的背景/特效节点名：`Background`、`WideBackdrop`、`DimOverlay`、`Vignette`、`Dim`、`SafeGuideDraw`、`StageBackground`、`AmbientSkyFx`、`AmbientFgFx`、`StartBannerOverlay`、`LawnBg`。

> **提示**：自动体检不会识别「文字与底色对比度不足」「主题残留投影发虚」「滚动区内部留白断层」或「滚动区内末行被切」等纯视觉问题，因此**必须配合打开 `shots/*.png` 人工/视觉复核**。
