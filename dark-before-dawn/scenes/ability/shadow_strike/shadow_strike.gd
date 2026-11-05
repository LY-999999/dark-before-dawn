extends Node2D

## 「影子」：在攻击的位置留下一个漆黑的小号主角，锁定最近的敌人冲过去补一刀。
const DASH_SPEED: float = 430.0
const LINGER_TIME: float = 0.35
const FADE_TIME: float = 0.15
const ARRIVE_DISTANCE: float = 8.0
## 「子影」：命中后向最近的另一个敌人弹射一次，伤害按比例打折
const BOUNCE_RATIO: float = 0.35
const SHADOW_SCENE := preload('res://scenes/ability/shadow_strike/shadow_strike.tscn')
const SLASH_TEXTURE := preload('res://scenes/ability/sword_ability/sword.png')

@onready var body: Sprite2D = $Body
@onready var slash: Sprite2D = $Slash
@onready var hitbox_component: HitboxComponent = $HitboxComponent
@onready var collision: CollisionShape2D = $HitboxComponent/Collision

## 由控制器在 add_child 之前设置
var damage: float = 1.0
var body_texture: Texture2D
## 「子影」：命中后弹射一次
var bounce_enabled: bool = false
## 弹射出来的子影不要再去追刚被打中的那只
var exclude_target: Node2D = null
## 「影步」：冲刺速度（默认 DASH_SPEED）
var dash_speed: float = DASH_SPEED
## 「影爆」：命中判定半径（默认 5，影爆后 26）
var hit_radius: float = 5.0

var _target: Node2D
var _finished: bool = false
var _linger: float = 0.0
## 已经通过 area_entered 结算过的受击框，避免 _strike() 里重复补刀
var _already_hit: Array[HurtboxComponent] = []

func _ready() -> void:
	hitbox_component.area_entered.connect(_on_hitbox_area_entered)
	if body_texture != null:
		body.texture = body_texture
	hitbox_component.damage = damage
	# 「影爆」：把命中判定圈放大
	if collision.shape is CircleShape2D:
		var circle := collision.shape.duplicate() as CircleShape2D
		circle.radius = hit_radius
		collision.shape = circle
	slash.texture = SLASH_TEXTURE
	slash.hide()
	_target = find_nearest_enemy(exclude_target)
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
		global_position += to_target.normalized() * dash_speed * delta
		return

	# 没有目标：原地停留一小会儿再消失
	_linger -= delta
	if _linger <= 0.0:
		_fade_out()

func _on_hitbox_area_entered(area: Area2D) -> void:
	var hurtbox := area as HurtboxComponent
	if hurtbox != null and not _already_hit.has(hurtbox):
		_already_hit.append(hurtbox)

func _strike() -> void:
	_finished = true
	# 到点时把身上重叠的判定先补结算一次：靠 area_entered 单条路径，
	# 卡顿跨帧或刚好停在边缘时这一刀会完全没有伤害
	for area in hitbox_component.get_overlapping_areas():
		var hurtbox := area as HurtboxComponent
		if hurtbox == null:
			continue
		if _already_hit.has(hurtbox):
			continue
		hurtbox.on_area_entered(hitbox_component)
	collision.disabled = true

	_spawn_bounce()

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

## 「子影」：命中之后再放一只小影子，扑向最近的另一个敌人
func _spawn_bounce() -> void:
	if not bounce_enabled:
		return
	if _target == null or not is_instance_valid(_target):
		return
	var parent := get_parent()
	if parent == null:
		return
	var bounced = SHADOW_SCENE.instantiate()
	bounced.damage = damage * BOUNCE_RATIO
	bounced.body_texture = body_texture
	bounced.exclude_target = _target
	# 影步/影爆的强化也要传给子影，否则子影会退回默认速度与默认判定圈
	bounced.dash_speed = dash_speed
	bounced.hit_radius = hit_radius
	# 先在父节点坐标系里落位，再 add_child —— _ready() 里要靠位置挑目标
	if parent is Node2D:
		bounced.position = (parent as Node2D).to_local(_target.global_position)
	parent.add_child(bounced)

func find_nearest_enemy(exclude: Node2D = null) -> Node2D:
	var nearest: Node2D = null
	var best: float = INF
	for enemy in get_tree().get_nodes_in_group("enemy"):
		var node := enemy as Node2D
		if node == null:
			continue
		if node == exclude:
			continue
		var distance: float = global_position.distance_squared_to(node.global_position)
		if distance < best:
			best = distance
			nearest = node
	return nearest
