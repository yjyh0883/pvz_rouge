# 豆包 / Seedream DLC 美术生图提示词总表（pvz_rouge）

> **分工约定**：豆包 / Seedream（`image_edit`）**只负责生图并保存实底原图**；透明抠图、内孔清理、身高/阴影对齐、`.reanim` 骨骼烘焙、`.tres`/`.tscn` 接线与 `qa_check.ps1` 验收统一由后续入库管线完成。

---

## 一、两种用法说明

- **用法 A · 逐张复制（推荐精修，网页端 / 电脑版通用）**：
  1. 按下文各「会话」在豆包新建独立对话，上传该会话标明的参考图；
  2. 先发送对应的「会话开场锁风格指令」（`S-A` / `S-B` / `S-C`）等待回复确认；
  3. 逐条复制 `B1-01`、`B1-02`… 的 ```text 代码块发送，检查无误后按标注路径保存到 `tmp/素材合集/gemini/inbox/...` 并勾选 `- [x]`。
- **用法 B · 豆包电脑版按批直跑（最省心）**：
  - 在豆包电脑版 `pvz_rouge` 项目中，直接复制对应批次顶部的「一键整批指令」发给它，由它按清单依次调用 `image_edit` 生图落盘并等待你确认。

### 路径速查
- **风格参考图目录**：`tmp/素材合集/gemini/style_refs/`
  - `01_lawn_day.jpg`（5×9 草坪与棋盘透视参考）
  - `02_zombie_bucket.png`（铁桶僵尸：平视略俯视头饰视角、粗黑描边、灰绿皮肤基准）
  - `02_zombie_cone.png`（路障僵尸）
  - `02_zombie_flag.png`（旗帜僵尸：旗面与绑杆朝向基准）
  - `03_item_barometer.jpg`、`03_item_taco.png`（PvZ1 独立道具质感与厚描边基准）
- **原图收图根目录**：`tmp/素材合集/gemini/inbox/`（已被 `tmp/.gdignore` 与 `.gitignore` 隔离，禁止将原图直接放进 `assets/`）。

---

## 二、6 条全局生图铁律

1. **只生图不抠图**：必须输出完全均匀无渐变的实色背景；**严禁**透明 PNG、**严禁**灰白棋盘格伪透明底、**严禁**任何文字/水印/编号/边框/外发光。
2. **背景色选择**：
   - 默认统一 **纯白 `#FFFFFF`**（直接兼容现有 `ingest_gemini_batch.py` / `process_canal_zombies.py` 白底去底与清内孔）。
   - **例外（白骨岭专场 `B3-17`～`B3-26`）**：因同时含惨白骨骼与冷灰/幽青鬼火，改用 **纯品红 `#FF00FF`** 实色背景（**严禁绿幕**，绿幕会与僵尸灰绿皮肤串色；`#FF00FF` 图入库时统一做色键去底与溢色净化）。
3. **严禁投影与环境雾**：严禁脚底阴影、地面接触影、草地底座、烟雾/雾气拖尾。
4. **单张单主体与朝向留白**：每张只画 1 个孤立主体，全部 **面朝左（3/4 侧面）**，四周留白 12%–15%，头顶羽毛/武器/旗尖不得裁边。
5. **头饰视角防悬浮铁律**：路线 A 的帽子/头盔/罩子/法冠必须采用 **平视略偏俯视、3/4 朝左视角**（参照 `02_zombie_bucket.png`），底缘呈自然向下微弧的实边收口，**严禁仰视角露出底部整圈空心黑洞**（否则贴到骨骼头上会像悬浮在脸前）。
6. **衍生图严格锁定机位**：`_bare`（去甲）、`_dmg1` / `_dmg2`（战损）、`_walk_b` / `_eat`（动作帧）必须以对应主图为底图做**图生图局部编辑**，严格锁定画幅、机位、缩放比例与双脚/轮廓像素坐标不变，禁止因移除道具而重新放大或重新居中。

---

## 三、全量批次进度总览（共 37 张必选 + 6 张可选 = 43 张）

| 批次 | 目标 | 必选 | 可选 | 背景色 | 收图子目录 |
|---|---|---:|---:|---|---|
| **批次 1（P0）** | 现有资产修补（图腾重绘平视 + 铜盔深潜去盔） | 2 | 0 | `#FFFFFF` | `inbox/zombies_dlc_props/`、`inbox/canal_zombies/` |
| **批次 2（P1）** | 盘丝洞 DLC 首发包（草坪 + 2 套路线 A + 精英 + Boss） | 13 | 2 | `#FFFFFF` | `inbox/themes_dlc/`、`dlc_props_pansidong/`、`zombies_custom_pansidong/` |
| **批次 3（P2）** | 雨林 / 中式园林 / 白骨岭 DLC 扩充与 Boss | 22 | 4 | 雨林/园林 `#FFFFFF`；白骨岭 **`#FF00FF`** | `dlc_props_{rainforest,garden,baiguling}/`、`zombies_custom_{rainforest,garden,baiguling}/` |

---

## 四、通用会话开场锁风格指令（每开新对话先发对应一条）

### `S-A` 路线 A 开场：混合 `.reanim` 独立部件（`1:1`）

- **适用编号**：`B1-01`、`B2-02`～`B2-05`、`B3-01`～`B3-03`、`B3-09`～`B3-11`、`B3-17`～`B3-19`
- **上传参考图**：`tmp/素材合集/gemini/style_refs/02_zombie_bucket.png`、`02_zombie_cone.png`、`02_zombie_flag.png`、`03_item_barometer.jpg`

```text
请严格学习我上传的《植物大战僵尸1》（PopCap PvZ1）原版 2D 卡通手绘美术风格：
- 清晰的粗黑/深色手绘赛璐璐外描边，内部柔和块面明暗与轻微卡通做旧质感；
- 高饱和标志性配色与简练清晰的造型（60px 缩略图下依然一眼可认，避免写实 3D、过度细碎暗黑照片质感或日系二次元画风）；
- 接下来我会逐张让你生成“挂接在僵尸骨骼上的独立头饰或旗面部件”，每张图只生成 1 个孤立部件，严格遵守：
  1. 除白骨岭批次明确说明使用纯品红（#FF00FF）外，背景一律为完全均匀无渐变的纯白色（#FFFFFF）；严禁透明底、灰白棋盘格、场景元素；
  2. 严禁任何投影、外发光、烟雾拖尾、文字、水印、边框或编号；
  3. 仅画道具本身，不要画任何僵尸的头、脸、手或身体；主体居中留白 15%，不裁边。
- 安全边界：若在本地工作环境中执行，仅调用 image_edit 生成并保存原始实底图到指定路径，不要透明抠图、不要修改任何代码或 .tres/.gd、不要运行测试、不要提交 Git。
请先回复“已锁定 S-A 风格，等待指令”，不要先画图。
```

### `S-B` 路线 B 开场：大剪影拆件僵尸 / Boss（`1:1`）

- **适用编号**：`B1-02`、`B2-06`～`B2-15`、`B3-04`～`B3-08`、`B3-12`～`B3-16`、`B3-20`～`B3-26`
- **上传参考图**：`tmp/素材合集/gemini/style_refs/02_zombie_bucket.png`、`02_zombie_cone.png`、`02_zombie_flag.png`

```text
请严格学习我上传的《植物大战僵尸1》（PopCap PvZ1）原版 2D 卡通手绘美术风格：
- 粗黑/深色赛璐璐外描边，灰绿卡通僵尸皮肤、大小不一对眼、缺牙微张嘴型与标志性大剪影道具；
- 接下来我会逐张让你生成“独立大剪影僵尸 / 去甲态 / 拆件 / 动作帧”，每张只生成 1 个孤立主体，严格遵守：
  1. 除白骨岭批次明确说明使用纯品红（#FF00FF）外，背景一律为完全均匀无渐变的纯白色（#FFFFFF）；严禁透明底、灰白棋盘格、草地底座；
  2. 严禁脚底阴影、地面投影、外发光、文字、水印或拼接多视图；
  3. 全部面向画面左侧（3/4 侧面），双腿自然分开不围死封闭白洞，四周留白 12%-15%，完整置于画内不裁边。
- 安全边界：若在本地工作环境中执行，仅调用 image_edit 生成并保存原始实底图到指定路径，不要透明抠图、不要修改任何代码或 .tres/.gd、不要运行测试、不要提交 Git。
请先回复“已锁定 S-B 风格，等待指令”，不要先画图。
```

### `S-C` 路线 C 开场：DLC 草坪背景（`16:9`）

- **适用编号**：`B2-01`
- **上传参考图**：`tmp/素材合集/gemini/style_refs/01_lawn_day.jpg`

```text
请严格学习我上传的 `01_lawn_day.jpg`（PopCap PvZ1 经典白天草坪）的美术风格、笔触质感、鲜明色彩对比与 5 行 × 9 列网格透视：
- 接下来的战斗背景必须严格锁定原图 5×9 战斗格子的横向起止范围、格宽比例与行间清晰可辨的棋盘格交替明暗对比；
- 5×9 战斗格区域内部保持干净平整、无植物、无僵尸、无遮挡物；严禁文字、水印或 UI 元素。
- 安全边界：若在本地工作环境中执行，仅调用 image_edit 生成并保存原始实底图到指定路径，不要透明抠图、不要修改任何代码或 .tres/.gd、不要运行测试、不要提交 Git。
请先回复“已锁定 S-C 风格，等待指令”，不要先画图。
```

---

## 五、批次 1（P0 · 现有资产修补｜2 张必选）

### 豆包电脑版「一键整批指令」（可选用法 B）

