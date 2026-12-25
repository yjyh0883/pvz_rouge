extends RefCounted
class_name ZombieMechanicAnimHelper

## 新机制僵尸（9 名）、烘焙盘丝洞（5 名）与其余 DLC 僵尸的脚步锚定律动、受击/施法脉冲与自身倒地转发助手（零 Autoload 静态引用）

const PROCEDURAL_GAIT_DLC_IDS: Array[String] = [
	"canal_diver", "canal_harpooner", "canal_lifeguard", "canal_netter", "canal_sailor",
	"pansidong_cocoon", "pansidong_guard", "pansidong_queen", "pansidong_rappler",
	"pansidong_shaman", "pansidong_spiderling", "pansidong_spinner", "pansidong_scout",
	"garden_fire_breather", "garden_face_changer", "garden_stilt_walker", "garden_tanghulu", "garden_taiji",
]

const BAKED_GARDEN_IDS: Array[String] = ["garden_fire_breather", "garden_face_changer", "garden_stilt_walker", "garden_tanghulu", "garden_taiji"]

const HEAVY_DLC_IDS: Array[String] = [
	"canal_diver", "canal_sailor", "pansidong_guard", "pansidong_cocoon", "garden_taiji",
]

const BAKED_PANSIDONG_IDS: Array[String] = [
	"pansidong_spinner", "pansidong_guard", "pansidong_cocoon", "pansidong_rappler", "pansidong_shaman", "pansidong_spiderling", "pansidong_scout",
]


static func is_new_mech(zb: ZombieBase) -> bool:
	return zb != null and zb.zombie_data != null and (zb.zombie_data.zombie_id in ZombieVisualAssets.NEW_MECH_IDS)


static func uses_procedural_gait(zb: Node) -> bool:
	if zb == null:
		return false
	var zd := zb.get("zombie_data") as ZombieData
	if zd == null:
		return false
	var zid := zd.zombie_id
	return (zid in ZombieVisualAssets.NEW_MECH_IDS) or (zid in PROCEDURAL_GAIT_DLC_IDS)


static func apply_nudge(zb: ZombieBase, dx: float, rot: float) -> bool:
	if not uses_procedural_gait(zb):
		return false
	zb.trait_state["gait_nudge_x"] = clampf(float(zb.trait_state.get("gait_nudge_x", 0.0)) + dx, -14.0, 14.0)
	zb.trait_state["gait_nudge_rot"] = clampf(float(zb.trait_state.get("gait_nudge_rot", 0.0)) + rot, -0.22, 0.22)
	return true


static func _get_gait_profile(zid: String) -> Dictionary:
	if zid == "pansidong_rappler":
		return {"stride_px": 26.0, "hop": 2.5, "sway": 0.08, "skew": 0.02, "lurch": 5.5, "squash": 0.015, "lean": 0.0, "foot_h": 60.0, "mode": "pendulum"}
	if zid == "pansidong_spiderling":
		return {"stride_px": 18.0, "hop": 3.2, "sway": 0.045, "skew": 0.028, "lurch": 2.0, "squash": 0.026, "lean": -0.02, "foot_h": 44.0, "mode": "walk"}
	if zid == "pansidong_queen":
		return {"stride_px": 34.0, "hop": 2.4, "sway": 0.032, "skew": 0.020, "lurch": 1.6, "squash": 0.020, "lean": -0.01, "foot_h": 74.0, "mode": "walk"}
	if zid in HEAVY_DLC_IDS:
		return {"stride_px": 28.0, "hop": 2.2, "sway": 0.036, "skew": 0.022, "lurch": 1.8, "squash": 0.022, "lean": -0.015, "foot_h": 66.0, "mode": "walk"}
	if zid in PROCEDURAL_GAIT_DLC_IDS:
		return {"stride_px": 26.0, "hop": 2.6, "sway": 0.038, "skew": 0.024, "lurch": 1.8, "squash": 0.022, "lean": -0.015, "foot_h": 64.0, "mode": "walk"}
	if zid == "fog_sprayer":
		return {"stride_px": 26.0, "hop": 4.2, "sway": 0.055, "skew": 0.050, "lurch": 3.2, "squash": 0.032, "lean": -0.05, "foot_h": 56.0, "mode": "walk"}
	return {"stride_px": 26.0, "hop": 7.0, "sway": 0.092, "skew": 0.075, "lurch": 4.0, "squash": 0.045, "lean": -0.04, "foot_h": 56.0, "mode": "walk"}


