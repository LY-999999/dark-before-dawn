extends Node

## 「飞镖」：每隔一段时间朝鼠标方向丢出一把飞镖
const INTERVAL: float = 1.5
const DART_DAMAGE: float = 4.0

@export var dart_scene: PackedScene

@onready var timer: Timer = $Timer

func _ready() -> void:
	timer.wait_time = INTERVAL
	timer.timeout.connect(on_timer_timeout)

func on_timer_timeout() -> void:
	# 城镇等安全区里不出手
	if get_tree().get_first_node_in_group('safe_zone') != null:
		return

	var player = get_tree().get_first_node_in_group('player') as Node2D
	if player == null or dart_scene == null:
		return
	var foreground_layer = get_tree().get_first_node_in_group('foreground_layer')
	if foreground_layer == null:
		return

	var mouse_offset: Vector2 = player.get_global_mouse_position() - player.global_position
	var direction: Vector2 = mouse_offset.normalized() if mouse_offset.length_squared() > 4.0 \
		else AimTargeting.get_aim_direction(player)

	var dart = dart_scene.instantiate()
	dart.direction = direction
	dart.damage = DART_DAMAGE * GameEvents.all_stats_multiplier
	foreground_layer.add_child(dart)
	dart.global_position = player.global_position + direction * 10.0