```text
请阅读文档 `docs/DOUBAO_ART_PROMPTS.md` 的「批次 1（B1-01 至 B1-02）」，严格按其中指定的参考图、比例、背景色（#FFFFFF）与 Prompt 逐张调用 image_edit 生成原始实底图，并保存到对应的完整路径。
硬性约束：仅生图落盘，不要透明抠图、不要在 inbox 外创建文件、不要修改任何代码或 .tres/.gd、不要运行测试、不要提交 Git。完成后列出生成的文件路径与尺寸。
```

### 会话 1：既有修补件（上传 `02_zombie_bucket.png`、`assets/generated_raw/gemini_batches/zombies_dlc_props/prop_rainforest_totem.webp`、`tmp/素材合集/gemini/inbox/canal_zombies/canal_diver.png`）

#### - [x] `B1-01` 雨林图腾头罩重绘（平视铁桶视角）
- **路线/比例/背景**：路线 A1 ｜ `1:1` ｜ 纯白 `#FFFFFF`
- **参考图**：`tmp/素材合集/gemini/style_refs/02_zombie_bucket.png` + `assets/generated_raw/gemini_batches/zombies_dlc_props/prop_rainforest_totem.webp`
- **保存路径**：`tmp/素材合集/gemini/inbox/zombies_dlc_props/prop_rainforest_totem.png`

```text
请参考 `02_zombie_bucket.png` 的铁桶佩戴视角与 `prop_rainforest_totem.webp` 的外观细节，重新生成 1 张 1:1 的《植物大战僵尸1》风格独立“雨林木雕图腾头罩”：
- 外观继承：保留木质图腾面具雕纹、金色回纹上下镶边、青绿色松石镶嵌与顶部一丛红绿热带羽叶的高饱和卡通配色与粗黑描边；
- 视角纠偏（极其重要）：彻底放弃原图的仰视角，改为像 `02_zombie_bucket.png` 那样平视略偏俯视的 3/4 朝左角度（头盔略微向左前倾斜可盖住僵尸整颗脑袋）；底部筒口呈自然向下微弧的厚实木边收口，严禁露出底部整圈空心黑洞；
- 仅绘制木雕头罩本身，绝对不要画任何僵尸的头、脸、眼睛或身体；
- 纯平纯白背景（#FFFFFF），无任何投影、阴影、反光、文字或水印，主体居中留白 15%，不裁边。
仅调用 image_edit 生成并保存原始实底图到 `tmp/素材合集/gemini/inbox/zombies_dlc_props/prop_rainforest_totem.png`，不要透明抠图、不要修改任何代码或 .tres/.gd、不要运行测试、不要提交 Git。
```

#### - [x] `B1-02` 铜盔深潜僵尸 · 无盔裸态 `_bare`
- **路线/比例/背景**：路线 B2（图生图） ｜ `1:1` ｜ 纯白 `#FFFFFF`
- **参考底图**：`tmp/素材合集/gemini/inbox/canal_zombies/canal_diver.png`（风格辅助：`02_zombie_bucket.png`）
- **保存路径**：`tmp/素材合集/gemini/inbox/canal_zombies/canal_diver_bare.png`

```text
请严格以 `canal_diver.png` 为底图执行图生图局部去甲编辑，生成铜盔深潜僵尸的“头盔与气瓶被摧毁后的无甲形态”：
- 需要移除的部件：完整移除头部球形黄铜潜水头盔、右侧波纹输气管以及背后的黄铜气瓶；
- 需要自然补全的部位：在原头盔内部的头部位置自然补全完整的 PvZ1 小鬼僵尸（Imp）大头（灰绿色皮肤、头顶稀疏翘起的黑色乱发、一大一小暴凸的黄白圆眼配小黑瞳孔、张嘴露牙的坏笑嘴型；造型参考 `assets/zombies/imp/sheet.png`），并补全深蓝色破旧帆布潜服的领口与双肩轮廓；
- 像素级机位锁定（极其重要）：必须 100% 保持与原图完全相同的画幅、摄像机角度、人物缩放比例，以及双臂、躯干、水草铅靴双脚在画面中的精确像素位置，绝对不要因为去掉大头盔而把身体重新放大或重新居中；
- 背景保持完全均匀纯白色（#FFFFFF），严禁任何投影、阴影、水花特效或文字。
仅调用 image_edit 生成并保存原始实底图到 `tmp/素材合集/gemini/inbox/canal_zombies/canal_diver_bare.png`，不要透明抠图、不要修改任何代码或 .tres/.gd、不要运行测试、不要提交 Git。
```

---

## 六、批次 2（P1 · 盘丝洞 DLC 首发包｜13 必选 + 2 可选）

> **仓库已预置**：`assets/audio/bgm/world_pansidong.ogg` 与 `world_pansidong_bass.ogg`；本批补齐后即可完整上线 **盘丝洞 DLC 世界**（1 张背景 + 2 只路线 A 基础/旗手怪 + 1 只路线 B 精英 + 1 只路线 B 关底 Boss）。

### 豆包电脑版「一键整批指令」（可选用法 B）

```text
请阅读文档 `docs/DOUBAO_ART_PROMPTS.md` 的「批次 2（B2-01 至 B2-15，可选 B2-14/B2-15 一并/按需生成）」，严格按其中指定的参考图、比例、背景色（#FFFFFF）与 Prompt 逐张调用 image_edit 生成原始实底图，并保存到对应的完整路径（其中 _dmg1/_dmg2/_bare/_walk_b/_eat 必须使用对应主图做图生图）。
硬性约束：仅生图落盘，不要透明抠图、不要在 inbox 外创建文件、不要修改任何代码或 .tres/.gd、不要运行测试、不要提交 Git。完成后逐条列出保存路径。
```

### 会话 2A：盘丝洞草坪背景（先发 `S-C`，上传 `01_lawn_day.jpg`）

#### - [x] `B2-01` 盘丝洞幽谷战斗背景
- **路线/比例/背景**：路线 C ｜ `16:9` ｜ 全景场景
- **参考图**：`tmp/素材合集/gemini/style_refs/01_lawn_day.jpg`
- **保存路径**：`tmp/素材合集/gemini/inbox/themes_dlc/lawn_pansidong.png`

```text
请严格以 `01_lawn_day.jpg`（PvZ1 白天草坪）的构图、网格透视与左右边界为参考，生成 1 张 16:9 的 PvZ1 卡通手绘风《盘丝洞幽谷》战斗场景背景图：
- 网格锁定（极其重要）：
  1. 严格保持画面中部 5 行 × 9 列战斗格子的透视角度、格宽、格高、左右起止范围与 `01_lawn_day.jpg` 完全一致，方便玩家一眼定位每一格；
  2. 将 5×9 区域铺设为“青灰石砖与幽绿/淡紫苔藓”交替拼接的清晰棋盘格地砖（明暗交替对比明确，5×9 区域内部干净平整、无大石块、无角色、无植物、无僵尸）；
  3. 上下多出的画面自然延展为：上方悬垂溶洞钟乳石、卡通白色蛛网与暖橘色古风灯笼，下方延展为石阶边缘与零星枯草。
- 左右两侧边界：左侧保留带有破旧木廊与灯笼的古宅/山门门槛，右侧保留僵尸进场的石板坡路与垂落蛛丝藤蔓；
- 色彩明度控制：整体保持“夜晚洞窟但照明充足的中等偏亮明度”，让灰绿色僵尸和翠绿色植物站在棋盘格上时拥有极高视觉对比度，严禁黑糊成一团；
- 严禁文字、水印或 UI 图标。
仅调用 image_edit 生成并保存原始实底图到 `tmp/素材合集/gemini/inbox/themes_dlc/lawn_pansidong.png`，不要透明抠图、不要修改任何代码或 .tres/.gd、不要运行测试、不要提交 Git。
```

### 会话 2B：盘丝洞路线 A 独立部件（先发 `S-A`，上传 `02_zombie_bucket.png`、`02_zombie_cone.png`、`02_zombie_flag.png`）

#### - [x] `B2-02` 蛛丝竹笠护帽 · 完好态（`pansidong_webber`）
- **路线/比例/背景**：路线 A1 ｜ `1:1` ｜ 纯白 `#FFFFFF`
- **参考图**：`tmp/素材合集/gemini/style_refs/02_zombie_bucket.png`、`02_zombie_cone.png`
- **保存路径**：`tmp/素材合集/gemini/inbox/dlc_props_pansidong/prop_pansidong_webhat.png`

```text
请生成 1 张 1:1 的《植物大战僵尸1》风格独立“蛛丝破竹笠护帽”（用作僵尸头部护甲）：
- 外观设定：古旧深紫褐色编织圆锥斗笠，笠檐略微参差破损，帽身缠绕一圈醒目的米白色粗卡通蛛丝，帽檐上方伏着一只可爱搞怪的大眼黑紫色小蜘蛛，正面额前点缀一枚翠绿圆玉扣；
- 视角与结构（非常重要）：采用平视略偏俯视的 3/4 朝左视角（参考铁桶角度），斗笠底缘呈自然向下微弧的实边收口，严禁仰视角露出底部空心黑洞；
- 仅画竹笠头饰本身，绝对不要画僵尸的头、脸、眼睛、脖子或身体；
- 细节克制，缩放到 60px 宽依然轮廓清晰；纯平纯白背景（#FFFFFF），无阴影、无投影、无发光、无文字，居中留白 15%，不裁边。
仅调用 image_edit 生成并保存原始实底图到 `tmp/素材合集/gemini/inbox/dlc_props_pansidong/prop_pansidong_webhat.png`，不要透明抠图、不要修改任何代码或 .tres/.gd、不要运行测试、不要提交 Git。
```

#### - [x] `B2-03` 蛛丝竹笠护帽 · 轻损态 `dmg1`
- **路线/比例/背景**：路线 A2（图生图） ｜ `1:1` ｜ 纯白 `#FFFFFF`
- **参考底图**：`tmp/素材合集/gemini/inbox/dlc_props_pansidong/prop_pansidong_webhat.png`（`B2-02`）
- **保存路径**：`tmp/素材合集/gemini/inbox/dlc_props_pansidong/prop_pansidong_webhat_dmg1.png`

