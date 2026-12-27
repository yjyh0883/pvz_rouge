extends RefCounted
class_name ShopPromoHelper

## 戴夫惊喜促销（5 类，30% 触发，同种子确定性随机，同幕不连出同类，叠乘底价硬封顶 50%）
## 零 Autoload 静态引用；mystery_box 挂载于商店服务栏，绝不挤占正常 5 格货架

const PROMO_CHANCE: float = 0.30
const DISCOUNT_FLOOR_MULT: float = 0.50
const MYSTERY_BOX_PRICE: int = 35
const MOD_LAST_PROMO: String = "last_shop_promo_id"
const MOD_LAST_ACT: String = "last_shop_promo_act"
const MOD_ACTIVE_PROMO: String = "active_shop_promo"

const PROMO_DEFS: Array[Dictionary] = [
	{"id": "flash_50", "name": "清仓闪购", "desc": "1 件非传说商品升级为 5 折", "color": Color(1.0, 0.38, 0.30)},
	{"id": "bogo_seed", "name": "买一赠一", "desc": "指定普通/稀有植物附赠同名 1 阶幼苗", "color": Color(1.0, 0.86, 0.28)},
	{"id": "storewide_85", "name": "甩卖日", "desc": "全场常规商品 85 折（总折最低 5 折）", "color": Color(0.45, 0.94, 0.55)},
	{"id": "mystery_box", "name": "神秘特惠箱", "desc": "服务栏解锁 35G 盲盒位（限购 1 次）", "color": Color(0.84, 0.56, 1.0)},
	{"id": "free_service", "name": "老顾客福利", "desc": "赠送 +1 次免费刷新与 1 次免费修车", "color": Color(0.46, 0.86, 1.0)},
]


static func _rd(rd: Node = null) -> Node:
	if rd != null:
		return rd
	var ml: SceneTree = Engine.get_main_loop() as SceneTree
	return ml.root.get_node_or_null("RunData") if (ml != null and ml.root != null) else null


static func get_promo_def(pid: String) -> Dictionary:
	for d: Dictionary in PROMO_DEFS:
		if str(d["id"]) == pid:
			return d
	return {}


static func get_active_promo(rd: Node = null) -> Dictionary:
	var r: Node = _rd(rd)
	if r == null:
		return {}
	var v: Variant = RunModifierHelper.get_mods(r).get(MOD_ACTIVE_PROMO, {})
	return v as Dictionary if v is Dictionary else {}


static func clear_active_promo(rd: Node) -> void:
	if rd != null:
		RunModifierHelper.get_mods(rd).erase(MOD_ACTIVE_PROMO)


static func _clamp_floor(orig_price: int, discounted: int) -> int:
	var floor_p: int = maxi(5, EconomyService.round_to_5(float(orig_price) * DISCOUNT_FLOOR_MULT))
	return maxi(floor_p, discounted)


static func roll_and_apply(rd: Node, offers: Array[Dictionary], rng: RandomNumberGenerator = null, force_promo_id: String = "") -> Dictionary:
	if rd == null or offers.is_empty():
		return {}
	var wave: int = int(rd.get("current_wave"))
	var act: int = maxi(1, int(rd.get("current_act")))
	var r: RandomNumberGenerator = rng if rng != null else RunRngService.next_for_run(rd, "shop_promo", wave)
	clear_active_promo(rd)
	var picked: Dictionary = {}
	if force_promo_id != "":
		picked = get_promo_def(force_promo_id)
		if picked.is_empty():
			return {}
	else:
		if r.randf() >= PROMO_CHANCE:
			return {}
		var last_id: String = str(RunModifierHelper.get_mods(rd).get(MOD_LAST_PROMO, ""))
		var last_act: int = int(RunModifierHelper.get_mods(rd).get(MOD_LAST_ACT, -1))
		var pool: Array[Dictionary] = []
		for d: Dictionary in PROMO_DEFS:
			if str(d["id"]) == last_id and last_act == act:
				continue
			pool.append(d)
		if pool.is_empty():
			pool.assign(PROMO_DEFS)
		picked = pool[r.randi() % pool.size()]
	var pid: String = str(picked["id"])
	RunModifierHelper.set_mod(rd, MOD_LAST_PROMO, pid)
	RunModifierHelper.set_mod(rd, MOD_LAST_ACT, act)
	var info: Dictionary = picked.duplicate(true)
	info["wave"] = wave
	if not _apply_effect(rd, offers, pid, info, r):
		return {}
	RunModifierHelper.set_mod(rd, MOD_ACTIVE_PROMO, info)
	return info


