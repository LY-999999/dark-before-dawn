extends Node
class_name BleedEffect

## 「流血了」：挂在敌人身上的持续伤害，每跳一次扣血并冒一个小号伤害飘字
const FLOATING_TEXT_FONT_SIZE: int = 11

var damage_per_tick: float = 1.0
var ticks_left: int = 0
var interval: float = 0.5
var health_component: HealthComponent

var _timer: Timer
var _floating_text_scene := preload('res://scenes/ui/floating_text.tscn')
const BLEED_BURST_SCENE := preload('res://scenes/effects/bleed_burst/bleed_burst.tscn')


func _ready() -> void:
	_timer = Timer.new()
	_timer.one_shot = false
	add_child(_timer)
	_timer.timeout.connect(on_tick)
	if interval > 0.0:
		_timer.start(interval)


## 再次命中时刷新：取更高的单跳伤害、重置持续时间
func refresh(per_tick: float, ticks: int, tick_interval: float, target_health: HealthComponent) -> void:
	damage_per_tick = maxf(damage_per_tick, per_tick) if ticks_left > 0 else per_tick
	ticks_left = maxi(ticks_left, ticks)
	interval = tick_interval
	health_component = target_health
	if _timer != null and is_instance_valid(_timer):
		_timer.start(interval)


func on_tick() -> void:
	if health_component == null or not is_instance_valid(health_component):
		queue_free()
		return
	if not is_instance_valid(health_component.get_parent()):
		queue_free()
		return

	ticks_left -= 1
	health_component.damage(damage_per_tick)
	spawn_bleed_burst()
	spawn_floating_text()
	if ticks_left <= 0:
		queue_free()


## 每跳一次在敌人身上散落一小撮红色粒子
func spawn_bleed_burst() -> void:
	var parent := get_parent() as Node2D
	if parent == null:
		return
	var foreground_layer = get_tree().get_first_node_in_group('foreground_layer')
	if foreground_layer == null:
		return
	var burst = BLEED_BURST_SCENE.instantiate()
	foreground_layer.add_child(burst)
	burst.global_position = parent.global_position + Vector2(0, -4)


func spawn_floating_text() -> void:
	var parent := get_parent() as Node2D
	if parent == null:
		return
	var foreground_layer = get_tree().get_first_node_in_group('foreground_layer')
	if foreground_layer == null:
		return
	var floating_text = _floating_text_scene.instantiate()
	foreground_layer.add_child(floating_text)
	floating_text.global_position = parent.global_position + (Vector2.UP * 16)
	floating_text.start(format_damage(damage_per_tick), FLOATING_TEXT_FONT_SIZE)


## 与受伤飘字一致的格式化规则，只是字号更小
static func format_damage(amount: float) -> String:
	var value := snappedf(amount, 0.1)
	var show_decimals: bool = SaveManager.get_setting('show_decimal_damage', false)
	if not show_decimals or is_equal_approx(value, roundf(value)):
		return "%d" % int(roundf(value))
	return "%0.1f" % value