```text
严格以 `prop_pansidong_webhat.png` 为底图执行局部战损编辑，生成轻损态 `dmg1`：
- 保持完全相同的视角、尺寸、位置、配色与纯白背景（#FFFFFF）；
- 仅在斗笠顶侧边缘增加 1 处小型撕裂缺口，竹编表面增添 1–2 道粗黑卡通裂纹与断裂竹条毛刺，总体造型完整；
- 严禁移动或旋转物体，严禁添加阴影、飞溅碎片、文字或僵尸头部。
仅调用 image_edit 生成并保存原始实底图到 `tmp/素材合集/gemini/inbox/dlc_props_pansidong/prop_pansidong_webhat_dmg1.png`，不要透明抠图、不要修改任何代码或 .tres/.gd、不要运行测试、不要提交 Git。
```

#### - [x] `B2-04` 蛛丝竹笠护帽 · 重损态 `dmg2`
- **路线/比例/背景**：路线 A2（图生图） ｜ `1:1` ｜ 纯白 `#FFFFFF`
- **参考底图**：`tmp/素材合集/gemini/inbox/dlc_props_pansidong/prop_pansidong_webhat.png`（`B2-02`）
- **保存路径**：`tmp/素材合集/gemini/inbox/dlc_props_pansidong/prop_pansidong_webhat_dmg2.png`

```text
严格以 `prop_pansidong_webhat.png` 为底图执行局部战损编辑，生成重损态 `dmg2`：
- 保持完全相同的视角、尺寸、位置、配色与纯白背景（#FFFFFF）；
- 在斗笠顶侧与左右斜边增加 2–3 处明显破损大缺口，表面出现多道较深裂痕、掀起的竹片与散乱蛛丝，但注意不要把底缘正中央挖穿成一个孤立孔洞，确保一眼仍能认出竹笠；
- 严禁移动或旋转物体，严禁添加阴影、飞溅碎片、文字或僵尸头部。
仅调用 image_edit 生成并保存原始实底图到 `tmp/素材合集/gemini/inbox/dlc_props_pansidong/prop_pansidong_webhat_dmg2.png`，不要透明抠图、不要修改任何代码或 .tres/.gd、不要运行测试、不要提交 Git。
```

#### - [x] `B2-05` 盘丝洞战旗 · 旗面布料（`pansidong_scout`）
- **路线/比例/背景**：路线 A3 ｜ `1:1` ｜ 纯白 `#FFFFFF`
- **参考图**：`tmp/素材合集/gemini/style_refs/02_zombie_flag.png`
- **保存路径**：`tmp/素材合集/gemini/inbox/dlc_props_pansidong/prop_pansidong_flag.png`

```text
请参考 `02_zombie_flag.png` 的旗帜质感，生成 1 张 1:1 的《植物大战僵尸1》风格独立“盘丝战旗旗面布料”：
- 外观设定：残破锯齿边缘的深紫色古风三角战旗布料，边缘镶一圈暗金绣边，旗面中央印有一枚简洁醒目的亮黄与乳白色卡通蜘蛛徽记（外圈粗黑描边）；
- 结构与朝向（非常重要）：
  1. 只画旗面布料本身（右侧边缘带 2 个深褐色绑绳套环用于绑旗杆），绝对不要画木杆、不要画僵尸的手或身体；
  2. 统一为“右侧是竖直绑杆边，旗面向左轻微飘动”；
- 纯平纯白背景（#FFFFFF），无阴影、无投影、无文字水印，居中留白 15%，不裁边。
仅调用 image_edit 生成并保存原始实底图到 `tmp/素材合集/gemini/inbox/dlc_props_pansidong/prop_pansidong_flag.png`，不要透明抠图、不要修改任何代码或 .tres/.gd、不要运行测试、不要提交 Git。
```

### 会话 2C：盘丝背卵精英 `pansidong_cocoon`（先发 `S-B`，上传 `02_zombie_bucket.png`、`02_zombie_cone.png`）

#### - [x] `B2-06` 盘丝背卵僵尸 · 主立绘
- **路线/比例/背景**：路线 B1 ｜ `1:1` ｜ 纯白 `#FFFFFF`
- **参考图**：`tmp/素材合集/gemini/style_refs/02_zombie_bucket.png`、`02_zombie_cone.png`
- **保存路径**：`tmp/素材合集/gemini/inbox/zombies_custom_pansidong/pansidong_cocoon.png`

```text
请生成 1 张 1:1 高清的《植物大战僵尸1》风格全新精英僵尸全身立绘《盘丝背卵僵尸》：
- 角色造型：微佝偻的灰绿皮肤卡通僵尸（大小不一对眼、微张缺牙嘴），身穿破烂墨绿色与暗紫色粗布古风短褂、黑布捆腿布鞋；背部用粗麻绳扛着一个比上半身还大的“暖米黄色/浅琥珀色半透明大蛛茧卵囊”（注意用暖米黄与琥珀阴影色，避免纯白与背景混淆），卵囊表面缠满暗紫粗蛛丝，半透明壳内隐约透出几只剪影小蜘蛛；
- 姿势与抠图约束：面向画面左侧（3/4 侧面）迈步站姿，双腿自然前后分开留出空气间隙，肩颈/手臂与背后卵囊间均有清晰粗黑描边分界，不要把双脚或手臂围成大块封闭白洞；
- 纯平纯白背景（#FFFFFF），严禁脚底阴影、地面投影、底座、雾气、文字或水印，四周留白 12%-15%，完整置于画内不裁边。
仅调用 image_edit 生成并保存原始实底图到 `tmp/素材合集/gemini/inbox/zombies_custom_pansidong/pansidong_cocoon.png`，不要透明抠图、不要修改任何代码或 .tres/.gd、不要运行测试、不要提交 Git。
```

#### - [x] `B2-07` 盘丝背卵僵尸 · 去卵无甲态 `_bare`
- **路线/比例/背景**：路线 B2（图生图） ｜ `1:1` ｜ 纯白 `#FFFFFF`
- **参考底图**：`tmp/素材合集/gemini/inbox/zombies_custom_pansidong/pansidong_cocoon.png`（`B2-06`）
- **保存路径**：`tmp/素材合集/gemini/inbox/zombies_custom_pansidong/pansidong_cocoon_bare.png`

```text
请严格以 `pansidong_cocoon.png` 为底图执行局部去甲编辑，生成它的“背后蛛茧卵囊破裂脱落后的无甲形态”：
- 需要移除的部件：完整移除背后的巨型暖米黄色蛛茧卵囊、捆绑麻绳与身上大片蛛丝；
- 需要自然补全的部位：自然补全破烂墨绿深紫短褂的后背、肩胛以及头部后脑勺边缘；
- 像素级机位锁定：100% 保持与原图相同的画幅、摄像机角度、人物缩放比例以及头/手/双脚像素坐标不变，绝不重新放大或居中；
- 背景保持完全均匀纯白色（#FFFFFF），无任何阴影、碎片或文字。
仅调用 image_edit 生成并保存原始实底图到 `tmp/素材合集/gemini/inbox/zombies_custom_pansidong/pansidong_cocoon_bare.png`，不要透明抠图、不要修改任何代码或 .tres/.gd、不要运行测试、不要提交 Git。
```

#### - [x] `B2-08` 盘丝背卵僵尸 · 独立头部拆件 `_part_head`
- **路线/比例/背景**：路线 B3（图生图） ｜ `1:1` ｜ 纯白 `#FFFFFF`
- **参考底图**：`tmp/素材合集/gemini/inbox/zombies_custom_pansidong/pansidong_cocoon_bare.png`（`B2-07`）
- **保存路径**：`tmp/素材合集/gemini/inbox/zombies_custom_pansidong/pansidong_cocoon_part_head.png`

```text
以 `pansidong_cocoon_bare.png` 为角色外观参考，生成 1 张 1:1 的独立掉落部件贴图《僵尸完整头部》：
- 仅绘制面向左侧 3/4 侧面的完整灰绿僵尸头部（含原版发型、大小眼、缺牙嘴），颈部底部为圆润收口的粗黑描边断裂口；
- 绝对不要带任何衣领、麻绳、肩膀、手臂或卵囊边缘；
- 纯平纯白背景（#FFFFFF），居中留白 15%，无阴影、无投影、无文字。
仅调用 image_edit 生成并保存原始实底图到 `tmp/素材合集/gemini/inbox/zombies_custom_pansidong/pansidong_cocoon_part_head.png`，不要透明抠图、不要修改任何代码或 .tres/.gd、不要运行测试、不要提交 Git。
```

#### - [x] `B2-09` 盘丝背卵僵尸 · 独立手臂拆件 `_part_arm`
- **路线/比例/背景**：路线 B3（图生图） ｜ `1:1` ｜ 纯白 `#FFFFFF`
- **参考底图**：`tmp/素材合集/gemini/inbox/zombies_custom_pansidong/pansidong_cocoon.png`（`B2-06`）
- **保存路径**：`tmp/素材合集/gemini/inbox/zombies_custom_pansidong/pansidong_cocoon_part_arm.png`

```text
以 `pansidong_cocoon.png` 为角色外观参考，生成 1 张 1:1 的独立掉落部件贴图《僵尸单条前侧手臂》：
- 仅绘制僵尸前侧那条含墨绿/暗紫破袖口与灰绿僵尸手掌的整条手臂，肩部断口用圆润粗黑描边封闭，略斜向下摆动角度；
- 绝对不要带任何躯干、衣服下摆或卵囊；
- 纯平纯白背景（#FFFFFF），居中留白 15%，无阴影、无投影、无文字。
仅调用 image_edit 生成并保存原始实底图到 `tmp/素材合集/gemini/inbox/zombies_custom_pansidong/pansidong_cocoon_part_arm.png`，不要透明抠图、不要修改任何代码或 .tres/.gd、不要运行测试、不要提交 Git。
```

