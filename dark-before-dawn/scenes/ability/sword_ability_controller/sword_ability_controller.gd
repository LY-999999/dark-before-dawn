extends Node

## 挥剑：在“鼠标指定的位置”出手。
## 鼠标到角色的距离就是出手距离，上限是射程：
##   - 鼠标在射程内：直接砍向鼠标所在位置（可以贴着角色身上挥，打近身怪）
##   - 鼠标超出射程：砍在射程边缘
##
## 两张特殊卡会改写这套行为：
##   - 「快刃」（稀有）：攻速大幅提升、伤害降低
##   - 「执剑」（罕见）：英灵剑式——剑身拉长、伤害提升，判定变成角色身前的扇形，
##     并且挥砍期间一直跟随角色；鼠标只改朝向
const BASE_RANGE: float = 70.0
const RANGE_BONUS_PER_LEVEL: float = 0.15

## 快刃：攻速 ×3（间隔 ÷3）、伤害 ×0.4
const FAST_BLADE_SPEED: float = 3.0
const FAST_BLADE_DAMAGE: float = 0.5

## 攻速软上限：再快也至少 0.2 秒一刀
const MIN_WAIT_TIME: float = 0.2

## 执剑：伤害 ×1.4，判定为身前扇形（半径 / 半角）
const GRIP_DAMAGE: float = 1.4
const GRIP_SECTOR_RADIUS: float = 70.0
const GRIP_SECTOR_HALF_ANGLE: float = 0.87

## 「影子」：每次挥剑有概率在原地留下影子，冲向最近的敌人补一刀
const SHADOW_CHANCE: float = 0.35
const SHADOW_DAMAGE_RATIO: float = 0.45
const SHADOW_SCENE := preload('res://scenes/ability/shadow_strike/shadow_strike.tscn')

## 「回响」：每次挥剑额外补一记 60% 伤害的剑影（形态照抄普攻，尺寸小一圈）
const ECHO_DELAY: float = 0.12
const ECHO_DAMAGE_RATIO: float = 0.6
const ECHO_SCALE: float = 0.72
## 剑影染成淡蓝色（直接用挥剑贴图调色）
const ECHO_TINT := Color(0.62, 0.86, 1.0, 1.0)

@export var sword_ability: PackedScene

@onready var timer: Timer = $Timer

var base_damage = 5
var additional_damage_percent = 1
var base_wait_time: float
var attack_range: float = BASE_RANGE

var fast_blade: bool = false
var grip_sword: bool = false
var has_shadow: bool = false
var has_echo: bool = false

func _ready():
	base_wait_time = timer.wait_time
	timer.timeout.connect(on_timer_timeout)
	GameEvents.ability_upgrade_added.connect(on_ability_upgrade_added)

func on_timer_timeout():
	# 城镇等安全区里不进行攻击
	if get_tree().get_first_node_in_group('safe_zone') != null:
		return
	var player = get_tree().get_first_node_in_group('player') as Node2D
	if player == null:
		return

	var aim_direction := get_aim_direction(player)
	var attack_distance := get_attack_distance(player)
	var sword_instance = sword_ability.instantiate() as SwordAbility
	if grip_sword:
		# 英灵剑式：扇形判定、剑身拉长、跟随角色
		sword_instance.spirit_sword = true
		sword_instance.follow_target = player
		sword_instance.sweep_angle = aim_direction.angle()
		sword_instance.sweep_radius = GRIP_SECTOR_RADIUS
		sword_instance.sweep_half_angle = GRIP_SECTOR_HALF_ANGLE

	var foreground_layer = get_tree().get_first_node_in_group('foreground_layer')
	if foreground_layer == null:
		return
	foreground_layer.add_child(sword_instance)
	sword_instance.hitbox_component.damage = get_damage()

	if grip_sword:
		# 扇形半径与剑身都随攻击范围放大
		sword_instance.scale = Vector2.ONE * get_range_scale()
		sword_instance.global_position = player.global_position
	else:
		sword_instance.global_position = player.global_position + (aim_direction * attack_distance)
		sword_instance.rotation = aim_direction.angle()
		sword_instance.scale = Vector2.ONE * get_range_scale()

	if has_shadow:
		maybe_spawn_shadow(player)
	if has_echo:
		spawn_echo(player, aim_direction, attack_distance)

