extends RefCounted
class_name ZombieNewspaperTraits

## 读报僵尸原版风格狂暴增强（参考 PvZ1/PvZ2）：
## 1. 破报不溢出：击破报纸的单次伤害不穿透本体（灼烧/处决/吞噬/窝瓜/巨坚果滚压除外）
## 2. 惊愕转暴怒：0.65s 失报停顿期间减伤 25%，先弹"?"，再爆红环弹"怒!"
## 3. 狂奔冲锋：移速飙升至 ~2.64x（约 55.4 px/s），轻度抗减速 20%
## 4. 撕咬狂暴：攻速与单口伤害大幅提升（87.5 伤 / 0.25s = 350 DPS）

const TRAIT_ID := "enrage_on_break"
const RIP_PAUSE_SEC := 0.65
const RIP_DR_MULT := 0.75
const ENRAGE_BASE_SPEED_MULT := 1.60
const ENRAGE_FACTOR_MULT := 1.65
const ENRAGE_ANIM_SPEED := 2.10
const ENRAGE_BITE_CD_MULT := 0.50
const ENRAGE_BITE_DMG_MULT := 1.75
const ENRAGE_SLOW_RESIST := 0.20


static func is_newspaper(zb: ZombieBase) -> bool:
	return zb != null and zb.zombie_data != null and zb.zombie_data.trait_id == TRAIT_ID


static func blocks_overkill(zb: ZombieBase, damage_type: String) -> bool:
	return is_newspaper(zb) and not (damage_type in ["burn", "execute", "swallow", "trap", "crush"])


static func modify_post_break_damage(zb: ZombieBase, amount: float, damage_type: String) -> float:
	if is_newspaper(zb) and float(zb.trait_state.get("lost_paper_timer", 0.0)) > 0.0 and not (damage_type in ["execute", "swallow"]):
		return amount * RIP_DR_MULT
	return amount


static func on_paper_broken(zb: ZombieBase) -> void:
	if zb == null or zb.anim_sprite == null:
		return
	zb.is_enraged = true
	if zb.zombie_data != null:
		zb.speed = zb.zombie_data.speed * zb.custom_speed_mult * ENRAGE_BASE_SPEED_MULT
	else:
		zb.speed *= ENRAGE_BASE_SPEED_MULT
	Sfx.play("newspaper_rip", 0.04)
	if zb.anim_sprite.sprite_frames != null and zb.anim_sprite.sprite_frames.has_animation("lost_paper"):
		zb.trait_state["lost_paper_timer"] = RIP_PAUSE_SEC
		zb.anim_sprite.play("lost_paper")
	else:
		apply_angry(zb)
	ZombieDamageVisuals.sync_damage_state(zb)


static func apply_angry(zb: ZombieBase) -> void:
	if zb == null or zb.anim_sprite == null:
		return
	zb.anim_sprite.sprite_frames = VisualAssets.get_zombie_frames("newspaper_angry")
	zb.speed_factors.set_factor("enrage", ENRAGE_FACTOR_MULT)
	zb._sync_anim_speed()
	zb.tint_comp.set_base(ZombieTraits.get_base_tint(zb.zombie_data.zombie_id, zb.is_golden, true), zb.anim_sprite)
	zb.anim_sprite.play(ZombieDamageVisuals.get_anim_name(zb, "eat" if zb.is_eating else "walk"))
	Sfx.play("newspaper_rage", 0.05, -1.5)
	if not zb.is_hidden_in_fog() and zb.get_parent() != null:
		FeedbackFX.spawn_ring_burst(zb.get_parent(), zb.position + Vector2(0, -10), Color(1.0, 0.24, 0.18, 0.85), 54.0, 0.30)
		if zb.get_parent() is Node2D:
			FeedbackFX.shake_node(zb.get_parent() as Node2D, 3.2, 0.16)


static func get_bite_cd_mult(zb: ZombieBase) -> float:
	if zb != null and zb.is_enraged and is_newspaper(zb):
		return ENRAGE_BITE_CD_MULT
	return 0.62 if (zb != null and zb.is_enraged) else 1.0


static func get_bite_damage_mult(zb: ZombieBase) -> float:
	return ENRAGE_BITE_DMG_MULT if (zb != null and zb.is_enraged and is_newspaper(zb)) else 1.0


static func get_anim_speed_mult(zb: ZombieBase) -> float:
	if zb != null and zb.is_enraged:
		return ENRAGE_ANIM_SPEED if is_newspaper(zb) else 1.55
	return 1.0


static func get_slow_mult(zb: ZombieBase) -> float:
	return (1.0 - ENRAGE_SLOW_RESIST) if (zb != null and zb.is_enraged and is_newspaper(zb)) else 1.0


static func _spawn_popup(zb: ZombieBase, txt: String, col: Color, size: int) -> void:
	if zb.is_hidden_in_fog() or zb.get_parent() == null:
		return
	var lbl := Label.new()
	lbl.position = zb.position + Vector2(-12, -74)
	lbl.text = txt
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color(0.18, 0.02, 0.02))
	lbl.add_theme_constant_override("outline_size", 4)
	zb.get_parent().add_child(lbl)
	var tw := lbl.create_tween().set_parallel(true)
	tw.tween_property(lbl, "position:y", lbl.position.y - 28.0, 0.52)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.52)
	tw.chain().tween_callback(lbl.queue_free)
