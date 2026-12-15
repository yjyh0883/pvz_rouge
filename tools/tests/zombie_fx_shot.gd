extends Node2D

## 僵尸死亡特效离屏预览：把「掉臂」「掉头倒地」两种效果摆在草坪底色上分帧截图
## 用法：godot --path . --position 4000,-4000 --resolution 900x420 --fixed-fps 60 res://tools/tests/zombie_fx_shot.tscn

const CAPTURE_FRAMES := [8, 20, 36]

var _frames := 0
var _shot_idx := 0


func _ready() -> void:
	DisplayServer.window_set_position(Vector2i(4000, -4000))
	DisplayServer.window_set_size(Vector2i(900, 420))

	var bg := ColorRect.new()
	bg.color = Color(0.24, 0.62, 0.22)
	bg.position = Vector2.ZERO
	bg.size = Vector2(900, 420)
	bg.z_index = -10
	add_child(bg)
	for i in range(4):
		var lane := ColorRect.new()
		lane.color = Color(0.28, 0.68, 0.26) if i % 2 == 0 else Color(0.22, 0.58, 0.20)
		lane.position = Vector2(0, 60 + i * 80)
		lane.size = Vector2(900, 76)
		lane.z_index = -9
		add_child(lane)

	var frames := VisualAssets.get_zombie_frames("basic")
	var tex: Texture2D = frames.get_frame_texture("walk", 0)

	# 左：半血掉臂（原僵尸本体立即移除，只留飞出的手臂）
	var z1 := Sprite2D.new()
	z1.texture = tex
	z1.position = Vector2(220, 210)
	add_child(z1)
	ZombieDeathFX.spawn_arm_drop(self, z1.position + Vector2(0, -30))
	z1.queue_free()

	# 右：普通死亡（掉头 + 倒地）
	var z2 := Sprite2D.new()
	z2.texture = tex
	z2.position = Vector2(620, 210)
	add_child(z2)
	ZombieDeathFX.spawn_normal_death(self, z2.position, tex, Color.WHITE, Vector2(1.0, 1.0), false)
	z2.queue_free()

	var ghost := Sprite2D.new()
	ghost.texture = tex
	ghost.position = Vector2(620, 210)
	ghost.modulate = Color(1, 1, 1, 0.28)
	add_child(ghost)
	move_child(ghost, 1)
	var gl := Label.new()
	gl.text = "灰影=死亡前位置"
	gl.position = Vector2(560, 250)
	gl.add_theme_font_size_override("font_size", 12)
	add_child(gl)

	var hint := Label.new()
	hint.text = "左：半血掉臂（原版袖子+手掌）　右：死亡掉头（原版头部）"
	hint.position = Vector2(16, 8)
	add_child(hint)

	print("掉臂部件=", ZombieDeathFX._build_arm_parts().size(), " 头素材=", ZombieDeathFX._load_part("zombie_head.png"))


func _process(_d: float) -> void:
	_frames += 1
	if _shot_idx < CAPTURE_FRAMES.size() and _frames >= CAPTURE_FRAMES[_shot_idx]:
		var img := get_viewport().get_texture().get_image()
		var path := "user://zombie_fx_%d.png" % _shot_idx
		img.save_png(path)
		print("截图 ", ProjectSettings.globalize_path(path))
		_shot_idx += 1
	elif _shot_idx >= CAPTURE_FRAMES.size():
		get_tree().quit(0)