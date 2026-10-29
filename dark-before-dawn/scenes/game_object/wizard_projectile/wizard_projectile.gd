extends Area2D

## 法师的法球：中心深红、外圈渐亮的圆形，飞得比较慢
var direction: Vector2 = Vector2.RIGHT
var speed: float = 95.0
var damage: float = 1.5

var _life: float = 4.0
var _pulse: float = 0.0


func _ready() -> void:
	body_entered.connect(on_body_entered)


func _process(delta: float) -> void:
	_pulse += delta * 12.0
	queue_redraw()

	var next_position: Vector2 = global_position + direction * speed * delta
	if hits_wall(global_position, next_position):
		queue_free()
		return
	global_position = next_position

	_life -= delta
	if _life <= 0.0:
		queue_free()


func _draw() -> void:
	# 由外向内叠圆：外圈亮、内圈越来越深红
	var steps := 7
	var breathe: float = 1.0 + sin(_pulse) * 0.06
	for i in steps:
		var t := float(i) / float(steps - 1)
		var radius: float = lerpf(6.5, 2.0, t) * breathe
		var color: Color = Color(1.0, 0.66, 0.34).lerp(Color(0.42, 0.02, 0.05), t)
		draw_circle(Vector2.ZERO, radius, color)


func hits_wall(from: Vector2, to: Vector2) -> bool:
	var query := PhysicsRayQueryParameters2D.create(from, to, 1)
	return not get_world_2d().direct_space_state.intersect_ray(query).is_empty()


func on_body_entered(body: Node) -> void:
	if not body.is_in_group('player'):
		return
	var health := body.get_node_or_null('HealthComponent') as HealthComponent
	if health != null:
		health.damage(damage)
	queue_free()
