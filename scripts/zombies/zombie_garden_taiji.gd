extends RefCounted
class_name ZombieGardenTaiji

const TRAIT := "taiji_balance"
const WINDUP := 0.8
const DURATION := 4.0
const COOLDOWN := 8.0
const SHARE := 0.35
const RETRY := 0.35
# 1.5 × the standard 100px lawn column.
const MAX_GAP := 150.0
const LAWN_LEFT := 160.0
const LAWN_RIGHT := 1060.0
const IGNORE_TYPES := ["fume", "trap", "spike", "execute"]


class LinkFX extends Node2D:
	var source_ref: WeakRef
	var partner_ref: WeakRef
	var linked := false
	var pulse := 0.0

	func _process(delta: float) -> void:
		if _resolve(source_ref) == null or _resolve(partner_ref) == null:
			queue_free()
			return
		pulse = maxf(0.0, pulse - delta * 2.8)
		queue_redraw()

	func _resolve(ref: WeakRef) -> Node2D:
		var unit := ref.get_ref() as Node2D if ref != null else null
		return unit if is_instance_valid(unit) and bool(unit.get("is_active")) else null

	func _draw() -> void:
		var source := _resolve(source_ref)
		var partner := _resolve(partner_ref)
		if source == null or partner == null:
			return
		var source_visible := not bool(source.call("is_hidden_in_fog"))
		var partner_visible := not bool(partner.call("is_hidden_in_fog"))
		var a := to_local(source.global_position + Vector2(0, 30))
		var b := to_local(partner.global_position + Vector2(0, 30))
		var glow := Color(0.73, 0.93, 1.0, 0.85)
		if source_visible and partner_visible:
			if linked:
				draw_line(a, b, Color(0.12, 0.18, 0.22, 0.9), 6.0, true)
				draw_line(a, b, glow, 2.5, true)
				if pulse > 0.0:
					draw_circle(a.lerp(b, 1.0 - pulse), 5.0, Color.WHITE)
			else:
				draw_dashed_line(a, b, glow, 2.0, 7.0)
		if source_visible:
			_mark(a, true, glow)
		if partner_visible:
			_mark(b, false, glow)

	func _mark(p: Vector2, yang: bool, glow: Color) -> void:
		if linked:
			draw_circle(p, 11.0, Color(0.95, 0.98, 1.0) if yang else Color(0.10, 0.14, 0.19))
		draw_arc(p, 11.0, 0.0, TAU, 20, glow, 2.0, true)
		if yang:
			draw_line(p - Vector2(5, 0), p + Vector2(5, 0), Color(0.35, 0.47, 0.55), 2.0, true)
		else:
			draw_circle(p, 3.0, glow)


static func _state(unit: Node) -> Dictionary:
	return unit.get("trait_state") as Dictionary


static func _is_taiji(unit: Node) -> bool:
	var data := unit.get("zombie_data") as ZombieData
	return data != null and data.trait_id == TRAIT


static func _ref(st: Dictionary, key: String) -> Node2D:
	var handle := st.get(key) as WeakRef
	return handle.get_ref() as Node2D if handle != null else null


static func _valid_partner(source: Node2D, partner: Node2D) -> bool:
	if not is_instance_valid(partner) or partner.is_queued_for_deletion() or not partner.has_method("_update_health_bar"):
		return false
	if not bool(partner.get("is_active")) or bool(partner.get("is_boss")) or _is_taiji(partner):
		return false
	var st := _state(partner)
	if bool(st.get("dive_submerged", false)) or float(partner.get("current_health")) <= 0.0:
		return false
	var owner := _ref(st, "taiji_owner")
	var locked := is_instance_valid(owner) and owner != source and bool(owner.get("is_active")) and not owner.is_queued_for_deletion()
	return not locked and abs(int(source.get("row")) - int(partner.get("row"))) == 1 \
		and absf(source.global_position.x - partner.global_position.x) <= MAX_GAP


static func _select_partner(source: Node2D) -> Node2D:
	var best: Node2D = null
	var best_gap := INF
	# Cache preserves scene insertion order within a row. Strict comparison keeps
	# the earlier row and earlier spawn when gaps are equal.
	var row := int(source.get("row"))
	for lane in [row - 1, row + 1]:
		for candidate: Variant in ZombieSpatialCache.get_in_row(source.get_tree(), lane):
			var partner := candidate as Node2D
			if not _valid_partner(source, partner):
				continue
			var gap := absf(source.global_position.x - partner.global_position.x)
			if gap < best_gap:
				best = partner
				best_gap = gap
	return best


