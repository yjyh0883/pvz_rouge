extends RefCounted
class_name BattleClock

## 统一战斗时钟（按战斗 delta 推进，暂停不计时、随倍速与子弹时间同步缩放，零 Autoload 静态引用）

static var _elapsed_sec: float = 0.0


static func reset(initial_ms: int = 0) -> void:
	_elapsed_sec = maxf(0.0, float(initial_ms) * 0.001)


static func tick(delta: float) -> void:
	if delta > 0.0:
		_elapsed_sec += delta


static func advance_ms(ms: int) -> void:
	if ms > 0:
		_elapsed_sec += float(ms) * 0.001


static func now_ms() -> int:
	return int(floor(_elapsed_sec * 1000.0 + 1e-6))


static func now_sec() -> float:
	return _elapsed_sec
