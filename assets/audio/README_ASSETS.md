# `pvz_rouge` 即插即用外部素材放置清单（音频 + 受损状态贴图）

> 本模组内置了**零版权程序合成音频（BGM/SFX）与程序绘制受损贴图**作为默认回退方案。当你从 GitHub 开源社区（如 `marblexu/PythonPlantsVsZombies`、`The Sounds Resource`、`The Spriters Resource`、`Kenney Audio`、`Freesound` 等）提取或下载素材后，只需按下列固定路径放入并启动一次 Godot 编辑器完成 `.import` 缓存，程序会自动优先加载外部素材，无需改动任何脚本。

---

## 一、音频素材目录 (`assets/audio/`)

### 1. 背景音乐 (`assets/audio/bgm/`)
支持格式：`.ogg`（推荐，自动开启循环）、`.mp3`、`.wav`（作为 BGM 加载时会自动启用 `LOOP_FORWARD`）。

| 文件名（不含后缀） | 场景用途 |
| :--- | :--- |
| `menu` | 主菜单与初始流派/难度选择界面 |
| `map` | 爬塔路线图 (`LevelSelectUI`) |
| `act_1` | 第 I 幕 · 阳光前院战斗 |
| `act_2` | 第 II 幕 · 霜裂冰原战斗 |
| `act_3` | 第 III 幕 · 永夜荒墓战斗 |
| `boss` | 各幕 7 层阶段首领战 |
| `shop` | 波间商店 / 整备中心 |
| `victory` | 单波胜利 & 凯旋通关提示短乐段（不循环） |
| `defeat` | 防线失守失败提示短乐段（不循环） |

### 2. 战斗与系统音效 (`assets/audio/sfx/`)
支持格式：`.wav`（推荐）、`.ogg`、`.mp3`。支持同 ID 多变体随机播放：例如同时放入 `zombie_chomp_1.wav`、`zombie_chomp_2.wav`、`zombie_chomp_3.wav`（程序会自动随机抽取并附加轻微音高抖动）。

- **植物与操作**：`plant_place`、`shovel_dig`、`glove_pick`、`glove_drop`、`shoot_pea`、`shoot_ice`、`shoot_spore`、`cherry_boom`、`jalapeno_flame`、`ice_freeze`、`spike_stab`、`imitater_morph`
- **僵尸受击与护甲**：`hit_flesh`、`hit_plastic`、`hit_metal`、`hit_paper`、`hit_ice`、`armor_break`、`newspaper_rip`、`zombie_chomp`、`zombie_groan`、`zombie_die`、`zombie_ash`、`yeti_alert`、`yeti_flee`、`mower_start`、`house_hit`
- **经济 / UI / 肉鸽**：`sun_collect`、`gold_drop`、`gold_collect`、`ui_click`、`ui_error`、`shop_buy`、`shop_reroll`、`card_ready`、`level_up`、`relic_gain`、`stamp_hit`、`wave_horn`、`bullet_time_on`、`bullet_time_off`、`focus_fire`

---

## 二、僵尸受损与专属变体图像 (`assets/zombies/`)

### 1. 僵尸序列帧扩展（分帧 PNG，按文件名排序）
对任意僵尸 `<id>`（如 `basic`、`cone`、`bucket`、`flag`、`newspaper`、`newspaper_angry`、`frost_cone`、`frost_bucket`、`night_sprinter`、`yeti_treasure`），在对应目录下放置：
- `assets/zombies/<id>/walk/`、`eat/`（为 `yeti_treasure` 等放置专属 `walk/` 后会自动解除染色别名复用）
- `assets/zombies/<id>/walk_armless/`、`eat_armless/`（半血断臂后自动切换）
- `assets/zombies/<id>/die/`（常规倒地死亡序列，单次播放）
- `assets/zombies/<id>/boom_die/`（爆破/岩浆击杀焦黑化灰序列，单次播放）

### 2. 僵尸受损叠加层与飞落部件 (`assets/zombies/_parts/`)
若不想重绘整套动画，只需替换以下单张透明 PNG（建议尺寸约 `44×44`~`64×64`）：
- 护甲裂纹叠加/飞落：`cone_dmg1.png`、`cone_dmg2.png`、`bucket_dmg1.png`、`bucket_dmg2.png`、`frost_cone_dmg1.png`、`frost_cone_dmg2.png`、`frost_bucket_dmg1.png`、`frost_bucket_dmg2.png`、`newspaper_torn.png`
- 断臂与死亡部件：`arm_debris.png`、`head_debris.png`、`arm_wound.png`、`yeti_crest.png`

---

## 三、植物受损状态图像 (`assets/plants/`)

- **专属多阶段植物序列帧**：如 `assets/plants/wallnut/{idle,cracked1,cracked2}/`；任意植物 `<id>` 只要放入 `assets/plants/<id>/cracked1/` 与 `cracked2/` 即可按 `<66% / <33%` 血量自动切帧。
- **全植物通用受损叠加与碎屑**：放入 `assets/plants/_damage/` 下的透明 PNG（`bite_light.png`、`bite_heavy.png`、`spike_worn.png`、`leaf_debris.png`、`nut_debris.png`）。

---

## 四、使用条件提醒

- 从正版 PvZ 解包或同人归档站获取的原版/衍生素材，版权归 **PopCap Games / EA** 所有，**仅限个人本地游玩、学习研究使用，不得用于商业发行或公开发布含原版资产的打包文件**。
- 若计划将模组公开发布，请使用 **CC0**（如 Kenney Audio）或遵循 **CC-BY** 署名要求（如 Freesound、Incompetech、OpenGameArt）的开放授权素材。

---

## 五、本地精简素材储备与避坑说明

- `tmp/素材合集/pvzjhb_183315/` 已完成去冗精简，仅保留可直接复用的 `.ogg/.wav` 音频（30 首 BGM + 222 份音效）、9 款经核实的 **SIL OFL 1.1** 开源字体（附 `licenses/`）与 4 份 `.slang` 着色器源码（其中部分已接入 `assets/`，具体清单见 [SOURCES.md](../SOURCES.md#11-精华版参考包精选可复用资产-tmp素材合集pvzjhb_183315) 与 `tmp/素材合集/pvzjhb_183315/CURATION_NOTES.md`）。
- **图像处理避坑**：带有大半径高斯模糊占位图的参考包（如该包原 `images/`、`reanim/` 目录，已在精简中删除）在 8-bit 量化与 Alpha 通道混合后高频特征已永久丢失，无法通过锐化或反卷积恢复为清晰序列帧。新增清晰植物/僵尸贴图请继续使用开源社区清晰序列帧管线（`tools/fetch_community_assets.py`）或原创绘制。
