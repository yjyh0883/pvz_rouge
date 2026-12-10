extends Area2D
class_name BrainDrop

## 僵尸死亡掉落的脑币，可点击或波末自动全屏吸取

var brain_amount: int = 8
var collected: bool = false


func _ready() -> void:
	add_to_group("brain_drops")
	input_event.connect(_on_input_event)
	var target_y := position.y + randf_range(6.0, 18.0)
	var tw := create_tween()
	tw.tween_property(self, "position:y", position.y - 18.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "position:y", target_y, 0.20).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func _on_input_event(_vp: Node, event: InputEvent, _idx: int) -> void:
	if not collected and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		collect()


func collect(target_pos: Vector2 = Vector2(960, 40)) -> void:
	if collected:
		return
	collected = true
	RunData.add_brains(brain_amount)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "position", target_pos, 0.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(self, "scale", Vector2(0.45, 0.45), 0.38)
	tw.tween_property(self, "modulate:a", 0.25, 0.38)
	tw.chain().tween_callback(queue_free)
