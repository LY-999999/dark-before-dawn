extends Node2D

## 流血跳伤害时在敌人身上炸开的一小撮红色粒子，播完自动销毁
const LIFETIME: float = 0.6


func _ready() -> void:
	var timer := get_tree().create_timer(LIFETIME)
	timer.timeout.connect(_on_timeout)


func _on_timeout() -> void:
	if is_instance_valid(self):
		queue_free()
