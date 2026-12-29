---
name: pvz-android-artboard
description: >-
  Use when creating or refreshing an Android-device resolution artboard
  (default 2000x909 / logical 1584x720, or auto-matched from a user screenshot),
  simulating common pvz_rouge UI screens offscreen via Godot 4.7 SubViewport,
  generating tmp/android_board/board.html, or visually inspecting mobile layout
  misalignment, overlap, punch-hole safe-area clipping, low contrast, or small
  fonts (<18px) without exporting an APK.
---

# pvz_rouge Android 设备画板与截图巡检

免打包 APK，直接用 Godot 4.7 离屏 `SubViewport` 按真机分辨率（默认 `2000×909`，逻辑视口 `1584×720`，左侧挖孔安全区 `80px`）批量渲染 18 个常用画面，输出交互式画板 `tmp/android_board/board.html` 与 UI 自动体检数据 `manifest.json`。

## 1. Quick Commands

```powershell
# 全量渲染 18 个常用画面并生成画板（加 -Open 自动用浏览器打开）
powershell -ExecutionPolicy Bypass -File .agents/skills/pvz-android-artboard/scripts/run_android_board.ps1 -Open

# 自动读取用户真机截图宽高，创建同分辨率画板
powershell -ExecutionPolicy Bypass -File .agents/skills/pvz-android-artboard/scripts/run_android_board.ps1 -FromScreenshot "path/to/phone.jpg" -Open

# UI 修改后只重拍指定画面（逗号分隔，快速对比）
powershell -ExecutionPolicy Bypass -File .agents/skills/pvz-android-artboard/scripts/run_android_board.ps1 -Only "08_seed_chooser,12_settlement,16_almanac_plant,18_game_over"

# 压力测试超大字号档位或更宽挖孔安全区
powershell -ExecutionPolicy Bypass -File .agents/skills/pvz-android-artboard/scripts/run_android_board.ps1 -FontPreset xlarge -SafeLeft 96 -OutDir "tmp/android_board_xl"
```

可选参数：

- `-FromScreenshot "<path>"`：用 `System.Drawing.Image` 自动读取图片分辨率（若同时显式传了 `-Resolution`，以 `-Resolution` 为准）。
- `-Resolution "<W>x<H>"`：目标物理分辨率，默认 `2000x909`；Godot 逻辑宽度自动按 `expand` 计算为 `round(W * 720 / H) × 720`。
- `-SafeLeft / -SafeTop / -SafeRight / -SafeBottom`：逻辑 px 安全区覆盖，默认 `80 / 0 / 0 / 0`。
- `-FontPreset auto|standard|large|xlarge`：字体倍率档位，默认 `large`（`1.15×`，仅内存覆盖不写盘）。
- `-Only "<csv>"`：仅渲染指定画面 ID（完整 ID 表见 [references/scenarios_and_audit.md](./references/scenarios_and_audit.md)）。
- `-OutDir "<path>"`：输出目录，默认 `tmp/android_board`。
- `-GodotBin "<path>"`：覆盖 Godot console 可执行文件路径（自动按 `$env:GODOT_BIN` → `D:\dev_sofeware\tools\godot4.7\...` → `D:\dev\godot\Godot_v4.7-stable_win64_console.exe` → `PATH` 解析）。
- `-TimeoutSec <sec>`：单次抓拍超时阈值，默认 `180`。
- `-Open`：完成后用默认浏览器打开 `board.html`。

## 2. Standard Workflow (UI Audit & Visual QA Loop)

1. **采集基线**：运行 `run_android_board.ps1`（有真机截图时传 `-FromScreenshot`），等待 `[PASS]`。
2. **先看体检表**：检查控制台 `Audit Summary` 中每页的 `MinF`、`Small`（`<18px`）、`Ovrlp`、`OOB`、`Safe`、`Clip`。
3. **视觉复核 PNG**：用 `read_file` 打开 `tmp/android_board/shots/<id>.png` 检查自动体检容易漏判的视觉问题——**羊皮纸阴影重影发虚、前景色与底色对比度不足、宽屏中轴偏移、滚动区空白断层、文字末行裁切、装饰按钮压住卡片**。
4. **修改与复拍**：修改对应 `scripts/ui/*.gd` 后，先用 `-Only "<ids>"` 快速复拍确认视觉效果，再运行 `godot-headless-qa` 做静态/数据/测试验收。

## 3. Outputs & Git Hygiene

- 全部产物输出到 `tmp/android_board/`（受 `.gitignore` 与 `tmp/.gdignore` 保护，绝不污染 Git 或触发 Godot 导入）：
  - `board.html`：零外部 CDN、内联 `manifest.json`，双击 `file://` 离线即开；含手机边框/挖孔开关、安全区与 `1280×720` 基准框、小字/重叠/越界高亮标注及 `1:1` 精检放大器（双坐标系实时读数）。
  - `manifest.json`：设备参数与每画面体检明细。
  - `shots/<id>.png`：精确 `W×H` 无损截图。
- 仅 `tools/android_board/` 下的 Godot `.gd`/`.tscn` 场景脚本需要随仓库保留（Godot `res://` 不加载点号目录 `.agents/`）。

## 4. Critical Invariants & Pitfalls

- **严禁加 `--headless` 抓图**：headless 使用 dummy 渲染器只会输出黑屏。脚本以屏外小窗口（`320×180` @ `4000,-4000`）启动 GPU 渲染，再用 `SubViewport`（`size = W×H`、`size_2d_override = round(W*720/H)×720`、`size_2d_override_stretch = true`）彻底绕开宿主显示器分辨率限制（例如 `1280×800` 笔记本也能无损拍 `2000×909`）。
- **严禁污染真实存档**：采集脚本启动时备份所有 `user://` 存档，退出前恢复；`DisplayAdaptService` 档位仅改内存缓存 `_loaded`/`_cfg`，不写盘。
- **挂在 `get_tree().root` 的弹窗需重挂进 `SubViewport`**：如 `hud.settings_menu`，重挂后须调用 `MobileViewportHelper.apply_centered_layout()` 与模式布局方法。
- **入场动画须等够帧数**：`MainMenu`（28 帧）、`BattleSettlementOverlay`（36 帧）、`GameOverUI`（34 帧）再 `await RenderingServer.frame_post_draw`，防止拍到半透明淡入态。
- **清理 Boss 状态机**：退出战斗场景前调用 `BossFsmController.fsm.dispose()`，避免 ObjectDB 泄漏。
- **新增 `class_name` 或脚本保持 `<= 300` 行**：`capture_android_screens.gd` 通过 `preload(...)` 引用同目录辅助脚本，不依赖 `global_script_class_cache`。

## 5. Resources

- 启动脚本：[scripts/run_android_board.ps1](./scripts/run_android_board.ps1)（兼容入口：`tools/android_board/run_android_board.ps1`）
- 画板生成器：[scripts/build_board.mjs](./scripts/build_board.mjs)
- 18 画面目录、扩展指南与体检规则：[references/scenarios_and_audit.md](./references/scenarios_and_audit.md)
- Godot 抓拍场景：`tools/android_board/capture_android_screens.tscn`
