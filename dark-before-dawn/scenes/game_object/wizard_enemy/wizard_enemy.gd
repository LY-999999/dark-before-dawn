extends CharacterBody2D

## 法师：不再一直追人，而是保持「逃跑距离」，隔一段时间放一颗慢速法球。
##   - 玩家太近  -> 边后退边打
##   - 玩家太远  -> 慢慢靠近到射程里
##   - 距离合适  -> 站住放法球
const RETREAT_DISTANCE := 92.0
const APPROACH_DISTANCE := 150.0
const SHOOT_RANGE := 260.0
const SHOOT_INTERVAL := 1.8
## 放完法球后原地定住一小会儿：不再边跑边打
const SHOOT_HOLD_TIME := 0.55
const PROJECTILE_SPEED := 95.0
const PROJECTILE_DAMAGE := 1.5
const PROJECTILE_SCENE := preload('res://scenes/game_object/wizard_projectile/wizard_projectile.tscn')

@onready var visuals = $Visuals
@onready var velocity_component = $VelocityComponent
@onready var hurtbox_component = $HurtboxComponent
@onready var hit_random_audio_player: RandomStreamPlayer2DComponent = $HitRandomAudioPlayerComponent

var is_moving: bool = false
var _shoot_timer: float = 0.9
## > 0 时站着不动（刚放完法球）
var _hold_timer: float = 0.0


func _ready():
	hurtbox_component.hit.connect(on_hit)


func _process(delta: float) -> void:
	var player := get_tree().get_first_node_in_group('player') as Node2D
	if player == null:
		velocity_component.decelerate()
		velocity_component.move(self)
		return

	var to_player: Vector2 = player.global_position - global_position
	var distance: float = to_player.length()
	var direction: Vector2 = to_player.normalized() if distance > 0.5 else Vector2.RIGHT

	var holding: bool = _hold_timer > 0.0
	if holding:
		_hold_timer = maxf(_hold_timer - delta, 0.0)

	if holding:
		# 刚放完法球：原地不动
		velocity_component.decelerate()
	elif distance < RETREAT_DISTANCE:
		# 太近了：往后退开
		velocity_component.accelerate_in_direction(-direction)
	elif distance > APPROACH_DISTANCE:
		# 太远了：慢慢凑到射程里
		velocity_component.accelerate_in_direction(direction)
	else:
		velocity_component.decelerate()

	velocity_component.move(self)

	var move_sign: float = sign(velocity.x)
	if move_sign != 0:
		visuals.scale = Vector2(move_sign, 1)

	_shoot_timer -= delta
	if _shoot_timer <= 0.0 and distance <= SHOOT_RANGE:
		shoot(direction)
		_shoot_timer = SHOOT_INTERVAL
		_hold_timer = SHOOT_HOLD_TIME


func shoot(direction: Vector2) -> void:
	var layer = get_tree().get_first_node_in_group('foreground_layer')
	if layer == null:
		return
	var projectile = PROJECTILE_SCENE.instantiate()
	projectile.direction = direction
	projectile.speed = PROJECTILE_SPEED
	projectile.damage = PROJECTILE_DAMAGE
	layer.add_child(projectile)
	projectile.global_position = global_position + Vector2(0, -8)


func set_is_moving(moving: bool):
	is_moving = moving


func on_hit() -> void:
	hit_random_audio_player.play_random()