## 「回响」：延迟一小段后补一记 60% 伤害的剑影。
## 完全照抄本次普攻的形态（含执剑的英灵剑式：同样挂在身上、同样扇形横扫），
## 只是整体缩小一圈、伤害打折。
func spawn_echo(player: Node2D, direction: Vector2, distance: float) -> void:
	await get_tree().create_timer(ECHO_DELAY).timeout
	if not is_inside_tree():
		return
	var foreground_layer = get_tree().get_first_node_in_group('foreground_layer')
	if foreground_layer == null:
		return
	var echo = sword_ability.instantiate() as SwordAbility
	if grip_sword:
		# 和普攻一样走英灵剑式（跟随角色 + 扇形判定）
		echo.spirit_sword = true
		echo.follow_target = player
		echo.sweep_angle = direction.angle()
		echo.sweep_radius = GRIP_SECTOR_RADIUS
		echo.sweep_half_angle = GRIP_SECTOR_HALF_ANGLE
	foreground_layer.add_child(echo)
	echo.hitbox_component.damage = get_damage() * ECHO_DAMAGE_RATIO
	# 剑影：同一张挥剑贴图染成淡蓝色
	var echo_texture := echo.get_node_or_null('Texture') as Sprite2D
	if echo_texture != null:
		echo_texture.modulate = ECHO_TINT
	if grip_sword:
		echo.scale = Vector2.ONE * get_range_scale() * ECHO_SCALE
		echo.global_position = player.global_position
	else:
		echo.global_position = player.global_position + direction * distance
		echo.rotation = direction.angle()
		echo.scale = Vector2.ONE * get_range_scale() * ECHO_SCALE


## 每次挥剑按概率在角色位置留下一个影子，冲向最近的敌人补一刀
func maybe_spawn_shadow(player: Node2D) -> void:
	if randf() > SHADOW_CHANCE:
		return
	var shadow = SHADOW_SCENE.instantiate()
	shadow.damage = get_damage() * SHADOW_DAMAGE_RATIO
	var player_texture = player.get_node_or_null('Visuals/PlayerTexture')
	if player_texture != null and player_texture.texture != null:
		shadow.body_texture = player_texture.texture
	var foreground_layer = get_tree().get_first_node_in_group('foreground_layer')
	if foreground_layer == null:
		return
	foreground_layer.add_child(shadow)
	shadow.global_position = player.global_position

## 以基础射程为 1 的缩放系数：1.0 / 1.15 / 1.3 / 1.45
func get_range_scale() -> float:
	return attack_range / BASE_RANGE

## 单发伤害：基础 × 剑伤加成 × 快刃/执剑的倍率
func get_damage() -> float:
	var damage: float = base_damage * additional_damage_percent * GameEvents.all_stats_multiplier * GameEvents.damage_multiplier
	if fast_blade:
		damage *= FAST_BLADE_DAMAGE
	if grip_sword:
		damage *= GRIP_DAMAGE
	return damage

## 鼠标离角色太近时，回退到“最近的敌人”方向，保证总有朝向。
func get_aim_direction(player: Node2D) -> Vector2:
	var mouse_offset: Vector2 = player.get_global_mouse_position() - player.global_position
	if mouse_offset.length_squared() > 4.0:
		return mouse_offset.normalized()
	return AimTargeting.get_aim_direction(player)

## 出手点距离：鼠标在射程内取鼠标距离（可以为 0），超出取射程。
## 执剑（英灵剑式）不走这里：剑固定在角色身上，判定是身前扇形。
func get_attack_distance(player: Node2D) -> float:
	var mouse_offset: Vector2 = player.get_global_mouse_position() - player.global_position
	return minf(mouse_offset.length(), attack_range)

## 按当前攻速强化 + 快刃重算出手间隔
func update_wait_time(current_upgrades: Dictionary) -> void:
	var rate_level := 0
	if current_upgrades.has('sword_rate'):
		rate_level = int(current_upgrades['sword_rate']['quantity'])
	var wait: float = base_wait_time * (1 - rate_level * .1) / GameEvents.get_stats_multiplier(current_upgrades)
	if fast_blade:
		wait /= FAST_BLADE_SPEED
	wait = maxf(wait, MIN_WAIT_TIME)
	timer.wait_time = wait
	timer.start()

func get_quantity(current_upgrades: Dictionary, upgrade_id: String) -> int:
	if not current_upgrades.has(upgrade_id):
		return 0
	return int(current_upgrades[upgrade_id]['quantity'])

func on_ability_upgrade_added(upgrade: AbilityUpgrade, current_upgrades: Dictionary) -> void:
	# 攻击范围：范围强化 × 全属性倍率
	attack_range = BASE_RANGE * (1 + get_quantity(current_upgrades, 'sword_range') * RANGE_BONUS_PER_LEVEL) * GameEvents.get_stats_multiplier(current_upgrades)

	match upgrade.id:
		'sword_rate':
			update_wait_time(current_upgrades)
		'sword_damage':
			additional_damage_percent = 1 + (current_upgrades['sword_damage']['quantity'] * .15)
		'sword_range':
			attack_range = BASE_RANGE * (1 + current_upgrades['sword_range']['quantity'] * RANGE_BONUS_PER_LEVEL)
		'fast_blade':
			fast_blade = get_quantity(current_upgrades, 'fast_blade') > 0
			update_wait_time(current_upgrades)
		'sword_grip':
			grip_sword = get_quantity(current_upgrades, 'sword_grip') > 0
		'shadow':
			has_shadow = get_quantity(current_upgrades, 'shadow') > 0
		'echo':
			has_echo = get_quantity(current_upgrades, 'echo') > 0
