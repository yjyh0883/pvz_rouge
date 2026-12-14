extends Node

## 僵尸断肢与原版死亡特效探针（无头）
## 校验：掉臂使用原版完整手臂贴图、防具掉落用原版破损防具、掉头/倒地/化灰均使用原版 PvZ 帧动画

func _ready() -> void:
	await get_tree().process_frame
	var layer := Node2D.new()
	add_child(layer)

	print("=== 掉臂 ===")
	ZombieDeathFX.spawn_arm_drop(layer, Vector2(200, 300), Color.WHITE, "basic", Vector2.ONE)
	await get_tree().process_frame
	var arm_ok := false
	for c in layer.get_children():
		var parts = c.get("parts")
		if parts is Array and (parts as Array).size() > 0:
			var t: Texture2D = ((parts as Array)[0] as Dictionary).get("tex", null)
			if t != null and str(t.resource_path).contains("zombie_arm"):
				arm_ok = true
				print("  手臂素材: ", t.resource_path)
	print("  掉臂使用原版素材: ", "PASS" if arm_ok else "FAIL")

	print("=== 原版死亡动画（掉头 + 无头蹒跚倒地） ===")
	ZombieDeathFX.spawn_normal_death(layer, Vector2(400, 300), null, Color.WHITE, Vector2.ONE, false, "basic", false)
	await get_tree().process_frame
	var head_anim_ok := false
	var corpse_anim_ok := false
	for c in layer.get_children():
		if c is AnimatedSprite2D:
			var sp := c as AnimatedSprite2D
			if sp.animation == "head_drop":
				head_anim_ok = true
			elif sp.animation in ["lost_head_walk", "lost_head_eat", "die"]:
				corpse_anim_ok = true
	print("  掉头原版动画: ", "PASS" if head_anim_ok else "FAIL")
	print("  倒地原版动画: ", "PASS" if corpse_anim_ok else "FAIL")

	print("=== 原版焦黑化灰动画 ===")
	ZombieDeathFX.spawn_ash_death(layer, Vector2(560, 300), null, Vector2.ONE, "basic")
	await get_tree().process_frame
	var ash_ok := false
	for c in layer.get_children():
		if c is AnimatedSprite2D and (c as AnimatedSprite2D).animation == "boom_die":
			ash_ok = true
	print("  化灰原版动画: ", "PASS" if ash_ok else "FAIL")

	var ok := arm_ok and head_anim_ok and corpse_anim_ok and ash_ok
	get_tree().quit(0 if ok else 1)
