# 白骨大将 Boss · V3 美术源

批准源包 SHA-256：`5552216eddd1aa78502b59e90a0134a15be8763c60cf5c6a9baf36fa48432af0`。
正式六张图集直接使用批准原字节；正式清单只关闭候选标志并补独立掉落件坐标。
身体尺寸保持一致：四个满甲/断臂/无甲/无甲断臂分支，唯一近侧右手握 159 px 一体骨刀，
远侧裸手放松下垂。半血只掉远侧左臂。行走向右后拖刀，战斗向前左侧挥砍。
死亡 F00 无兽骨盔、肩甲及左臂，F01 裸头脱离，F04 头落地，F05 后残身向左前扑；右手一直握刀。
冠和双肩碎片已烘入 armor_break 动画（F02），同一转场勿叠同款运行时甲片。

每个 atlas 8 列，frame=i：column=i%8, row=animation.row + i//8。所有格共用中心足底 +103 px；
缩放 0.78，局部 position=(-23,-45.34) 后足底 y=35，不含 Boss 实体外围的 1.28。
独立部件中心偏移见正式 sheet.json 的 part_offsets（相对 zombie.position，已含 0.78，未含实体缩放）。
独立头 PNG 只供专属调用，常规死亡图本身只有一个头，不应再叠场景落头。

使用 Python 3 + Pillow 从已提取的部件烘焙：
`python tools/art_source/baiguling_lord/bake.py --output-dir <empty-dir>`。
如需从两张生成参考重新生成部件，先运行同目录 `prepare_parts.py`。
烘焙输出六张 runtime PNG、sheet.json、motion_audit.json 和 runtime_parts 下九个独立配件。
正式仓库源目录不包含预览图、GIF 或 ZIP。

同时生成 256×256 图鉴立绘 a3_baiguling_lord.png，直接从确认的满甲 F00 裁出，正式位于 assets/ui/bosses/。
