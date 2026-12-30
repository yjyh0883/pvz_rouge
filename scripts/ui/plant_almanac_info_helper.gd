extends RefCounted
class_name PlantAlmanacInfoHelper

## 植物图鉴信息整理器（零 Autoload 静态引用、零 Emoji、1阶真实面板 + 生态筹码 + 不重复 4 阶分支 + 精选双核）

const ICON_SUN := "res://assets/ui/icon_sun_mini.png"
const ICON_HEART := "res://assets/ui/icon_heart.png"
const ICON_CLOCK := "res://assets/ui/icon_bullet_time.png"
const ICON_ATK := "res://assets/ui/icon_focus_fire.svg"
const ICON_UTIL := "res://assets/ui/icon_upgrade.png"


static func format_core_perf(pd: PlantData) -> String:
	if pd == null:
		return "常规"
	match pd.plant_id:
		"imitater": return "复制目标植物"
		"lily_pad": return "水陆承载·60水膜盾"
		"flower_pot": return "耐候托举·伤+6%/+15%"
		"pumpkin": return "外层护壳·不占主格"
		"wallnut", "tall_nut", "giant_wallnut": return "高血前排阻挡"
		"garlic": return "啃咬改道"
		"plantern": return "2.5格破雾·3×3产阳+"
		"blover": return "吹雾击退·6s顺风"
		"umbrella_leaf": return "3×3挡雹与投石"
		"magnet_shroom": return "吸金属甲/引雷"
		"gold_magnet": return "自动吸金银币"
		"coffee_bean": return "唤醒沉睡菌菇"
		"grave_buster": return "吞噬墓碑"
		"torchwood": return "豌豆化火·3×3供暖"
	if pd.sun_production > 0:
		var iv := pd.sun_production_interval if pd.sun_production_interval > 0.0 else 24.0
		if pd.plant_id == "sun_shroom" and pd.grown_sun_production > 0:
			return "产阳 %d→%d / %.0fs" % [pd.sun_production, pd.grown_sun_production, iv]
		return "产阳 %d / %.0fs" % [pd.sun_production, iv]
	if pd.explosion_damage > 0.0:
		return "爆伤 %d" % int(round(pd.explosion_damage))
	if pd.attack_damage > 0.0:
		var cd := pd.attack_cooldown if pd.attack_cooldown > 0.0 else 1.5
		if pd.shots_per_burst > 1:
			return "%d×%d / %.2fs" % [int(round(pd.attack_damage)), pd.shots_per_burst, cd]
		if pd.multi_lane:
			return "3路 %d / %.2fs" % [int(round(pd.attack_damage)), cd]
		if pd.slow_effect > 0.0:
			return "%d伤+减速 / %.2fs" % [int(round(pd.attack_damage)), cd]
		return "%d伤 / %.2fs" % [int(round(pd.attack_damage)), cd]
	return "辅助/承载"


static func build_metrics(pd: PlantData, locked: bool) -> Array[Dictionary]:
	if locked or pd == null:
		return [
			{"icon": ICON_SUN, "label": "基础阳光 / 军费", "value": "???", "color": AlmanacBookHelper.INK_PAPER_MUTED},
			{"icon": ICON_HEART, "label": "1阶基础生命", "value": "???", "color": AlmanacBookHelper.INK_PAPER_MUTED},
			{"icon": ICON_CLOCK, "label": "种植冷却", "value": "???", "color": AlmanacBookHelper.INK_PAPER_MUTED},
			{"icon": ICON_ATK, "label": "核心效能（1阶）", "value": "???", "color": AlmanacBookHelper.INK_PAPER_MUTED},
		]
	var perf_ico := ICON_SUN if pd.sun_production > 0 else (ICON_ATK if (pd.attack_damage > 0.0 or pd.explosion_damage > 0.0) else ICON_UTIL)
	return [
		{"icon": ICON_SUN, "label": "基础阳光 / 军费", "value": "%d 阳光 · %dG" % [pd.sun_cost, StarterShopService.get_plant_starter_price(pd)], "color": Color(0.54, 0.24, 0.0)},
		{"icon": ICON_HEART, "label": "1阶基础生命", "value": "%d 生命" % int(round(pd.max_health)), "color": Color(0.06, 0.36, 0.09)},
		{"icon": ICON_CLOCK, "label": "种植冷却", "value": "%.1f 秒" % pd.cooldown_time, "color": AlmanacBookHelper.INK_PAPER},
		{"icon": perf_ico, "label": "核心效能（1阶）", "value": format_core_perf(pd), "color": Color(0.58, 0.09, 0.07)},
	]


