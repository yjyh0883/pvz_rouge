extends RefCounted
class_name BrainTraitUiCatalog



const SUB_COLOR: = Color(0.91, 0.83, 0.64, 1.0)

const META: Dictionary = {
	"ocd": {
		"role": "对称", 
		"badge_bg": Color(0.18, 0.36, 0.42, 0.96), 
		"badge_rim": Color(0.58, 0.9, 0.96, 1.0), 
		"flavor": "左右差一格都不行——摆出完美镜像，全队就越打越顺手。", 
		"pills": [
			{"t": "镜像伤 +8% / 速 +6%", "pos": true}, 
			{"t": "单边伤害 -12%", "pos": false}, 
		], 
		"mechanics": [
			{"lead": "镜像共振", "body": "第 0/1 行与第 4/3 行对应格种下同株植物，双方获得 [b]伤+8%、速+6%[/b]；保持对称每 [b]6s[/b] 叠 1 层秩序（上限 8 层，每层伤+3%/速+2%）。"}, 
			{"lead": "破功惩罚", "body": "单边放置超宽限期未配对或阵亡会清零层数并焦躁（速-10%，3s）；无伤无阵亡过波 [b]永久层+1[/b]，掉血或启车扣 [b]2 层[/b]。"}, 
		], 
	}, 
	"minimalist": {
		"role": "精英", 
		"badge_bg": Color(0.38, 0.28, 0.12, 0.96), 
		"badge_rim": Color(0.98, 0.84, 0.38, 1.0), 
		"flavor": "地盘不在多，够强就行——十二株精兵照样守住后院。", 
		"pills": [
			{"t": "伤害 +25%", "pos": true}, 
			{"t": "攻速 +14%", "pos": true}, 
			{"t": "生命 +30%", "pos": true}, 
			{"t": "经验 -10%", "pos": false}, 
			{"t": "上限 12 株", "pos": false}, 
		], 
		"mechanics": [
			{"lead": "精兵法则", "body": "全场非载具植物 [b]≤8 株[/b] 时，全队额外获得 [b]暴击率 +12%[/b]。"}, 
			{"lead": "数量上限", "body": "场上最多同时存活 [b]12 株[/b] 植物（不含睡莲、花盆等载具），超限需先铲除旧株。"}, 
		], 
	}, 
	"monochrome": {
		"role": "同族", 
		"badge_bg": Color(0.16, 0.34, 0.18, 0.96), 
		"badge_rim": Color(0.6, 0.94, 0.52, 1.0), 
		"flavor": "一家人就是要整整齐齐——同族贴得越紧，共振越凶猛。", 
		"pills": [
			{"t": "开局可重选同卡", "pos": true}, 
			{"t": "超 2 族每族伤 -12%", "pos": false}, 
		], 
		"mechanics": [
			{"lead": "同族邻接", "body": "四方向每相邻 1 株同族即共振（豌豆 [b]伤+6%/速+5%[/b]、蘑菇 [b]伤+5%/血+10%[/b]、投掷 [b]伤+8%/速+4%[/b]、坚壁 [b]血+12%[/b]、向阳 [b]伤+5%/阳+8%[/b]）。"}, 
			{"lead": "家族纯净", "body": "场上超过 [b]2 个[/b] 家族（不含载具与爆破家族）时，每多出 1 族全队 [b]伤害 -12%[/b]。"}, 
		], 
	}, 
	"miser": {
		"role": "经济", 
		"badge_bg": Color(0.42, 0.3, 0.08, 0.96), 
		"badge_rim": Color(1.0, 0.86, 0.28, 1.0), 
		"flavor": "阳光存着就是战斗力——花钱一时痛，捂紧钱包才踏实。", 
		"pills": [
			{"t": "结转上限 125☀", "pos": true}, 
			{"t": "初阳 -25", "pos": false}, 
			{"t": "商店价 +10%", "pos": false}, 
		], 
		"mechanics": [
			{"lead": "囤阳增伤", "body": "每持有 [b]100☀[/b] 全队 [b]伤+4.5%[/b]（上限 8 层 / [b]+36%[/b]，与阳能增伤合计封顶 [b]1.9×[/b]）。"}, 
			{"lead": "复利与肉痛", "body": "关末余阳每 100☀ 转 [b]4G[/b]（上限 [b]20G[/b]）；但每次花阳光种植后，全队萎靡 [b]1.2s[/b]（攻速 -20%）。"}, 
		], 
	}, 
	"hyperactive": {
		"role": "连击", 
		"badge_bg": Color(0.4, 0.22, 0.14, 0.96), 
		"badge_rim": Color(0.96, 0.68, 0.42, 1.0), 
		"flavor": "手停下来就浑身难受——边种边铲，孢子也能砸翻僵尸。", 
		"pills": [
			{"t": "冷却 -25%", "pos": true}, 
			{"t": "铲除返阳 70%", "pos": true}, 
			{"t": "产阳效率 -15%", "pos": false}, 
		], 
		"mechanics": [
			{"lead": "连击狂热", "body": "每次种或铲叠 1 层多动（上限 8 层，每层 [b]伤+3%/速+4%[/b]）；每 [b]4 次[/b] 操作额外发射 1 枚追踪孢子。"}, 
			{"lead": "走神惩罚", "body": "连续 [b]6s[/b] 未进行种植、铲除或战术操作会走神，全队 [b]伤-18% / 速-12%[/b]。"}, 
		], 
	}, 
	"warlord": {
		"role": "汲阳", 
		"badge_bg": Color(0.42, 0.16, 0.12, 0.96), 
		"badge_rim": Color(1.0, 0.56, 0.36, 1.0), 
		"flavor": "不种花，只打仗——僵尸身上掉出来的阳光才是最香的。", 
		"pills": [
			{"t": "开局阳光 +100", "pos": true}, 
			{"t": "全队伤害 +10%", "pos": true}, 
			{"t": "禁产阳植物", "pos": false}, 
			{"t": "无天降阳光", "pos": false}, 
		], 
		"mechanics": [
			{"lead": "攻击汲阳", "body": "攻击命中僵尸汲取 [b]+2☀[/b]（单僵 [b]0.35s[/b] 冷却，全局上限 [b]14☀/s[/b]），战利阳光上限 [b]999☀[/b]。"}, 
			{"lead": "击杀爆球", "body": "击杀僵尸额外掉落实体阳光球（按威胁值 [b]10 / 20 / 35☀[/b]）。"}, 
		], 
	}, 
	"masochist": {
		"role": "防御", 
		"badge_bg": Color(0.28, 0.28, 0.3, 0.96), 
		"badge_rim": Color(0.84, 0.78, 0.68, 1.0), 
		"flavor": "挨最狠的啃，扎最疼的刺——前排越挨打，全队越凶悍。", 
		"pills": [
			{"t": "植物生命 +30%", "pos": true}, 
			{"t": "直射/爆炸伤 -10%", "pos": false}, 
			{"t": "控制时长 -10%", "pos": false}, 
		], 
		"mechanics": [
			{"lead": "荆棘反甲", "body": "植物被啃食时，向攻击者及周围 [b]72px[/b] 僵尸反弹自身最大生命 [b]5%[/b] 伤害。"}, 
			{"lead": "痛觉战意", "body": "每承伤 [b]250[/b] 点叠 1 层（防御植物阵亡直接 [b]+2 层[/b]，上限 8 层），每层 [b]伤+4%[/b] 并减全卡冷 [b]0.8s[/b]；失血击退且永久 [b]伤+8%/血+10%[/b]（限 3 次）。"}, 
		], 
	}, 
	"chaos_seed": {
		"role": "随机", 
		"badge_bg": Color(0.32, 0.18, 0.4, 0.96), 
		"badge_rim": Color(0.92, 0.62, 0.98, 1.0), 
		"flavor": "塞进一颗种子，开出惊喜——原卡阳光越高，越容易开出强力植物！", 
		"pills": [
			{"t": "盲盒产物全属性 +15%", "pos": true}, 
			{"t": "盲盒铲除不退阳", "pos": false}, 
			{"t": "商店禁用锁定", "pos": false}, 
		], 
		"mechanics": [
			{"lead": "按费开盒", "body": "种下单格植物 [b]100%[/b] 变形为随机植物；以原卡阳光（最低 [b]25☀[/b]）为基准抽取 [b][基准-25, 基准+50]☀[/b]，投入越高越易开出强力高费植物。"}, 
			{"lead": "奇迹与增幅", "body": "[b]8%[/b] 概率触发奇迹放宽至 [b]基准+100☀[/b]（含传奇强卡）；所有产物 [b]伤/速/血 +15%[/b]，同职能权重 [b]×1.6[/b]（排除载具与模仿者）。"}, 
		], 
	}, 
	"bipolar": {
		"role": "双态", 
		"badge_bg": Color(0.2, 0.24, 0.42, 0.96), 
		"badge_rim": Color(0.74, 0.84, 1.0, 1.0), 
		"flavor": "蓝态闷头攒粮，红态掀桌猛攻——踩准节奏就是一台永动机。", 
		"pills": [
			{"t": "蓝态产阳 +35% / 冷 -20%", "pos": true}, 
			{"t": "红态伤 +32% / 速 +15%", "pos": true}, 
			{"t": "蓝态伤 -20%", "pos": false}, 
			{"t": "红态停产阳", "pos": false}, 
		], 
		"mechanics": [
			{"lead": "双态切换", "body": "战斗中按 [b][R][/b] 或触控按钮切换蓝/红态（[b]4s[/b] 冷却）；蓝态停留满 [b]4s[/b] 后切红态额外迸发 [b]+25☀[/b]。"}, 
			{"lead": "红态代价", "body": "红态爆发期间暂停产阳，且僵尸获得 [b]移速 +15%[/b]、[b]啃咬伤 +25%[/b]。"}, 
		], 
	}, 
	"tactician": {
		"role": "微操", 
		"badge_bg": Color(0.18, 0.3, 0.24, 0.96), 
		"badge_rim": Color(0.56, 0.94, 0.82, 1.0), 
		"flavor": "炮台长了脚，僵尸就找不到北——勤挪位才能打出王牌火力。", 
		"pills": [
			{"t": "手套冷 6s / 集火冷 8.4s", "pos": true}, 
			{"t": "集火增伤 +28%", "pos": true}, 
			{"t": "静止超35s伤 -12%", "pos": false}, 
		], 
		"mechanics": [
			{"lead": "移位超频", "body": "用手套移动植物会击退周围 [b]95px[/b] 僵尸，并赐予 [b]3.5s[/b] 超频（[b]伤+15% / 速+35%[/b]）。"}, 
			{"lead": "强效集火", "body": "释放集火为全队刷新 [b]15s[/b] 活跃计时，避免攻击/陷阱植物静止超 [b]35s[/b] 触发怠工减伤。"}, 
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
		"nightmare": return Color(1.0, 0.38, 0.34, 1.0)
		"hard": return Color(1.0, 0.72, 0.24, 1.0)
		"normal": return Color(0.96, 0.88, 0.42, 1.0)
		"casual": return Color(0.48, 0.92, 0.56, 1.0)
	return Color(0.85, 0.8, 0.65, 0.55)
