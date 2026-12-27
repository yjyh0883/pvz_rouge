# pvz_rouge PvZ1 界面优化专项 Tasklist（v2 审计修订版）

> **创建日期**：`2026-12-27`（v2 审计修订版）
> **执行顺序**：**`Batch 0（首轮已完成）→ Batch 0.9（前置解阻与母版收口 · P0 必先执行）→ Batch 1 → Batch 2 → Batch 3 → Batch 4 → Batch 5`**
> **核心目标**：保持界面简洁、去冗余说明、放大可读字号、按背景明暗保证对比度、利好移动端触控阅读，并将主流程弹窗/卡片统一至 PvZ1 暖橡木/羊皮纸/蓝天草坪视觉母版。
> **规范约束**：严格遵守 [AGENTS.md](../AGENTS.md)（脚本 `≤ 300` 行、`EventBus` 信号 `≤ 15`、独立 `--script` 工具零 Autoload 静态引用、显式 GDScript 类型、`TintCompositor` / `FactorComposer` / `"battle_camera"` 统一入口）。

### 非目标与排除范围

- **排除「我是僵尸」与调试面板**：`scripts/izombie/` 全目录（含 `izombie_hud.gd` 299L、`izombie_shop_overlay.gd` 238L、`izombie_planning_panel.gd` 153L 原生 `AcceptDialog`/`ConfirmationDialog`）、[i_zombie_preview_dialog.gd](../scripts/ui/i_zombie_preview_dialog.gd)（126L）以及 `scripts/debug/` 暂不纳入本轮移动端/PvZ1 换装与 Batch 5.1 UI 门禁扫描。
  - *唯一例外*：Batch 0.9.1 会对 [izombie_mode.gd](../scripts/izombie/izombie_mode.gd) 做纯 `load(...)` 动态解耦以修绿 `tools/validate_data.gd`；Batch 5.2 会修复根目录 [izombie_game.tscn](../scenes/izombie_game.tscn) 的失效 UID 警告。
- **不改数值与玩法**：本轮 UI 改造不修改数值平衡与玩法规则；不擅自提交或丢弃工作区既有未提交改动。

---

## 修订后的四条硬性 UI 标准

1. **PvZ1 视觉母版四合一收口**：以 [pvz1_ui_style.gd](../scripts/ui/pvz1_ui_style.gd) 为统一入口收口既有 4 套样式助手（桥接 [almanac_book_helper.gd](../scripts/ui/almanac_book_helper.gd) 的红 `×` 钮 `make_close_button`、[reward_card_style_helper.gd](../scripts/ui/reward_card_style_helper.gd) 的蓝天草坪卡底 `build_sky_lawn_backdrop`、修正 [pvz_seed_packet_helper.gd](../scripts/ui/pvz_seed_packet_helper.gd) `make_ink_lbl` 改走 `FontStyles` 字体回退链），并在底层 [visual_assets.gd](../scripts/ui/visual_assets.gd) 统一修好 CTA/石质/小按钮的禁用态底板与高对比禁用字色。
2. **按背景明暗分级的双对比度标准 + 按语义分层的字号底线**：
   - **对比度双标准**：
     - **深木/暗石底**（背景亮度 `≤ 0.42`）：主文本亮度 `≥ 0.88`，禁用/弱化文本亮度 **`≥ 0.72`**（配深色描边）；
     - **羊皮纸/浅卡底**（`PAPER_BG` / `CARD_BG`，背景亮度 `≥ 0.72`）：主文本亮度 `≤ 0.22`（`INK_DARK`），弱化/辅助文本亮度 **`≤ 0.40`**（`INK_MUTED`，严禁在浅底使用亮白/亮黄/亮青字）。
   - **字号分层标准**：
     - **正文与可交互控件文案**：桌面端 `≥ 14–16px`（标题 `≥ 18–24px`），移动端 **`≥ 18px`**（标题 `≥ 21–26px`）；
     - **微型角标与桌面键帽**：移动端图标微角标（如进阶 `A%d`、星级角标）`≥ 13–14px` 且必须配 `≥ 2px` 深色描边、不得承载正文语义；仅桌面端快捷键帽（如 `ToolTrayStyleHelper` `16×16` 键帽）在移动端必须隐藏。