static func get_eco_profile(pd: PlantData) -> Dictionary:
	var chips: Array[Dictionary] = []
	var pid := pd.plant_id if pd != null else ""
	var summary := ""
	match pid:
		"lily_pad":
			chips = [{"text": "水陆两栖", "kind": "pro"}, {"text": "免沤根+8%速", "kind": "pro"}, {"text": "60水膜盾", "kind": "util"}]
			summary = "水路免沤根并提速；陆地提供水膜护盾防烧根，支持套底。"
		"flower_pot":
			chips = [{"text": "耐候高台", "kind": "pro"}, {"text": "屋顶伤+15%", "kind": "pro"}, {"text": "隔绝冷热", "kind": "util"}]
			summary = "全图上方伤害+6%（屋顶+15%），隔绝烧根、冰减速与浅水。"
		"sea_shroom":
			chips = [{"text": "水面/积水", "kind": "util"}, {"text": "黑夜/积水+", "kind": "pro"}, {"text": "干涸枯萎", "kind": "con"}]
			summary = "可种在水面或积水格，享黑夜与积水双加成；干涸15s枯萎。"
		"cattail":
			chips = [{"text": "水路加速", "kind": "pro"}, {"text": "防空追踪", "kind": "util"}, {"text": "无视迷雾", "kind": "util"}]
			summary = "可直接入水并享加速；全图追踪防空，无视迷雾与逆风。"
		"plantern":
			chips = [{"text": "2.5格破雾", "kind": "pro"}, {"text": "3×3产阳+", "kind": "pro"}, {"text": "陆生常规", "kind": "util"}]
			summary = "驱暗破雾并令3×3内产阳+25%；深水与酷暑需睡莲/保护伞。"
		"umbrella_leaf":
			chips = [{"text": "3×3挡雹", "kind": "pro"}, {"text": "遮阴-8°C", "kind": "util"}, {"text": "积水-80%", "kind": "pro"}]
			summary = "保护周围3×3挡雹挡投石、遮阴减热并减少积水损伤。"
		"blover":
			chips = [{"text": "全屏吹雾", "kind": "pro"}, {"text": "6s顺风", "kind": "pro"}]
			summary = "吹散迷雾、击退飞敌并开启6秒顺风（弹速+25%/蒸发×3）。"
		"torchwood":
			chips = [{"text": "3×3供暖", "kind": "pro"}, {"text": "火甲+15%", "kind": "util"}, {"text": "深水减弱", "kind": "con"}]
			summary = "3×3供暖抗寒，普通豌豆化火球；深水/降雨减弱火力。"
		"snow_pea", "winter_melon":
			chips = [{"text": "降雪增伤", "kind": "pro"}, {"text": "减速脆化", "kind": "util"}, {"text": "邻格降温", "kind": "util"}]
			summary = "寒区增伤且减速触发脆化(+10%全伤)；非酷暑邻格攻速微增。"
		_:
			if "mushroom" in pd.tags:
				chips = [{"text": "黑夜增强", "kind": "pro"}, {"text": "无视浓雾", "kind": "util"}, {"text": "酷暑烧根", "kind": "con"}]
				summary = "黑夜与阴雨浓雾下增强且免雾遮挡；酷暑降速易烧根。"
			elif pid in ["potato_mine", "spikeweed", "spikerock"]:
				chips = [{"text": "耐寒免雹", "kind": "pro"}, {"text": "深水失效", "kind": "con"}]
				summary = "地下耐候，免疫冰雹与部分寒风；深水淹没时失效。"
			elif pd.sun_production > 0:
				chips = [{"text": "晴天提速", "kind": "pro"}, {"text": "阴雨降产", "kind": "con"}, {"text": "极寒降产", "kind": "con"}]
				summary = "喜阳植物：晴天/酷暑加快产阳；阴雨、黑夜与深水降产。"
			elif "defender" in pd.tags or pid == "pumpkin":
				chips = [{"text": "耐寒抗冻", "kind": "pro"}, {"text": "高温烧根", "kind": "con"}, {"text": "深水沤根", "kind": "con"}]
				summary = "前排耐候抗冷；高温烧根与深水沤根可用花盆/睡莲缓解。"
			else:
				chips = [{"text": "常规陆生", "kind": "util"}, {"text": "深水沤根", "kind": "con"}, {"text": "极寒减速", "kind": "con"}, {"text": "酷暑烧根", "kind": "con"}]
				summary = "护根对策：深水用睡莲、极寒用火炬、酷暑用花盆/保护伞。"
	return {"chips": chips, "summary": summary}


