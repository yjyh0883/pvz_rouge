# 僵王博士死亡演出修复（2026-12-24）

## 素材完整性、来源与授权
本次使用本地现有美术，未额外下载授权不明的原版文件。项目 `assets/SOURCES.md` 第37节记录的上游为 [ruslan831/PlantsVsZombies-decompilation](https://github.com/ruslan831/PlantsVsZombies-decompilation/tree/master/SexyAppFramework/DebugVS2005) 的 reanim 与 particles 目录。已有四份 Reanim JSON 全部逐轨逐帧校验，62 张实际引用 PNG 均可解码。机甲死亡 107 帧/44轨，驾驶员死亡 86 帧/12轨，举旗14帧、挥旗循环9帧，收头45帧。爆炸复用本地 `fx/boss_explosion_1..3.png`、`explosion_cloud.png`、`zomboss_debris.png`；现有16张粒子贴图来源记录在 SOURCES.md，由并行攻击工作加入。

[公开资源镜像](https://github.com/FregD156/PvZ_Assets) 是原游戏提取资源，不等于授权；[PvZ-x64](https://github.com/NecipFG/PvZ-x64) 明确需要自备原版、未提供美术。行为参考 [逆向技术资料](https://github.com/Patoke/re-plants-vs-zombies/blob/main/Lawn/Zombie.cpp)，代码独立实现。**尚无权利人美术再分发许可**：[EA 内容政策](https://help.ea.com/en/articles/security-and-rules/ea-content-policy/) 明确不允许粉丝游戏、复刻及分发原游戏内容。公开仓库或自有游戏副本不等同发布许可；正式发布前需取得适用权利或替换原创/有适用许可素材。本次未推送远程。

## 实现
- 战斗控制器统一机甲/驾驶员时钟，保持各技能时间进度触发。
- 致命伤交接活机甲，不生成通用僵尸尸体或灰烬。最终战损、瞬时受击闪光、原轨收头、短轨道混合、机甲崩塌；死亡以18fps分别推进机甲与驾驶员。
- 关键帧定位爆炸、烟云、金属零件飞散；旗帜作为独立覆盖层，驾驶员身体不跳层。完整挥旗停留1.25秒，再淡出0.85秒。
- 死亡取消所属未落地房车/蹦极、冰火球，清预警；演出结束后才允许结算，保留其他存活敌人的既有胜利条件。
- 隔离测试存档实录25.3秒，1280×720、30fps，无运行脚本错误；退出有资源泄漏警告。专项17/17（含7个新增死亡断言及并行新增攻击断言）；未进行APK真机复测。

