# Android 15 移动端适配与 PvZ1 UI 统一规范

> **状态**：现行权威规格（合并自 `ANDROID15_MOBILE_ADAPTATION_V1.md`、`MOBILE_READING_PHASE_2_3.md`，并吸收原 `UI_PVZ1_OPTIMIZATION_TASKLIST.md` 的四条硬性 UI 标准）  
> **实施状态**：Android 15 配置、PvZ2 三区战斗 HUD、手机端存档备份与 PvZ1 界面换装（Batch 0–5）均已落地；Android 15 真机与 APK 导出仍需单独实机复验。

---

## 1. Android 15（API 35）合规红线

| 维度 | 配置规范 | 说明 |
| --- | --- | --- |
| 引擎与构建 | Godot 4.7 · Gradle（`gradle_build/use_gradle_build=true`） | 原生支持 API 35 与 16KB 内存页对齐 |
| SDK 与架构 | `min_sdk=26`、`target_sdk=35`、`arm64-v8a` | 禁用 32 位与 x86 精简包体 |
| 渲染后端 | `renderer/rendering_method.mobile="gl_compatibility"` | 桌面端保留 `d3d12` / `Forward Plus`；移动端走 GLES3 |
| 纹理压缩 | `textures/vram_compression/import_etc2_astc=true` | 禁用 `s3tc_bptc` |
| 屏幕适配 | `window/stretch/aspect="expand"` + 横屏 `orientation=0` | 20:9 / 21:9 全面屏消除黑边 |
| Edge-to-Edge | `screen/edge_to_edge=true` + `immersive_mode=true` | 关键交互通过 `DisplayServer.get_display_safe_area()` 避让挖孔与手势条 |
| 返回手势 | 接管 `NOTIFICATION_WM_GO_BACK_REQUEST` | 先关子弹出窗/取消选中工具或卡片，无选中时才开设置弹窗 |
| 触控与隔离 | `pointing/emulate_mouse_from_touch=true`；`CheatPanel` 按 `OS.is_debug_build()` 拦截 | 发布包禁用作弊快捷键 |

---

## 2. PvZ1 视觉母版与四条硬性 UI 标准

> 排除范围：`scripts/izombie/` 全目录、`i_zombie_preview_dialog.gd` 与 `scripts/debug/` 暂不纳入主流程 PvZ1/UI 门禁扫描。

1. **PvZ1 视觉母版四合一收口**：以 [pvz1_ui_style.gd](../../scripts/ui/pvz1_ui_style.gd) 为统一入口（暖橡木/羊皮纸/蓝天草坪卡底/红底白 `×` 钮/禁用态高对比底板与字体回退链）。
2. **双对比度标准 + 分层字号底线**：
   - **深木/暗石底**（亮度 `≤ 0.42`）：主文本亮度 `≥ 0.88`，禁用/弱化文本亮度 **`≥ 0.72`**（配深描边）；
   - **羊皮纸/浅卡底**（亮度 `≥ 0.72`）：主文本亮度 `≤ 0.22`（`INK_DARK`），弱化/辅助文本亮度 **`≤ 0.40`**（`INK_MUTED`）；
   - **字号底线**：正文/按钮桌面端 `≥ 14–16px`（标题 `≥ 18–24px`），移动端 **`≥ 18px`**（标题 `≥ 21–26px`）；图标微角标移动端 `≥ 13–14px` 配 `≥ 2px` 深描边；仅桌面端快捷键帽在移动端隐藏。
3. **文案零冗余与平台感知按键提示**：清零教练式提示语、按钮快捷键括号（`[S]`/`[F9]`/`[F10]`/`"ESC"`）与无信息量副标题；正文键位提示须经 `PlatformProfile.should_show_hotkeys()` 动态切换桌面按键与移动端触控文案。
4. **触控热区、零原生弹窗与返回键防穿底**：按钮触控高度 `≥ 42–48px`；主流程 UI 禁用原生 `ConfirmationDialog` / `AcceptDialog` / `PopupMenu`（统一改用 [pvz1_choice_modal.gd](../../scripts/ui/pvz1_choice_modal.gd)）；居中弹窗接 `MobileViewportHelper.attach_centered_layout()`，普通 `Control` 子弹窗纳入 `MobileViewportHelper.close_top_overlay_in()` 防返回键穿底退出商店。

---

## 3. 战斗 PvZ2 三区布局与局外高频阅读页