static func _apply_foot_anchored_pose(sp: AnimatedSprite2D, base_pos: Vector2, base_s: Vector2, foot_h: float, rot: float, sk: float, sx_m: float, sy_m: float, extra_off: Vector2) -> void:
	var sy := base_s.y * sy_m
	var sx := base_s.x * sx_m
	var rest_foot := Vector2(0.0, foot_h * base_s.y)
	var now_foot := Vector2(-sin(rot + sk) * foot_h * sy, cos(rot + sk) * foot_h * sy)
	sp.rotation = rot
	sp.skew = sk
	sp.scale = Vector2(sx, sy)
	sp.position = base_pos + (rest_foot - now_foot) + extra_off


static func tick_locomotion(zb: ZombieBase, delta: float) -> void:
	if not uses_procedural_gait(zb) or zb.anim_sprite == null or not zb.is_active:
		return
	if ZombieQueenVisuals.tick(zb, delta): return
	if bool(zb.get_meta("_ground_rising", false)) or bool(zb.trait_state.get("vaulting", false)):
		return
	var sp := zb.anim_sprite
	var zid := zb.zombie_data.zombie_id
	var st := zb.trait_state
	if not zb.has_meta("_base_sprite_scale"):
		zb.set_meta("_base_sprite_scale", sp.scale)
	var base_s: Vector2 = zb.get_meta("_base_sprite_scale", sp.scale) as Vector2
	if zb.shadow_sprite != null and not zb.has_meta("_base_shadow_scale"):
		zb.set_meta("_base_shadow_scale", zb.shadow_sprite.scale)
	var prof := _get_gait_profile(zid)
	var foot_h := float(prof["foot_h"])

	var nudge_x := float(st.get("gait_nudge_x", 0.0))
	var nudge_rot := float(st.get("gait_nudge_rot", 0.0))
	if absf(nudge_x) > 0.05 or absf(nudge_rot) > 0.002:
		var decay := exp(-16.0 * delta)
		nudge_x *= decay
		nudge_rot *= decay
		st["gait_nudge_x"] = 0.0 if absf(nudge_x) <= 0.05 else nudge_x
		st["gait_nudge_rot"] = 0.0 if absf(nudge_rot) <= 0.002 else nudge_rot
	var pulse_t := float(st.get("cast_pulse_t", 0.0))
	var pulse_env := 0.0
	var pulse_lx := 0.0
	if pulse_t > 0.0:
		pulse_t = maxf(0.0, pulse_t - delta)
		st["cast_pulse_t"] = pulse_t
		pulse_env = sin(clampf(pulse_t / 0.22, 0.0, 1.0) * PI)
		pulse_lx = float(st.get("cast_lunge_x", -8.0)) * pulse_env

	var phase := float(st.get("mech_anim_ph", 0.0))
	var painting := bool(st.get("painting_cell", null) != null)
	var lifting := float(st.get("lift_timer", 0.0)) > 0.0
	var lift_shadow := 0.0
	var sq_p_x := 1.0 + 0.10 * pulse_env
	var sq_p_y := 1.0 - 0.08 * pulse_env

	if painting:
		zb._sync_anim_speed()
		_apply_foot_anchored_pose(sp, zb._base_sprite_pos, base_s, foot_h, nudge_rot, 0.0, sq_p_x, sq_p_y, Vector2(nudge_x + pulse_lx, 0.0))
		_tick_ambient_fx(zb, zid, "paint", delta)
	elif str(sp.animation) in ["net_cast", "net_smash", "fire_breath", "fire_breath_armless", "oil_panic", "oil_panic_armless", "face_swap", "face_swap_armless", "throw", "throw_armless", "taiji_guard", "taiji_guard_armless"] or ZombieCanalCombatVisuals.is_baked_transient(str(sp.animation)) or ZombieNewMechVisuals.is_transient(str(sp.animation)):
		zb._sync_anim_speed()
		_apply_foot_anchored_pose(sp, zb._base_sprite_pos, base_s, foot_h, nudge_rot, 0.0, sq_p_x, sq_p_y, Vector2(nudge_x + pulse_lx, 0.0))
	elif lifting:
		zb._sync_anim_speed()
		_apply_foot_anchored_pose(sp, zb._base_sprite_pos, base_s, foot_h, nudge_rot, 0.0, sq_p_x, sq_p_y, Vector2(nudge_x + pulse_lx, 0.0))
		_tick_ambient_fx(zb, zid, "lift", delta)
	elif zb.is_eating and (zid in ["canal_diver", "canal_sailor", "canal_harpooner", "canal_lifeguard"] or zid in BAKED_PANSIDONG_IDS or zid in BAKED_GARDEN_IDS or zid in ZombieVisualAssets.NEW_MECH_IDS):
		zb._sync_anim_speed()
		_apply_foot_anchored_pose(sp, zb._base_sprite_pos, base_s, foot_h, nudge_rot, 0.0, 1.0, 1.0, Vector2(nudge_x, 0.0))
	elif zb.is_eating:
		zb._sync_anim_speed()
		phase += delta * 9.5
		var lunge := absf(sin(phase))
		var rot := -0.04 - lunge * 0.095 + nudge_rot
		_apply_foot_anchored_pose(sp, zb._base_sprite_pos, base_s, foot_h, rot, -lunge * 0.055, (1.0 + lunge * 0.04) * sq_p_x, (1.0 - lunge * 0.04) * sq_p_y, Vector2(-lunge * 5.8 + nudge_x + pulse_lx, -lunge * 1.8))
	elif zb.speed > 0.5 and not zb.is_stunned:
		var eff_spd := zb.speed * zb.speed_factors.get_product()
		var stride_px := maxf(10.0, float(prof["stride_px"]))
		phase += (maxf(eff_spd, 6.0) * delta / stride_px) * TAU
		var hires_gait := false
		var baked_lock := false
		if sp.sprite_frames != null and sp.sprite_frames.has_animation(sp.animation):
			var base_fps := maxf(1.0, sp.sprite_frames.get_animation_speed(sp.animation))
			var fcnt := sp.sprite_frames.get_frame_count(sp.animation)
			hires_gait = fcnt >= 12
			baked_lock = (zid in ZombieCanalCombatVisuals.BAKED_IDS or zid in BAKED_PANSIDONG_IDS or zid in BAKED_GARDEN_IDS or zid in ZombieVisualAssets.NEW_MECH_IDS) and fcnt >= 16
			var cadence_frames := 12.0 if hires_gait else 4.0
			var target_fps := clampf((eff_spd / (maxf(1.0, zb.zombie_data.speed) if baked_lock else stride_px)) * cadence_frames, 2.6, 16.0 if baked_lock else 14.0)
			sp.speed_scale = clampf(target_fps / base_fps, 0.42, 2.1)
		if str(prof["mode"]) == "pendulum" and str(st.get("rappler_phase", "init")) != "grounded":
			var sw := sin(phase)
			sp.rotation = sw * float(prof["sway"]) + nudge_rot
			sp.skew = sw * float(prof["skew"])
			sp.scale = Vector2(base_s.x * sq_p_x, base_s.y * sq_p_y)
			sp.position = zb._base_sprite_pos + Vector2(sw * float(prof["lurch"]) + nudge_x + pulse_lx, -absf(cos(phase)) * float(prof["hop"]))
			lift_shadow = 0.55
		else:
			var submerged := bool(st.get("dive_submerged", false))
			var assist := 0.0 if baked_lock else (0.38 if hires_gait else 1.0)
			var hop_amp := (3.8 if submerged else float(prof["hop"])) * assist
			var sway_amp := (0.05 if submerged else float(prof["sway"])) * assist
			var skew_amp := (0.04 if submerged else float(prof["skew"])) * assist
			var lurch_amp := (2.5 if submerged else float(prof["lurch"])) * assist
			var squash_amp := float(prof["squash"]) * assist
			var dive_y := 10.0 if submerged else 0.0
			var step_s := sin(phase)
			var lift := absf(step_s)
			lift_shadow = lift
			var limp := 1.0 + 0.22 * step_s
			var hop_y := -pow(lift, 0.85) * hop_amp * limp + dive_y + float(zb.get_meta("_water_sink_offset", 0.0))
			var lurch_x := -sin(phase * 2.0) * lurch_amp
			var rot := (0.0 if baked_lock else float(prof["lean"])) + step_s * sway_amp + nudge_rot
			var sk := -step_s * skew_amp
			var sq := (0.5 - lift) * 2.0 * squash_amp
			_apply_foot_anchored_pose(sp, zb._base_sprite_pos, base_s, foot_h, rot, sk, (1.0 + sq) * sq_p_x, (1.0 - sq) * sq_p_y, Vector2(lurch_x + nudge_x + pulse_lx, hop_y))
		if zid == "leaf_blower" and not bool(st.get("blower_detonated", false)):
			_tick_ambient_fx(zb, zid, "wind", delta)
	elif zb.is_stunned:
		sp.speed_scale = 0.0
	if zb.shadow_sprite != null and not bool(zb.get_meta("_water_submerged", false)):
		var base_sh: Vector2 = zb.get_meta("_base_shadow_scale", zb.shadow_sprite.scale) as Vector2
		zb.shadow_sprite.scale = base_sh * (1.0 - lift_shadow * 0.14)
		zb.shadow_sprite.modulate.a = clampf(0.90 - lift_shadow * 0.16, 0.55, 1.0)
	st["mech_anim_ph"] = phase


