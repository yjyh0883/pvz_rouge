extends RefCounted
class_name SaveLifecycleHelper

## 安卓/桌面切后台与退出时的统一自动落盘协调器（零 Autoload 静态引用）


static func on_app_background(tree: SceneTree, context: String = "", shop_offers: Array = []) -> void:
	UnlockService.flush()
	if tree == null or tree.root == null:
		return
	var rd := tree.root.get_node_or_null("RunData")
	match context:
		"map":
			if rd != null and rd.get("current_map") is Dictionary and not (rd.get("current_map") as Dictionary).is_empty():
				RunSaveService.save_run(rd, "res://scenes/level_select.tscn")
		"shop":
			if rd != null:
				if rd.get("current_map") is Dictionary and not (rd.get("current_map") as Dictionary).is_empty():
					RunSaveService.save_run(rd, "res://scenes/ui/shop_ui.tscn", shop_offers)
				else:
					TravelBattleBridge.handle_shop_autosave(rd, shop_offers)
		"travel":
			if rd != null:
				TravelSaveService.save_travel(rd)
		"izombie":
			IZombieSaveService.save_checkpoint()
		_:
			pass
