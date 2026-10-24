extends Node2D
class_name BowAbility

@onready var spawn_position = $Position
var bullet_scene: PackedScene = preload('res://scenes/game_object/bullet/bullet.tscn')

func shoot(damage: int, direction: Vector2) -> void:
	var bullet_instance: Bullet = bullet_scene.instantiate()
	get_tree().get_first_node_in_group("foreground_layer").add_child(bullet_instance)
	bullet_instance.global_position = spawn_position.global_position
	bullet_instance.direction = direction.normalized()
	bullet_instance.rotation = bullet_instance.direction.angle()
	bullet_instance.hitbox_component.damage = damage