#### - [x] `B2-10` 盘丝背卵僵尸 · 独立破损蛛卵囊拆件 `_part_armor`
- **路线/比例/背景**：路线 B3（图生图） ｜ `1:1` ｜ 纯白 `#FFFFFF`
- **参考底图**：`tmp/素材合集/gemini/inbox/zombies_custom_pansidong/pansidong_cocoon.png`（`B2-06`）
- **保存路径**：`tmp/素材合集/gemini/inbox/zombies_custom_pansidong/pansidong_cocoon_part_armor.png`

```text
以 `pansidong_cocoon.png` 背后的卵囊为参考，生成 1 张 1:1 的独立掉落护甲部件贴图《破裂的蛛丝卵囊》：
- 仅绘制暖米黄/浅琥珀色大蛛茧卵囊本体，上方增加 1–2 道粗黑卡通裂口与翘起茧壳，完整粗黑外描边；
- 绝对不要带僵尸的后背、手臂、头或身体；
- 纯平纯白背景（#FFFFFF），居中留白 15%，无阴影、无投影、无文字。
仅调用 image_edit 生成并保存原始实底图到 `tmp/素材合集/gemini/inbox/zombies_custom_pansidong/pansidong_cocoon_part_armor.png`，不要透明抠图、不要修改任何代码或 .tres/.gd、不要运行测试、不要提交 Git。
```

### 会话 2D：盘丝洞关底 Boss `pansidong_queen` 盘丝蛛母（先发 `S-B`，上传 `02_zombie_bucket.png`、`02_zombie_cone.png`）

#### - [x] `B2-11` 盘丝蛛母 Boss · 主立绘
- **路线/比例/背景**：路线 B1 ｜ `1:1` ｜ 纯白 `#FFFFFF`
- **参考图**：`tmp/素材合集/gemini/style_refs/02_zombie_bucket.png`、`02_zombie_cone.png`
- **保存路径**：`tmp/素材合集/gemini/inbox/zombies_custom_pansidong/pansidong_queen.png`

```text
请生成 1 张 1:1 高清的《植物大战僵尸1》风格关卡 Boss 全身立绘《盘丝蛛母僵尸 Boss》：
- 角色气场与造型：体态高挑威严的 PvZ1 灰绿皮肤女性风卡通僵尸 Boss（保留经典一大一小卡通瞪眼、紫红色嘴唇与搞怪尖牙，不能画成唯美日系二次元美女），头戴华丽的暗金镶紫玉蜘蛛发冠，身穿破烂华贵的深紫绣金古装长袍与蛛网纹披帛；背后背架伸出 4 条夸张卡通化的粗黑亮紫节肢蜘蛛长腿（左右两侧各伸出 2 条，尖端带金饰护套，辨识度极强）；
- 姿势与抠图约束：面向画面左侧（3/4 侧面）威慑站姿，双脚分开露出完整下摆空隙，背后 4 条节肢蛛腿张开分布在外轮廓外侧、切勿交错围死大块封闭纯白洞；
- 纯平纯白背景（#FFFFFF），严禁脚底阴影、地面投影、底座、法阵或文字水印，四周留白 12%-15%，蛛腿与冠顶完整不裁边。
仅调用 image_edit 生成并保存原始实底图到 `tmp/素材合集/gemini/inbox/zombies_custom_pansidong/pansidong_queen.png`，不要透明抠图、不要修改任何代码或 .tres/.gd、不要运行测试、不要提交 Git。
```

#### - [x] `B2-12` 盘丝蛛母 Boss · 独立头部拆件 `_part_head`
- **路线/比例/背景**：路线 B3（图生图） ｜ `1:1` ｜ 纯白 `#FFFFFF`
- **参考底图**：`tmp/素材合集/gemini/inbox/zombies_custom_pansidong/pansidong_queen.png`（`B2-11`）
- **保存路径**：`tmp/素材合集/gemini/inbox/zombies_custom_pansidong/pansidong_queen_part_head.png`

```text
以 `pansidong_queen.png` 为参考，生成 1 张 1:1 的独立掉落部件贴图《盘丝蛛母头部（含蜘蛛发冠）》：
- 仅绘制面向左侧 3/4 侧面的完整蛛母头部连同暗金紫玉发冠，颈部底部为圆润完整的粗黑描边断裂口；
- 绝对不要带披帛、衣领、肩膀或背后的蜘蛛长腿；
- 纯平纯白背景（#FFFFFF），居中留白 15%，无阴影、无投影、无文字。
仅调用 image_edit 生成并保存原始实底图到 `tmp/素材合集/gemini/inbox/zombies_custom_pansidong/pansidong_queen_part_head.png`，不要透明抠图、不要修改任何代码或 .tres/.gd、不要运行测试、不要提交 Git。
```

#### - [x] `B2-13` 盘丝蛛母 Boss · 独立手臂拆件 `_part_arm`
- **路线/比例/背景**：路线 B3（图生图） ｜ `1:1` ｜ 纯白 `#FFFFFF`
- **参考底图**：`tmp/素材合集/gemini/inbox/zombies_custom_pansidong/pansidong_queen.png`（`B2-11`）
- **保存路径**：`tmp/素材合集/gemini/inbox/zombies_custom_pansidong/pansidong_queen_part_arm.png`

```text
以 `pansidong_queen.png` 为参考，生成 1 张 1:1 的独立掉落部件贴图《盘丝蛛母前侧单臂》：
- 仅绘制前侧含深紫绣金宽袖与尖甲灰绿手掌的整条手臂，肩部断口用圆润粗黑描边封闭，不要带躯干、裙摆或蛛腿；
- 纯平纯白背景（#FFFFFF），居中留白 15%，无阴影、无投影、无文字。
仅调用 image_edit 生成并保存原始实底图到 `tmp/素材合集/gemini/inbox/zombies_custom_pansidong/pansidong_queen_part_arm.png`，不要透明抠图、不要修改任何代码或 .tres/.gd、不要运行测试、不要提交 Git。
```

#### - [x] `B2-14` [可选] 盘丝蛛母 Boss · 交替迈步帧 `_walk_b`
- **路线/比例/背景**：路线 B4（图生图） ｜ `1:1` ｜ 纯白 `#FFFFFF`
- **参考底图**：`tmp/素材合集/gemini/inbox/zombies_custom_pansidong/pansidong_queen.png`（`B2-11`）
- **保存路径**：`tmp/素材合集/gemini/inbox/zombies_custom_pansidong/pansidong_queen_walk_b.png`

```text
严格以 `pansidong_queen.png` 为底图生成“行走交替迈步帧”：
- 100% 保持相同的角色服饰、发冠、配色、画幅、缩放比例、脚底水平高度和纯白背景（#FFFFFF）；
- 仅做动作变化：双腿前后交换迈步，4 条背后节肢蛛腿略微高低错开支撑摆动，双臂自然微摆，躯干微起伏；
- 严禁改变人物整体大小或横向居中位置，无阴影、无特效、无文字。
仅调用 image_edit 生成并保存原始实底图到 `tmp/素材合集/gemini/inbox/zombies_custom_pansidong/pansidong_queen_walk_b.png`，不要透明抠图、不要修改任何代码或 .tres/.gd、不要运行测试、不要提交 Git。
```

#### - [x] `B2-15` [可选] 盘丝蛛母 Boss · 扑咬帧 `_eat`
- **路线/比例/背景**：路线 B4（图生图） ｜ `1:1` ｜ 纯白 `#FFFFFF`
- **参考底图**：`tmp/素材合集/gemini/inbox/zombies_custom_pansidong/pansidong_queen.png`（`B2-11`）
- **保存路径**：`tmp/素材合集/gemini/inbox/zombies_custom_pansidong/pansidong_queen_eat.png`

```text
严格以 `pansidong_queen.png` 为底图生成“啃食/扑击动作帧”：
- 100% 保持相同的角色外观、服饰、发冠、画幅、缩放比例、脚底水平高度和纯白背景（#FFFFFF）；
- 仅做动作变化：上身略微前倾朝左，双臂与上侧 2 条节肢蛛腿抬起伸向左前方作抓取攻击姿态，嘴巴大大张开露出尖牙；
- 严禁改变人物整体大小，无阴影、无特效、无文字。
仅调用 image_edit 生成并保存原始实底图到 `tmp/素材合集/gemini/inbox/zombies_custom_pansidong/pansidong_queen_eat.png`，不要透明抠图、不要修改任何代码或 .tres/.gd、不要运行测试、不要提交 Git。
```

---

## 七、批次 3（P2 · 雨林 / 中式园林 / 白骨岭 DLC 扩充与 Boss｜22 必选 + 4 可选）

> **仓库已预置**：`lawn_rainforest.jpg` / `lawn_chinese_garden.jpg` / `lawn_baiguling.jpg` 与对应世界 BGM（含 `world_rainforest_boss.ogg` 与 `world_west_boss.ogg`），且已有各 2 只小怪。本批把三个世界扩展为完整阵容 + Boss。

### 豆包电脑版「一键整批指令」（可选用法 B，建议拆成 3A / 3B / 3C 三轮各发一次以免单轮过长）

```text
请先执行文档 `docs/DOUBAO_ART_PROMPTS.md` 的【会话 3A（B3-01 至 B3-08） / 会话 3B（B3-09 至 B3-16） / 会话 3C（B3-17 至 B3-26，注意会话 3C 全程强制使用纯品红 #FF00FF 背景）】中的其中一组。
严格按每条标注的参考图、比例、背景色与 Prompt 调用 image_edit 生成原始实底图并保存到指定完整路径。仅生图落盘，不要透明抠图、不要修改任何代码或 .tres/.gd、不要运行测试、不要提交 Git。
```

