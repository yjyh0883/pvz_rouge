extends RefCounted
class_name DuoSynergyEffectsExt

const EXTRA_DUOS: Array[Dictionary] = [
	{"id": "duo_solar_volley", "title": "耀斑齐射", "arch_name": "弹幕×阳能", "pair": ["barrage", "solar"], "lab_cost": 135,
	"stat_label": "每拾取75☀蓄1层(最多2层)，暴击/穿透命中耗1层，对95px内敌人造成45%火焰溅射(单目标0.6s)"},
	{"id": "duo_ember_barrage", "title": "余烬连射", "arch_name": "弹幕×灰烬", "pair": ["barrage", "ash"], "lab_cost": 135,
	"stat_label": "灰烬引爆后4s，弹道命中附加18%火焰伤(Boss减半，单目标0.5s)"},
	{"id": "duo_solar_mycelium", "title": "光合菌潮", "arch_name": "阳能×菌潮", "pair": ["solar", "swarm"], "lab_cost": 135,
	"stat_label": "植物战斗阵亡返15☀(每战5次)，下次拾阳对最低血敌人造成65伤并减速1.2s"},
]
static var _sun_acc: int = 0
static var _volley_charges: int = 0
static var _ember_until: int = -1
static var _death_count: int = 0
static var _mycelium_pending: bool = false
static var _resolving: bool = false


static func reset_wave_counters() -> void:
	_sun_acc = 0
	_volley_charges = 0
	_ember_until = -1
	_death_count = 0
	_mycelium_pending = false
	_resolving = false


static func _rd() -> Node:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null("RunData") if tree != null else null


static func on_sun_collected(_gm: Node, amount: int) -> void:
	if amount <= 0 or _resolving:
		return
	if RunModifierHelper.has_duo(_rd(), "duo_solar_volley"):
		_sun_acc += amount
		_volley_charges = mini(2, _volley_charges + _sun_acc / 75)
		_sun_acc %= 75
	if not _mycelium_pending or not RunModifierHelper.has_duo(_rd(), "duo_solar_mycelium"):
		return
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var target: Node2D = null
	var lowest: float = INF
	for value: Variant in ZombieSpatialCache.get_all(tree):
		var zombie: Node2D = value as Node2D
		if _active(zombie) and float(zombie.get("current_health")) < lowest:
			lowest = float(zombie.get("current_health"))
			target = zombie
	if target == null:
		return
	_mycelium_pending = false
	_resolving = true
	target.call("take_damage", 65.0, "burn")
	if _active(target) and target.has_method("apply_slow"):
		target.call("apply_slow", 0.50, 1.2, "tactical")
	_resolving = false


static func on_plant_died(plant: Node, by_combat: bool) -> void:
	if not by_combat or plant == null or _death_count >= 5 or not RunModifierHelper.has_duo(_rd(), "duo_solar_mycelium"):
		return
	_death_count += 1
	_mycelium_pending = true
	BattleSunService.grant_refund(15)


static func on_ash_detonate() -> void:
	if RunModifierHelper.has_duo(_rd(), "duo_ember_barrage"):
		_ember_until = BattleClock.now_ms() + 4000


static func on_projectile_hit(proj: Node, zombie: Node2D, final_damage: float, is_crit: bool) -> void:
	if _resolving or proj == null or zombie == null or not is_instance_valid(zombie) or final_damage <= 0.0 or bool(proj.get_meta("duo_secondary", false)):
		return
	_resolving = true
	if _volley_charges > 0 and (is_crit or int(proj.get("pierce_remaining")) > 0) and RunModifierHelper.has_duo(_rd(), "duo_solar_volley"):
		_solar_splash(zombie, final_damage)
	var now: int = BattleClock.now_ms()
	if _active(zombie) and now < _ember_until and RunModifierHelper.has_duo(_rd(), "duo_ember_barrage") and now - int(zombie.get_meta("ember_barrage_ms", -99999)) >= 500:
		zombie.set_meta("ember_barrage_ms", now)
		zombie.call("take_damage", final_damage * (0.09 if bool(zombie.get("is_boss")) else 0.18), "burn")
	_resolving = false


static func _solar_splash(primary: Node2D, final_damage: float) -> void:
	var now: int = BattleClock.now_ms()
	if now - int(primary.get_meta("solar_volley_trigger_ms", -99999)) < 600:
		return
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var targets: Array[Node2D] = []
	for value: Variant in ZombieSpatialCache.get_all(tree):
		var zombie: Node2D = value as Node2D
		if _active(zombie) and zombie.position.distance_to(primary.position) <= 95.0 and now - int(zombie.get_meta("solar_volley_damage_ms", -99999)) >= 600:
			targets.append(zombie)
	if targets.is_empty():
		return
	_volley_charges -= 1
	primary.set_meta("solar_volley_trigger_ms", now)
	for zombie: Node2D in targets:
		if _active(zombie):
			zombie.set_meta("solar_volley_damage_ms", now)
			zombie.call("take_damage", final_damage * 0.45, "burn")


static func _active(zombie: Node) -> bool:
	return zombie != null and is_instance_valid(zombie) and bool(zombie.get("is_active"))
