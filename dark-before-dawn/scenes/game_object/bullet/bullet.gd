extends Node2D
class_name Bullet

@onready var hitbox_component: HitboxComponent = $HitboxComponent

const SPEED := 260.0
const LIFETIME := 1.25

var direction := Vector2.RIGHT
var elapsed := 0.0

func _ready() -> void:
	hitbox_component.area_entered.connect(on_hitbox_area_entered)

func _process(delta: float) -> void:
	global_position += direction * SPEED * delta
	elapsed += delta
	if elapsed >= LIFETIME:
		queue_free()

func on_hitbox_area_entered(area: Area2D) -> void:
	if area is HurtboxComponent:
		queue_free()
