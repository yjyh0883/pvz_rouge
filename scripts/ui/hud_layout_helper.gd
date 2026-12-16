extends RefCounted
class_name HudLayoutHelper

## 战斗顶部栏动态自适应布局（1~12 张植物卡槽均与战术栏/金币/大脑/生命/暂停零重叠）


static func apply_top_bar_layout(hud: HUD) -> void:
	if hud == null:
		return
	var count := maxi(1, hud.plant_cards.size())
	var card_w := 58.0 if count <= 8 else (52.0 if count == 9 else 47.0)
	var sep := 3 if count <= 8 else 2
	var compact := count >= 10

	if hud.plant_cards_container:
		hud.plant_cards_container.add_theme_constant_override("separation", sep)
	for c in hud.plant_cards:
		if c != null and c.has_method("apply_card_width"):
			c.apply_card_width(card_w)

	var bank_left := 6.0 if count >= 10 else 12.0
	var cards_w := float(count) * card_w + float(maxi(0, count - 1)) * float(sep)
	var right_pad := 6.0 if count >= 10 else 10.0

	if hud.plant_cards_container:
		hud.plant_cards_container.offset_left = 80.0 if count >= 10 else 82.0
		hud.plant_cards_container.offset_right = hud.plant_cards_container.offset_left + cards_w
	if hud.seed_bank_panel:
		hud.seed_bank_panel.offset_left = bank_left
		hud.seed_bank_panel.offset_right = bank_left + (80.0 if count >= 10 else 82.0) + cards_w + right_pad

	var sh_w := 46.0 if compact else 56.0
	var gap := 4.0 if compact else 8.0
	var is_conv := hud.is_conveyor_active()
	var left_right := (hud.conveyor_bar.position.x + hud.conveyor_bar.size.x) if is_conv else (hud.seed_bank_panel.offset_right if hud.seed_bank_panel else 520.0)
	if is_conv:
		sh_w = 56.0; gap = 8.0; compact = false
	if hud.shovel_button:
		hud.shovel_button.offset_left = left_right + gap
		hud.shovel_button.offset_right = hud.shovel_button.offset_left + sh_w

	if hud.tactical_bar and hud.shovel_button:
		hud.tactical_bar.set_compact(compact)
		hud.tactical_bar.position = Vector2(hud.shovel_button.offset_right + gap, 12.0)

	# 右侧信息栏紧凑化（确保 12 卡时战术栏右缘 ≤ 金币面板左缘）
	if hud.pause_button:
		hud.pause_button.offset_left = 1206.0; hud.pause_button.offset_right = 1272.0
	if hud.lives_panel:
		hud.lives_panel.offset_left = 1130.0; hud.lives_panel.offset_right = 1200.0
	if hud.brain_hud_panel:
		hud.brain_hud_panel.offset_left = 998.0; hud.brain_hud_panel.offset_right = 1124.0
		var b_icon := hud.brain_hud_panel.get_node_or_null("BrainIcon") as Control
		var b_lbl := hud.brain_hud_panel.get_node_or_null("BrainLabel") as Control
		if b_icon: b_icon.offset_left = 6.0; b_icon.offset_right = 34.0
		if b_lbl: b_lbl.offset_left = 34.0; b_lbl.offset_right = 122.0
	if hud._brain_exp_bar:
		hud._brain_exp_bar.position = Vector2(8, 44); hud._brain_exp_bar.size = Vector2(110, 13)
	if hud._gold_panel:
		hud._gold_panel.position = Vector2(904, 10); hud._gold_panel.size = Vector2(88, 62)
		if hud._gold_label:
			hud._gold_label.position = Vector2(32, 12); hud._gold_label.size = Vector2(52, 38)
