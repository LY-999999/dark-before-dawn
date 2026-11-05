extends Node2D
class_name AxeAbility

## 飞斧本体：从角色身上螺旋往外飞（0 → 最大半径，转两圈）。
## 支持：
##   回旋斧（return_ratio > 0）—— 到最大半径后原路收回，返回段按比例造成伤害
##   自瞄（homing_enabled）—— 前半程朝附近的敌人缓慢转向
##   斧砧（carry_anvil）—— 铁砧贴图叠在斧刃上一起飞，整体放大、伤害已由控制器算好
##   史莱姆砧 + 斧砧（split_on_first_hit）—— 第一次接触敌人时分裂三把绕着自己转的小斧
const MAX_RADIUS: float = 100.0
## 往外飞的时长（转两圈）
const OUT_TIME: float = 3.0
## 回旋斧收回段的时长
const BACK_TIME: float = 1.5
## 没有回旋斧时，飞到最大半径后停留多久再消失
const LINGER_TIME: float = 0.25
## 自瞄：范围与转向速度（每秒 150°）
const HOMING_RANGE: float = 70.0
const HOMING_TURN_RATE: float = PI * 5.0 / 6.0
## 分裂出来的小斧
const SPLIT_COUNT: int = 3
const SPLIT_ORBIT_RADIUS: float = 18.0
const SPLIT_LIFE: float = 2.0
const SPLIT_SPRITE_SCALE: float = 0.45
const SHARD_SCRIPT := preload('res://scenes/ability/axe_ability/axe_orbit_shard.gd')
const HITBOX_SCENE := preload('res://scenes/component/hitbox_component.tscn')
const ANVIL_TEXTURE := preload('res://scenes/ability/anvil_ability/anvil.png')

@onready var hitbox_component: HitboxComponent = $HitboxComponent
@onready var texture: Sprite2D = $Texture

var base_rotation: Vector2 = Vector2.RIGHT
var start_direction: Vector2 = Vector2.RIGHT
## 出刀这一程的伤害（斧砧时已经把铁砧伤害叠进来）
var forward_damage: float = 0.0
## 回旋斧返回段的伤害比例（0 = 不返回）
var return_ratio: float = 0.0
var homing_enabled: bool = false
## 斧砧：铁砧贴图叠在斧刃上
var carry_anvil: bool = false
var anvil_overlay_scale: float = 0.55
## 整体放大倍数（斧砧 1.42；再叠砧用瞄准镜更大）
var size_multiplier: float = 1.0
## 史莱姆砧 + 斧砧：第一次命中分裂小斧
var split_on_first_hit: bool = false
var split_damage: float = 0.0
## 命中回调（淬火）
var on_hit: Callable = Callable()
## 「影斧」：命中时按概率留下影子
var shadow_chance: float = 0.0
var shadow_spawner: Callable = Callable()
## 一把斧最多留几只影子，避免一次穿过一堆敌人刷屏
const SHADOW_PER_AXE_MAX: int = 2

var _elapsed: float = 0.0
var _split_done: bool = false
var _shadows_spawned: int = 0

func _ready() -> void:
	base_rotation = start_direction.normalized()
	hitbox_component.damage = forward_damage
	hitbox_component.area_entered.connect(_on_hitbox_area_entered)
	_apply_visuals()

func _process(delta: float) -> void:
	_elapsed += delta

	var returning: bool = return_ratio > 0.0 and _elapsed > OUT_TIME
	var rotations: float
	if returning:
		var back_t: float = clampf((_elapsed - OUT_TIME) / BACK_TIME, 0.0, 1.0)
		rotations = 2.0 * (1.0 - back_t)
		hitbox_component.damage = forward_damage * return_ratio
		if back_t >= 1.0:
			queue_free()
			return
	else:
		rotations = minf(_elapsed / OUT_TIME, 1.0) * 2.0
		hitbox_component.damage = forward_damage
		# 没有「回旋斧」时飞到最大半径就该消失，否则会一直挂在场上
		if _elapsed >= OUT_TIME + LINGER_TIME:
			queue_free()
			return

	if homing_enabled and not returning and _elapsed <= OUT_TIME * 0.5:
		_apply_homing(delta)

	var player := get_tree().get_first_node_in_group('player') as Node2D
	if player == null:
		return
	var percent: float = rotations / 2.0
	global_position = player.global_position + base_rotation.rotated(rotations * TAU) * (percent * MAX_RADIUS)

