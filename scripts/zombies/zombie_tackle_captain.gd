extends RefCounted
class_name ZombieTackleCaptain

const ID := "frontyard_tackle_captain"

static func is_captain(z: ZombieBase) -> bool:
	return z!=null and z.is_boss and z.zombie_data!=null and z.zombie_data.zombie_id==ID

static func suffix(z: ZombieBase) -> String:
	var arm := "_armless" if z.arm_dropped else ""
	if z.current_armor_health<=0.0 or bool(z.trait_state.get("helmet_lost",false)): return "_alt"+arm
	var ratio:=z.current_armor_health/maxf(1.0,z.zombie_data.armor_health*z.custom_hp_mult)
	var stage:="_dmg2" if ratio<0.33 else ("_dmg1" if ratio<0.66 else "")
	return stage+arm

static func action(z: ZombieBase, base: String) -> String:
	return base+suffix(z)

static func sync_damage(z: ZombieBase) -> void:
	if not is_captain(z) or z.anim_sprite==null or z.anim_sprite.sprite_frames==null: return
	var pose:=str(z.trait_state.get("early_pose",""))
	var base:=pose if pose in ["charge","dash","recover"] else ("eat" if z.is_eating else "walk")
	var name:=action(z,base)
	var a:=z.anim_sprite
	if a.sprite_frames.has_animation(name) and a.animation!=name:
		ZombieDamageVisuals.play_preserve_progress(a,name)

static func begin_pose(z: ZombieBase, duration: float) -> void:
	z.trait_state["captain_visual_duration"]=duration
	sync_damage(z)
	if z.anim_sprite!=null: z.anim_sprite.set_frame_and_progress(0,0.0)

static func tick_pose(z: ZombieBase, remaining: float) -> void:
	if z.anim_sprite==null or z.anim_sprite.sprite_frames==null:return
	sync_damage(z)
	var a:=z.anim_sprite
	var count:=a.sprite_frames.get_frame_count(a.animation)
	if count<=0:return
	var duration:=maxf(0.01,float(z.trait_state.get("captain_visual_duration",1.3)))
	a.set_frame_and_progress(clampi(floori((1.0-clampf(remaining/duration,0.0,1.0))*count),0,count-1),0.0)

static func spawn_death(z: ZombieBase) -> bool:
	if not is_captain(z) or z.get_parent()==null or z.anim_sprite==null:return false
	var sf:=z.anim_sprite.sprite_frames
	if sf==null or not sf.has_animation("die"):return false
	if not z.arm_dropped:
		z.arm_dropped=true
		ZombieDeathFX.spawn_arm_drop(z.get_parent(),z.position,z._get_base_tint(),ID,z.scale)
	if z.current_armor_health>0.0:
		ZombieDeathFX.spawn_armor_pop(z.get_parent(),z.position,ID,z._get_base_tint(),z.scale)
	var sp:=AnimatedSprite2D.new()
	sp.name="TackleCaptainDeath";sp.sprite_frames=sf;sp.z_index=4
	sp.position=z.position+z.anim_sprite.position*z.scale
	sp.scale=z.anim_sprite.scale*z.scale;sp.flip_h=z.anim_sprite.flip_h;sp.modulate=z._get_base_tint()
	z.get_parent().add_child(sp);sp.play("die")
	sp.animation_finished.connect(func():
		if not is_instance_valid(sp):return
		var tw:=sp.create_tween();tw.tween_interval(0.25);tw.tween_property(sp,"modulate:a",0.0,0.4);tw.tween_callback(sp.queue_free))
	return true
