extends PlantBase
class_name Plantern

## 路灯花（照明增幅塔）：恒定破雾、3×3产阳+25%；2阶暴击/攻速+8%，3阶易伤+15%，4阶15s产阳+耀光闪

var _sun_timer: float = 15.0
var _holy_timer: float = 0.25
var _sun_scene: PackedScene = null


func _ready() -> void:
	super._ready()
	_sun_timer = 15.0


func _attack_process(delta: float) -> void:
	_holy_timer -= delta
	if _holy_timer <= 0.0:
		_holy_timer = 0.25
		SecretSeedVampire.tick_plantern_holy_light(self, 0.25)
	if star_level < 4:
		return
	var gm := get_tree().get_first_node_in_group("game_manager")
	if gm == null or int(gm.get("game_state")) != GameManager.GameState.PLAYING or BrainTraitService.is_sun_production_paused():
		return
	_sun_timer -= delta
	if _sun_timer <= 0.0:
		_sun_timer = 15.0
		if _sun_scene == null:
			_sun_scene = load("res://scenes/effects/sun.tscn")
		if _sun_scene != null and get_parent() != null:
			var orb := _sun_scene.instantiate() as Sun
			orb.position = position + Vector2(randf_range(-16.0, 16.0), -28.0)
			orb.sun_amount = 25
			get_parent().add_child(orb)
			FeedbackFX.spawn_ring_burst(get_parent(), position, Color(1.0, 0.90, 0.36, 0.72), 42.0, 0.26)
		EcoAuraCombatHelper.trigger_plantern_flash(self, get_tree())
