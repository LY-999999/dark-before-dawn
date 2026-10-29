extends Camera2D

@export var zoom_vector: Vector2 = Vector2.ONE

const SMOOTHNESS = 20
const ZOOM_SMOOTHNESS = 6

var target_position = Vector2.ZERO

## 临时锁定某个目标（Boss 入场时跟拍）
var _follow_override: Node2D = null
var _zoom_target: float = 1.0

func _ready() -> void:
	make_current()
	zoom = zoom_vector

func _process(delta: float) -> void:
	acquire_target()
	global_position = global_position.lerp(target_position, 1.0 - exp(-delta * SMOOTHNESS))

	var desired_zoom: Vector2 = zoom_vector * _zoom_target
	zoom = zoom.lerp(desired_zoom, 1.0 - exp(-delta * ZOOM_SMOOTHNESS))

func acquire_target():
	var target: Node2D = null
	if is_instance_valid(_follow_override):
		target = _follow_override
	else:
		var player_nodes = get_tree().get_nodes_in_group('player')
		if player_nodes.size() > 0:
			target = player_nodes[0] as Node2D

	if target != null:
		target_position = target.global_position

## 镜头临时跟拍某个目标并放大（zoom_multiplier > 1 表示拉近）
func focus_on(target: Node2D, zoom_multiplier: float) -> void:
	_follow_override = target
	_zoom_target = zoom_multiplier
	process_mode = Node.PROCESS_MODE_ALWAYS

## 结束跟拍，恢复跟随玩家与原始缩放
func release_focus() -> void:
	_follow_override = null
	_zoom_target = 1.0
	process_mode = Node.PROCESS_MODE_INHERIT

func is_focusing() -> bool:
	return is_instance_valid(_follow_override)
