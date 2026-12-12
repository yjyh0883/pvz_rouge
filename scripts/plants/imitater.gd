extends PlantBase
class_name Imitater

## 模仿者独立植物节点（正常战斗中会直接实例化目标植物，本节点作为安全兜底）


func _ready() -> void:
	super._ready()
	set_process(false)
