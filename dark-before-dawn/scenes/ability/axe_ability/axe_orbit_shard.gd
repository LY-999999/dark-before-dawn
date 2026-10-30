extends Node2D

## 斧砧 + 史莱姆砧 分裂出来的小斧：绕着斧砧转，2 秒后消失。
var owner_node: Node2D = null
var phase: float = 0.0
var radius: float = 18.0
var life: float = 2.0

var _elapsed: float = 0.0

func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= life or not is_instance_valid(owner_node):
		queue_free()
		return
	var angle: float = phase + _elapsed * TAU * 1.5
	global_position = owner_node.global_position + Vector2.RIGHT.rotated(angle) * radius
	rotation += delta * TAU * 3.0
