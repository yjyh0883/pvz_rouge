extends RefCounted
class_name PlantDamageFx

## 非防御植物受伤角标动效、槽位避让、本体蔫萎与单植物专属角标回退助手（无 Autoload 依赖，空闲零 _process 开销）

const BADGE_SCALE := Vector2(0.42, 0.42)
const BADGE_POS_DEFAULT := Vector2(24.0, -30.0)
const BADGE_POS_AVOID_BUBBLE := Vector2(26.0, -8.0)

const WILT_ROT_LIGHT := -0.045
const WILT_ROT_HEAVY := -0.095
const WILT_SQUASH_LIGHT := 0.97
const WILT_SQUASH_HEAVY := 0.93

const TINT_LIGHT := Color(0.95, 0.90, 0.80, 1.0)
const TINT_HEAVY := Color(0.84, 0.74, 0.66, 1.0)

static var _override_cache: Dictionary = {}


static func get_badge_texture(plant: Node, stage: int, fallback_tex: Texture2D) -> Texture2D:
	if plant == null or stage <= 0:
		return fallback_tex
	var pd: Resource = plant.get("plant_data") as Resource
	var pid := str(pd.get("plant_id")) if pd != null else ""
	if pid != "":
		var suffix := "hurt_badge_1" if stage == 1 else "hurt_badge_2"
		var key := "%s:%d" % [pid, stage]
		if _override_cache.has(key):
			var cached := _override_cache[key] as Texture2D
			return cached if cached != null else fallback_tex
		var ext_path := "res://assets/plants/%s/%s.png" % [pid, suffix]
		var custom_tex: Texture2D = load(ext_path) as Texture2D if ResourceLoader.exists(ext_path) else null
		_override_cache[key] = custom_tex
		if custom_tex != null:
			return custom_tex
	return fallback_tex


static func is_need_bubble_visible(plant: Node) -> bool:
	if plant == null or not is_instance_valid(plant):
		return false
	var nb := plant.get_node_or_null("NeedBubble") as Node2D
	return nb != null and nb.visible


static func get_badge_rest_pos(_plant: Node) -> Vector2:
	return BADGE_POS_DEFAULT


static func update_badge_position(plant: Node) -> void:
	if plant == null or not is_instance_valid(plant):
		return
	var ex := plant.get_node_or_null("ExpressionOverlay") as Sprite2D
	if ex != null:
		ex.visible = false
	if plant is PlantBase:
		PlantBadgePresenter.sync_all(plant as PlantBase)


static func sync_body_wilt(plant: Node, anim: AnimatedSprite2D, prev_stage: int, stage: int, tc: TintCompositor, rest_tint: Color) -> void:
	if anim == null:
		return
	if stage <= 0:
		anim.rotation = 0.0
		if tc != null:
			tc.clear_factor("damage", anim)
		else:
			anim.modulate = rest_tint
	elif stage == 1:
		anim.rotation = WILT_ROT_LIGHT
		if tc != null:
			tc.set_factor("damage", TINT_LIGHT, anim)
		else:
			anim.modulate = rest_tint * TINT_LIGHT
	else:
		anim.rotation = WILT_ROT_HEAVY
		if tc != null:
			tc.set_factor("damage", TINT_HEAVY, anim)
		else:
			anim.modulate = rest_tint * TINT_HEAVY
	if prev_stage != stage:
		var star := maxi(1, int(plant.get("star_level")))
		var base_s := 1.06 + float(star - 1) * 0.04
		var sy := 1.0 if stage <= 0 else (WILT_SQUASH_LIGHT if stage == 1 else WILT_SQUASH_HEAVY)
		anim.scale = Vector2(base_s, base_s * sy)


static func play_badge_pop(plant: Node, ex: Sprite2D) -> void:
	if plant == null or ex == null or not is_instance_valid(plant) or not is_instance_valid(ex):
		return
	if float(plant.get("current_health")) <= 0.0 or not plant.is_inside_tree():
		ex.scale = BADGE_SCALE
		return
	if ex.has_meta("_dmg_pop_tw"):
		var prev_tw := ex.get_meta("_dmg_pop_tw") as Tween
		if prev_tw != null and prev_tw.is_valid():
			prev_tw.kill()
	ex.scale = BADGE_SCALE * 1.28
	var tw := plant.create_tween()
	ex.set_meta("_dmg_pop_tw", tw)
	tw.tween_property(ex, "scale", BADGE_SCALE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void:
		if is_instance_valid(ex) and ex.has_meta("_dmg_pop_tw"):
			ex.remove_meta("_dmg_pop_tw")
	)


static func tick_plant_fx(plant: Node, delta: float) -> void:
	if plant == null or not is_instance_valid(plant):
		return
	if int(plant.get("damage_stage")) < 2:
		return
	var ex := plant.get_node_or_null("ExpressionOverlay") as Sprite2D
	if ex == null or not ex.visible:
		return
	var rest := get_badge_rest_pos(plant)
	var ph := fmod(float(plant.get_meta("_dmg_tremor_ph", 0.0)) + delta, 1.8)
	plant.set_meta("_dmg_tremor_ph", ph)
	if ph < 0.22:
		var amp := 2.0 * (1.0 - ph / 0.22)
		ex.position = Vector2(rest.x + sin(ph * 75.0) * amp, rest.y + cos(ph * 62.0) * amp * 0.4)
	else:
		ex.position = rest