static func play_transient_anim(zb: ZombieBase, anim_name: String, dur: float, start_frame: int = 0) -> void:
	if zb == null or zb.anim_sprite == null or zb.anim_sprite.sprite_frames == null: return
	if not zb.anim_sprite.sprite_frames.has_animation(anim_name): return
	zb.anim_sprite.play(anim_name)
	if start_frame > 0: zb.anim_sprite.set_frame_and_progress(mini(start_frame, zb.anim_sprite.sprite_frames.get_frame_count(anim_name) - 1), 0.0)
	zb.trait_state["trans_anim_t"] = dur


static func tick_transient_anim(zb: ZombieBase, delta: float, names: Array[String]) -> void:
	var rem := float(zb.trait_state.get("trans_anim_t", 0.0))
	if rem <= 0.0: return
	rem -= delta; zb.trait_state["trans_anim_t"] = maxf(0.0, rem)
	if rem <= 0.0 and zb.anim_sprite != null and (str(zb.anim_sprite.animation) in names):
		var back := ZombieDamageVisuals.get_anim_name(zb, ZombieTraits.get_eat_anim(zb) if zb.is_eating else ZombieTraits.get_walk_anim(zb))
		if zb.anim_sprite.sprite_frames != null and zb.anim_sprite.sprite_frames.has_animation(back): zb.anim_sprite.play(back)