static func build_base_tab_bbcode(pd: PlantData, state: String) -> String:
	if pd == null:
		return ""
	if state == "locked":
		var prog := UnlockService.get_rule_progress("plant", pd.plant_id)
		return "[color=#8A140C]条件：%s[/color]\n进度：%d / %d" % [str(prog["desc"]), int(prog["cur"]), int(prog["target"])]
	var eco := get_eco_profile(pd)
	var out := "[color=#6B3000]【基础能力】[/color] %s\n[color=#0C4866]【生态与对策】[/color] %s" % [pd.description, str(eco["summary"])]
	if state == "discovered":
		var flavor := AlmanacFlavorCatalog.get_plant_flavor(pd.plant_id)
		if flavor != "":
			out += "\n\n[color=#6E4B28]“%s”[/color]" % flavor
	return out


static func build_growth_tab_bbcode(pd: PlantData, state: String, tree: SceneTree) -> String:
	if pd == null:
		return ""
	if state == "locked":
		var prog := UnlockService.get_rule_progress("plant", pd.plant_id)
		return "[color=#8A140C]条件：%s[/color]\n进度：%d / %d" % [str(prog["desc"]), int(prog["cur"]), int(prog["target"])]
	var pid := pd.plant_id
	var parts: Array[String] = []
	var t2 := PlantGrowthService.get_tier_trait(pid, 2)
	var t3 := PlantGrowthService.get_tier_trait(pid, 3)
	var t4 := PlantGrowthService.get_tier_trait(pid, 4)
	if not t2.is_empty():
		parts.append("[color=#0F4478]【2阶特性 · %s】[/color]\n%s" % [str(t2["title"]), str(t2["desc"])])
	if not t3.is_empty():
		parts.append("[color=#56167E]【3阶特性 · %s】[/color]\n%s" % [str(t3["title"]), str(t3["desc"])])
	if Tier4BranchService.has_branches(pid):
		var ba := Tier4BranchService.get_branch_info(pid, "a")
		var bb := Tier4BranchService.get_branch_info(pid, "b")
		parts.append("[color=#7A3B00]【4阶 · 二选一改造】[/color]\nA（默认）%s：%s\nB（改造）%s：%s" % [str(ba["title"]), str(ba["desc"]), str(bb["title"]), str(bb["desc"])])
	elif not t4.is_empty():
		parts.append("[color=#7A3B00]【4阶特性 · %s】[/color]\n%s" % [str(t4["title"]), str(t4["desc"])])

	var chain := _get_upgrade_chain_text(pd, tree)
	if chain != "":
		parts.append("[color=#4A2D70]【紫卡进化】[/color]\n%s" % chain)

	var archs := _get_matching_archetypes(pid)
	var syn_lines: Array[String] = ["家族：%s" % PlantFamilyService.get_family_name(PlantFamilyService.get_family_id(pd))]
	if not archs.is_empty():
		var anames: Array[String] = []
		for aid: String in archs:
			anames.append(str((BuildArchetypeService.ARCHETYPES[aid] as Dictionary).get("name", aid)))
		syn_lines.append("契合流派：%s" % "、".join(anames))
	var duos := _get_curated_duos(pd, archs)
	for dline: String in duos:
		syn_lines.append(dline)
	parts.append("[color=#1B5E20]【家族与构筑】[/color]\n%s" % "\n".join(syn_lines))
	return "\n\n".join(parts)


