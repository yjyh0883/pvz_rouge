extends RefCounted
class_name AshBossRefundService

## 首领直击零击杀补偿，独立于击杀返阳和拾阳联动。
static var _last_ms: int = -4000
static var _wave_sun: int = 0


static func reset() -> void:
	_last_ms = -4000
	_wave_sun = 0


static func boss_hp(zombie: Node) -> float:
	if zombie == null or not is_instance_valid(zombie) or not bool(zombie.get("is_boss")):
		return 0.0
	return float(zombie.get("current_health")) + float(zombie.get("current_armor_health"))


static func was_hit(zombie: Node, before: float) -> bool:
	return before > 0.0 and is_instance_valid(zombie) and boss_hp(zombie) < before


static func try_refund(gm: Node, rd: Node, killed: int, hit_boss: bool, refund_active: bool) -> int:
	if gm == null or rd == null or killed != 0 or not hit_boss or not refund_active:
		return 0
	var now: int = BattleClock.now_ms()
	if now - _last_ms < 4000 or _wave_sun >= 100:
		return 0
	var amount: int = mini(mini(20, 100 - _wave_sun), int(gm.get("max_sun")) - int(gm.get("current_sun")))
	if amount <= 0:
		return 0
	_last_ms = now
	_wave_sun += amount
	gm.set("current_sun", int(gm.get("current_sun")) + amount)
	rd.set("total_sun_collected", int(rd.get("total_sun_collected")) + amount)
	BattleMetricsService.record_sun(amount)
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var bus: Node = tree.root.get_node_or_null("EventBus") if tree != null else null
	if bus != null:
		bus.emit_signal("sun_changed", int(gm.get("current_sun")), amount)
	return amount
