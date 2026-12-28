extends RefCounted
class_name LegacyRunNotice

static func show_if_legacy(menu: Node, on_start: Callable) -> bool:
	var status := RunSaveService.get_legacy_status()
	if not bool(status.get("legacy", false)): return false
	if menu.get_node_or_null("RetiredRunDialog") != null: return true
	var backed := bool(status.get("backed_up", false))
	var options: Array[Dictionary] = [{"id": "keep", "label": "保留旧档", "sub": "旧存档已备份保护，请开启新局。" if backed else "备份失败，旧档已保留；请检查存储空间后重试。"}]
	if backed: options.append({"id": "start", "label": "清理进行中旧档并开启新局", "sub": "保留已备份的旧存档"})
	Pvz1ChoiceModal.open(menu, "彩蛋种子模式已停止支持", options, func(id: Variant) -> void:
		if str(id) == "start" and RunSaveService.discard_legacy_run(): on_start.call()
	, "RetiredRunDialog")
	return true
