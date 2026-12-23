# 白骨旗手 V3 美术源
这是普通 `baiguling_banner`，不是白骨元帅。确认的 V3 ZIP SHA-256 为
`51a775ede3cc7d544f2108e6390875249089a91270c0aa0bcb3e9403a9d2e89b`。

用 Python 3 + Pillow 运行 `python tools/art_source/baiguling_banner/bake.py --output-dir <empty-directory>`；
`prepare_parts.py` 可从原始 RGBA 重新抽取部件。烘焙的 `sheet.png`、`death_sheet.png`、
`sheet.json` 放入普通旗手目录；`baiguling_banner_arm.png`（26×29）和
`baiguling_banner_head.png`（48×50）放入 `assets/zombies/parts`，不与其他白骨洞僵尸共享。
双图集足底距离中心均为 +93 像素。死亡 F01 头脱离，F04 头落地，
F05 无头躯体开始向左前倒，F07 放旗，全程保持左臂断袖。从常规死亡只播放这条合成动画，
不叠加旧无头行进或另生成一个头。若用真实掉臂物件，不再并行播放含掉臂的 left_arm_loss 行。
魂速触发仍走游戏原机制；源脚本输出的特效图仅预览，不装进正式运行图集。
