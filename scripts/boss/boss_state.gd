extends RefCounted
class_name BossState

## 分层 Boss 状态机原子状态基类

var state_id: String = ""
var boss: Node = null
var machine: BossStateMachine = null


func setup(p_boss: Node, p_machine: BossStateMachine) -> void:
	boss = p_boss
	machine = p_machine


func enter(_ctx: Dictionary = {}) -> void:
	pass


func exit() -> void:
	pass


func update(_delta: float) -> void:
	pass


func on_event(_event_name: String, _payload: Variant = null) -> void:
	pass


func dispose() -> void:
	boss = null
	machine = null
