extends Node2D
class_name GardenRake

## 原版 PvZ 防盗钉耙遗物（每战一次，自动追击最先入场僵尸造成重击）

const RAKE_TEX_PATH := "res://assets/items/pvz/rake.png"
const DEFAULT_DAMAGE := 600.0
const BOSS_DAMAGE := 800.0

var triggered: bool = false
var _sprite: Sprite2D = null
var _pulse_t: float = 0.0


static func spawn_if_owned(parent: Node) -> GardenRake:
	if parent == null or not ("garden_rake" in RunData.owned_items):
		return null
	var tree := parent.get_tree()
	if tree != null:
		for old in tree.get_nodes_in_group("garden_rake"):
			if is_instance_valid(old):
				old.queue_free()
	var rake := GardenRake.new()
	rake.position = Vector2(
		GridManager.GRID_START_X + 7.4 * GridManager.CELL_SIZE.x,
		GridManager.GRID_START_Y + 2.5 * GridManager.CELL_SIZE.y
	)
	rake.z_index = 8
	rake.add_to_group("garden_rake")
	parent.add_child(rake)
	return rake


func _ready() -> void:
	_sprite = Sprite2D.new()
	var tex := VisualAssets.get_texture(RAKE_TEX_PATH)
	if tex != null:
		_sprite.texture = tex
	_sprite.scale = Vector2(0.86, 0.86)
	add_child(_sprite)


func _process(delta: float) -> void:
	if triggered:
		return
	_pulse_t += delta
	if _sprite != null:
		_sprite.rotation = sin(_pulse_t * 3.0) * 0.06
	var target := _find_first_intruder()
	if target == null:
		return
	var target_y := GridManager.GRID_START_Y + float(target.row) * GridManager.CELL_SIZE.y + GridManager.CELL_SIZE.y * 0.5
	position.y = move_toward(position.y, target_y, 520.0 * delta)
	if absf(target.position.y - position.y) <= 46.0 and target.position.x <= position.x + 36.0 and target.position.x >= position.x - 90.0:
		trigger_on(target)


func _find_first_intruder() -> ZombieBase:
	var tree := get_tree()
	if tree == null:
		return null
	var best: ZombieBase = null
	var min_x := 1245.0
	for n in tree.get_nodes_in_group("zombies"):
		var z := n as ZombieBase
		if z == null or not is_instance_valid(z) or not z.is_active or z.current_health <= 0.0:
			continue
		if z.position.x <= min_x:
			min_x = z.position.x
			best = z
	return best


func trigger_on(target: ZombieBase) -> float:
	if triggered or target == null or not is_instance_valid(target) or not target.is_active or target.current_health <= 0.0:
		return 0.0
	triggered = true
	var ehp := maxf(0.0, target.current_health) + maxf(0.0, target.current_armor_health)
	var dmg := (BOSS_DAMAGE + ehp * 0.08) if target.is_boss else (ehp + 9999.0)
	if not target.is_boss:
		target.current_armor_health = 0.0
	target.take_damage(dmg, "trap")
	Sfx.play("armor_break", 0.05)
	var tree := get_tree()
	if tree != null:
		var hud := tree.get_first_node_in_group("hud")
		if hud != null and hud.has_method("show_toast"):
			var msg := "防盗钉耙触发！猛击首领 -%d 伤害" % int(dmg) if target.is_boss else "防盗钉耙触发！一耙秒杀首只僵尸"
			hud.call("show_toast", msg, Color(1.0, 0.82, 0.35))
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "rotation", -1.45, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "position:y", position.y - 26.0, 0.24)
	tw.tween_property(self, "modulate:a", 0.0, 0.45).set_delay(0.12)
	tw.chain().tween_callback(queue_free)
	return dmg