### 会话 3A：失落雨林扩充（羽冠先锋 + 雨林巨灵酋长 Boss｜6 必选 + 2 可选｜`#FFFFFF`）
*(先发 `S-A` / `S-B`，上传 `02_zombie_bucket.png`、`02_zombie_cone.png`)*

#### - [ ] `B3-01` 雨林羽冠头饰 · 完好态（`rainforest_feather`）
- **路线/比例/背景**：路线 A1 ｜ `1:1` ｜ 纯白 `#FFFFFF`
- **参考图**：`tmp/素材合集/gemini/style_refs/02_zombie_bucket.png`、`02_zombie_cone.png`
- **保存路径**：`tmp/素材合集/gemini/inbox/dlc_props_rainforest/prop_rainforest_feather.png`

```text
请生成 1 张 1:1 的《植物大战僵尸1》风格独立“雨林酋长羽冠头饰”：
- 外观设定：古朴黄金与木环额箍，正面镶嵌 1 颗亮绿松石菱形宝石，环上斜插着 5 片浓烈鲜红、橙黄与翠绿色的热带大羽毛（羽毛呈扇形略偏向右侧飘展）；
- 视角与结构：平视略偏俯视的 3/4 朝左角度（参考铁桶戴在头上的角度），底缘额环呈自然向下微弧的实边收口，严禁仰视角露出空心大黑洞；
- 仅画羽冠头饰本身，绝对不要画任何僵尸的头、脸、眼睛或身体；
- 纯平纯白背景（#FFFFFF），居中留白 15%，无阴影、无投影、无文字，羽毛尖端不裁边。
仅调用 image_edit 生成并保存原始实底图到 `tmp/素材合集/gemini/inbox/dlc_props_rainforest/prop_rainforest_feather.png`，不要透明抠图、不要修改任何代码或 .tres/.gd、不要运行测试、不要提交 Git。
```

#### - [ ] `B3-02` 雨林羽冠头饰 · 轻损态 `dmg1`
- **路线/比例/背景**：路线 A2（图生图） ｜ `1:1` ｜ 纯白 `#FFFFFF`
- **参考底图**：`tmp/素材合集/gemini/inbox/dlc_props_rainforest/prop_rainforest_feather.png`（`B3-01`）
- **保存路径**：`tmp/素材合集/gemini/inbox/dlc_props_rainforest/prop_rainforest_feather_dmg1.png`

```text
严格以 `prop_rainforest_feather.png` 为底图执行局部战损编辑，生成轻损态 `dmg1`：
- 保持完全相同的视角、尺寸、位置、配色与纯白背景（#FFFFFF）；
- 仅让右侧 1 片羽毛折弯并出现小缺口，额箍表面增加 1–2 道粗黑卡通划痕裂纹，其余完整；
- 严禁移动或旋转物体，无阴影、无碎片、无文字、无僵尸头部。
仅调用 image_edit 生成并保存原始实底图到 `tmp/素材合集/gemini/inbox/dlc_props_rainforest/prop_rainforest_feather_dmg1.png`，不要透明抠图、不要修改任何代码或 .tres/.gd、不要运行测试、不要提交 Git。
```

#### - [ ] `B3-03` 雨林羽冠头饰 · 重损态 `dmg2`
- **路线/比例/背景**：路线 A2（图生图） ｜ `1:1` ｜ 纯白 `#FFFFFF`
- **参考底图**：`tmp/素材合集/gemini/inbox/dlc_props_rainforest/prop_rainforest_feather.png`（`B3-01`）
- **保存路径**：`tmp/素材合集/gemini/inbox/dlc_props_rainforest/prop_rainforest_feather_dmg2.png`

```text
严格以 `prop_rainforest_feather.png` 为底图执行局部战损编辑，生成重损态 `dmg2`：
- 保持完全相同的视角、尺寸、位置、配色与纯白背景（#FFFFFF）；
- 中后方 2 片羽毛残断一半并明显破损缺角，正面绿松石出现裂纹，金木额箍两侧出现缺口与深裂纹（保留底部额环连贯不断开）；
- 严禁移动或旋转物体，无阴影、无碎片、无文字、无僵尸头部。
仅调用 image_edit 生成并保存原始实底图到 `tmp/素材合集/gemini/inbox/dlc_props_rainforest/prop_rainforest_feather_dmg2.png`，不要透明抠图、不要修改任何代码或 .tres/.gd、不要运行测试、不要提交 Git。
```

#### - [ ] `B3-04` 雨林巨灵酋长 Boss · 主立绘（`rainforest_chief`）
- **路线/比例/背景**：路线 B1 ｜ `1:1` ｜ 纯白 `#FFFFFF`
- **参考图**：`tmp/素材合集/gemini/style_refs/02_zombie_bucket.png`、`02_zombie_cone.png`
- **保存路径**：`tmp/素材合集/gemini/inbox/zombies_custom_rainforest/rainforest_chief.png`

```text
请生成 1 张 1:1 高清的《植物大战僵尸1》风格关卡 Boss 全身立绘《雨林巨灵酋长僵尸 Boss》：
- 体型与角色设定：如同巨人僵尸般上身宽大魁梧、粗臂厚腿的苔绿肤色卡通僵尸 Boss（保留经典搞怪大小眼与微张大嘴），头戴霸气的宽大彩色羽毛黄金木雕酋长头冠；左/右肩披挂青苔古石雕肩甲与藤蔓绳腰带，穿破旧卡其草裙裤，赤脚踩厚实泥草；右手斜提一根粗壮的刻满荧光青绿符文的图腾石柱木杖作为砸地重武器；
- 姿势与抠图约束：面向画面左侧（3/4 侧面）微俯威慑站姿，双脚自然大幅分开留出明显空隙，图腾重杖向前下方斜指且不遮挡双腿之间；
- 纯平纯白背景（#FFFFFF），严禁脚底阴影、地面投影、底座或文字，四周留白 12%-15%，羽冠与杖端完整不裁边。
仅调用 image_edit 生成并保存原始实底图到 `tmp/素材合集/gemini/inbox/zombies_custom_rainforest/rainforest_chief.png`，不要透明抠图、不要修改任何代码或 .tres/.gd、不要运行测试、不要提交 Git。
```

#### - [ ] `B3-05` 雨林巨灵酋长 Boss · 独立头部拆件 `_part_head`
- **路线/比例/背景**：路线 B3（图生图） ｜ `1:1` ｜ 纯白 `#FFFFFF`
- **参考底图**：`tmp/素材合集/gemini/inbox/zombies_custom_rainforest/rainforest_chief.png`（`B3-04`）
- **保存路径**：`tmp/素材合集/gemini/inbox/zombies_custom_rainforest/rainforest_chief_part_head.png`

```text
以 `rainforest_chief.png` 为参考，生成 1 张 1:1 的独立掉落部件贴图《雨林酋长头部（含羽冠）》：
- 仅绘制面向左侧 3/4 侧面的完整酋长僵尸头部连同羽冠头饰，颈部底部为圆润完整的粗黑描边断裂口；
- 绝对不要带石雕肩甲、藤蔓腰带、手臂或石柱木杖；
- 纯平纯白背景（#FFFFFF），居中留白 15%，无阴影、无投影、无文字。
仅调用 image_edit 生成并保存原始实底图到 `tmp/素材合集/gemini/inbox/zombies_custom_rainforest/rainforest_chief_part_head.png`，不要透明抠图、不要修改任何代码或 .tres/.gd、不要运行测试、不要提交 Git。
```

#### - [ ] `B3-06` 雨林巨灵酋长 Boss · 独立手臂拆件 `_part_arm`
- **路线/比例/背景**：路线 B3（图生图） ｜ `1:1` ｜ 纯白 `#FFFFFF`
- **参考底图**：`tmp/素材合集/gemini/inbox/zombies_custom_rainforest/rainforest_chief.png`（`B3-04`）
- **保存路径**：`tmp/素材合集/gemini/inbox/zombies_custom_rainforest/rainforest_chief_part_arm.png`

```text
以 `rainforest_chief.png` 为参考，生成 1 张 1:1 的独立掉落部件贴图《雨林酋长粗壮单臂》：
- 仅绘制带青苔手臂纹与厚实大手掌的单条粗臂，肩部断口用圆润粗黑描边封闭，不要带石肩甲、躯干或图腾木杖；
- 纯平纯白背景（#FFFFFF），居中留白 15%，无阴影、无投影、无文字。
仅调用 image_edit 生成并保存原始实底图到 `tmp/素材合集/gemini/inbox/zombies_custom_rainforest/rainforest_chief_part_arm.png`，不要透明抠图、不要修改任何代码或 .tres/.gd、不要运行测试、不要提交 Git。
```

#### - [ ] `B3-07` [可选] 雨林巨灵酋长 Boss · 交替迈步帧 `_walk_b`
- **路线/比例/背景**：路线 B4（图生图） ｜ `1:1` ｜ 纯白 `#FFFFFF`
- **参考底图**：`tmp/素材合集/gemini/inbox/zombies_custom_rainforest/rainforest_chief.png`（`B3-04`）
- **保存路径**：`tmp/素材合集/gemini/inbox/zombies_custom_rainforest/rainforest_chief_walk_b.png`

```text
严格以 `rainforest_chief.png` 为底图生成“行走交替迈步帧”：
- 100% 保持相同的角色外形、羽冠、图腾木杖、画幅、缩放比例、脚底水平高度和纯白背景（#FFFFFF）；
- 仅调整双腿前后迈步与肩部微摆、杖头微微前探，绝不改变角色整体大小，无阴影无文字。
仅调用 image_edit 生成并保存原始实底图到 `tmp/素材合集/gemini/inbox/zombies_custom_rainforest/rainforest_chief_walk_b.png`，不要透明抠图、不要修改任何代码或 .tres/.gd、不要运行测试、不要提交 Git。
```