static func _apply_effect(rd: Node, offers: Array[Dictionary], pid: String, info: Dictionary, r: RandomNumberGenerator) -> bool:
	match pid:
		"flash_50":
			# Prefer upgrading the existing non-legend on_sale slot so sale_n stays 1
			for o: Dictionary in offers:
				if not bool(o.get("sold", false)) and bool(o.get("on_sale", false)) and str(o.get("rarity", "common")) != "legend":
					var orig_s: int = maxi(int(o.get("orig_price", o.get("price", 25))), int(o.get("price", 25)))
					o["orig_price"] = orig_s
					o["price"] = _clamp_floor(orig_s, EconomyService.round_to_5(float(orig_s) * 0.50))
					o["promo_tag"] = "5折"
					o["promo_id"] = pid
					return true
			var cands: Array[int] = []
			for i: int in range(offers.size()):
				var o: Dictionary = offers[i]
				if not bool(o.get("sold", false)) and not bool(o.get("on_sale", false)) and str(o.get("rarity", "common")) != "legend":
					cands.append(i)
			if cands.is_empty():
				return false
			var target: Dictionary = offers[cands[r.randi() % cands.size()]]
			var orig_p: int = maxi(int(target.get("orig_price", target.get("price", 25))), int(target.get("price", 25)))
			target["orig_price"] = orig_p
			target["price"] = _clamp_floor(orig_p, EconomyService.round_to_5(float(orig_p) * 0.50))
			target["promo_tag"] = "5折"
			target["promo_id"] = pid
			return true
		"bogo_seed":
			var cands: Array[int] = []
			for i: int in range(offers.size()):
				var o: Dictionary = offers[i]
				if not bool(o.get("sold", false)) and str(o.get("kind", "")) == "plant" and str(o.get("rarity", "common")) in ["common", "rare"]:
					var pl_id: String = str(o.get("plant_id", ""))
					var s_idx: int = int(rd.call("find_plant_slot", pl_id)) if rd.has_method("find_plant_slot") else -1
					var deck: Array = rd.get("deck") as Array if rd.get("deck") is Array else []
					var tier: int = int((deck[s_idx] as Dictionary).get("star", 1)) if (s_idx >= 0 and s_idx < deck.size()) else 0
					if tier < PlantGrowthService.MAX_TIER:
						cands.append(i)
			if cands.is_empty():
				return false
			var target: Dictionary = offers[cands[r.randi() % cands.size()]]
			target["promo_tag"] = "买1赠1"
			target["promo_id"] = pid
			target["bogo_seed"] = true
			return true
		"storewide_85":
			_apply_storewide_85(offers)
			return true
		"mystery_box":
			info["mystery_box_available"] = true
			info["mystery_box_bought"] = false
			info["mystery_box_price"] = MYSTERY_BOX_PRICE
			return true
		"free_service":
			rd.set("free_rerolls", int(rd.get("free_rerolls")) + 1)
			var mowers: Variant = rd.get("damaged_mower_rows")
			if mowers is Array and not (mowers as Array).is_empty():
				(mowers as Array).remove_at(0)
			else:
				for o: Dictionary in offers:
					if not bool(o.get("sold", false)) and not bool(o.get("on_sale", false)) and str(o.get("kind", "")) == "plant" and str(o.get("rarity", "common")) == "common":
						var orig_p: int = maxi(int(o.get("orig_price", o.get("price", 25))), int(o.get("price", 25)))
						o["orig_price"] = orig_p
						o["price"] = _clamp_floor(orig_p, EconomyService.round_to_5(float(o.get("price", orig_p)) * 0.70))
						o["promo_tag"] = "7折"
						break
			return true
	return false


