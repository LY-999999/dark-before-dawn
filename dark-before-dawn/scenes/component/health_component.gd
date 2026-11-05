extends Node
class_name HealthComponent

signal died
signal health_changed
signal health_decreased

@export var max_health: float = 10
var current_health: float
## 为 true 时忽略一切伤害（管理员模式的“无敌”开关用）。
var invincible: bool = false
## 已经死过了：同一帧多个判定命中时只结算一次死亡
var _dead: bool = false

func _ready() -> void:
	current_health = max_health

func damage(damage_amount: float) -> void:
	if _dead:
		return
	if invincible and damage_amount > 0:
		return
	current_health = clamp(current_health - damage_amount, 0, max_health)
	health_changed.emit()
	if damage_amount > 0:
		health_decreased.emit()
	Callable(check_death).call_deferred()

func heal(heal_amount):
	damage(-heal_amount)

func get_health_percent() -> float:
	if max_health <= 0: return 0
	return min(current_health / max_health, 1)

func check_death():
	if _dead or current_health > 0:
		return
	_dead = true
	died.emit()
	# 保持原来的归属语义（owner = 实例化场景的根），只补上空引用保护
	var entity := owner
	if entity is Node and is_instance_valid(entity):
		entity.queue_free()
