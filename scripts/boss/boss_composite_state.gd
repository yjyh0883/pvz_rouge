extends BossState
class_name BossCompositeState

## 复合 Boss 状态：持有外部驱动的子状态机；父状态退出时原子终止整个内部技能子流程

var child_machine: BossStateMachine = BossStateMachine.new()
var initial_sub_id: String = ""


func _init() -> void:
	child_machine.externally_driven = true


func setup(p_boss: Node, p_machine: BossStateMachine) -> void:
	super.setup(p_boss, p_machine)
	child_machine.initialize(p_boss)


func enter(ctx: Dictionary = {}) -> void:
	if initial_sub_id != "":
		child_machine.start(initial_sub_id, ctx)


func exit() -> void:
	child_machine.stop()


func update(delta: float) -> void:
	child_machine.advance(delta)


func on_event(event_name: String, payload: Variant = null) -> void:
	child_machine.dispatch_event(event_name, payload)


func dispose() -> void:
	child_machine.dispose()
	super.dispose()
