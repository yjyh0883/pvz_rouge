extends RefCounted
class_name BrainTraitUiCatalog

## 选大脑界面的高可读视觉元数据（独立于 BrainTraitCatalog，严守 <=300 行且零 Autoload 静态引用）

const SUB_COLOR := Color(0.91, 0.83, 0.64, 1.0)  # 统一暖沙黄 #E8D3A2

const META: Dictionary = {
	"ocd": {
		"role": "对称",
		"badge_bg": Color(0.18, 0.36, 0.42, 0.96),
		"badge_rim": Color(0.58, 0.90, 0.96, 1.0),
		"flavor": "镜像摆阵叠层，单边扣伤。",
		"pills": [
			{"t": "镜像 伤+8%/速+6%", "pos": true},
			{"t": "单边 伤-12%", "pos": false},
		],
		"mechanics": [
			{"lead": "镜像", "body": "上下行同格同株，每 [b]6s[/b] 叠秩序层（上限 8，每层 [b]伤+3%/速+2%[/b]）。"},
			{"lead": "破功", "body": "单边未配对或阵亡清层；无伤过波 [b]永久层+1[/b]，掉血 [b]-2[/b]。"},
		],
	},
	"minimalist": {
		"role": "精英",
		"badge_bg": Color(0.38, 0.28, 0.12, 0.96),
		"badge_rim": Color(0.98, 0.84, 0.38, 1.0),
		"flavor": "少株高配，上限 12 株。",
		"pills": [
			{"t": "伤+25%", "pos": true},
			{"t": "速+14%", "pos": true},
			{"t": "血+30%", "pos": true},
			{"t": "经验-10%", "pos": false},
			{"t": "上限12株", "pos": false},
		],
		"mechanics": [
			{"lead": "精兵", "body": "非载具植物 [b]≤8 株[/b] 时，全队 [b]暴击+12%[/b]。"},
			{"lead": "上限", "body": "最多存活 [b]12 株[/b]（不含载具），超限需先铲除。"},
		],
	},
	"monochrome": {
		"role": "同族",
		"badge_bg": Color(0.16, 0.34, 0.18, 0.96),
		"badge_rim": Color(0.60, 0.94, 0.52, 1.0),
		"flavor": "同族相邻共振，超 2 族扣伤。",
		"pills": [
			{"t": "可重选同卡", "pos": true},
			{"t": "超2族每族伤-12%", "pos": false},
		],
		"mechanics": [
			{"lead": "邻接", "body": "四向相邻同族触发共振（豌豆/蘑菇/投掷/坚壁/向阳各自加成）。"},
			{"lead": "纯净", "body": "超 [b]2 族[/b]（不含载具/爆破）时，每多 1 族全队 [b]伤-12%[/b]。"},
		],
	},
	"miser": {
		"role": "经济",
		"badge_bg": Color(0.42, 0.30, 0.08, 0.96),
		"badge_rim": Color(1.0, 0.86, 0.28, 1.0),
		"flavor": "囤阳增伤转金，种花肉痛。",
		"pills": [
			{"t": "结转125☀", "pos": true},
			{"t": "初阳-25", "pos": false},
			{"t": "商店+10%", "pos": false},
		],
		"mechanics": [
			{"lead": "囤阳", "body": "每 [b]100☀[/b] 全队 [b]伤+4.5%[/b]（上限 [b]+36%[/b]）；关末每 100☀ 转 [b]4G[/b]（上限 [b]20G[/b]）。"},
			{"lead": "肉痛", "body": "种植后全队萎靡 [b]1.2s[/b]（[b]速-20%[/b]）。"},
		],
	},
	"hyperactive": {
		"role": "连击",
		"badge_bg": Color(0.40, 0.22, 0.14, 0.96),
		"badge_rim": Color(0.96, 0.68, 0.42, 1.0),
		"flavor": "高频种铲叠层，停手走神。",
		"pills": [
			{"t": "冷却-25%", "pos": true},
			{"t": "铲返70%", "pos": true},
			{"t": "产阳-15%", "pos": false},
		],
		"mechanics": [
			{"lead": "连击", "body": "种/铲叠层（上限 8，每层 [b]伤+3%/速+4%[/b]）；每 [b]4 次[/b] 发追踪孢子。"},
			{"lead": "走神", "body": "连续 [b]6s[/b] 未操作，全队 [b]伤-18%/速-12%[/b]。"},
		],
	},
	"warlord": {
		"role": "汲阳",
		"badge_bg": Color(0.42, 0.16, 0.12, 0.96),
		"badge_rim": Color(1.0, 0.56, 0.36, 1.0),
		"flavor": "禁产阳植物，打怪汲阳爆球。",
		"pills": [
			{"t": "初阳+100", "pos": true},
			{"t": "伤+10%", "pos": true},
			{"t": "禁产阳", "pos": false},
			{"t": "无天阳", "pos": false},
		],
		"mechanics": [
			{"lead": "汲阳", "body": "命中汲取 [b]+2☀[/b]（[b]0.35s[/b] 冷却，限 [b]14☀/s[/b]），上限 [b]999☀[/b]。"},
			{"lead": "爆球", "body": "击杀掉落阳光球（[b]10 / 20 / 35☀[/b]）。"},
		],
	},
	"masochist": {
		"role": "防御",
		"badge_bg": Color(0.28, 0.28, 0.30, 0.96),
		"badge_rim": Color(0.84, 0.78, 0.68, 1.0),
		"flavor": "厚血反伤，承伤叠战意。",
		"pills": [
			{"t": "血+40%", "pos": true},
			{"t": "反伤1.2%", "pos": true},
			{"t": "速-12%", "pos": false},
		],
		"mechanics": [
			{"lead": "反甲", "body": "被啃时反弹最大生命 [b]1.2%[/b]（[b]10~140[/b]）。"},
			{"lead": "震击", "body": "承伤 [b]300[/b] 或防御阵亡叠战意（上限 6，每层 [b]伤+6%[/b]）；失血 [b]+2 层[/b] 并震退。"},
		],
	},
	"chaos_seed": {
		"role": "随机",
		"badge_bg": Color(0.32, 0.18, 0.40, 0.96),
		"badge_rim": Color(0.92, 0.62, 0.98, 1.0),
		"flavor": "按费开盒，产物全属性 +15%。",
		"pills": [
			{"t": "产物全属性+15%", "pos": true},
			{"t": "铲不退阳", "pos": false},
			{"t": "禁锁商店", "pos": false},
		],
		"mechanics": [
			{"lead": "开盒", "body": "单格植物按原卡阳光 [b][-25, +50]☀[/b] 随机变形（最低 25☀）。"},
			{"lead": "奇迹", "body": "[b]8%[/b] 放宽至 [b]+100☀[/b]；产物全属性 [b]+15%[/b]。"},
		],
	},
	"bipolar": {
		"role": "双态",
		"badge_bg": Color(0.20, 0.24, 0.42, 0.96),
		"badge_rim": Color(0.74, 0.84, 1.0, 1.0),
		"flavor": "寒冰减速减冷，烈焰融爆清场。",
		"pills": [
			{"t": "寒冰25%减速", "pos": true},
			{"t": "烈焰伤+35%/速+15%", "pos": true},
			{"t": "寒冰伤-15%", "pos": false},
			{"t": "烈焰产阳-30%", "pos": false},
		],
		"mechanics": [
			{"lead": "切换", "body": "按 [b][R][/b] 切换寒冰/烈焰（[b]3.5s[/b] 冷却）；寒冰态全卡冷却 [b]-20%[/b]。"},
			{"lead": "融爆", "body": "切入烈焰引爆减速僵尸，造成 [b]45[/b] 真实伤害。"},
		],
	},
	"tactician": {
		"role": "微操",
		"badge_bg": Color(0.18, 0.30, 0.24, 0.96),
		"badge_rim": Color(0.56, 0.94, 0.82, 1.0),
		"flavor": "手套移位超频，集火高额易伤。",
		"pills": [
			{"t": "手套5s/集火8s", "pos": true},
			{"t": "移位超频", "pos": true},
			{"t": "伤-8%", "pos": false},
		],
		"mechanics": [
			{"lead": "移位", "body": "手套移动震退周围僵尸，并赐 [b]5s[/b] 超频（[b]伤+25%/速+35%[/b]）。"},
			{"lead": "集火", "body": "锁定目标承伤 [b]+30%[/b]。"},
		],
	},
}


static func get_ui_meta(brain_id: String) -> Dictionary:
	return META.get(brain_id, {}) as Dictionary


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
