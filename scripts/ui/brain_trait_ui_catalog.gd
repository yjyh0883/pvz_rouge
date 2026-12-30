extends RefCounted
class_name BrainTraitUiCatalog

## 选大脑界面的高可读视觉元数据（独立于 BrainTraitCatalog，严守 <=300 行且零 Autoload 静态引用）

const SUB_COLOR := Color(0.91, 0.83, 0.64, 1.0)  # 统一暖沙黄 #E8D3A2

const META: Dictionary = {
	"ocd": {
		"role": "对称",
		"badge_bg": Color(0.18, 0.36, 0.42, 0.96),
		"badge_rim": Color(0.58, 0.90, 0.96, 1.0),
		"flavor": "对称种植更强，单边减伤。",
		"pills": [
			{"t": "对称 +8%伤/+6%速", "pos": true},
			{"t": "单边 -12%伤", "pos": false},
		],
		"mechanics": [
			{"lead": "对称", "body": "上下对称种同种植物，每 [b]6s[/b] 叠 1 层（最多 8 层，每层 [b]+3%伤/+2%速[/b]）；宽限随卡冷却延长。"},
			{"lead": "失衡", "body": "坚果类阵亡仅 [b]-2 层[/b] 且不断无伤；非坚果阵亡清层；掉血或推车 [b]-1 永久层[/b]。"},
		],
	},
	"minimalist": {
		"role": "精英",
		"badge_bg": Color(0.38, 0.28, 0.12, 0.96),
		"badge_rim": Color(0.98, 0.84, 0.38, 1.0),
		"flavor": "少种叠强化，暴击爆裂清群，最多 12 株。",
		"pills": [
			{"t": "初阳+50", "pos": true},
			{"t": "+25%伤/+15%速/+30%血", "pos": true},
			{"t": "自带叠种✦2", "pos": true},
			{"t": "暴击爆裂AOE", "pos": true},
			{"t": "最多12株", "pos": false},
		],
		"mechanics": [
			{"lead": "空位精锐", "body": "每空 [b]1 个[/b] 编队位（不含载具，最多算 6 空位），全队 [b]+2.5%暴击/+3%攻速[/b]（最高 [b]+15%暴/+18%速[/b]）。"},
			{"lead": "暴击爆裂", "body": "任意攻击暴击时在目标处炸开金环（[b]95px[/b] 最多 4 敌），造成 [b]45%[/b] 溅射伤害；同名植物可原地叠种强化（初始至 [b]✦2[/b]，不占上限）。"},
		],
	},
	"monochrome": {
		"role": "同族",
		"badge_bg": Color(0.16, 0.34, 0.18, 0.96),
		"badge_rim": Color(0.60, 0.94, 0.52, 1.0),
		"flavor": "同系相邻加成，系太多减伤。",
		"pills": [
			{"t": "可重复选卡", "pos": true},
			{"t": "超2系每系-12%伤", "pos": false},
		],
		"mechanics": [
			{"lead": "相邻加成", "body": "上下左右相邻的同系植物互相增强。"},
			{"lead": "专一", "body": "超过 [b]2 个[/b] 植物系（不含载具和爆破）时，每多 1 系全队 [b]-12%伤[/b]。"},
		],
	},
	"miser": {
		"role": "经济",
		"badge_bg": Color(0.42, 0.30, 0.08, 0.96),
		"badge_rim": Color(1.0, 0.86, 0.28, 1.0),
		"flavor": "存阳光加伤换钱，种花会短暂减速。",
		"pills": [
			{"t": "保留125阳", "pos": true},
			{"t": "波末3%息(限8G)", "pos": true},
			{"t": "商店贵5%", "pos": false},
		],
		"mechanics": [
			{"lead": "存阳光", "body": "每存 [b]75 阳光[/b] 全队 [b]+4.5%伤[/b]（最多 [b]+36%[/b]）；关末每 100 阳光换 [b]5G[/b]（最多 [b]25G[/b]）。"},
			{"lead": "舍不得", "body": "种植物后全队减速 [b]12%[/b]，持续 [b]0.8s[/b]；波末余金 [b]3%[/b] 利息（最多 [b]8G[/b]）。"},
		],
	},
	"hyperactive": {
		"role": "连击",
		"badge_bg": Color(0.40, 0.22, 0.14, 0.96),
		"badge_rim": Color(0.96, 0.68, 0.42, 1.0),
		"flavor": "常种常铲越打越快，停手会变弱。",
		"pills": [
			{"t": "冷却-25%", "pos": true},
			{"t": "开局阳光铲(返50%阳)", "pos": true},
			{"t": "产阳-10%", "pos": false},
		],
		"mechanics": [
			{"lead": "手速", "body": "每次种/铲叠 1 层（最多 8 层，每层 [b]+3%伤/+4%速[/b]）；每 [b]4 次[/b] 发追踪弹（随幕成长）。"},
			{"lead": "停手", "body": "停手 [b]6s[/b] 后每 2s 掉 1 层，[b]8s[/b] 走神（[b]-12%伤/-8%速[/b]）。"},
		],
	},
	"warlord": {
		"role": "汲阳",
		"badge_bg": Color(0.42, 0.16, 0.12, 0.96),
		"badge_rim": Color(1.0, 0.56, 0.36, 1.0),
		"flavor": "不能种产阳植物，靠打怪拿阳光。",
		"pills": [
			{"t": "初阳+100", "pos": true},
			{"t": "+10%伤", "pos": true},
			{"t": "禁产阳植物", "pos": false},
			{"t": "不掉天阳", "pos": false},
		],
		"mechanics": [
			{"lead": "打怪吸阳", "body": "命中得 [b]+2 阳光[/b]（每秒最多 [b]14 阳光[/b]），阳光上限 [b]999 阳光[/b]。"},
			{"lead": "击杀掉落", "body": "消灭僵尸掉阳光球（[b]10 / 20 / 35 阳光[/b]），速杀返还剩余汲阳额度的 [b]40%[/b]。"},
		],
	},
	"masochist": {
		"role": "防御",
		"badge_bg": Color(0.28, 0.28, 0.30, 0.96),
		"badge_rim": Color(0.84, 0.78, 0.68, 1.0),
		"flavor": "高血反伤，挨打越痛越猛。",
		"pills": [
			{"t": "+40%血", "pos": true},
			{"t": "反伤1.2%", "pos": true},
			{"t": "-8%速", "pos": false},
		],
		"mechanics": [
			{"lead": "反伤", "body": "被啃时反弹自身最大血量 [b]1.2%[/b] 的伤害（[b]10~140[/b]）。"},
			{"lead": "越挨越猛", "body": "承伤 [b]300[/b] 或肉盾阵亡叠 1 层（最多 6 层，每层 [b]+6%伤[/b]）；掉命/主动扣血/血祭可充入[b]血怒过载[/b]（上限+4层，每层+6%伤/+3%速）。"},
		],
	},
	"chaos_seed": {
		"role": "随机",
		"badge_bg": Color(0.32, 0.18, 0.40, 0.96),
		"badge_rim": Color(0.92, 0.62, 0.98, 1.0),
		"flavor": "种下随机变身，变出的植物更强。",
		"pills": [
			{"t": "变身全属性+15%", "pos": true},
			{"t": "赌定离手", "pos": false},
			{"t": "不能锁商店", "pos": false},
		],
		"mechanics": [
			{"lead": "盲盒", "body": "单格植物按原价 [b][-25, +50] 阳光[/b] 随机变身；产阳 [b]45%[/b] 保底且非爆破防空爆。"},
			{"lead": "好运", "body": "[b]8%[/b] 概率多变出贵 [b]100 阳光[/b] 的植物；变身产物全属性 [b]+15%[/b]。"},
		],
	},
	"bipolar": {
		"role": "双态",
		"badge_bg": Color(0.20, 0.24, 0.42, 0.96),
		"badge_rim": Color(0.74, 0.84, 1.0, 1.0),
		"flavor": "按 R 切换冰/火，冰减速、火爆发。",
		"pills": [
			{"t": "冰：25%减速", "pos": true},
			{"t": "火：+35%伤/+15%速", "pos": true},
			{"t": "冰：-15%伤", "pos": false},
			{"t": "火：产阳-30%", "pos": false},
		],
		"mechanics": [
			{"lead": "切换", "body": "按 [b]R[/b] 切冰/火（冷却 [b]3.5s[/b]）；冰状态全卡冷却 [b]-20%[/b]。"},
			{"lead": "引爆", "body": "切回火状态时，引爆所有减速僵尸，造成 [b]45[/b] 点伤害。"},
		],
	},
	"tactician": {
		"role": "微操",
		"badge_bg": Color(0.18, 0.30, 0.24, 0.96),
		"badge_rim": Color(0.56, 0.94, 0.82, 1.0),
		"flavor": "双株互换十字超频，集火破甲斩杀，缓时全速压制。",
		"pills": [
			{"t": "移位5s/集火8s", "pos": true},
			{"t": "双株互换+超频", "pos": true},
			{"t": "破甲35%/斩杀", "pos": true},
			{"t": "-12%生命", "pos": false},
		],
		"mechanics": [
			{"lead": "调度", "body": "手套可互换双株并触发 [b]5s[/b] 十字超频（中心 [b]+25%伤/+35%速[/b]，邻格 [b]+12%伤/+18%速[/b]）；集火 [b]+30%伤[/b] 且破甲 [b]+35%[/b]、破甲残血斩杀爆破。"},
			{"lead": "时域", "body": "缓时我方保持 [b]90%[/b] 速；攒满 [b]5 格[/b] 指挥连携开启缓时释放「完美指挥」并刷新手套。"},
		],
	},
}


