extends Node2D

## 「影子」：在攻击的位置留下一个漆黑的小号主角，锁定最近的敌人冲过去补一刀。
const DASH_SPEED: float = 430.0
const LINGER_TIME: float = 0.35
const FADE_TIME: float = 0.15
const ARRIVE_DISTANCE: float = 8.0

@onready var body: Sprite2D = $Body
@onready var slash: Sprite2D = $Slash
@onready var hitbox_component: HitboxComponent = $HitboxComponent
@onready var collision: CollisionShape2D = $HitboxComponent/Collision

## 由控制器在 add_child 之前设置
var damage: float = 1.0
var body_texture: Texture2D

var _target: Node2D
var _finished: bool = false
var _linger: float = 0.0

func _ready() -> void:
	if body_texture != null:
		body.texture = body_texture
	hitbox_component.damage = damage
	slash.texture = load("res://scenes/ability/sword_ability/sword.png")
	slash.hide()
	_target = find_nearest_enemy()
	if _target == null:
		_linger = LINGER_TIME

func _process(delta: float) -> void:
	if _finished:
		return

	if _target != null and is_instance_valid(_target):
		var to_target: Vector2 = _target.global_position - global_position
		if to_target.length() <= ARRIVE_DISTANCE:
			_strike()
			return
		global_position += to_target.normalized() * DASH_SPEED * delta
		return

	# 没有目标：原地停留一小会儿再消失
	_linger -= delta
	if _linger <= 0.0:
		_fade_out()

func _strike() -> void:
	_finished = true
	collision.disabled = true

	# 补一刀的小斩击（同样是漆黑剪影）
	var direction: Vector2 = (_target.global_position - global_position)
	slash.global_position = global_position
	slash.rotation = direction.angle() + PI * 0.5
	slash.show()
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(slash, "scale", Vector2(2.2, 2.2), FADE_TIME)
	tween.tween_property(slash, "modulate:a", 0.0, FADE_TIME)
	tween.tween_property(body, "modulate:a", 0.0, FADE_TIME)
	await tween.finished
	queue_free()

func _fade_out() -> void:
	_finished = true
	var tween := create_tween()
	tween.tween_property(body, "modulate:a", 0.0, FADE_TIME)
	await tween.finished
	queue_free()

func find_nearest_enemy() -> Node2D:
	var nearest: Node2D = null
	var best: float = INF
	for enemy in get_tree().get_nodes_in_group("enemy"):
		var node := enemy as Node2D
		if node == null:
			continue
		var distance: float = global_position.distance_squared_to(node.global_position)
		if distance < best:
			best = distance
			nearest = node
	return nearest
