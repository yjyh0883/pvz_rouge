extends RefCounted
class_name PvzWavePacingHelper

## 原版 PvZ 1.0 动态波次节奏控制器（零 Autoload 静态引用）
## 1. 开局首波准备时间：18s
## 2. 常规波间倒计时：25–31s；旗帜大波前上限：45s
## 3. 本波开刷 >= 4.0s 且本波初始总血甲削减 >= 50%–65% 时，倒计时压至 <= 2.0s 自动提前推进

const OPENING_PREP_SEC: float = 18.0
const NORMAL_WAVE_MIN_SEC: float = 25.0
const NORMAL_WAVE_MAX_SEC: float = 31.0
const FLAG_WAVE_MAX_SEC: float = 45.0
const MIN_WAVE_ELAPSED_SEC: float = 4.0
const HP_LOSS_MIN_RATIO: float = 0.50
const HP_LOSS_MAX_RATIO: float = 0.65
const ACCEL_REMAINING_SEC: float = 2.0
const ESTIMATED_NORMAL_WAVE_SEC: float = 14.0
const ESTIMATED_FLAG_WAVE_SEC: float = 18.0

var active: bool = false
var next_is_major: bool = false
var elapsed: float = 0.0
var countdown: float = 0.0
var hp_loss_threshold: float = 0.58
var hp_accelerated: bool = false
var natural_countdown: float = 0.0


func start_wave(is_next_major: bool, rng: RandomNumberGenerator = null) -> void:
	active = true
	next_is_major = is_next_major
	elapsed = 0.0
	hp_accelerated = false
	if is_next_major:
		countdown = FLAG_WAVE_MAX_SEC
		hp_loss_threshold = 1.0
	else:
		var r1: float = rng.randf() if rng != null else randf()
		var r2: float = rng.randf() if rng != null else randf()
		countdown = lerpf(NORMAL_WAVE_MIN_SEC, NORMAL_WAVE_MAX_SEC, r1)
		hp_loss_threshold = lerpf(HP_LOSS_MIN_RATIO, HP_LOSS_MAX_RATIO, r2)
	natural_countdown = countdown


func reset() -> void:
	active = false
	next_is_major = false
	elapsed = 0.0
	countdown = 0.0
	natural_countdown = 0.0
	hp_accelerated = false


func tick(delta: float, spawner: ZombieSpawner) -> bool:
	if not active or spawner == null or not spawner.wave_active or spawner.is_waiting_for_wave:
		return false
	elapsed += delta
	countdown -= delta
	natural_countdown -= delta
	var relief := spawner.has_spawn_rank_relief()
	if relief and hp_accelerated:
		countdown = maxf(countdown, natural_countdown)
		hp_accelerated = false
	if not relief and not next_is_major and not hp_accelerated and elapsed >= MIN_WAVE_ELAPSED_SEC and not spawner.is_spawning and spawner.spawn_queue.is_empty():
		var init_hp: float = spawner.current_batch_initial_hp
		var rem_hp: float = spawner.get_current_batch_remaining_hp()
		if init_hp > 0.0 and rem_hp <= init_hp * (1.0 - hp_loss_threshold):
			hp_accelerated = true
			countdown = minf(countdown, ACCEL_REMAINING_SEC)
	if countdown <= 0.0:
		# Advancing the director clears the current queue; never discard a held elite.
		if not spawner.spawn_rank_runtime.rules.is_empty() and not spawner.spawn_queue.is_empty():
			return false
		active = false
		return true
	return false
