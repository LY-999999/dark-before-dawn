extends Node

## 挥剑：在“鼠标指定的位置”出手。
## 鼠标到角色的距离就是出手距离，上限是射程：
##   - 鼠标在射程内：直接砍向鼠标所在位置（可以贴着角色身上挥，打近身怪）
##   - 鼠标超出射程：砍在射程边缘
##
## 两张特殊卡会改写这套行为：
##   - 「快刃」（稀有）：攻速大幅提升、伤害降低
##   - 「执剑」（罕见）：剑变巨大、伤害提升，但只能朝身前挥，鼠标只改方向
const BASE_RANGE: float = 70.0
const RANGE_BONUS_PER_LEVEL: float = 0.15

## 快刃：攻速 ×1.6、伤害 ×0.8
const FAST_BLADE_SPEED: float = 1.6
const FAST_BLADE_DAMAGE: float = 0.8

## 执剑：剑 ×2、伤害 ×1.4，出手点固定在身前
const GRIP_SCALE: float = 2.0
const GRIP_DAMAGE: float = 1.4
const GRIP_FORWARD_OFFSET: float = 12.0

@export var sword_ability: PackedScene

@onready var timer: Timer = $Timer

var base_damage = 5
var additional_damage_percent = 1
var base_wait_time: float
var attack_range: float = BASE_RANGE

var fast_blade: bool = false
var grip_sword: bool = false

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
	sword_instance.hitbox_component.damage = get_damage()
	sword_instance.global_position = player.global_position + (aim_direction * attack_distance)
	sword_instance.rotation = aim_direction.angle()
	# 攻击范围越大剑越大；执剑再翻一倍（判定框跟着放大）
	sword_instance.scale = Vector2.ONE * get_sword_scale()

## 以基础射程为 1 的缩放系数：1.0 / 1.15 / 1.3 / 1.45，执剑时再 ×2
func get_range_scale() -> float:
	return attack_range / BASE_RANGE

func get_sword_scale() -> float:
	return get_range_scale() * (GRIP_SCALE if grip_sword else 1.0)

## 单发伤害：基础 × 剑伤加成 × 快刃/执剑的倍率
func get_damage() -> float:
	var damage: float = base_damage * additional_damage_percent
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

## 出手点距离：鼠标在射程内取鼠标距离（可以为 0），超出取射程；
## 执剑之后固定在身前一小段，鼠标只决定朝向。
func get_attack_distance(player: Node2D) -> float:
	if grip_sword:
		return GRIP_FORWARD_OFFSET
	var mouse_offset: Vector2 = player.get_global_mouse_position() - player.global_position
	return minf(mouse_offset.length(), attack_range)

## 按当前攻速强化 + 快刃重算出手间隔
func update_wait_time(current_upgrades: Dictionary) -> void:
	var rate_level := 0
	if current_upgrades.has('sword_rate'):
		rate_level = int(current_upgrades['sword_rate']['quantity'])
	var wait: float = base_wait_time * (1 - rate_level * .1)
	if fast_blade:
		wait /= FAST_BLADE_SPEED
	timer.wait_time = wait
	timer.start()

func get_quantity(current_upgrades: Dictionary, upgrade_id: String) -> int:
	if not current_upgrades.has(upgrade_id):
		return 0
	return int(current_upgrades[upgrade_id]['quantity'])

func on_ability_upgrade_added(upgrade: AbilityUpgrade, current_upgrades: Dictionary) -> void:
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
