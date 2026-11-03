extends Node

@export var bow_ability_scene: PackedScene

@onready var timer: Timer = $Timer

const BASE_DAMAGE := 8

func _ready() -> void:
	timer.timeout.connect(on_timer_timeout)

func on_timer_timeout() -> void:
	# 城镇等安全区里不进行攻击
	if get_tree().get_first_node_in_group('safe_zone') != null:
		return
	var player = get_tree().get_first_node_in_group("player") as Node2D
	var foreground = get_tree().get_first_node_in_group("foreground_layer") as Node2D
	if player == null or foreground == null or bow_ability_scene == null:
		return
	var aim_direction = AimTargeting.get_aim_direction(player)
	var bow = bow_ability_scene.instantiate() as BowAbility
	foreground.add_child(bow)
	bow.global_position = player.global_position
	bow.rotation = aim_direction.angle()
	bow.shoot(BASE_DAMAGE, aim_direction)
	bow.queue_free()
