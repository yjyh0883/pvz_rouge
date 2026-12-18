extends RefCounted
class_name BattleSunService

## 非拾取型返阳，只更新余额与统计，避免返阳递归触发拾取联动。
static func grant_refund(amount: int) -> int:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null or amount <= 0:
		return 0
	var gm: Node = tree.get_first_node_in_group("game_manager")
	var rd: Node = tree.root.get_node_or_null("RunData")
	if gm == null or rd == null:
		return 0
	var gained: int = clampi(amount, 0, maxi(0, int(gm.get("max_sun")) - int(gm.get("current_sun"))))
	if gained <= 0:
		return 0
	var balance: int = int(gm.get("current_sun")) + gained
	gm.set("current_sun", balance)
	rd.set("total_sun_collected", int(rd.get("total_sun_collected")) + gained)
	BattleMetricsService.record_sun(gained)
	var bus: Node = tree.root.get_node_or_null("EventBus")
	if bus != null:
		bus.emit_signal("sun_changed", balance, gained)
	return gained
