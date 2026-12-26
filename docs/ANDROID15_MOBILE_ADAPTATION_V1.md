# Android 15（API 35）移动端适配规范 V1

> 本文档定义 `pvz_rouge`（植物大战僵尸 · 爬塔版）在 **一套代码双端兼容** 前提下适配 **Android 15（API 35）** 的技术架构、PvZ2 风格战斗 HUD 布局改造方案、核心触控交互规范与分期验收标准。

---

## 一、目标平台与 Android 15（API 35）合规红线

| 维度 | 配置规范 | 说明 |
| --- | --- | --- |
| **引擎与导出模板** | Godot 4.7 · Gradle 构建（`gradle_build/use_gradle_build=true`） | 原生支持 API 35 与 16KB 内存页对齐 |
| **SDK 与架构** | `min_sdk=26`、`target_sdk=35`、`arm64-v8a` | 禁用 32 位旧架构与 x86 以精简包体 |
| **渲染后端** | `renderer/rendering_method.mobile="gl_compatibility"` | 保留桌面端 `d3d12` / `Forward Plus`；移动端走 GLES3 最稳 |
| **纹理压缩** | `textures/vram_compression/import_etc2_astc=true` | Android 预设启用 `etc2_astc=true`、`s3tc_bptc=false` |
| **屏幕适配** | `window/stretch/aspect="expand"` + 横屏 `orientation=0` | 20:9 / 21:9 全面屏消除黑边，草坪外延背景自然铺满 |
| **强制 Edge-to-Edge** | `screen/edge_to_edge=true` + `immersive_mode=true` | 所有 HUD/关键交互通过 `DisplayServer.get_display_safe_area()` 避让挖孔/圆角/手势条 |
| **预测性返回手势** | 接管 `NOTIFICATION_WM_GO_BACK_REQUEST` | 战斗内优先取消当前选中工具/卡槽，无选中时打开设置弹窗 |
| **触控模拟与调试隔离** | `pointing/emulate_mouse_from_touch=true`；`CheatPanel` 按 `OS.is_debug_build()` 拦截 | 发布包禁用 F1/F2/F4/F6 作弊快捷键 |

---

## 二、界面布局决策：战斗参考 PvZ2，局外保留肉鸽骨架

### 2.1 战斗内 HUD（PvZ2 移动端方案）

桌面端 10–12 张植物卡横排顶栏在手机上单卡不足 `3.5mm` 极易误触，左侧 `x=8` 的工具栏也会撞上挖孔屏。移动端切换为 **PvZ2 三区布局**：

1. **左上阳光徽章**：复用 `SeedBankPanel` 左侧 `88px` 阳光槽，停靠安全区 `(safe_left + 8, safe_top + 4)`。
2. **左侧竖排可滑大卡槽（`MobileSeedDock`）**：
   - 宽 `96px`，单卡 **`82×62px`**，支持 6–12 张卡纵向滚动；
   - 避开前置挖孔与底部手势条，保留草坪 5×9 全尺寸显示；
   - 自动隐藏键盘数字角标 `[1]..[=]`。
3. **顶栏极简状态条**：仅保留 `金币 / 生命 / 倍速 / 暂停 / 菜单`，右对齐于 `viewport_w - safe_right`。
4. **右下拇指工具区**：`64×64` 大热区并排 `手套`、`缓时`、`铲子`；选中任一工具或卡片时在上方浮现 **`✕ 取消`** 按钮（替代 PC 右键取消）。
5. **底中旗帜波次条**：水平居中置于 `viewport_h - safe_bottom - 54`，同时避让手势条与右下工具区。
6. **双相切态 & 集火 / 禅境工具**：
   - 为「双相躁郁大脑」补齐独立蓝/红态大按钮（消除 `[R]` 键硬依赖）；
   - 左侧副栏自动移至 `MobileSeedDock` 右侧（`safe_left + 110`），不与卡槽或挖孔重叠。

