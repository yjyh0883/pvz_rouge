extends PlantBase
class_name GoldMagnet

## 吸金磁（紫卡，无 producer 标签兼容战斗狂大脑）：每 0.55s 自动吸附全场阳光与金币并额外 +15%

const COLLECT_INTERVAL: float = 0.55
const BONUS_MULT: float = 0.15


func _ready() -> void:
	super._ready()
	attack_timer = COLLECT_INTERVAL


func _attack_process(delta: float) -> void:
	if IZombieMode.is_active():
		return
	attack_timer -= delta
	if attack_timer > 0.0:
		return
	attack_timer = COLLECT_INTERVAL
	var bonus_ratio: float = 0.25 if star_level >= 4 else (0.20 if star_level >= 3 else BONUS_MULT)
	for node in get_tree().get_nodes_in_group("suns"):
		if not is_instance_valid(node) or node.is_queued_for_deletion() or bool(node.get("collected")):
			continue
		if node.has_method("collect"):
			var amt: int = int(node.get("sun_amount")) if node.get("sun_amount") != null else 0
			node.call("collect")
			if amt > 0:
				var extra: int = maxi(1, int(round(float(amt) * bonus_ratio)))
				EventBus.sun_collected.emit(extra)
			Sfx.play("gold_magnet_coin", 0.08, -7.0)
			return
	for node in get_tree().get_nodes_in_group("gold_coins"):
		if not is_instance_valid(node) or node.is_queued_for_deletion() or bool(node.get("collected")):
			continue
		if node.has_method("collect"):
			var g_amt: int = int(node.get("gold_amount")) if node.get("gold_amount") != null else 0
			node.call("collect")
			if g_amt > 0:
				var rd: Node = get_tree().root.get_node_or_null("RunData")
				if rd != null and rd.has_method("add_gold"):
					rd.call("add_gold", maxi(1, int(round(float(g_amt) * bonus_ratio))))
			Sfx.play("gold_magnet_coin", 0.08, -5.0)
			return