static func reset_pose(zb: ZombieBase) -> void:
	if zb == null:
		return
	if zb.anim_sprite != null:
		zb.anim_sprite.position = zb._base_sprite_pos
		zb.anim_sprite.rotation = 0.0
		zb.anim_sprite.skew = 0.0
		if zb.has_meta("_base_sprite_scale"):
			zb.anim_sprite.scale = zb.get_meta("_base_sprite_scale") as Vector2
	if zb.shadow_sprite != null and not bool(zb.get_meta("_water_submerged", false)):
		if zb.has_meta("_base_shadow_scale"):
			zb.shadow_sprite.scale = zb.get_meta("_base_shadow_scale") as Vector2
		zb.shadow_sprite.modulate.a = 1.0


static func _tick_ambient_fx(zb: ZombieBase, _zid: String, kind: String, delta: float) -> void:
	if zb.get_parent() == null or zb.is_hidden_in_fog() or DisplayServer.get_name() == "headless":
		return
	var cd := float(zb.trait_state.get("mech_fx_cd", 0.0)) - delta
	if cd > 0.0:
		zb.trait_state["mech_fx_cd"] = cd
		return
	match kind:
		"wind":
			zb.trait_state["mech_fx_cd"] = 0.42
			spawn_wind_gust(zb.get_parent(), zb.position + Vector2(-28.0, -10.0))
		"paint":
			zb.trait_state["mech_fx_cd"] = 0.30
			FeedbackFX.spawn_ring_burst(zb.get_parent(), zb.position + Vector2(-18.0, 14.0), Color(0.58, 0.60, 0.64, 0.68), 22.0, 0.24)
		"lift":
			zb.trait_state["mech_fx_cd"] = 0.45
			FeedbackFX.spawn_ring_burst(zb.get_parent(), zb.position + Vector2(-16.0, 16.0), Color(1.0, 0.78, 0.32, 0.65), 24.0, 0.26)