- **战斗内 HUD**：
  1. 左上阳光徽章停靠安全区 `(safe_left + 8, safe_top + 4)`；
  2. 左侧竖排可滑大卡槽 `MobileSeedDock`（宽 `96px`，单卡 `82×62px`，支持 6–12 卡滚动，隐藏键盘角标）；
  3. 顶栏极简状态条右对齐于 `viewport_w - safe_right`；
  4. 右下拇指工具区 `64×64` 热区并排 `手套 / 缓时 / 铲子`，选中时浮现 `✕ 取消`；
  5. 底中旗帜波次条避让手势条与工具区；
  6. 「双相躁郁大脑」提供独立蓝/红态大按钮；左侧副栏右移至 `safe_left + 110`。
- **高频阅读页**：战前选种第二步/详情、商店详情、奖励三选一、奇遇、结算、Boss 预告及植物/僵尸/饰品/天气图鉴的长说明一律采用独立可触控滚动区（不靠缩小字号塞内容）；Toast 长文自动折行并限制在安全区。

---

## 4. 双端共码核心模块清单

| 模块 | 文件路径 | 职责 |
| --- | --- | --- |
| 平台特征抽象 | [platform_profile.gd](../../scripts/core/platform_profile.gd) | 零 Autoload 静态依赖；安全区、手指上偏 `Vector2(0, -44)`、拾取半径 `94px`、轻量缓时开关 |
| 移动端触控路由 | [mobile_touch_helper.gd](../../scripts/ui/mobile_touch_helper.gd) | 拖拽种植/铲除（阈值 `28px`）、返回键路由、取消浮标显隐 |
| 移动端 HUD 布局 | [mobile_hud_layout_helper.gd](../../scripts/ui/mobile_hud_layout_helper.gd) | 懒创建 `MobileSeedDock`/`MobileCancelBtn`，双端无损切换 |
| 路线图滑动 | [map_scroll_helper.gd](../../scripts/ui/map_scroll_helper.gd) | `InputEventScreenDrag` 单指横向拖滑 |
| 资源划收 | [sun.gd](../../scripts/effects/sun.gd)、[gold_coin.gd](../../scripts/effects/gold_coin.gd) | 兼容 `InputEventScreenTouch`/`Drag` 滑动拾取 |
| 轻量缓时降级 | [tactical_skill_helper.gd](../../scripts/core/tactical_skill_helper.gd)、[tactical_controller.gd](../../scripts/core/tactical_controller.gd) | 移动端跳过 `BackBufferCopy` 改纯色冷青覆层 |
| 调试与设置隔离 | [cheat_panel.gd](../../scripts/debug/cheat_panel.gd)、[settings_menu.gd](../../scripts/ui/settings_menu.gd) | 发布版禁作弊键；移动端隐藏快捷键与全屏行 |

---

## 5. 手机端存档备份与跨端迁移系统

- **原子写盘与容灾**：`SaveStorageHelper` 为 `RunSaveService` / `TravelSaveService` 提供 `.tmp` 原子替换与 `.bak` 自动回退。
- **切后台自动落盘**：`SaveLifecycleHelper` 在 `NOTIFICATION_APPLICATION_PAUSED` / `NOTIFICATION_WM_CLOSE_REQUEST` 统一落盘。
- **免权限 SAF 导入导出**：`SaveManagerOverlay` 调用 Godot 4.7 原生 `DisplayServer.file_dialog_show` 读写 `pvz_tower_save_*.json`（含 SHA-256 校验）。
- **跨设备存档码**：`MobileSaveBundleService` 提供 Deflate + Base64 + 校验头（`PVZR1:...`）一键复制粘贴。
- **本地 3 槽位与撤销**：导入/读档前自动备份 `auto_pre_import.json`。
- **导出预设**：`package/retain_data_on_uninstall=true` 与 `user_data_backup/allow=true`（注意：本地 `export_presets.cfg` 已被 `.gitignore` 忽略，需在构建机按上述参数准备）。

---

## 6. 自动化验收套件索引

- [android_mobile_suite.gd](../../tools/tests/android_mobile_suite.gd)（`AM-1 ~ AM-9`：配置、安全区、双相按钮、划收、拖拽、返回键、轻量缓时、路线图拖滑）
- [android_mobile_p2_suite.gd](../../tools/tests/android_mobile_p2_suite.gd)（含 `AM-23A ~ H` 阅读页与结算卡片验收）
- [mobile_reading_suite.gd](../../tools/tests/mobile_reading_suite.gd)（分层字号、双对比度、容器零重叠、返回键防穿底）
- [mobile_save_suite.gd](../../tools/tests/mobile_save_suite.gd)（`MS-1 ~ MS-6`：原子存盘、SAF 序列化、存档码与撤销）
- [ui_copy_lock_suite.gd](../../tools/tests/ui_copy_lock_suite.gd)（零 `"ESC"`/括号热键、零原生弹窗断言）
