extends Node

## =============================================================================
## 全局事件总线 (EventBus) - 自动加载单例
## =============================================================================
## 项目中所有模块通过 EventBus 解耦通信。任何模块只需要 emit 信号，
## 其他模块 connect 对应信号即可，无需持有对方引用。
##
## 设计原则：
##   - 发布-订阅模式：发送者不关心谁在监听，接收者不关心谁发送的
##   - 单一职责：每个信号只负责一件事
##   - 低耦合：模块间通过信号间接通信，可独立开发和测试
##
## 使用示例：
##   # 发送方
##   EventBus.sun_collected.emit(25)
##
##   # 接收方
##   EventBus.sun_collected.connect(_on_sun_collected)
##   func _on_sun_collected(amount: int):
##       print("获得阳光: ", amount)
## =============================================================================

# =============================================================================
# 游戏流程信号
# =============================================================================

## 游戏开始（进入战斗场景后）
signal game_started

## 游戏暂停
signal game_paused

## 游戏恢复
signal game_resumed

## 游戏结束
## @param victory: true=胜利, false=失败
signal game_over(victory: bool)

## 游戏重开（重新开始整局）
signal game_restarted

# =============================================================================
# 关卡/波次信号
# =============================================================================

## 新波次开始
## @param wave_index: 波次编号（从 1 开始）
signal wave_started(wave_index: int)

## 波次清除（一波僵尸全部消灭）
## @param wave_index: 波次编号
signal wave_cleared(wave_index: int)

## 关卡开始
## @param level_data: 关卡配置数据
signal level_started(level_data: Dictionary)

## 关卡完成（所有波次结束）
## @param level_data: 关卡配置数据
signal level_completed(level_data: Dictionary)

## 所有僵尸被消灭
signal all_zombies_defeated

# =============================================================================
# 僵尸相关信号
# =============================================================================

## 僵尸生成
## @param zombie: 新生成的僵尸节点
signal zombie_spawned(zombie: Node)

## 僵尸死亡
## @param zombie: 死亡的僵尸节点
signal zombie_died(zombie: Node)

## 僵尸到达玩家基地（最左侧）
## @param zombie: 到达的僵尸节点
signal zombie_reached_house(zombie: Node)

# =============================================================================
# 植物相关信号
# =============================================================================

## 植物放置成功
## @param plant: 放置的植物节点
## @param cell_pos: 放置的格子位置 (col, row)
signal plant_placed(plant: Node, cell_pos: Vector2i)

## 植物被移除
## @param plant: 移除的植物节点
## @param cell_pos: 格子位置 (col, row)
signal plant_removed(plant: Node, cell_pos: Vector2i)

## 植物死亡
## @param plant: 死亡的植物节点
signal plant_died(plant: Node)

# =============================================================================
# 资源信号
# =============================================================================

## 阳光数量变化
## @param current_sun: 当前阳光数量
## @param delta: 变化量（正=增加，负=减少）
signal sun_changed(current_sun: int, delta: int)

## 收集到阳光
## @param amount: 收集的阳光数量
signal sun_collected(amount: int)

# =============================================================================
# 肉鸽系统信号
# =============================================================================

## 路线节点被选择
## @param node_type: 节点类型字符串
## @param node_data: 节点数据
signal node_selected(node_type: String, node_data: Dictionary)

## 强化项被选择
## @param upgrade_id: 强化项 ID
signal upgrade_chosen(upgrade_id: String)

## 肉鸽 round 开始
signal run_started

## 肉鸽 round 结束
signal run_ended

# =============================================================================
# 战斗信号
# =============================================================================

## 僵尸受到伤害
## @param zombie: 受伤的僵尸
## @param damage: 伤害值
signal zombie_damaged(zombie: Node, damage: float)

## 植物受到伤害
## @param plant: 受伤的植物
## @param damage: 伤害值
signal plant_damaged(plant: Node, damage: float)