static func play_cast_pulse(zb: ZombieBase, col: Color, ring_r: float = 48.0, lunge_x: float = -8.0) -> void:
	if zb == null or not is_instance_valid(zb):
		return
	if uses_procedural_gait(zb):
		zb.trait_state["cast_pulse_t"] = 0.22
		zb.trait_state["cast_lunge_x"] = lunge_x
	elif zb.anim_sprite != null and zb.is_inside_tree() and not ZombieMarshalVisuals.is_marshal(zb):
		var base_s := zb.anim_sprite.scale
		var tw := zb.create_tween().set_parallel(true)
		tw.tween_property(zb.anim_sprite, "position:x", zb._base_sprite_pos.x + lunge_x, 0.08)
		tw.tween_property(zb.anim_sprite, "scale", Vector2(base_s.x * 1.12, base_s.y * 0.90), 0.08)
		tw.chain().set_parallel(true)
		tw.tween_property(zb.anim_sprite, "position:x", zb._base_sprite_pos.x, 0.14)
		tw.tween_property(zb.anim_sprite, "scale", base_s, 0.14)
	if zb.get_parent() != null and not zb.is_hidden_in_fog() and DisplayServer.get_name() != "headless":
		FeedbackFX.spawn_ring_burst(zb.get_parent(), zb.position + Vector2(0.0, -8.0), col, ring_r, 0.32)


static func spawn_wind_gust(parent: Node, origin: Vector2) -> void:
	var ln := Line2D.new()
	ln.width = 3.0
	ln.default_color = Color(0.76, 1.0, 0.86, 0.65)
	ln.z_index = 9
	var y_off := randf_range(-20.0, 20.0)
	ln.add_point(Vector2(0.0, 0.0))
	ln.add_point(Vector2(-38.0, 0.0))
	ln.position = origin + Vector2(0.0, y_off)
	parent.add_child(ln)
	var tw := ln.create_tween().set_parallel(true)
	tw.tween_property(ln, "position:x", ln.position.x - 140.0, 0.34)
	tw.tween_property(ln, "modulate:a", 0.0, 0.34)
	tw.chain().tween_callback(ln.queue_free)


static func spawn_self_collapse_death(parent: Node, world_pos: Vector2, frame_tex: Texture2D, tint: Color, z_scale: Vector2, sprite_pos: Vector2, sprite_scale: Vector2, flip_h: bool, is_ice: bool, is_ash: bool = false, zombie_id: String = "") -> void:
	ZombieCustomDeathFX.spawn_self_collapse_death(parent, world_pos, frame_tex, tint, z_scale, sprite_pos, sprite_scale, flip_h, is_ice, is_ash, zombie_id)


static func spawn_reflect_diamond(parent: Node, from_pos: Vector2, to_pos: Vector2) -> void:
	if parent == null or DisplayServer.get_name() == "headless":
		return
	var bolt := Polygon2D.new()
	bolt.polygon = PackedVector2Array([Vector2(-11.0, 0.0), Vector2(0.0, -7.0), Vector2(11.0, 0.0), Vector2(0.0, 7.0)])
	bolt.color = Color(0.42, 0.96, 1.0, 0.96)
	bolt.position = from_pos
	bolt.z_index = 12
	parent.add_child(bolt)
	var tw := bolt.create_tween()
	tw.tween_property(bolt, "position", to_pos, 0.22)
	tw.tween_callback(func() -> void:
		if is_instance_valid(bolt) and bolt.get_parent() != null:
			FeedbackFX.spawn_ring_burst(bolt.get_parent(), to_pos, Color(0.45, 0.96, 1.0, 0.85), 26.0, 0.20)
		if is_instance_valid(bolt):
			bolt.queue_free()
	)
