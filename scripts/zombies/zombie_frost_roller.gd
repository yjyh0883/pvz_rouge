extends RefCounted
class_name ZombieFrostRoller

## Non-classic ice roller art, with a single timer for action and actual impact.
static func is_roller(z: ZombieBase) -> bool:
	return z != null and z.zombie_data != null and z.zombie_data.zombie_id == "frost_ice_roller"

static func walk(z: ZombieBase) -> String:
	if z.current_armor_health <= 0.0: return "damaged2"
	return "damaged1" if z.current_armor_health < z.zombie_data.armor_health * z.custom_hp_mult * 0.66 else "walk"

static func action(z: ZombieBase) -> String:
	var pose := str(z.trait_state.get("early_pose",""))
	if pose=="roll" and z.current_armor_health>0.0: return "roll"
	if pose=="recover":
		if bool(z.trait_state.get("roller_break",false)): return "wheel_break"
		return "recover_broken" if z.current_armor_health<=0.0 else "recover"
	return ("eat_broken" if z.current_armor_health<=0.0 else "eat") if z.is_eating else walk(z)

static func sync_damage(z: ZombieBase) -> void:
	if not is_roller(z) or z.anim_sprite==null or z.anim_sprite.sprite_frames==null: return
	var target:=action(z)
	if z.anim_sprite.sprite_frames.has_animation(target) and z.anim_sprite.animation!=target:
		z.anim_sprite.play(target)

static func tick_pose(z: ZombieBase, pose: String, remaining: float) -> void:
	if pose not in ["roll","recover"] or z.anim_sprite==null or z.anim_sprite.sprite_frames==null: return
	sync_damage(z)
	var a:=z.anim_sprite
	var n:=a.sprite_frames.get_frame_count(a.animation)
	var duration:=1.2 if pose=="roll" else (0.6 if bool(z.trait_state.get("roller_break",false)) else (0.8 if z.current_armor_health>0.0 else 0.6))
	a.set_frame_and_progress(clampi(floori((1.0-clampf(remaining/duration,0.0,1.0))*n),0,n-1),0.0)

static func spawn_death(z: ZombieBase) -> bool:
	if not is_roller(z) or z.get_parent()==null or z.anim_sprite==null: return false
	var frames:=z.anim_sprite.sprite_frames
	var anim:="die" if z.current_armor_health<=0.0 else "die_intact"
	if frames==null or not frames.has_animation(anim): return false
	var sp:=AnimatedSprite2D.new()
	sp.name="FrostRollerDeath"; sp.sprite_frames=frames;sp.z_index=4
	sp.position=z.position+z.anim_sprite.position*z.scale
	sp.scale=z.anim_sprite.scale*z.scale;sp.flip_h=z.anim_sprite.flip_h
	sp.modulate=z._get_base_tint()
	if z._last_damage_type=="burn": sp.modulate=Color(0.53,0.50,0.48)
	z.get_parent().add_child(sp)
	sp.play(anim)
	sp.animation_finished.connect(func():
		if not is_instance_valid(sp): return
		var tw:=sp.create_tween()
		tw.tween_interval(0.25);tw.tween_property(sp,"modulate:a",0.0,0.4);tw.tween_callback(sp.queue_free))
	return true