static func _apply_storewide_85(offers: Array[Dictionary]) -> void:
	for o: Dictionary in offers:
		if bool(o.get("sold", false)):
			continue
		var orig_p: int = maxi(int(o.get("orig_price", o.get("price", 25))), int(o.get("price", 25)))
		var cur_p: int = int(o.get("price", orig_p))
		o["orig_price"] = orig_p
		o["price"] = _clamp_floor(orig_p, EconomyService.round_to_5(float(cur_p) * 0.85))
		if str(o.get("promo_tag", "")) == "":
			o["promo_tag"] = "85折"


static func apply_on_reroll(rd: Node, offers: Array[Dictionary]) -> void:
	if str(get_active_promo(rd).get("id", "")) == "storewide_85":
		_apply_storewide_85(offers)


static func apply_bogo_if_needed(rd: Node, offer: Dictionary) -> bool:
	if rd == null or not bool(offer.get("bogo_seed", false)):
		return false
	offer["bogo_seed"] = false
	var pid: String = str(offer.get("plant_id", ""))
	if pid != "" and rd.has_method("add_plant_card"):
		rd.call("add_plant_card", pid, 1, true)
		return true
	return false


static func open_mystery_box(rd: Node, rng: RandomNumberGenerator = null) -> Dictionary:
	var wave: int = int(rd.get("current_wave")) if rd != null else 1
	var r: RandomNumberGenerator = rng if rng != null else RunRngService.next_for_run(rd, "mystery_box", wave)
	var dr_ml: SceneTree = Engine.get_main_loop() as SceneTree
	var dr: Node = dr_ml.root.get_node_or_null("DataRegistry") if (dr_ml != null and dr_ml.root != null) else null
	if dr == null:
		return {"kind": "empty"}
	if r.randf() < 0.65:
		var owned: Array = rd.get("owned_items") as Array if (rd != null and rd.get("owned_items") is Array) else []
		var cands: Array[ItemData] = []
		for iv: Variant in (dr.call("get_all_items") as Array):
			var it: ItemData = iv as ItemData
			if it == null or not PostBattleLootHelper.can_offer_item(it, owned) or not ItemPoolPolicy.can_offer_in_shop(it.item_id):
				continue
			if ItemPoolPolicy.is_filler(it.item_id) or it.rarity == "legend" or not UnlockService.is_item_unlocked(it.item_id):
				continue
			cands.append(it)
		if cands.is_empty():
			cands = VitalityItemEffects.collect_fallback_items(dr.call("get_all_items") as Array)
		if not cands.is_empty():
			var epic_pool: Array[ItemData] = cands.filter(func(x: ItemData) -> bool: return x.rarity in ["rare", "epic"])
			var use_pool: Array[ItemData] = epic_pool if (not epic_pool.is_empty() and r.randf() < 0.72) else cands
			var picked: ItemData = use_pool[r.randi() % use_pool.size()]
			if rd != null and rd.has_method("acquire_item"):
				rd.call("acquire_item", picked)
			return {"kind": "item", "name": picked.item_name, "desc": picked.description, "icon_path": picked.icon_path}
	var loots: Array[Dictionary] = PostBattleLootHelper.roll_battle_plant_rewards(rd, false, 1, r)
	if not loots.is_empty():
		var pid: String = str(loots[0]["plant_id"])
		if rd != null and rd.has_method("add_plant_card"):
			rd.call("add_plant_card", pid, 2, true)
		return {"kind": "plant", "plant_id": pid, "name": "%s (2阶)" % str(loots[0]["name"]), "desc": "盲盒开出 2 阶植物卡"}
	return {"kind": "gold", "name": "+40G", "desc": "盲盒折算返还 40G"}


static func buy_mystery_box(rd: Node, rng: RandomNumberGenerator = null) -> Dictionary:
	var promo: Dictionary = get_active_promo(rd)
	if rd == null or str(promo.get("id", "")) != "mystery_box" or bool(promo.get("mystery_box_bought", false)):
		return {"ok": false, "reason": "盲盒不可购买"}
	if not bool(rd.call("spend_gold", MYSTERY_BOX_PRICE)):
		return {"ok": false, "reason": "金币不足"}
	promo["mystery_box_bought"] = true
	var res: Dictionary = open_mystery_box(rd, rng)
	if str(res.get("kind", "")) == "gold":
		rd.call("add_gold", 40)
	res["ok"] = true
	return res


