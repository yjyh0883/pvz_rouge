# 归档说明：内置 4 声道蓝白机 (NES 2A03) 程序合成 BGM 模块

本目录保存了项目早期自创的零版权程序合成背景音乐系统（现已替换为 `assets/audio/bgm/` 下的原版 PvZ 音频素材）。目录内含 `.gdignore`，Godot 编辑器与运行时不会加载其中的脚本。

## 归档文件清单
- `audio_bgm_synth.gd`：`AudioBgmSynth` 4 声道 NES 2A03 合成器（Pulse 1/2、4-bit Triangle 贝斯、LFSR 鼓组与无缝循环母带处理）。
- `audio_bgm_scores_core.gd`：`AudioBgmScoresCore` 高频核心曲目乐谱（`menu`、`map`、`act_1`、`shop`、`victory`、`defeat`）。
- `audio_bgm_scores_acts.gd`：`AudioBgmScoresActs` 进阶幕次与首领曲目乐谱（`act_2`、`act_3`、`boss`）。

## 如何恢复使用
1. 将上述三个 `.gd` 文件移回 `scripts/audio/`。
2. 在 `scripts/audio/audio_manager.gd` 的 `_load_bgm_stream` / `_load_jingle_stream` 中重新接回 `AudioBgmSynth.get_bgm()` / `AudioBgmSynth.get_jingle()` 作为缺失回退，并移除 `assets/audio/bgm/` 下对应 `.ogg` 文件即可。
