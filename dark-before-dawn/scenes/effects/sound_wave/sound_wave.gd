extends Node2D

## 声波环：从中心扩散出去的波纹（Boss 吼叫用）
@export var max_radius: float = 150.0
@export var duration: float = 0.9
@export var ring_count: int = 2
@export var ring_color: Color = Color(0.85, 0.93, 1.0, 0.95)
@export var line_width: float = 2.0

var _time: float = 0.0


func _ready() -> void:
	# Boss 入场时整棵树是暂停的，这里必须继续动
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 60


func _process(delta: float) -> void:
	_time += delta
	if _time >= duration + duration * 0.2:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	for i in ring_count:
		var delay: float = duration * 0.22 * float(i)
		var t: float = (_time - delay) / duration
		if t < 0.0 or t > 1.0:
			continue
		var radius: float = max_radius * pow(t, 0.6)
		var alpha: float = (1.0 - t) * ring_color.a
		var width: float = line_width * (1.0 - t * 0.4)
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 64, Color(ring_color.r, ring_color.g, ring_color.b, alpha), width, true)
