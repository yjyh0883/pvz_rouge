# 盘丝空降盗贼（pansidong_rappler）· Method 4C 美术源

由 `rappler_parts_source.png`（3×3 纯白底模块化拼图，无任何绳索）经 `prepare_parts.py` 切分，精准镂空蛛卵提篮手柄蛛网空隙。

## 关键约定
- 悬吊行 `walk` **不绘制任何绳索**，由运行时 `ZombiePansidongRappler.attach_rope()` 的 `Line2D` 提供。
- 抓绳拳心严格锚定在格内像素 `(115.4, 32.0)`（对应 `RAPPLER_ROPE_LOCAL = (15.4, -58.0)` + 格心 `(100, 90)`），烘焙脚本强断言误差 `<= 2px`。

## 动画行（`cell 200×180`, `BASE = 176`, `pos = [0.0, -41.1]`, `scale = [0.78, 0.78]`）
- `walk`：16f @ 12 FPS 循环（悬吊摆腿、无绳）
- `eat` / `eat_armless`：12f @ 10 FPS 循环（落地啃咬）
- `walk_alt` / `walk_alt_armless`：16f @ 12 FPS 循环（落地行进拎篮，匹配 `speed = 22 px/s`）
- `fall`：6f @ 11 FPS 非循环（松绳→落地蹲伏挤压→衔接 `walk_alt[0]`）

## 复烘焙命令
```powershell
py -3 tools/art_source/pansidong_rappler/prepare_parts.py
py -3 tools/art_source/pansidong_rappler/bake.py tmp/work_previews/pansidong_rappler
```
