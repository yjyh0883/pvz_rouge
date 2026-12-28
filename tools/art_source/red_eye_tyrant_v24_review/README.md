# 红眼暴君 V2.4 美术审核版

基于 V2.3 修复用户红框标注的两处问题（保留 v2 / v22_review / v23_review 原目录不变）：

1. **头盔贴合与比例修正**：去除 `helmet.png` 羽翎下残留白三角；拆分 `helmet_back.png`（暗色盔内衬 + 内收左侧护颊，置于头后）与 `helmet_front.png`（穹顶/眉弓/羽翎/右侧护颊，收口左眉角，置于头前），配合近等比缩放 `(0.60, 0.56)` 与 `-7°` 贴眉倾角，彻底消除左侧护颊与额头间的绿底缝隙且不遮挡右红眼。
2. **近侧挥击手臂与双层握锤重构**：去除 `near_strike.png` 护腕口内穿插的假木柄，改用 `rear_arm_grip.png` 同色调纯绿皮手腕与手掌嫁接，保留青铜护腕前金圈压住腕根；手掌拆分为 `front_arm_strike_back.png`（腕/掌背，在锤后）与 `front_arm_strike_fingers.png`（拇指+四指，包覆在真实 `weapon.png` 锤柄前），零假柄残留。

运行：`python rig_v24.py`（仅依赖 Python 标准库 + Pillow）。