static func _get_upgrade_chain_text(pd: PlantData, tree: SceneTree) -> String:
	var dr := tree.root.get_node_or_null("DataRegistry") if (tree != null and tree.root != null) else null
	if dr == null:
		return ""
	var items: Array[String] = []
	if pd.upgrade_from != "":
		var src := dr.call("get_plant", pd.upgrade_from) as PlantData
		items.append("由「%s」进化" % (src.plant_name if src != null else pd.upgrade_from))
	for other_v: Variant in (dr.call("get_all_plant_ids") as Array):
		var opd := dr.call("get_plant", str(other_v)) as PlantData
		if opd != null and opd.upgrade_from == pd.plant_id:
			items.append("可进化为「%s」" % opd.plant_name)
	return " · ".join(items)


static func _get_matching_archetypes(pid: String) -> Array[String]:
	var out: Array[String] = []
	for aid_v: Variant in BuildArchetypeService.ARCHETYPES:
		var aid := str(aid_v)
		var cores: Array = (BuildArchetypeService.ARCHETYPES[aid] as Dictionary).get("core_plants", []) as Array
		if pid in cores:
			out.append(aid)
	return out


static func _get_curated_duos(pd: PlantData, archs: Array[String]) -> Array[String]:
	var pid := pd.plant_id
	var directs: Array[String] = []
	var refs: Array[String] = []
	for d: Dictionary in DuoSynergyService.get_all_duos():
		var did := str(d["id"])
		var title := str(d["title"])
		var pair: Array = d.get("pair", []) as Array
		var is_direct := false
		match did:
			"duo_garlic_vortex": is_direct = (pid == "garlic")
			"duo_prism_refract": is_direct = ("frost" in pd.tags) or (pd.plant_type == "attacker")
			"duo_thermal_shock": is_direct = ("frost" in pd.tags) or ("bomber" in pd.tags)
			"duo_solar_aegis": is_direct = ("producer" in pd.tags) or ("defender" in pd.tags)
			"duo_blazing_spores": is_direct = ("mushroom" in pd.tags) or ("bomber" in pd.tags)
			"duo_thorn_corridor": is_direct = (pid in ["wallnut", "tall_nut", "giant_wallnut", "pumpkin", "garlic"])
			"duo_tempest_arc": is_direct = ("frost" in pd.tags) or ("support" in pd.tags)
			"duo_solar_volley": is_direct = ("producer" in pd.tags) or (pd.plant_type == "attacker")
			"duo_ember_barrage": is_direct = ("bomber" in pd.tags) or (pd.plant_type == "attacker")
			"duo_solar_mycelium": is_direct = ("producer" in pd.tags) or ("mushroom" in pd.tags)
		if is_direct:
			directs.append("直接联动：%s（%s）" % [title, str(d.get("arch_name", ""))])
		else:
			for aid: String in archs:
				if aid in pair:
					refs.append("流派参考：%s（%s）" % [title, str(d.get("arch_name", ""))])
					break
	var out: Array[String] = []
	for s: String in directs:
		if out.size() < 2: out.append(s)
	for s: String in refs:
		if out.size() < 3: out.append(s)
	return out