static func get_ui_meta(brain_id: String) -> Dictionary:
	var base: Dictionary = META.get(brain_id, {}) as Dictionary
	if brain_id == "bipolar" and not base.is_empty():
		var out: Dictionary = base.duplicate(true)
		var show_keys: bool = PlatformProfile.should_show_hotkeys()
		out["flavor"] = "按 R 切换冰/火，冰减速、火爆发。" if show_keys else "点击切态钮切冰/火，冰减速、火爆发。"
		var mechs: Array = out.get("mechanics", []) as Array
		if not mechs.is_empty() and mechs[0] is Dictionary:
			(mechs[0] as Dictionary)["body"] = ("按 [b]R[/b] 切冰/火（冷却 [b]3.5s[/b]）；冰状态全卡冷却 [b]-20%[/b]。" if show_keys else "点击切态钮切冰/火（冷却 [b]3.5s[/b]）；冰状态全卡冷却 [b]-20%[/b]。")
		return out
	return base


static func get_icon_path(brain_id: String) -> String:
	return "res://assets/ui/brains/brain_%s.png" % brain_id


static func has_custom_icon(brain_id: String) -> bool:
	return ResourceLoader.exists(get_icon_path(brain_id))


static func get_highest_cleared_diff(brain_id: String) -> String:
	for did in ["nightmare", "hard", "normal", "casual"]:
		if SaveService.is_brain_cleared(brain_id, did):
			return did
	if SaveService.is_hero_cleared(brain_id):
		return "normal"
	return ""


static func get_diff_medal_color(diff_id: String) -> Color:
	match diff_id:
		"nightmare": return Color(0.85, 0.26, 0.26, 1.0)
		"hard": return Color(1.0, 0.72, 0.20, 1.0)
		"normal": return Color(0.50, 0.70, 0.84, 1.0)
		"casual": return Color(0.32, 0.77, 0.41, 1.0)
	return Color(0.85, 0.80, 0.65, 0.55)
