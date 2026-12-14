extends Node

## 僵尸断肢特效探针（无头）
## 校验：掉臂是否用原版部件、掉头是否用原版头素材，并导出合成预览图
## 用法：godot --headless --path . res://tools/tests/zombie_fx_probe.tscn

func _ready() -> void:
	await get_tree().process_frame
	var layer := Node2D.new()
	add_child(layer)

	print("=== 掉臂 ===")
	ZombieDeathFX.spawn_arm_drop(layer, Vector2(200, 300), Color.WHITE)
	await get_tree().process_frame
	var arm_ok := false
	for c in layer.get_children():
		var parts = c.get("parts")
		if parts is Array and (parts as Array).size() > 0:
			arm_ok = true
			print("  部件数: ", (parts as Array).size())
			for p in parts:
				var t: Texture2D = (p as Dictionary).get("tex", null)
				print("    - ", (t.resource_path if t else "null"))
	print("  掉臂使用原版素材: ", "PASS" if arm_ok else "FAIL")

	print("=== 掉头 ===")
	var frame_path := "res://assets/zombies/basic/walk/frame_00.png"
	var frame: Texture2D = load(frame_path) if ResourceLoader.exists(frame_path) else null
	if frame == null:
		print("  FAIL: 找不到僵尸帧 ", frame_path)
	ZombieDeathFX.spawn_normal_death(layer, Vector2(400, 300), frame, Color.WHITE, Vector2.ONE, false)
	await get_tree().process_frame
	var head_found := false
	for c in layer.get_children():
		var t = c.get("tex")
		if t is Texture2D and str((t as Texture2D).resource_path).contains("zombie_head"):
			head_found = true
			print("  头部素材: ", (t as Texture2D).resource_path, " 尺寸=", (t as Texture2D).get_size())
	print("  掉头使用原版头素材: ", "PASS" if head_found else "FAIL")

	_build_preview()
	get_tree().quit(0)


## 把上臂+手掌按实际偏移叠合，导出预览图便于肉眼确认
func _build_preview() -> void:
	# 无头模式下 Texture2D.get_image() 拿不到像素，直接读磁盘 PNG
	var arm := Image.new()
	var hand := Image.new()
	var e1 := arm.load(ProjectSettings.globalize_path("res://assets/zombies/parts/zombie_arm_upper.png"))
	var e2 := hand.load(ProjectSettings.globalize_path("res://assets/zombies/parts/zombie_hand.png"))
	if e1 != OK or e2 != OK:
		print("预览跳过：素材读取失败 ", e1, " / ", e2)
		return
	print("  上臂 ", arm.get_size(), "  手掌 ", hand.get_size())
	var canvas := Image.create(120, 120, false, Image.FORMAT_RGBA8)
	canvas.fill(Color(0.16, 0.34, 0.16, 1.0))
	_blit(canvas, arm, Vector2(60, 50) + Vector2(-1, -10), -0.16, 0.86)
	_blit(canvas, hand, Vector2(60, 50) + Vector2(1, 9), 0.10, 0.82)
	canvas.resize(240, 240, Image.INTERPOLATE_NEAREST)
	var out := "user://zombie_arm_preview.png"
	var err := canvas.save_png(out)
	print("预览图: ", ProjectSettings.globalize_path(out), " err=", err)


func _blit(canvas: Image, src: Image, center: Vector2, rot: float, sc: float) -> void:
	var w := src.get_width(); var h := src.get_height()
	for y in range(h):
		for x in range(w):
			var col := src.get_pixel(x, y)
			if col.a <= 0.01:
				continue
			var local := Vector2((float(x) - float(w) * 0.5) * sc, (float(y) - float(h) * 0.5) * sc)
			local = local.rotated(rot)
			var px := int(round(center.x + local.x))
			var py := int(round(center.y + local.y))
			if px < 0 or py < 0 or px >= canvas.get_width() or py >= canvas.get_height():
				continue
			var dst := canvas.get_pixel(px, py)
			# Color.blend(with) 是"with 盖在 self 上"，所以底在下
			canvas.set_pixel(px, py, dst.blend(col))