3. **文案零冗余与平台感知按键提示**：清零教练式提示语（`"👆 请点选上方..."`）、按钮文本上的快捷键括号与 `"ESC"`（`[S]`/`[F9]`/`[F10]`/`"ESC"`）及无信息量副标题；正文中的键盘操作提示（如 [brain_trait_ui_catalog.gd](../scripts/ui/brain_trait_ui_catalog.gd#L142) 的 `[R]`）必须按 `PlatformProfile.should_show_hotkeys()` 动态切换桌面按键文案与移动端触控文案。
4. **移动端触控、零原生下拉/弹窗与返回键防穿底**：按钮触控高度 `≥ 42–48px`；主流程 UI 禁用原生 `ConfirmationDialog` / `AcceptDialog` / `PopupMenu`（统一替换为 PvZ1 暖木+羊皮纸触控选择轻弹窗）；所有居中弹窗接入 `MobileViewportHelper.attach_centered_layout()`，且所有普通 `Control` 子弹窗统一纳入 `MobileViewportHelper.close_top_overlay_in()` 返回键路由防穿底；全部受改脚本保持 `≤ 300` 行且零 Autoload 静态依赖。

---

## 前置审计记录（300 行热点与全库实测校准）

### 300 行红线高危热点（叠加代码前须先拆分或瘦身）

| 当前行数 | 脚本 | 处理策略 |
| --- | --- | --- |
| **300 / 300** | [conveyor_belt_bar.gd](../scripts/ui/conveyor_belt_bar.gd) | Batch 4.2 改色/提字前先瘦身或拆出样式 Helper |
| **300 / 300** | [settlement_loot_helper.gd](../scripts/ui/settlement_loot_helper.gd) | Batch 2.1 先拆分卡片构建/样式至独立 Helper |
| **300 / 300** | [zombie_base.gd](../scripts/zombies/zombie_base.gd) | Batch 0.9.1 修复 L188 `EventBus` 静态引用并压至 `≤ 290` 行 |
| **299 / 300** | [pvz_wave_meter.gd](../scripts/ui/pvz_wave_meter.gd)、[visual_assets.gd](../scripts/ui/visual_assets.gd) | **改 `visual_assets.gd` 按钮禁用态前必须先瘦身至 `≤ 285` 行**；`pvz_wave_meter.gd` 禁止直接追加逻辑 |
| **296–298** | [hero_select_ui.gd](../scripts/ui/hero_select_ui.gd)（298）、[challenge_hub_overlay.gd](../scripts/ui/challenge_hub_overlay.gd)（296） | 后续改动走 Helper |
| **292–294** | [map_node_inspector.gd](../scripts/ui/map_node_inspector.gd)（294）、[stat_pipeline.gd](../scripts/roguelike/stat_pipeline.gd)（292）、[terrain_hint_panel.gd](../scripts/ui/terrain_hint_panel.gd)（292） | Batch 0.9.1 不扩张 `stat_pipeline.gd`；Batch 4.2 先瘦身 `terrain_hint_panel.gd` |
| **285–289** | [shop_ui_renderer.gd](../scripts/ui/shop_ui_renderer.gd)（289）、[shop_theme_helper.gd](../scripts/ui/shop_theme_helper.gd)（288）、[hud.gd](../scripts/ui/hud.gd)（288）、[achievements_overlay.gd](../scripts/ui/achievements_overlay.gd)（286）、[keybind_settings_overlay.gd](../scripts/ui/keybind_settings_overlay.gd)（286）、[mobile_hud_layout_helper.gd](../scripts/ui/mobile_hud_layout_helper.gd)（286）、[shop_ui.gd](../scripts/ui/shop_ui.gd)（285） | Batch 1/3 改动前优先抽离样式 Helper，目标压至 `≤ 280` 行 |
| **279–283** | [battle_settlement_overlay.gd](../scripts/ui/battle_settlement_overlay.gd)（283）、[display_adapt_overlay.gd](../scripts/ui/display_adapt_overlay.gd)（281）、[secret_seed_battle_tray.gd](../scripts/ui/secret_seeds/secret_seed_battle_tray.gd)（280）、[map_event_overlay.gd](../scripts/ui/map_event_overlay.gd)（279） | 改动时控行 `≤ 285`，必要时外抽子 Helper |

### 全库主流程遗留 UI 问题校准清单

- **仍用 `"ESC"` 文本关闭钮（3 处）**：`CoreGuideOverlay`、`ShopLabModal`、`RunHistoryOverlay`（桌面端）。
- **原生 Godot 弹窗与下拉菜单（主流程共 9 处：1 处 `ConfirmationDialog`+`OptionButton` + 8 处 `PopupMenu`）**：
  - [card_inherit_modal.gd](../scripts/ui/card_inherit_modal.gd)（47L，`ConfirmationDialog` + `OptionButton`）；
  - [shop_services_panel_helper.gd](../scripts/ui/shop_services_panel_helper.gd)（251L，**5 处 `PopupMenu`**：铭文选植 / 铭文词条 / 重铸选植 / 饰品置换源 / 饰品置换目标）；
  - [shop_tool_workshop_helper.gd](../scripts/ui/shop_tool_workshop_helper.gd)（76L，**1 处 `PopupMenu`**：工具工坊升级）；
  - [boss_curse_shop_panel.gd](../scripts/ui/boss_curse_shop_panel.gd)（65L，**1 处 `PopupMenu`**：商店诅咒净化；注：[curse_ui_helper.gd](../scripts/ui/curse_ui_helper.gd) 的 `attach_shop_purify_button()` 为全库零调用死代码）；
  - [challenge_pact_ui_helper.gd](../scripts/ui/challenge_pact_ui_helper.gd)（73L，**1 处 `PopupMenu`**：挑战契约选择）。
- **冷暗底板与微字重灾区（已补齐漏单）**：
  - **全库头号微字热点**：[run_history_detail_helper.gd](../scripts/ui/run_history_detail_helper.gd)（266L，**10 处 `9–12px` 微字** + 冷暗框）与 [run_history_overlay.gd](../scripts/ui/run_history_overlay.gd)（237L，3 处黑底滚动框）；
  - **Act I 必经漏单界面**：[specialty_awaken_helper.gd](../scripts/ui/specialty_awaken_helper.gd)（235L，流派觉醒 3 选 1，3 处冷暗卡底 + `12px` 标签）；
  - **Batch 0 残留字号反截断与微字**：[pvz1_ui_style.gd](../scripts/ui/pvz1_ui_style.gd) `maxi(desk_px + 6, fl + 4)` 把 `desk_px = 11` 调用反压至 `17px`（波及 [map_run_info_renderer.gd](../scripts/ui/map_run_info_renderer.gd#L187)、[seed_chooser_renderer.gd](../scripts/ui/seed_chooser_renderer.gd#L100)）；另有 [map_run_dock_helper.gd](../scripts/ui/map_run_dock_helper.gd#L71)（`9px`）、[map_chrome_helper.gd](../scripts/ui/map_chrome_helper.gd#L76)（`12px`）、[mobile_hud_style_helper.gd](../scripts/ui/mobile_hud_style_helper.gd#L211)（移动端 `11px` 星标）、[tactical_hud_bar.gd](../scripts/ui/tactical_hud_bar.gd#L185)（上限 `16px`）、[zen_tool_hud_bar.gd](../scripts/ui/zen_tool_hud_bar.gd#L139)（上限 `14px`）、[almanac_book_helper.gd](../scripts/ui/almanac_book_helper.gd#L229)（`FontStyles.sz(12, 14, 16)`）；
  - **其余高频暗板/微字**：`travel_hub_ui.gd`、`travel_hub_overlays.gd`、`relocation_tray_bar.gd`、`tower_progress_bar.gd`、`terrain_hint_panel.gd`、`shop_ui_renderer.gd`、`weather_hud_pill.gd`、`secret_seed_popover_helper.gd`、`game_over_renderer.gd`、`battle_settlement_overlay.gd`、`core_guide_overlay.gd`、`event_plant_picker_helper.gd`。
- **残留按键括号、漏接居中与返回键穿底**：
  - [keybind_settings_overlay.gd](../scripts/ui/keybind_settings_overlay.gd#L153) `"🛠 调试 [F9]"`，且漏接 `attach_centered_layout()` 与返回手势；
  - [brain_trait_ui_catalog.gd](../scripts/ui/brain_trait_ui_catalog.gd#L142) 正文写死 `"按 [b][R][/b] 切冰/火"`（移动端同样可见）；
  - [act_transition_overlay.gd](../scripts/ui/act_transition_overlay.gd)、[secret_seed_choice_overlay.gd](../scripts/ui/secret_seeds/secret_seed_choice_overlay.gd) 漏接 `attach_centered_layout()`；
  - 商店普通 `Control` 子弹窗（`ShopLabModal`、`Tier4BranchModal`、`CurseUiHelper` 净化弹窗、`CardInheritModal`）未纳入 [mobile_viewport_helper.gd](../scripts/ui/mobile_viewport_helper.gd#L175) `close_top_overlay_in()`，按安卓返回键会穿透至 [mobile_ui_inspect_helper.gd](../scripts/ui/mobile_ui_inspect_helper.gd) 触发 `shop_ui._on_save_exit_pressed()` 直接退回主菜单；
  - 残留教练文案：[settlement_style_helper.gd](../scripts/ui/settlement_style_helper.gd) 含 `"👆 请点选上方 1 张战利品，或点右侧跳过"`。

---

## Batch 0｜基础样式工具与 8 大核心界面（首轮已完成）

> 基于 8 张实机反馈截图完成主流程核心界面首轮统一，已通过 `qa_check.ps1 -ForceImport -SkipTests`（STEP 1/2/4 绿）及定向回归 **151/152** 断言通过（唯一失败为既有 `AM-1`，详见 Batch 0.9.2；残留微字与 `pvz1_ui_style.gd` 能力收口已排入 Batch 0.9.3–0.9.4）。

- [x] **0.1 新增基础样式工具 [pvz1_ui_style.gd](../scripts/ui/pvz1_ui_style.gd)（124L）**
  - 零 Autoload 静态引用，当前仅提供暖橡木外框/木槽/胶囊、羊皮纸底板/卡片及 `make_ink_label` / `make_wood_label`（已生成 `.uid`）；红底白 `×` 钮、蓝天草坪卡底、按钮样式转发及 `max_px` 反截断 Bug 修复排入 **Batch 0.9.3** 收口。
- [x] **0.2 设置墓碑菜单**：[settings_menu.gd](../scripts/ui/settings_menu.gd)（270L）、[pvz_options_style_helper.gd](../scripts/ui/pvz_options_style_helper.gd)（261L）、[save_manager_overlay.gd](../scripts/ui/save_manager_overlay.gd)（257L）
  - 修复非战斗界面控件重叠（`MuteRow` + `FullscreenRow` 归入 `CheckRow`，`$SideButtons` 改为 `GridContainer`）；提高开关文字与关闭态对比度；移除 `[F9]` / `[F10]` 后缀并隐藏移动端非战斗 `ActionRow` 与空闲 `status_label`。
- [x] **0.3 局内僵尸情报弹窗**：[battle_zombie_intel_overlay.gd](../scripts/ui/battle_zombie_intel_overlay.gd)（229L）、[battle_zombie_intel_renderer.gd](../scripts/ui/battle_zombie_intel_renderer.gd)（278L）
  - 2×3 属性卡改为单行左标签右数值（消除纵向叠字）；移除冗余 `← 返回` 与 `【防具与行路提示】` 段落；保留 `42×42` 红 `×`、`磁力菇` 与 `当前卡组应对评估`（兼容 `INTEL-3`）；桌面卡名提至 `15px` 暖木货架。
- [x] **0.4 地图本局详情弹窗**：[map_run_inspector_overlay.gd](../scripts/ui/map_run_inspector_overlay.gd)（136L）、[map_run_info_renderer.gd](../scripts/ui/map_run_info_renderer.gd)（223L）
  - 接入 `attach_centered_layout` 与返回手势；换装暖橡木 + 羊皮纸 + `44×44` 红 `×`；大脑页读取 `BrainTraitUiCatalog` 真实机制数值（去 BBCode）；3×2 属性与饰品/植物卡片统一羊皮纸/蓝天草坪风格并保留 `make_icon_frame()` / `lbl()` 公共静态接口。
- [x] **0.5 地图顶栏、底栏与节点检视器**：[level_select_ui.gd](../scripts/ui/level_select_ui.gd)（261L）、[map_chrome_helper.gd](../scripts/ui/map_chrome_helper.gd)（226L）、[map_run_dock_helper.gd](../scripts/ui/map_run_dock_helper.gd)（210L）、[map_node_inspector.gd](../scripts/ui/map_node_inspector.gd)（294L）、[map_inspector_chips_helper.gd](../scripts/ui/map_inspector_chips_helper.gd)（229L）
  - 统一暖橡木配色；删除重复 `槽%d/%d` 与极小 `"经验"` 标签；恢复最多 6 张僵尸头像卡与 `"战利品"` 标签（恢复 `AM-23I` 通过），按钮文案精简为 `"进入%s"`。
- [x] **0.6 战前筹备向导与初始图鉴**：[hero_select_wizard_helper.gd](../scripts/ui/hero_select_wizard_helper.gd)（269L）、[difficulty_select_helper.gd](../scripts/ui/difficulty_select_helper.gd)（224L）、[starter_almanac_panel.gd](../scripts/ui/starter_almanac_panel.gd)（183L）
  - 标题统一为 `"战前筹备"`，步骤胶囊放大至 `146×44`，移除 `"✓ 已就绪"` 冗余角标；难度入口补充奖牌图标与 `"切换难度 ▸"`；修复已选植物误显红字限购提示（优先显示绿色 `"✓ 已加入卡槽"`）。
- [x] **0.7 选种盘界面**：[seed_chooser_overlay.gd](../scripts/ui/seed_chooser_overlay.gd)（264L）、[seed_chooser_renderer.gd](../scripts/ui/seed_chooser_renderer.gd)（167L）
  - 移除 `"上限12"` 冗余标签，修复卡槽阳光条宽度，新增 `"全部图鉴"` / `"仅看已有"` 筛选开关（默认隐藏未解锁，保留 `show_locked: bool = true` 默认参数兼容 `AM-10`）；统一蓝天草坪卡底、橡木右栏与羊皮纸详情页。
- [x] **0.8 战斗内 HUD**：[game_speed_helper.gd](../scripts/ui/game_speed_helper.gd)（120L）、[hud_layout_helper.gd](../scripts/ui/hud_layout_helper.gd)（154L）、[mobile_hud_layout_helper.gd](../scripts/ui/mobile_hud_layout_helper.gd)（286L）、[mobile_hud_style_helper.gd](../scripts/ui/mobile_hud_style_helper.gd)（264L）、[pvz_wave_meter.gd](../scripts/ui/pvz_wave_meter.gd)（299L）、[plant_card.gd](../scripts/ui/plant_card.gd)（278L）、[tool_tray_style_helper.gd](../scripts/ui/tool_tray_style_helper.gd)（240L）、[tactical_hud_bar.gd](../scripts/ui/tactical_hud_bar.gd)（280L）、[zen_tool_hud_bar.gd](../scripts/ui/zen_tool_hud_bar.gd)（211L）
  - 加宽倍速钮并排显示图标与 `"1x"`/`"2x"`；放大跳过等待按钮（`188×36`）与进度文字；加宽桌面端植物卡（`≤ 7` 张时 `62px`）及阳光字号（`18px`），买不起时数字变深红；工具栏按钮放大至 `64px`，去掉 `[S]`/`[E]`/`[Q]` 括号改用桌面端左上角 `16×16` 键帽角标。

---

## Batch 0.9｜前置解阻、五阶段 QA 修绿与视觉母版收口（`P0` · 必先于 Batch 1 执行）

> 目标：在进入 Batch 1 前先打通 **5/5 全绿 QA 基线**（避免后续每批验收恒红掩盖回归），完成 PvZ1 四套母版收口与底层禁用态修复，堵住商店返回键穿底 Bug，并清理 Batch 0 残留微字。

- [x] **0.9.1 切断 `validate_data.gd` 预编译期的全部静态跨层依赖桥（修绿 STEP 3/5）**
  - **已根治**：在 [plant_data.gd](../scripts/resources_data/plant_data.gd) 将 `StatPipeline` 改为缓存动态加载（`load("res://scripts/roguelike/stat_pipeline.gd")`），一次性切断全部 19 脚本 Autoload 编译级联报错，无需触碰 `zombie_base.gd:188`。
  - **验收结果**：`validate_data.gd` PASS，零 `SCRIPT ERROR`。
- [x] **0.9.2 修绿 `AM-1` 安卓配置门禁**
  - 在 [project.godot](../project.godot) `[input_devices]` 下补回 `pointing/emulate_mouse_from_touch=true`；对齐 Batch 0 遗留 2 条 UI 断言（`test_runner.gd` `1x`/`2x` 徽章与 `CostPill` `Control`）。
  - **验收结果**：STEP 1/2/3/4 全绿，`AM-1`、`AM-20`、`AM-23*`、`UL-*`、`SHOP-UI-*`、`INTEL-*` 全绿（全量 `test_runner` 剩余 ~35 条失败均为既有非 UI 数据/平衡红灯）。
- [x] **0.9.3 视觉母版四合一收口、底层按钮禁用态修复与触控选择轻弹窗**
  - 修复 [pvz1_ui_style.gd](../scripts/ui/pvz1_ui_style.gd#L96-L122) `make_ink_label` / `make_wood_label` 的 `max_px` 反截断 Bug，并新增 `make_close_button()`、`make_sky_lawn_backdrop()`、`mark_dismissible_modal()` 与 `apply_disabled_contrast()`。
  - 新建通用触控选择轻弹窗 [pvz1_choice_modal.gd](../scripts/ui/pvz1_choice_modal.gd)（零 Autoload 静态引用，106L，已替换 `scripts/ui/` 全部 7 处原生 `PopupMenu`）。
  - 新建 [visual_button_styles.gd](../scripts/ui/visual_button_styles.gd)（零 Autoload 静态依赖，95L），拆分并瘦身 [visual_assets.gd](../scripts/ui/visual_assets.gd)（246L），提亮 `apply_cta_button_style()` 禁用字色并补齐 `stone`/`small` 禁用样式盒与 `font_disabled_color`。
- [x] **0.9.4 普通 `Control` 子弹窗返回键防穿底路由与 Batch 0 残留微字清理**
  - 扩展 [mobile_viewport_helper.gd](../scripts/ui/mobile_viewport_helper.gd#L200) `close_top_overlay_in()` 支持商店子弹窗名与 `pvz_dismissible_modal` 组/meta 拦截，阻断返回键穿底退出商店。
  - 清理 Batch 0 残留微字与字号上限（`map_run_info_renderer.gd`、`seed_chooser_renderer.gd`、`map_chrome_helper.gd`、`mobile_hud_style_helper.gd`、`tactical_hud_bar.gd`、`zen_tool_hud_bar.gd`、`map_run_dock_helper.gd`）。

---

## Batch 1｜商店、7 处商店 `PopupMenu` 清零与子弹窗（`P0`）

> 目标：消除商店与子弹窗中的暗底霓虹风、`11–12px` 微字、`"ESC"` 关闭钮、死代码与全部原生弹窗/下拉菜单。

- [x] **1.1 商店货架与卡组卡换装（含浅底字色/星级色/促销划价重配）**
  - 新建 [shop_card_style_helper.gd](../scripts/ui/shop_card_style_helper.gd)（181L），将 [shop_ui_renderer.gd](../scripts/ui/shop_ui_renderer.gd) 压至 225L、[shop_ui.gd](../scripts/ui/shop_ui.gd) 压至 279L；切换暖橡木/羊皮纸/蓝天草坪卡底，重配浅底深墨字、星级色与促销划价 `#6e4526`，升级芯片卡同步换装羊皮纸。`shop_ui_layout_suite.gd` 双端全绿。
- [x] **1.2 清理诅咒净化死代码与商店子弹窗统一（含居中与返回键防穿底）**
  - 已删除死代码 `CurseUiHelper.attach_shop_purify_button()`；[boss_curse_shop_panel.gd](../scripts/ui/boss_curse_shop_panel.gd) 停用原生 `PopupMenu` 改调 `CurseUiHelper.open_purify_modal()`。
  - [shop_lab_modal.gd](../scripts/ui/shop_lab_modal.gd)（`"ESC"` → 红 `×`）、[tier4_branch_modal.gd](../scripts/ui/tier4_branch_modal.gd)、[curse_ui_helper.gd](../scripts/ui/curse_ui_helper.gd) 全部统一暖橡木+羊皮纸并接入 `mark_dismissible_modal()` 防返回键穿底。
- [x] **1.3 重写 `CardInheritModal` 并替换其余 6 处商店 `PopupMenu`**
  - 重写 [card_inherit_modal.gd](../scripts/ui/card_inherit_modal.gd)（211L，移除原生 `ConfirmationDialog` + `OptionButton`，改为双栏羊皮纸卡片选择器，兼容 `get_ok_button()` 与 `confirmed` 信号）。
  - 使用 `Pvz1ChoiceModal` 替换 [shop_services_panel_helper.gd](../scripts/ui/shop_services_panel_helper.gd)（5 处）、[shop_tool_workshop_helper.gd](../scripts/ui/shop_tool_workshop_helper.gd)（1 处）及 [challenge_pact_ui_helper.gd](../scripts/ui/challenge_pact_ui_helper.gd)（1 处），`scripts/ui/` 原生弹窗控件已 **100% 清零**。

---

## Batch 2｜结算、流派觉醒、失败结算与地图事件全链路（`P0`）

> 目标：补齐此前漏单的主控脚本与 Act I 必经弹窗，统一局后结算与地图事件视觉语言，清除教练式冗余文案。

- [x] **2.1 战斗结算、战利品拆分、流派觉醒与胜利三选一**
  - 新建 [settlement_loot_card_helper.gd](../scripts/ui/settlement_loot_card_helper.gd)（162L），将 [settlement_loot_helper.gd](../scripts/ui/settlement_loot_helper.gd) 从 300L 压至 173L，全战利品/精英饰品/圣物卡切换暖羊皮纸+蓝天草坪+深墨字。
  - [battle_settlement_overlay.gd](../scripts/ui/battle_settlement_overlay.gd)（289L）与 [settlement_style_helper.gd](../scripts/ui/settlement_style_helper.gd)（106L）：换装暖橡木+深木凹槽，彻底移除 `"👆 请点选上方 1 张战利品，或点右侧跳过"` 冗余文案。
  - [specialty_awaken_helper.gd](../scripts/ui/specialty_awaken_helper.gd)（224L）：3 张流派觉醒卡与适配胶囊切换暖羊皮纸/暖木+蓝天草坪，去 12px 标签。
- [x] **2.2 失败结算主控、渲染器与爬塔进度条**
  - [game_over_renderer.gd](../scripts/ui/game_over_renderer.gd)（250L）与 [tower_progress_bar.gd](../scripts/ui/tower_progress_bar.gd)（199L）：冷灰蓝外框/KPI/分区全量换装暖橡木+羊皮纸，去 emoji，消除全部 `10–12px` 微字并保留 `AM-10` 锁图标尺寸规范。
- [x] **2.3 地图事件全链路、过幕过渡与结局罗盘**
  - [map_event_overlay.gd](../scripts/ui/map_event_overlay.gd)（279L）、[map_event_style_helper.gd](../scripts/ui/map_event_style_helper.gd)（202L）、[event_plant_picker_helper.gd](../scripts/ui/event_plant_picker_helper.gd)（199L）、[event_tier2_picker_helper.gd](../scripts/ui/event_tier2_picker_helper.gd)（73L）、[slot_machine_event_view.gd](../scripts/ui/slot_machine_event_view.gd)（269L）统一暖橡木+羊皮纸+蓝天草坪与深墨字，铭文工坊与只读卡组弹窗接入 `mark_dismissible_modal()` 防返回键穿底。
  - [act_transition_overlay.gd](../scripts/ui/act_transition_overlay.gd)（122L，已补接 `attach_centered_layout()`）与 [ending_compass_overlay.gd](../scripts/ui/ending_compass_overlay.gd)（112L）统一换装暖橡木+羊皮纸。

---

## Batch 3｜系统辅助弹窗与挑战契约（`P1`）

> 目标：清零剩余 `"ESC"` 关闭钮与最后 1 处主流程 `PopupMenu`，治理全库头号微字热点。

- [x] **3.1 核心速查卡 [core_guide_overlay.gd](../scripts/ui/core_guide_overlay.gd)（123L）**
  - `"ESC"` 关闭钮改为红底白 `×`，替换 2 处暗板为羊皮纸卡片；移动端自动将「键盘快捷键」说明卡切换为「触控操作」说明卡。
- [x] **3.2 历史战绩簿（重点治理全库第一微字热点）**
  - [run_history_overlay.gd](../scripts/ui/run_history_overlay.gd)（237L）：换装木质书架 + 羊皮纸；`"ESC"` 改为红 `×`；清除 3 处黑底滚动框；桌面端 `32px / 13px` 筛选按钮提升至 `40px / ≥ 15px`。
  - [run_history_detail_helper.gd](../scripts/ui/run_history_detail_helper.gd)（266L）：**专项清理 10 处 `9–12px` 微字**并重配浅底羊皮纸字色。
- [x] **3.3 画面适配、按键设置与挑战契约**
  - [display_adapt_overlay.gd](../scripts/ui/display_adapt_overlay.gd)（281L）：补齐暖橡木外框与红 `×` 关闭钮（控行 `≤ 285`）。
  - [keybind_settings_overlay.gd](../scripts/ui/keybind_settings_overlay.gd)（286L）：**移除 L153 `"🛠 调试 [F9]"` 的 `[F9]` 后缀**、精简 `12px` 冗余副标题、**补接 `attach_centered_layout()` 与返回手势**（必要时抽离样式 Helper 控行 `≤ 280`）。
  - [x] [challenge_pact_ui_helper.gd](../scripts/ui/challenge_pact_ui_helper.gd)（70L）：已于 Batch 1 提前使用 `Pvz1ChoiceModal` 替换最后 1 处主流程原生 `PopupMenu`。

---

## Batch 4｜旅行无尽大厅、局内浮层与平台感知文案（`P1`）

> 目标：消灭副模式暗底面板与局内浮层微字，补齐居中适配，并清除正文中写死的键盘提示。

- [x] **4.1 旅行无尽大厅与移栽托盘**
  - [travel_hub_ui.gd](../scripts/ui/travel_hub_ui.gd)（242L）与 [travel_hub_overlays.gd](../scripts/ui/travel_hub_overlays.gd)（217L）：替换 5+2 处冷暗面板为暖橡木+羊皮纸；左侧情报与契约区支持移动端触控滚动。
  - [relocation_tray_bar.gd](../scripts/ui/relocation_tray_bar.gd)（250L）：消除 6 处 `10–12px` 微字与 1 处暗底，放大按钮触控区。
- [x] **4.2 传送带、地形提示、天气角标、秘密种子浮层与 `[R]` 提示平台化**
  - 先瘦身 300/300 行的 [conveyor_belt_bar.gd](../scripts/ui/conveyor_belt_bar.gd) 与 292/300 行的 [terrain_hint_panel.gd](../scripts/ui/terrain_hint_panel.gd)（抽离样式/排版 Helper）。
  - 提亮并放大以下脚本中的 `10–12px` 微字与暗底板：
    - [terrain_hint_panel.gd](../scripts/ui/terrain_hint_panel.gd)（4 处微字 + 1 处暗板）
    - [weather_hud_pill.gd](../scripts/ui/weather_hud_pill.gd)（3 处微字 + 1 处暗板）
    - [left_hint_toast.gd](../scripts/ui/left_hint_toast.gd)（170L）
    - `scripts/ui/secret_seeds/` 全部 4 个脚本：[secret_seed_battle_tray.gd](../scripts/ui/secret_seeds/secret_seed_battle_tray.gd)（280L）、[secret_seed_choice_overlay.gd](../scripts/ui/secret_seeds/secret_seed_choice_overlay.gd)（159L，**补接 `attach_centered_layout()`**）、[secret_seed_popover_helper.gd](../scripts/ui/secret_seeds/secret_seed_popover_helper.gd)（150L，含 3 处微字）、[secret_seed_sticker_tab.gd](../scripts/ui/secret_seeds/secret_seed_sticker_tab.gd)（87L）
  - **平台感知按键文案**：将 [brain_trait_ui_catalog.gd](../scripts/ui/brain_trait_ui_catalog.gd#L142) 正文写死的 `"按 [b][R][/b] 切冰/火"` 改为按 `PlatformProfile.should_show_hotkeys()` 动态输出桌面按键或移动端触控提示。

---

## Batch 5｜精确化自动化门禁固化与失效 UID 收尾（`P0/P1`）

> 目标：将修订后的 UI 规范固化为无误报自动测试，清理历史失效 UID 警告，完成五阶段全绿终验。

- [x] **5.1 扩展精确化 UI 回归门禁（排除 `scripts/izombie/`、`i_zombie_preview_dialog.gd`、`scripts/debug/`）**
  - 扩展 [ui_copy_lock_suite.gd](../tools/tests/ui_copy_lock_suite.gd) 与 [mobile_reading_suite.gd](../tools/tests/mobile_reading_suite.gd)，新增硬断言：
    - 主流程 UI 零 `"ESC"` 文本关闭钮与按钮快捷键括号；
    - 主流程 UI 零原生 `ConfirmationDialog` / `AcceptDialog` / `PopupMenu`；
    - **分层字号断言**：正文/按钮移动端 `≥ 18px`；图标微角标白名单 `≥ 13px` 且配深色描边；仅桌面端键帽在移动端必须隐藏；
    - **双标准对比度断言**：深底（背景亮度 `≤ 0.42`）禁用/弱化文本亮度 `≥ 0.72`；浅底（背景亮度 `≥ 0.72`）弱化文本亮度 `≤ 0.40`；
    - **防误报零重叠断言**：仅检查布局容器（`HBoxContainer` / `VBoxContainer` / `GridContainer`）子项，以及可见 `Label` 与兄弟 `Label` / `Button` 之间无矩形重叠（放行合法的背景图/边框/选中框/锁图标/热区叠层）；
    - **返回键防穿底回归**：商店子弹窗（`ShopLabModal` / `Tier4BranchModal` / 净化弹窗 / `CardInheritModal` / `Pvz1ChoiceModal`）打开时触发返回手势仅关闭子弹窗，不退出到主菜单。
- [x] **5.2 清理失效 UID 警告与全量五阶段终验**
  - 修复根目录 [scenes/izombie_game.tscn](../scenes/izombie_game.tscn)（第 8 行 `izombie_potion_bar.gd`）与 [scenes/ui/pause_menu.tscn](../scenes/ui/pause_menu.tscn)（第 4 行 `dialog_panel.png`）失效 UID 警告（并顺带修复 [scenes/plants/explode_o_nut.tscn](../scenes/plants/explode_o_nut.tscn) 与 [scenes/plants/giant_wallnut.tscn](../scenes/plants/giant_wallnut.tscn) 失效 UID 警告）。
  - 跑通完整五阶段 `qa_check.ps1`（0 失败、0 `SCRIPT ERROR`、0 ObjectDB 泄漏）。

---

## 跨批次验收命令与纪律

- **每批改动后执行**：
  ```powershell
  powershell -ExecutionPolicy Bypass -File .agents/skills/godot-headless-qa/scripts/qa_check.ps1
  ```
  - 新增 `class_name` 或新脚本时禁用 `-SkipImport`；
  - 必验 [ui_copy_lock_suite.gd](../tools/tests/ui_copy_lock_suite.gd)、[mobile_reading_suite.gd](../tools/tests/mobile_reading_suite.gd)、[shop_ui_layout_suite.gd](../tools/tests/shop_ui_layout_suite.gd)、[battle_zombie_intel_suite.gd](../tools/tests/battle_zombie_intel_suite.gd)、[android_mobile_suite.gd](../tools/tests/android_mobile_suite.gd)、[android_mobile_p2_suite.gd](../tools/tests/android_mobile_p2_suite.gd)；
  - 确认零 `SCRIPT ERROR`、零 ObjectDB 泄漏、全部修改脚本 `≤ 300` 行。
