extends RefCounted
class_name BattleEventRing

## 战斗近期关键事件环形缓存（最多保留 30 条，供 Bug 快照导出定位异常序列）

const MAX_EVENTS := 30
static var _events: Array[Dictionary] = []


static func clear() -> void:
	_events.clear()


static func push(kind: String, detail: Dictionary = {}) -> void:
	var item := {
		"t_ms": BattleClock.now_ms(),
		"ts": Time.get_time_string_from_system(),
		"kind": kind,
	}
	for k in detail:
		item[k] = detail[k]
	_events.append(item)
	while _events.size() > MAX_EVENTS:
		_events.remove_at(0)


static func snapshot() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e in _events:
		out.append(e.duplicate(true))
	return out
