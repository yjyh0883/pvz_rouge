# 红眼暴君 V3.0 定稿验收版（Dual-Mace Final Lock）

- 其余 5 个姿态（`REST`、`FAR ARM RAISE`、`FAR ARM STRIKE`、`NEAR ARM RAISE`、`ARM LOSS`）与 V2.8 **逐像素 100% 一致**。
- `NEAR ARM STRIKE` 使用修正后的手背朝外左手（`parts/front_arm_strike_dorsal.png`）与双铆钉平口皮护腕，锁定刚性虎口锚点 `local_grip_socket=[395.0, 740.0]`。
- 锁定参数：`arm_ccw=-20.0°`, `hammer_ang=-12.0°`, `shaft_x=355.0`, `w_sc=0.53`。
- 实测验收：`ground_dy=+0px`（紧贴 `GROUND LINE`），`true_boot_gap=+63px`（与前靴留有充裕空隙），`hand_sep=200.8px`，`ball_sep=306.8px`。
- 已输出完整 6 姿态合集图 [red_eye_tyrant_v30_joint_test.png](red_eye_tyrant_v30_joint_test.png)、特写锚点校验图 [red_eye_tyrant_v30_closeup_qa.png](red_eye_tyrant_v30_closeup_qa.png)、配置 [rig_config.json](rig_config.json) 及左右锤交替砸击动态预览 [red_eye_tyrant_v30_dual_slam.gif](red_eye_tyrant_v30_dual_slam.gif)。