#### - [ ] `B3-08` [可选] 雨林巨灵酋长 Boss · 砸地前扑帧 `_eat`
- **路线/比例/背景**：路线 B4（图生图） ｜ `1:1` ｜ 纯白 `#FFFFFF`
- **参考底图**：`tmp/素材合集/gemini/inbox/zombies_custom_rainforest/rainforest_chief.png`（`B3-04`）
- **保存路径**：`tmp/素材合集/gemini/inbox/zombies_custom_rainforest/rainforest_chief_eat.png`

```text
严格以 `rainforest_chief.png` 为底图生成“高举重杖准备重砸/啃击帧”：
- 100% 保持相同的角色外观、画幅、缩放比例、脚底水平高度和纯白背景（#FFFFFF）；
- 仅做动作变化：高举起图腾石柱木杖朝左前方蓄势重砸，大嘴怒张露出牙齿，无阴影无特效无文字。
仅调用 image_edit 生成并保存原始实底图到 `tmp/素材合集/gemini/inbox/zombies_custom_rainforest/rainforest_chief_eat.png`，不要透明抠图、不要修改任何代码或 .tres/.gd、不要运行测试、不要提交 Git。
```

---

### 会话 3B：中式园林扩充（戏曲脸谱盔 + 舞狮重甲精英｜8 必选｜`#FFFFFF`）
*(先发 `S-A` / `S-B`，上传 `02_zombie_bucket.png`、`02_zombie_cone.png`)*

#### - [x] `B3-09` 朱红戏曲武将盔 · 完好态（`garden_general`）
- **路线/比例/背景**：路线 A1 ｜ `1:1` ｜ 纯白 `#FFFFFF`
- **参考图**：`tmp/素材合集/gemini/style_refs/02_zombie_bucket.png`、`02_zombie_cone.png`
- **保存路径**：`tmp/素材合集/gemini/inbox/dlc_props_garden/prop_garden_mask.png`

```text
请生成 1 张 1:1 的《植物大战僵尸1》风格独立“朱红鎏金戏曲武将头盔”：
- 外观设定：中式园林卡通风武将钢盔，主体朱红烤漆金属配明黄鎏金云纹护额、正面小石狮金属徽记，头顶竖起一只红色小绒球帽缨（两侧点缀两条短短的弧形雉尾短翎）；
- 视角与结构：平视略偏俯视的 3/4 朝左角度（参考铁桶戴在头上的角度），底缘呈自然向下微弧的实边收口，严禁仰视角露出底部整圈空心黑洞；
- 仅画头盔本身，绝对不要画任何僵尸的头、脸、眼睛或身体；
- 纯平纯白背景（#FFFFFF），居中留白 15%，无阴影、无投影、无文字，翎羽完整不裁边。
仅调用 image_edit 生成并保存原始实底图到 `tmp/素材合集/gemini/inbox/dlc_props_garden/prop_garden_mask.png`，不要透明抠图、不要修改任何代码或 .tres/.gd、不要运行测试、不要提交 Git。
```

#### - [x] `B3-10` 朱红戏曲武将盔 · 轻损态 `dmg1`
- **路线/比例/背景**：路线 A2（图生图） ｜ `1:1` ｜ 纯白 `#FFFFFF`
- **参考底图**：`tmp/素材合集/gemini/inbox/dlc_props_garden/prop_garden_mask.png`（`B3-09`）
- **保存路径**：`tmp/素材合集/gemini/inbox/dlc_props_garden/prop_garden_mask_dmg1.png`

```text
严格以 `prop_garden_mask.png` 为底图执行局部战损编辑，生成轻损态 `dmg1`：
- 保持完全相同的视角、尺寸、位置、配色与纯白背景（#FFFFFF）；
- 仅在盔顶侧面增添 1 处小凹陷与 1–2 道粗黑卡通掉漆裂纹，帽缨微微歪斜；
- 严禁移动或旋转头盔，无阴影、无碎片、无文字、无僵尸头部。
仅调用 image_edit 生成并保存原始实底图到 `tmp/素材合集/gemini/inbox/dlc_props_garden/prop_garden_mask_dmg1.png`，不要透明抠图、不要修改任何代码或 .tres/.gd、不要运行测试、不要提交 Git。
```

#### - [x] `B3-11` 朱红戏曲武将盔 · 重损态 `dmg2`
- **路线/比例/背景**：路线 A2（图生图） ｜ `1:1` ｜ 纯白 `#FFFFFF`
- **参考底图**：`tmp/素材合集/gemini/inbox/dlc_props_garden/prop_garden_mask.png`（`B3-09`）
- **保存路径**：`tmp/素材合集/gemini/inbox/dlc_props_garden/prop_garden_mask_dmg2.png`

```text
严格以 `prop_garden_mask.png` 为底图执行局部战损编辑，生成重损态 `dmg2`：
- 保持完全相同的视角、尺寸、位置、配色与纯白背景（#FFFFFF）；
- 顶侧边缘与护额处各增 1 处明显缺口与大面积掉漆铁痕、一根短翎折断、帽顶产生较深裂纹（保留底缘轮廓不断开）；
- 严禁移动或旋转头盔，无阴影、无碎片、无文字、无僵尸头部。
仅调用 image_edit 生成并保存原始实底图到 `tmp/素材合集/gemini/inbox/dlc_props_garden/prop_garden_mask_dmg2.png`，不要透明抠图、不要修改任何代码或 .tres/.gd、不要运行测试、不要提交 Git。
```

#### - [x] `B3-12` 舞狮重甲精英 `garden_lion` · 主立绘
- **路线/比例/背景**：路线 B1 ｜ `1:1` ｜ 纯白 `#FFFFFF`
- **参考图**：`tmp/素材合集/gemini/style_refs/02_zombie_bucket.png`、`02_zombie_cone.png`
- **保存路径**：`tmp/素材合集/gemini/inbox/zombies_custom_garden/garden_lion.png`

```text
请生成 1 张 1:1 高清的《植物大战僵尸1》风格重甲精英僵尸全身立绘《舞狮僵尸》：
- 角色造型：壮实敦厚的 PvZ1 僵尸，头上戴着一只超大超夸张的“朱红鎏金中式喜庆卡通舞狮头套”（大圆卡通狮眼、宽扁鼻、明黄卷绒毛边框、额头金色独角与“王”字铜饰）；狮头下方连接红黄彩绸毛绒披肩罩住肩膀，身着深藏青色古风功夫灯笼裤与黑布鞋，粗壮灰绿手臂露在披肩外作舞狮摆动状；
- 佩戴贴合与抠图约束：狮头套下摆与毛绒披肩自然贴合在僵尸脖颈和双肩上，严禁像空壳一样悬浮或露出底部整圈空心黑洞；面向画面左侧（3/4 侧面），双腿明显分开站稳不围死白洞；
- 纯平纯白背景（#FFFFFF），严禁脚底阴影、地面投影、底座或文字，四周留白 12%-15%，狮角不裁边。
仅调用 image_edit 生成并保存原始实底图到 `tmp/素材合集/gemini/inbox/zombies_custom_garden/garden_lion.png`，不要透明抠图、不要修改任何代码或 .tres/.gd、不要运行测试、不要提交 Git。
```

#### - [x] `B3-13` 舞狮重甲精英 `garden_lion` · 去狮头裸态 `_bare`
- **路线/比例/背景**：路线 B2（图生图） ｜ `1:1` ｜ 纯白 `#FFFFFF`
- **参考底图**：`tmp/素材合集/gemini/inbox/zombies_custom_garden/garden_lion.png`（`B3-12`）
- **保存路径**：`tmp/素材合集/gemini/inbox/zombies_custom_garden/garden_lion_bare.png`

```text
请严格以 `garden_lion.png` 为底图执行局部去甲编辑，生成它的“舞狮头套与彩绸披肩被打碎后的无甲形态”：
- 需要移除的部件：完整移除头部巨大的舞狮头套以及肩上的红黄彩绸毛绒披肩；
- 需要自然补全的部位：露出原尺寸位置的灰绿/青灰调僵尸头部（几撮乱发、大小不一对眼、微张缺牙嘴），以及深藏青色中式短褂上衣与双肩轮廓；
- 像素级机位锁定：100% 保持与原图完全相同的画幅、摄像机角度、人物缩放比例以及手臂、深藏青功夫裤和双脚的精确像素坐标，绝不因去掉大狮头而把身体重新放大或重新居中；
- 背景保持完全均匀纯白色（#FFFFFF），无任何阴影、碎片或文字。
仅调用 image_edit 生成并保存原始实底图到 `tmp/素材合集/gemini/inbox/zombies_custom_garden/garden_lion_bare.png`，不要透明抠图、不要修改任何代码或 .tres/.gd、不要运行测试、不要提交 Git。
```

#### - [x] `B3-14` 舞狮重甲精英 · 独立头部拆件 `_part_head`
- **路线/比例/背景**：路线 B3（图生图） ｜ `1:1` ｜ 纯白 `#FFFFFF`
- **参考底图**：`tmp/素材合集/gemini/inbox/zombies_custom_garden/garden_lion_bare.png`（`B3-13`）
- **保存路径**：`tmp/素材合集/gemini/inbox/zombies_custom_garden/garden_lion_part_head.png`

```text
以 `garden_lion_bare.png` 为参考，生成 1 张 1:1 的独立掉落部件贴图《僵尸完整头部》：
- 仅绘制面向左侧 3/4 侧面的无帽僵尸头部，颈部底部为圆润完整的粗黑描边断裂口，不要带衣领或肩膀；
- 纯平纯白背景（#FFFFFF），居中留白 15%，无阴影、无投影、无文字。
仅调用 image_edit 生成并保存原始实底图到 `tmp/素材合集/gemini/inbox/zombies_custom_garden/garden_lion_part_head.png`，不要透明抠图、不要修改任何代码或 .tres/.gd、不要运行测试、不要提交 Git。
```