static func _play(unit: Node2D, key: String) -> void:
	var sprite := unit.get("anim_sprite") as AnimatedSprite2D
	if sprite == null or sprite.sprite_frames == null:
		return
	var target := key + "_armless" if (bool(unit.get("arm_dropped")) and sprite.sprite_frames.has_animation(key + "_armless")) else key
	if sprite.sprite_frames.has_animation(target):
		sprite.play(target)


static func _finish(source: Node2D) -> void:
	var st := _state(source)
	var partner := _ref(st, "taiji_partner")
	if is_instance_valid(partner) and _ref(_state(partner), "taiji_owner") == source:
		_state(partner).erase("taiji_owner")
	var fx := st.get("taiji_fx") as LinkFX if is_instance_valid(st.get("taiji_fx")) else null
	if fx != null:
		fx.hide()
		fx.queue_free()
	st.erase("taiji_fx")
	st.erase("taiji_partner")
	st.erase("taiji_windup")
	st.erase("taiji_link")
	st["taiji_cd"] = COOLDOWN
	if bool(source.get("is_active")):
		_play(source, "eat" if bool(source.get("is_eating")) else "walk")


static func on_spawn(source: Node) -> void:
	_state(source)["taiji_cd"] = 0.0


static func tick_cooldown(source: Node, delta: float) -> void:
	var st := _state(source)
	st["taiji_cd"] = maxf(0.0, float(st.get("taiji_cd", 0.0)) - delta)


static func process_state(source: Node2D, delta: float) -> Variant:
	var st := _state(source)
	if st.has("taiji_partner"):
		var partner := _ref(st, "taiji_partner")
		if not _valid_partner(source, partner) or bool(source.get("is_stunned")):
			_finish(source)
			return null
		if st.has("taiji_windup"):
			var left := float(st["taiji_windup"]) - delta
			if left > 0.0:
				st["taiji_windup"] = left
				return true
			st.erase("taiji_windup")
			st["taiji_link"] = DURATION
			var fx := st["taiji_fx"] as LinkFX
			fx.linked = true
			_play(source, "eat" if bool(source.get("is_eating")) else "walk")
			return null
		st["taiji_link"] = float(st["taiji_link"]) - delta
		if float(st["taiji_link"]) <= 0.0:
			_finish(source)
		return null
	tick_cooldown(source, delta)
	if float(st["taiji_cd"]) > 0.0 or source.position.x > LAWN_RIGHT or source.position.x < LAWN_LEFT:
		return null
	var partner := _select_partner(source)
	if partner == null or source.get_parent() == null:
		st["taiji_cd"] = RETRY
		return null
	var fx := LinkFX.new()
	fx.name = "TaijiLinkFX"
	fx.z_index = 9
	fx.source_ref = weakref(source)
	fx.partner_ref = weakref(partner)
	source.get_parent().add_child(fx)
	st["taiji_fx"] = fx
	st["taiji_partner"] = weakref(partner)
	st["taiji_windup"] = WINDUP
	_state(partner)["taiji_owner"] = weakref(source)
	_play(source, "taiji_guard")
	return true


static func share_damage(source: Node2D, hp_damage: float, damage_type: String) -> float:
	if hp_damage <= 0.0 or not _is_taiji(source) or damage_type in IGNORE_TYPES:
		return 0.0
	var st := _state(source)
	if float(st.get("taiji_link", 0.0)) <= 0.0:
		return 0.0
	var partner := _ref(st, "taiji_partner")
	if not _valid_partner(source, partner) or bool(source.get("is_stunned")):
		_finish(source)
		return 0.0
	var fx := st["taiji_fx"] as LinkFX
	var taken := _apply_settled_damage(partner, hp_damage * BiomeEnvCombatHooks.get_taiji_share_ratio(source), damage_type)
	if taken > 0.0 and is_instance_valid(fx) and not fx.is_queued_for_deletion():
		fx.pulse = 1.0
	return taken


# This amount is already settled; don't call take_damage again. Death
# still goes through the standard reward and cleanup path.
static func _apply_settled_damage(partner: Node2D, damage: float, damage_type: String) -> float:
	var hp := float(partner.get("current_health"))
	var applied := minf(damage, hp)
	partner.set("current_health", hp - applied)
	BattleMetricsService.record_damage(partner, 0.0, applied, damage_type, false)
	if hp <= applied:
		partner.set("_last_damage_type", damage_type)
		partner.call("die")
	else:
		partner.call("_update_health_bar")
	return applied


static func on_stun(source: Node) -> void:
	if _state(source).has("taiji_partner"):
		_finish(source as Node2D)


static func on_departure(unit: Node2D) -> void:
	var st := _state(unit)
	if st.has("taiji_partner"):
		_finish(unit)
	var owner := _ref(st, "taiji_owner")
	if is_instance_valid(owner) and _ref(_state(owner), "taiji_partner") == unit:
		_finish(owner)
