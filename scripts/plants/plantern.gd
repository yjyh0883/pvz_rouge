extends PlantBase
class_name Plantern

## 路灯花（照明辅助）：恒定破雾、驱散黑屏、3×3产阳+25%；3阶照亮僵尸易伤+12%，4阶每18s额外产阳+25

var _sun_timer: float = 18.0
var _sun_scene: PackedScene = null


func _ready() -> void:
	super._ready()
	_sun_timer = 18.0


func _attack_process(delta: float) -> void:
	if star_level < 4:
		return
	var gm := get_tree().get_first_node_in_group("game_manager")
	if gm == null or int(gm.get("game_state")) != GameManager.GameState.PLAYING or BrainTraitService.is_sun_production_paused():
		return
	_sun_timer -= delta
	if _sun_timer <= 0.0:
		_sun_timer = 18.0
		if _sun_scene == null:
			_sun_scene = load("res://scenes/effects/sun.tscn")
		if _sun_scene != null and get_parent() != null:
			var orb := _sun_scene.instantiate() as Sun
			orb.position = position + Vector2(randf_range(-16.0, 16.0), -28.0)
			orb.sun_amount = 25
			get_parent().add_child(orb)
			FeedbackFX.spawn_ring_burst(get_parent(), position, Color(1.0, 0.90, 0.36, 0.72), 42.0, 0.26)