#### - [x] `B3-15` 舞狮重甲精英 · 独立手臂拆件 `_part_arm`
- **路线/比例/背景**：路线 B3（图生图） ｜ `1:1` ｜ 纯白 `#FFFFFF`
- **参考底图**：`tmp/素材合集/gemini/inbox/zombies_custom_garden/garden_lion_bare.png`（`B3-13`）
- **保存路径**：`tmp/素材合集/gemini/inbox/zombies_custom_garden/garden_lion_part_arm.png`

```text
以 `garden_lion_bare.png` 为参考，生成 1 张 1:1 的独立掉落部件贴图《僵尸前侧单臂》：
- 仅绘制含深藏青袖口与灰绿手掌的前侧单条手臂，肩部断口用圆润粗黑描边封闭，不要带躯干或披肩；
- 纯平纯白背景（#FFFFFF），居中留白 15%，无阴影、无投影、无文字。
仅调用 image_edit 生成并保存原始实底图到 `tmp/素材合集/gemini/inbox/zombies_custom_garden/garden_lion_part_arm.png`，不要透明抠图、不要修改任何代码或 .tres/.gd、不要运行测试、不要提交 Git。
```

#### - [x] `B3-16` 舞狮重甲精英 · 独立破损舞狮头套拆件 `_part_armor`
- **路线/比例/背景**：路线 B3（图生图） ｜ `1:1` ｜ 纯白 `#FFFFFF`
- **参考底图**：`tmp/素材合集/gemini/inbox/zombies_custom_garden/garden_lion.png`（`B3-12`）
- **保存路径**：`tmp/素材合集/gemini/inbox/zombies_custom_garden/garden_lion_part_armor.png`

```text
以 `garden_lion.png` 头上的舞狮头套为参考，生成 1 张 1:1 的独立掉落护甲部件贴图《破损的舞狮头套》：
- 仅绘制朱红鎏金舞狮头套本体（带轻微破损裂纹与 1 处边缘小缺口），完整粗黑外描边；
- 绝对不要带僵尸的颈部、手臂或裤子；
- 纯平纯白背景（#FFFFFF），居中留白 15%，无阴影、无投影、无文字。
仅调用 image_edit 生成并保存原始实底图到 `tmp/素材合集/gemini/inbox/zombies_custom_garden/garden_lion_part_armor.png`，不要透明抠图、不要修改任何代码或 .tres/.gd、不要运行测试、不要提交 Git。
```

---

### 会话 3C：白骨岭扩充与 Boss（白骨法冠 + 白骨大将 Boss｜8 必选 + 2 可选｜⚠️ 全程强制 `#FF00FF` 纯品红底）
*(先发 `S-A` / `S-B`，上传 `02_zombie_bucket.png`、`02_zombie_cone.png`；**注意：本组 10 张背景全部改用纯品红 `#FF00FF`，角色本体绝对不能出现品红/洋红/亮紫红配色，确保骨骼与幽青鬼火能干净抠出**)*

#### - [ ] `B3-17` 白骨法冠 · 完好态（`baiguling_acolyte`）
- **路线/比例/背景**：路线 A1 ｜ `1:1` ｜ **纯品红 `#FF00FF`**
- **参考图**：`tmp/素材合集/gemini/style_refs/02_zombie_bucket.png`、`02_zombie_cone.png`
- **保存路径**：`tmp/素材合集/gemini/inbox/dlc_props_baiguling/prop_baiguling_crown.png`

```text
请生成 1 张 1:1 的《植物大战僵尸1》风格独立“白骨鬼火法冠”（⚠️ 注意：本张强制使用纯平纯品红色 #FF00FF 背景，且道具本身严禁使用任何品红、洋红或紫红色）：
- 外观设定：暗银铁环底座上拼接数根象牙白/灰白兽骨獠牙组成王冠轮廓，法冠正中嵌着一枚冰青色晶石，顶部燃着一撮俏皮卡通的青蓝色冷鬼火（高饱和冰青配深青描边）；
- 视角与结构：平视略偏俯视的 3/4 朝左角度（参考铁桶戴在头上的角度），底缘暗银铁环呈自然向下微弧的实边收口，严禁仰视角露出底部整圈空心黑洞；
- 仅画白骨法冠本身，绝对不要画僵尸的头、脸、眼睛或身体；
- 背景必须为完全均匀无渐变的纯品红色（#FF00FF），严禁白底、透明底、棋盘格、任何投影、光晕或文字，主体居中留白 15%，不裁边。
仅调用 image_edit 生成并保存原始实底图到 `tmp/素材合集/gemini/inbox/dlc_props_baiguling/prop_baiguling_crown.png`，不要透明抠图、不要修改任何代码或 .tres/.gd、不要运行测试、不要提交 Git。
```

#### - [ ] `B3-18` 白骨法冠 · 轻损态 `dmg1`
- **路线/比例/背景**：路线 A2（图生图） ｜ `1:1` ｜ **纯品红 `#FF00FF`**
- **参考底图**：`tmp/素材合集/gemini/inbox/dlc_props_baiguling/prop_baiguling_crown.png`（`B3-17`）
- **保存路径**：`tmp/素材合集/gemini/inbox/dlc_props_baiguling/prop_baiguling_crown_dmg1.png`

```text
严格以 `prop_baiguling_crown.png` 为底图执行局部战损编辑，生成轻损态 `dmg1`：
- 保持完全相同的视角、尺寸、位置、配色与完全均匀的纯品红色背景（#FF00FF）；
- 仅在右侧一根白骨尖角增添 1 处断缺与 1–2 道粗黑卡通裂纹，其余完整；
- 严禁出现品红色系道具色、阴影、碎片或僵尸头部。
仅调用 image_edit 生成并保存原始实底图到 `tmp/素材合集/gemini/inbox/dlc_props_baiguling/prop_baiguling_crown_dmg1.png`，不要透明抠图、不要修改任何代码或 .tres/.gd、不要运行测试、不要提交 Git。
```

#### - [ ] `B3-19` 白骨法冠 · 重损态 `dmg2`
- **路线/比例/背景**：路线 A2（图生图） ｜ `1:1` ｜ **纯品红 `#FF00FF`**
- **参考底图**：`tmp/素材合集/gemini/inbox/dlc_props_baiguling/prop_baiguling_crown.png`（`B3-17`）
- **保存路径**：`tmp/素材合集/gemini/inbox/dlc_props_baiguling/prop_baiguling_crown_dmg2.png`

```text
严格以 `prop_baiguling_crown.png` 为底图执行局部战损编辑，生成重损态 `dmg2`：
- 保持完全相同的视角、尺寸、位置、配色与完全均匀的纯品红色背景（#FF00FF）；
- 左右两侧共 2 根骨角折断，青玉出现裂痕，暗银底座两侧有明显凹缺与深裂纹（保留底缘环连贯不断开）；
- 严禁阴影、碎片、文字或僵尸头部。
仅调用 image_edit 生成并保存原始实底图到 `tmp/素材合集/gemini/inbox/dlc_props_baiguling/prop_baiguling_crown_dmg2.png`，不要透明抠图、不要修改任何代码或 .tres/.gd、不要运行测试、不要提交 Git。
```

#### - [ ] `B3-20` 白骨大将 Boss `baiguling_lord` · 主立绘
- **路线/比例/背景**：路线 B1 ｜ `1:1` ｜ **纯品红 `#FF00FF`**
- **参考图**：`tmp/素材合集/gemini/style_refs/02_zombie_bucket.png`、`02_zombie_cone.png`
- **保存路径**：`tmp/素材合集/gemini/inbox/zombies_custom_baiguling/baiguling_lord.png`

```text
请生成 1 张 1:1 高清的《植物大战僵尸1》风格关卡 Boss 全身立绘《白骨大将僵尸 Boss》（⚠️ 注意：本张强制使用纯平纯品红色 #FF00FF 背景，角色本体严禁出现任何品红、洋红或紫红色调）：
- 角色造型：高大威猛的 PvZ1 灰淡蓝皮肤卡通僵尸大将（保持大小不一对眼且瞳孔泛青蓝冷光、咧嘴尖牙的 PvZ 搞怪质感），头戴高耸惨白兽骨头盔/骨冠，双肩佩戴厚实的象牙白兽骨巨型肩甲，身穿炭黑与深靛蓝破烂重甲战袍（配暗银铁片腰带与黑靴），右手斜拖一把带缺口的惨白巨兽骨大刀指向左下方；
- 姿势与抠图约束：面向画面左侧（3/4 侧面）霸气站姿，双腿自然大幅分开不沾粘衣摆，骨刀在前侧斜指、切勿与双腿围出封闭背景空洞；
- 背景必须为完全均匀无渐变的纯品红色（#FF00FF），严禁白底、透明底、棋盘格、脚底阴影、地面投影或文字，四周留白 12%-15%，骨冠与刀尖完整不裁边。
仅调用 image_edit 生成并保存原始实底图到 `tmp/素材合集/gemini/inbox/zombies_custom_baiguling/baiguling_lord.png`，不要透明抠图、不要修改任何代码或 .tres/.gd、不要运行测试、不要提交 Git。
```

#### - [ ] `B3-21` 白骨大将 Boss `baiguling_lord` · 去骨甲裸态 `_bare`
- **路线/比例/背景**：路线 B2（图生图） ｜ `1:1` ｜ **纯品红 `#FF00FF`**
- **参考底图**：`tmp/素材合集/gemini/inbox/zombies_custom_baiguling/baiguling_lord.png`（`B3-20`）
- **保存路径**：`tmp/素材合集/gemini/inbox/zombies_custom_baiguling/baiguling_lord_bare.png`