static func append_mystery_box_button(shop: Node, box: Container, rd: Node) -> void:
	var promo: Dictionary = get_active_promo(rd)
	if shop == null or box == null or str(promo.get("id", "")) != "mystery_box":
		return
	var bought: bool = bool(promo.get("mystery_box_bought", false))
	var btn: Button = Button.new()
	btn.name = "MysteryBoxBtn"
	btn.text = "盲盒已购" if bought else ("神秘盲盒\n%dG" % MYSTERY_BOX_PRICE)
	btn.disabled = bought or not bool(rd.call("can_afford_gold", MYSTERY_BOX_PRICE))
	btn.tooltip_text = ""
	btn.custom_minimum_size = Vector2(134, 52)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.add_theme_font_size_override("font_size", FontStyles.sz(14, 18, 19))
	VisualAssets.apply_small_button_style(btn)
	btn.pressed.connect(func() -> void:
		var mb: Dictionary = buy_mystery_box(rd)
		if bool(mb.get("ok", false)):
			FeedbackFX.spawn_buff_banner(shop, "神秘箱：%s" % str(mb.get("name", "")), str(mb.get("desc", "")), Color(0.84, 0.56, 1.0), VisualAssets.get_texture(str(mb.get("icon_path", "res://assets/ui/icon_gift.png"))))
			Sfx.play("shop_buy", 0.04)
			shop.call("_refresh_all")
	)
	box.add_child(btn)


static func render_promo_banner(shop_ui: ShopUI, rd: Node = null) -> void:
	if shop_ui == null or shop_ui.shop_panel == null:
		return
	var old: Node = shop_ui.shop_panel.get_node_or_null("PromoBannerPill")
	if old != null: old.queue_free()
	var promo: Dictionary = get_active_promo(_rd(rd))
	if shop_ui.shop_title != null: shop_ui.shop_title.offset_right = 270.0 if not promo.is_empty() else 460.0
	if promo.is_empty(): return
	var col: Color = promo.get("color", Color(1.0, 0.86, 0.28)) as Color
	var pill: Panel = Panel.new()
	pill.name = "PromoBannerPill"; pill.position = Vector2(276.0, 10.0); pill.size = Vector2(286.0, 34.0)
	pill.tooltip_text = str(promo.get("desc", "")); pill.mouse_filter = Control.MOUSE_FILTER_PASS
	pill.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_frame_style(col.darkened(0.68), col, 2, 7))
	var pl: Label = PvzSeedPacketHelper.make_dark_lbl("★ %s" % str(promo.get("name", "")), FontStyles.sz(13, 15, 16), col.lightened(0.25), HORIZONTAL_ALIGNMENT_CENTER, false)
	pl.clip_text = true; pl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	pl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; pl.position = Vector2(8, 2); pl.size = Vector2(270, 30)
	pill.add_child(pl); shop_ui.shop_panel.add_child(pill)


static func decorate_promo_badge(card: Panel, offer: Dictionary, _card_w: float) -> void:
	var tag: String = str(offer.get("promo_tag", ""))
	if card == null or tag == "":
		return
	var bg: Color = Color(0.82, 0.16, 0.14, 0.96) if ("5折" in tag) else Color(0.86, 0.62, 0.10, 0.96)
	var pc: PanelContainer = PanelContainer.new()
	pc.name = "PromoBadge"
	pc.position = Vector2(4.0, 22.0)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb: StyleBoxFlat = PvzSeedPacketHelper.make_frame_style(bg, bg.lightened(0.35), 1, 5)
	sb.content_margin_left = 5; sb.content_margin_right = 5; sb.content_margin_top = 1; sb.content_margin_bottom = 1
	pc.add_theme_stylebox_override("panel", sb)
	pc.add_child(PvzSeedPacketHelper.make_ink_lbl(tag, FontStyles.sz(11, 12), Color(1.0, 0.99, 0.94), HORIZONTAL_ALIGNMENT_CENTER, false, true))
	card.add_child(pc)