## 自瞄：朝角色附近最近的敌人缓慢转向
func _apply_homing(delta: float) -> void:
	var target := _find_nearest_enemy()
	if target == null:
		return
	var desired := target.global_position - global_position
	if desired.length() < 1.0:
		return
	var current_angle: float = base_rotation.angle()
	var diff: float = wrapf(desired.angle() - current_angle, -PI, PI)
	var step: float = clampf(diff, -HOMING_TURN_RATE * delta, HOMING_TURN_RATE * delta)
	base_rotation = Vector2.RIGHT.rotated(current_angle + step)

## 找“离这把斧头最近”的敌人（以前是从角色算，斧头飞远之后就锁不到了）
func _find_nearest_enemy() -> Node2D:
	var closest: Node2D = null
	var closest_distance_squared: float = HOMING_RANGE * HOMING_RANGE
	for node in get_tree().get_nodes_in_group('enemy'):
		var enemy := node as Node2D
		if enemy == null:
			continue
		var distance_squared: float = global_position.distance_squared_to(enemy.global_position)
		if distance_squared < closest_distance_squared:
			closest = enemy
			closest_distance_squared = distance_squared
	return closest

func _apply_visuals() -> void:
	if not is_equal_approx(size_multiplier, 1.0):
		scale = Vector2.ONE * size_multiplier
	if not carry_anvil:
		return
	var anvil := Sprite2D.new()
	anvil.texture = ANVIL_TEXTURE
	anvil.scale = Vector2.ONE * anvil_overlay_scale
	anvil.position = Vector2(0, -7)
	# 挂在斧头上而不是会跟着斧刃自转的贴图上
	add_child(anvil)

func _on_hitbox_area_entered(area: Area2D) -> void:
	if not area is HurtboxComponent:
		return
	if on_hit.is_valid():
		on_hit.call()
	_maybe_spawn_shadow()
	if split_on_first_hit and not _split_done:
		_split_done = true
		_spawn_orbit_shards()

## 「影斧」：命中时按概率在斧的位置留下影子
func _maybe_spawn_shadow() -> void:
	if shadow_chance <= 0.0 or _shadows_spawned >= SHADOW_PER_AXE_MAX:
		return
	if not shadow_spawner.is_valid():
		return
	if randf() >= shadow_chance:
		return
	_shadows_spawned += 1
	shadow_spawner.call(global_position)

## 分裂三把绕着斧砧转的小斧
func _spawn_orbit_shards() -> void:
	var parent := get_parent()
	if parent == null:
		return
	for i in SPLIT_COUNT:
		var shard := Node2D.new()
		shard.set_script(SHARD_SCRIPT)
		shard.owner_node = self
		shard.phase = TAU * float(i) / float(SPLIT_COUNT)
		shard.radius = SPLIT_ORBIT_RADIUS
		shard.life = SPLIT_LIFE
		var sprite := Sprite2D.new()
		sprite.texture = texture.texture
		sprite.scale = Vector2.ONE * SPLIT_SPRITE_SCALE
		shard.add_child(sprite)
		var hitbox := HITBOX_SCENE.instantiate() as HitboxComponent
		# hitbox_component.tscn 只有 Area2D 根节点，形状必须自己补，否则判定为空
		var shard_shape := CollisionShape2D.new()
		var shard_circle := CircleShape2D.new()
		shard_circle.radius = SPLIT_SPRITE_SCALE * 16.0
		shard_shape.shape = shard_circle
		hitbox.add_child(shard_shape)
		shard.add_child(hitbox)
		hitbox.damage = split_damage
		parent.add_child(shard)
		shard.global_position = global_position
