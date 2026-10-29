extends Node2D

## 「飞镖」：朝鼠标方向丢出的小型投射物，可以穿透 1 个目标（最多命中 2 个）
const SPEED: float = 340.0
const LIFETIME: float = 1.4
const PIERCE: int = 1

@onready var hitbox_component: HitboxComponent = $HitboxComponent

## 由控制器在 add_child 之前设置
var direction: Vector2 = Vector2.RIGHT
var damage: float = 4.0

var _hits: int = 0

func _ready() -> void:
	rotation = direction.angle()
	hitbox_component.damage = damage
	hitbox_component.area_entered.connect(_on_area_entered)
	var timer := get_tree().create_timer(LIFETIME)
	timer.timeout.connect(_on_lifetime_timeout)

func _process(delta: float) -> void:
	global_position += direction * SPEED * delta

func _on_area_entered(area: Area2D) -> void:
	if not area is HurtboxComponent:
		return
	_hits += 1
	if _hits > PIERCE:
		queue_free()

func _on_lifetime_timeout() -> void:
	if is_instance_valid(self):
		queue_free()