```text
请严格以 `baiguling_lord.png` 为底图执行局部去甲编辑，生成它的“兽骨头冠与巨型骨肩甲被击碎后的无甲形态”：
- 需要移除的部件：完整移除头顶的兽骨头冠与双肩的惨白兽骨肩甲（手上的兽骨大刀可保留或换成破损残柄，请统一为：保留破损骨刀在手中，仅卸去头冠与双肩骨甲）；
- 需要自然补全的部位：露出原头部位置的灰淡蓝僵尸光头与乱发、发亮青瞳，以及炭黑深靛蓝战袍双肩布料；
- 像素级机位锁定：100% 保持与原图相同的画幅、摄像机角度、人物缩放比例以及战袍下摆和双脚的精确像素坐标不变，绝不重新放大或居中；
- 背景保持完全均匀的纯品红色（#FF00FF），无任何阴影、碎片或文字。
仅调用 image_edit 生成并保存原始实底图到 `tmp/素材合集/gemini/inbox/zombies_custom_baiguling/baiguling_lord_bare.png`，不要透明抠图、不要修改任何代码或 .tres/.gd、不要运行测试、不要提交 Git。
```

#### - [ ] `B3-22` 白骨大将 Boss · 独立头部拆件 `_part_head`
- **路线/比例/背景**：路线 B3（图生图） ｜ `1:1` ｜ **纯品红 `#FF00FF`**
- **参考底图**：`tmp/素材合集/gemini/inbox/zombies_custom_baiguling/baiguling_lord_bare.png`（`B3-21`）
- **保存路径**：`tmp/素材合集/gemini/inbox/zombies_custom_baiguling/baiguling_lord_part_head.png`

```text
以 `baiguling_lord_bare.png` 为参考，生成 1 张 1:1 的独立掉落部件贴图《白骨大将头部》：
- 仅绘制面向左侧 3/4 侧面的无冠僵尸头部（灰淡蓝皮肤、青蓝亮眼、乱发），颈部底部为圆润完整的粗黑描边断裂口，不要带战袍领口或肩甲；
- 纯平纯品红色背景（#FF00FF），居中留白 15%，无阴影、无投影、无文字。
仅调用 image_edit 生成并保存原始实底图到 `tmp/素材合集/gemini/inbox/zombies_custom_baiguling/baiguling_lord_part_head.png`，不要透明抠图、不要修改任何代码或 .tres/.gd、不要运行测试、不要提交 Git。
```

#### - [ ] `B3-23` 白骨大将 Boss · 独立手臂拆件 `_part_arm`
- **路线/比例/背景**：路线 B3（图生图） ｜ `1:1` ｜ **纯品红 `#FF00FF`**
- **参考底图**：`tmp/素材合集/gemini/inbox/zombies_custom_baiguling/baiguling_lord_bare.png`（`B3-21`）
- **保存路径**：`tmp/素材合集/gemini/inbox/zombies_custom_baiguling/baiguling_lord_part_arm.png`

```text
以 `baiguling_lord_bare.png` 为参考，生成 1 张 1:1 的独立掉落部件贴图《白骨大将前侧单臂》：
- 仅绘制前侧含炭黑深靛蓝甲袖与灰淡蓝手掌的整条手臂（不带大刀、不带肩甲、不带躯干），肩部断口用圆润粗黑描边封闭；
- 纯平纯品红色背景（#FF00FF），居中留白 15%，无阴影、无投影、无文字。
仅调用 image_edit 生成并保存原始实底图到 `tmp/素材合集/gemini/inbox/zombies_custom_baiguling/baiguling_lord_part_arm.png`，不要透明抠图、不要修改任何代码或 .tres/.gd、不要运行测试、不要提交 Git。
```

#### - [ ] `B3-24` 白骨大将 Boss · 独立破损骨甲拆件 `_part_armor`
- **路线/比例/背景**：路线 B3（图生图） ｜ `1:1` ｜ **纯品红 `#FF00FF`**
- **参考底图**：`tmp/素材合集/gemini/inbox/zombies_custom_baiguling/baiguling_lord.png`（`B3-20`）
- **保存路径**：`tmp/素材合集/gemini/inbox/zombies_custom_baiguling/baiguling_lord_part_armor.png`

```text
以 `baiguling_lord.png` 头上的兽骨头冠为参考，生成 1 张 1:1 的独立掉落护甲部件贴图《破裂的兽骨大将头冠》：
- 仅绘制惨白兽骨大将头冠本体（带 2 处断角与粗黑裂纹），完整粗黑外描边，不要带僵尸头部或肩膀；
- 纯平纯品红色背景（#FF00FF），居中留白 15%，无阴影、无投影、无文字。
仅调用 image_edit 生成并保存原始实底图到 `tmp/素材合集/gemini/inbox/zombies_custom_baiguling/baiguling_lord_part_armor.png`，不要透明抠图、不要修改任何代码或 .tres/.gd、不要运行测试、不要提交 Git。
```

#### - [ ] `B3-25` [可选] 白骨大将 Boss · 交替迈步帧 `_walk_b`
- **路线/比例/背景**：路线 B4（图生图） ｜ `1:1` ｜ **纯品红 `#FF00FF`**
- **参考底图**：`tmp/素材合集/gemini/inbox/zombies_custom_baiguling/baiguling_lord.png`（`B3-20`）
- **保存路径**：`tmp/素材合集/gemini/inbox/zombies_custom_baiguling/baiguling_lord_walk_b.png`

```text
严格以 `baiguling_lord.png` 为底图生成“行走交替迈步帧”：
- 100% 保持相同的角色盔甲、骨刀、画幅、缩放比例、脚底水平高度和完全均匀的纯品红色背景（#FF00FF）；
- 仅调整双腿前后交换迈步与手臂微摆、身体略微前倾，绝不改变角色整体大小，无阴影无文字。
仅调用 image_edit 生成并保存原始实底图到 `tmp/素材合集/gemini/inbox/zombies_custom_baiguling/baiguling_lord_walk_b.png`，不要透明抠图、不要修改任何代码或 .tres/.gd、不要运行测试、不要提交 Git。
```

#### - [ ] `B3-26` [可选] 白骨大将 Boss · 挥刀啃击帧 `_eat`
- **路线/比例/背景**：路线 B4（图生图） ｜ `1:1` ｜ **纯品红 `#FF00FF`**
- **参考底图**：`tmp/素材合集/gemini/inbox/zombies_custom_baiguling/baiguling_lord.png`（`B3-20`）
- **保存路径**：`tmp/素材合集/gemini/inbox/zombies_custom_baiguling/baiguling_lord_eat.png`

```text
严格以 `baiguling_lord.png` 为底图生成“挥刀劈砍/啃食动作帧”：
- 100% 保持相同的角色外观、画幅、缩放比例、脚底水平高度和完全均匀的纯品红色背景（#FF00FF）；
- 仅做动作变化：高举起手中巨兽骨大刀向前劈砍、上身前倾、嘴大张露出尖牙，无阴影无光效无文字。
仅调用 image_edit 生成并保存原始实底图到 `tmp/素材合集/gemini/inbox/zombies_custom_baiguling/baiguling_lord_eat.png`，不要透明抠图、不要修改任何代码或 .tres/.gd、不要运行测试、不要提交 Git。
```

---

## 八、附录

### 1. 通用空白模板速查（后续扩写自定义批次复用）

| 模板代号 | 路线 | 用途 | 关键控制点 |
|---|---|---|---|
| **A1** | `.reanim` 独立部件 | 完好头饰/帽子/头盔 | 平视略俯视 3/4 朝左，底缘实边收口，严禁底部黑洞与头部 |
| **A2** | `.reanim` 独立部件 | `dmg1` / `dmg2` 战损编辑 | 基于 A1 图生图，锁定机位大小与底缘不断开 |
| **A3** | `.reanim` 独立部件 | 独立旗面布料 | 仅画旗面与右侧绑环，右侧竖直边，不画木杆和手 |
| **B1** | 大剪影拆件僵尸 | 主立绘（`1536×1536` 推荐） | 3/4 朝左，双腿分开不围死白洞，护甲与躯干粗描边分界 |
| **B2** | 大剪影拆件僵尸 | `_bare` 去甲态 | 基于 B1 图生图，锁定脚底/躯干/画幅像素位置绝不缩放 |
| **B3** | 大剪影拆件僵尸 | `_part_{head,arm,armor}` | 圆润粗黑描边断口，剥离衣领/肩膀/躯干防矩形硬裁 |
| **B4** | 大剪影拆件僵尸 | `_walk_b` / `_eat` 动作帧 | 基于 B1 图生图，同脚底水平线与缩放比例 |
| **C** | DLC 战斗背景 | `16:9` 地图背景 | 参考 `01_lawn_day.jpg` 锁死 5×9 格子透视与棋盘对比度 |

### 2. 收图 10 秒自检 & 交付话术

放进 `tmp/素材合集/gemini/inbox/` 后快速目视检查：
1. 每张图仅 1 个主体、纯平背景（无棋盘格伪透明、无文字/边框/投影/外发光）；
2. 全部面朝左且四周留白充足，头部/羽冠/武器未裁边；
3. `B1-01` 与所有 `A1` 头饰均为**平视略偏俯视实边**，底部无黑洞；
4. `B1-02`、`B2-07`、`B3-13`、`B3-21` 等 `_bare` 与对应主图的身体位置、比例肉眼一致；
5. `B3-17`～`B3-26` 为干净 `#FF00FF` 品红底且骨骼/鬼火/战袍内未渗入品红色。

**完成任意一批后，回我一句即可直接入库验收**：
> `批次 1（或盘丝洞批次 2 / 批次 3A）已按规范放到 tmp/素材合集/gemini/inbox/，请验图抠图、烘焙/接线并运行全量 qa_check.ps1。`
