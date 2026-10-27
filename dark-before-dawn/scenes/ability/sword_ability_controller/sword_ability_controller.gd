extends Node

## 挥剑：在“鼠标指定的位置”出手。
## 鼠标到角色的距离就是出手距离，上限是射程：
##   - 鼠标在射程内：直接砍向鼠标所在位置（可以贴着角色身上挥，打近身怪）
##   - 鼠标超出射程：砍在射程边缘
const BASE_RANGE: float = 70.0
const RANGE_BONUS_PER_LEVEL: float = 0.15

@export var sword_ability: PackedScene

@onready var timer: Timer = $Timer

var base_damage = 5
var additional_damage_percent = 1
var base_wait_time: float
var attack_range: float = BASE_RANGE

func _ready():
	base_wait_time = timer.wait_time
	timer.timeout.connect(on_timer_timeout)
	GameEvents.ability_upgrade_added.connect(on_ability_upgrade_added)

func on_timer_timeout():
	var player = get_tree().get_first_node_in_group('player') as Node2D
	if player == null:
		return

	var aim_direction := get_aim_direction(player)
	var attack_distance := get_attack_distance(player)
	var sword_instance = sword_ability.instantiate() as SwordAbility
	var foreground_layer = get_tree().get_first_node_in_group('foreground_layer')
	foreground_layer.add_child(sword_instance)
	sword_instance.hitbox_component.damage = base_damage * additional_damage_percent
	sword_instance.global_position = player.global_position + (aim_direction * attack_distance)
	sword_instance.rotation = aim_direction.angle()
	# 攻击范围越大，剑本身（连同伤害判定框）一起放大
	sword_instance.scale = Vector2.ONE * get_range_scale()

## 以基础射程为 1 的缩放系数：1.0 / 1.15 / 1.3 / 1.45
func get_range_scale() -> float:
	return attack_range / BASE_RANGE

## 鼠标离角色太近时，回退到“最近的敌人”方向，保证总有朝向。
func get_aim_direction(player: Node2D) -> Vector2:
	var mouse_offset: Vector2 = player.get_global_mouse_position() - player.global_position
	if mouse_offset.length_squared() > 4.0:
		return mouse_offset.normalized()
	return AimTargeting.get_aim_direction(player)

## 出手点距离：鼠标在射程内取鼠标距离（可以为 0，也就是贴着角色身上挥），超出取射程。
func get_attack_distance(player: Node2D) -> float:
	var mouse_offset: Vector2 = player.get_global_mouse_position() - player.global_position
	return minf(mouse_offset.length(), attack_range)

## 鼠标离角色太近时，回退到“最近的敌人”方向，保证总有朝向。
func get_aim_direction(player: Node2D) -> Vector2:
	var mouse_offset: Vector2 = player.get_global_mouse_position() - player.global_position
	if mouse_offset.length_squared() > 4.0:
		return mouse_offset.normalized()
	return AimTargeting.get_aim_direction(player)

## 出手点距离：鼠标在射程内取鼠标距离（可以为 0，也就是贴着角色身上挥），超出取射程。
func get_attack_distance(player: Node2D) -> float:
	var mouse_offset: Vector2 = player.get_global_mouse_position() - player.global_position
	return minf(mouse_offset.length(), attack_range)

func on_ability_upgrade_added(upgrade: AbilityUpgrade, current_upgrades: Dictionary) -> void:
	match upgrade.id:
		'sword_rate':
			var percent_reduction = current_upgrades['sword_rate']['quantity'] * .1
			timer.wait_time = base_wait_time * (1 - percent_reduction)
			timer.start()
		'sword_damage':
			additional_damage_percent = 1 + (current_upgrades['sword_damage']['quantity'] * .15)
		'sword_range':
			attack_range = BASE_RANGE * (1 + current_upgrades['sword_range']['quantity'] * RANGE_BONUS_PER_LEVEL)