### 2.2 局外界面（保持骨架，做触控减负）

- 保留现有的两步选卡（选大脑 → 选植物）、图鉴羊皮纸与杀戮尖塔式路线图骨架；
- **路线图**：[map_scroll_helper.gd](file:///d:/workspace/Godot/pvz_rouge/scripts/ui/map_scroll_helper.gd) 支持 `InputEventScreenDrag` 单指横向拖滑；
- **设置菜单**：[settings_menu.gd](file:///d:/workspace/Godot/pvz_rouge/scripts/ui/settings_menu.gd) 在移动端隐藏 `快捷键` 与 `全屏` 行，移除 `[F9]` 等键位后缀；
- 后续（P1 延伸）：将选卡与图鉴的纯 Hover 详情逐步转为「单击看详情 + 二次点击/按钮确认」。

---

## 三、双端共码架构与模块清单

| 模块 | 文件 | 职责与约束 |
| --- | --- | --- |
| **平台特征抽象** | `scripts/core/platform_profile.gd` | 无静态 Autoload 引用；提供 `is_mobile()`、桌面预览覆盖、安全区映射、手指上偏 `Vector2(0, -44)`、拾取半径 `94px`、轻量缓时开关 |
| **移动端触控路由** | `scripts/ui/mobile_touch_helper.gd` | 管理拖拽种植/拖拽铲除状态（阈值 `28px`，短点保留选中态、拖放直接落子/铲除）、手指防遮挡偏移、返回键优先级、取消浮标显隐 |
| **移动端 HUD 布局器** | `scripts/ui/mobile_hud_layout_helper.gd` | 懒创建 `MobileSeedDock` 与 `MobileCancelBtn`，动态重排顶栏/工具区/波次条；切回桌面时无损还原卡槽父节点 |
| **资源拾取划收** | [sun.gd](file:///d:/workspace/Godot/pvz_rouge/scripts/effects/sun.gd)、[gold_coin.gd](file:///d:/workspace/Godot/pvz_rouge/scripts/effects/gold_coin.gd) | 兼容 `InputEventScreenTouch` 点击与 `InputEventScreenDrag` 滑动收取，半径按 `PlatformProfile.get_pickup_radius()` 放大 |
| **双相切态 & 键位隐藏** | [tactical_hud_bar.gd](file:///d:/workspace/Godot/pvz_rouge/scripts/ui/tactical_hud_bar.gd)、[zen_tool_hud_bar.gd](file:///d:/workspace/Godot/pvz_rouge/scripts/ui/zen_tool_hud_bar.gd)、[plant_card.gd](file:///d:/workspace/Godot/pvz_rouge/scripts/ui/plant_card.gd) | 增加双相切态实体按钮、隐藏桌面键位角标、支持卡片按下即拖 |
| **轻量缓时降级** | [tactical_skill_helper.gd](file:///d:/workspace/Godot/pvz_rouge/scripts/core/tactical_skill_helper.gd)、[tactical_controller.gd](file:///d:/workspace/Godot/pvz_rouge/scripts/core/tactical_controller.gd) | 移动端跳过 `BackBufferCopy` 与 `hint_screen_texture`，改用纯色呼吸冷青覆层，避免低端 GPU 掉帧 |
| **调试与设置隔离** | [cheat_panel.gd](file:///d:/workspace/Godot/pvz_rouge/scripts/debug/cheat_panel.gd)、[settings_menu.gd](file:///d:/workspace/Godot/pvz_rouge/scripts/ui/settings_menu.gd) | 发布版禁用作弊键；移动端隐藏快捷键与全屏开关 |

---

## 四、分期落地与验收清单

- **P0（本轮已完成）**：Android 15 引擎配置与导出预设、`PlatformProfile`、安全区适配与返回键接管、阳光/金币划收、双相切态实体按钮、轻量缓时覆层、发布版作弊键隔离。
- **P1（本轮完成战斗核心）**：PvZ2 左侧竖排滚动卡槽 + 右下拇指工具栏 + `✕ 取消` 浮标、拖拽种植/铲除与手指上偏预览、路线图单指横滑、隐藏热键文字。后续可继续补齐局外商店/图鉴的单击详情确认与移动端我是僵尸预览手势。
- **P2（包体与真机压测）**：`assets/` 当前约 207 MB（排除 `generated_raw` 约 185 MB，其中 `zombies/` 92.3 MB、`audio/` 41.6 MB、`fonts/` 16.4 MB）。后续实施中文字体子集化、高帧图集压缩瘦身（目标 `<100 MB`）及 Android 15 挖孔屏/折叠屏/高刷真机回归。

### 自动化验收指标（`tools/tests/android_mobile_suite.gd`）

1. `AM-1`：`project.godot` 与 `export_presets.cfg` Android 15 合规参数校验；
2. `AM-2`：`PlatformProfile` 切换、安全区覆盖、偏移与拾取半径校验；
3. `AM-3`：10 卡 + 模拟挖孔安全区下 `MobileSeedDock` 布局、卡片宽度 `>=72px`、键位隐藏、波次条避让与 `MobileCancelBtn` 校验；
4. `AM-4`：双相躁郁大脑触控切态按钮显隐与 `blue -> red` 切换；
5. `AM-5`：触控滑动 `InputEventScreenDrag` 拾取阳光与金币；
6. `AM-6`：拖拽种植落子与短点保留选中态；
7. `AM-7`：`NOTIFICATION_WM_GO_BACK_REQUEST` 返回键优先取消工具；
8. `AM-8`：移动端轻量缓时覆层（无 `BackBufferCopy` / `ShaderMaterial`）与设置弹窗隐藏快捷键/全屏行；
9. `AM-9`：`MapScrollHelper` 支持 `InputEventScreenDrag` 横向滑动。

---

## 五、手机端存档备份与跨端迁移系统

为绕过 Android 11–15 对 `/Android/data/com.pvzrouge.tower/` 的 Scoped Storage 访问限制，同时保障卸载/切后台不丢进度，已实装以下能力：

- **原子写盘与 `.bak` 容灾**：`SaveStorageHelper` 为 `RunSaveService` / `TravelSaveService` 提供 `.tmp` 原子替换与 `.bak` 自动回退恢复。
- **切后台自动落盘**：`SaveLifecycleHelper` 在 `NOTIFICATION_APPLICATION_PAUSED` / `NOTIFICATION_WM_CLOSE_REQUEST` 时统一落盘 `UnlockService`、地图、商店、旅行营地与战斗外进度。
- **SAF 文件导出/导入（免权限）**：`SaveManagerOverlay` 调用 Godot 4.7 原生 Android SAF（`DisplayServer.file_dialog_show` + `content://` 直接读写），将全量存档（`pvz_tower_save_*.json`，含 SHA-256 校验）保存到任意用户可见目录或从微信/QQ/浏览器文件直接导入。
- **跨设备存档码**：`MobileSaveBundleService` 支持 Deflate + Base64 + 校验头（`PVZR1:...`）一键复制粘贴迁移。
- **本地 3 槽位与导入前备份**：沙盒内提供 3 个手动存档槽位（存入/读档/清空），每次导入/读档前自动保存 `auto_pre_import.json` 支持一键撤销。
- **卸载保留与系统备份**：`export_presets.cfg` 已启用 `package/retain_data_on_uninstall=true` 与 `user_data_backup/allow=true`（同步更新 `AndroidManifest.xml`）。
- **双入口**：主菜单移动端木牌「存档管理」（原「对局日志」位）与设置菜单侧栏「存档管理」。
- **自动化验收**：`tools/tests/mobile_save_suite.gd`（`MS-1 ~ MS-6`）。
