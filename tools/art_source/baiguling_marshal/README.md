# 白骨旗主动画源（Boss 独立外观）

普通 `baiguling_banner` 的素材不变。角色持旗、步态、断臂和前扑来自已确认的 116 帧候选。
原技能预演的本地地面色环不进入运行图集，避免在错误的格子上预报技能；格位预警由战斗逻辑绘制。
三技能共用第 3 帧（从零计数）为技能触发姿态。受伤切为同进度的断臂版本。实时掉臂用独立掉落件；
`left_arm_loss` 保留作为可复用预演动作为一组，不叠加播放，避免在 Boss 施法时出现第二条胳膊。
死于普通伤害时，头部脱离与身体前扑均烘在同一动图内，不再生成额外的头部节点。
所有图集使用相同中心到足底的 95 px 偏移。离线首次烘焙：`python tools/art_source/baiguling_marshal/bake_marshal.py --output-dir <new-directory>`（需 Pillow）。
输出 PNG/JSON 对比后放入 `assets/zombies/baiguling_marshal/`，独立掉臂贴图放入 `assets/zombies/parts/`。
