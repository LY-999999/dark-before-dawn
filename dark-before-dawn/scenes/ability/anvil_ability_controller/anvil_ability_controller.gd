extends Node

## 铁砧：砸向“攻击范围内最近的敌人”；范围内没有敌人时，随机落在攻击范围内。
##
## 强度控制：
##   - 爆炸半径 20，伤害 3，出手间隔 0.8 秒，射程 52（比挥剑小一圈）
##   - 追踪落点带 38 的散布，比爆炸+受击半径大，所以会砸偏
##   - 伤害成长：吃“剑击伤害”“飞斧伤害”的加成，但只吃一半
##     （剑每级 +15% → 铁砧 +7.5%；斧每级 +10% → 铁砧 +5%）
##   - “攻击范围”强化对剑和铁砧同时生效
const BASE_RANGE: float = 52.0
const BASE_DAMAGE: float = 3.0
const RANGE_BONUS_PER_LEVEL: float = 0.15
## 铁砧从剑/斧伤害加成里继承的比例（卡面文案写“同时强化铁砧”，数值按 50%）
const DAMAGE_INHERIT: float = 0.5
const SWORD_DAMAGE_PER_LEVEL: float = 0.15
const AXE_DAMAGE_PER_LEVEL: float = 0.10
## 伤害保留一位小数
const DAMAGE_STEP: float = 0.1
## 追踪落点的随机偏移半径（越大越容易砸偏）
const TRACK_SCATTER: float = 38.0
## 随机落点的最近距离（占射程比例），避免每次都砸在自己脚边
const RANDOM_MIN_RATIO: float = 0.4

@export var anvil_ability_scene: PackedScene

@onready var timer: Timer = $Timer 

var attack_range: float = BASE_RANGE
var damage: float = BASE_DAMAGE

func _ready() -> void:
	timer.timeout.connect(on_timer_timeout)
	GameEvents.ability_upgrade_added.connect(on_ability_upgrade_added)
	refresh_from_state()

func on_timer_timeout() -> void:
	# 城镇等安全区里不进行攻击
	if get_tree().get_first_node_in_group('safe_zone') != null:
		return
	var player = get_tree().get_first_node_in_group('player') as Node2D
	if player == null: return

	var spawn_position = get_landing_position(player)

	var anvil_ability = anvil_ability_scene.instantiate()
	var foreground_layer = get_tree().get_first_node_in_group('foreground_layer')
	if foreground_layer == null:
		return
	foreground_layer.add_child(anvil_ability)
	anvil_ability.global_position = spawn_position
	anvil_ability.hitbox_component.damage = damage
	# 攻击范围越大，铁砧本身（连同爆炸判定圈）一起放大
	anvil_ability.scale = Vector2.ONE * get_range_scale()

## 以基础射程为 1 的缩放系数：1.0 / 1.15 / 1.3 / 1.45
func get_range_scale() -> float:
	return attack_range / BASE_RANGE

## 落点：范围内最近的敌人（带偏移，可能砸偏）；没有敌人就在攻击范围内随机挑一个位置。
func get_landing_position(player: Node2D) -> Vector2:
	var target := get_nearest_enemy(player)
	if target != null:
		return target.global_position + get_hit_scatter()
	return get_random_position(player)

## 追踪的散布：半径取平方根，让落点在圆内按面积均匀分布，
## 命中率约为 (爆炸半径 + 敌人受击半径) / TRACK_SCATTER 的平方。
func get_hit_scatter() -> Vector2:
	return get_random_direction() * sqrt(randf()) * TRACK_SCATTER

## 只在攻击范围内找最近的敌人。
func get_nearest_enemy(player: Node2D) -> Node2D:
	var closest_enemy: Node2D = null
	var closest_distance_squared: float = attack_range * attack_range
	for node in get_tree().get_nodes_in_group("enemy"):
		var enemy := node as Node2D
		if enemy == null:
			continue
		var distance_squared: float = player.global_position.distance_squared_to(enemy.global_position)
		if distance_squared < closest_distance_squared:
			closest_enemy = enemy
			closest_distance_squared = distance_squared
	return closest_enemy

## 攻击范围内随机取一点，遇到墙体就落在挡板前。
func get_random_position(player: Node2D) -> Vector2:
	var distance := randf_range(attack_range * RANDOM_MIN_RATIO, attack_range)
	var candidate: Vector2 = player.global_position + get_random_direction() * distance

	var query_parameters = PhysicsRayQueryParameters2D.create(
			player.global_position,
			candidate,
			1 #Layer Mask Bit
		)
	var result = get_tree().root.world_2d.direct_space_state.intersect_ray(query_parameters)
	if !result.is_empty():
		return result['position']
	return candidate

func get_random_direction() -> Vector2:
	return Vector2.RIGHT.rotated(randf() * TAU)

## 铁砧伤害 = 基础伤害 ×（1 + 剑/斧伤害加成之和 × 50%），保留一位小数。
func compute_damage(upgrades: Dictionary) -> float:
	var sword_bonus := get_quantity(upgrades, 'sword_damage') * SWORD_DAMAGE_PER_LEVEL
	var axe_bonus := get_quantity(upgrades, 'axe_damage') * AXE_DAMAGE_PER_LEVEL
	var multiplier := 1.0 + (sword_bonus + axe_bonus) * DAMAGE_INHERIT
	return snappedf(BASE_DAMAGE * multiplier * GameEvents.get_stats_multiplier(upgrades) * GameEvents.damage_multiplier, DAMAGE_STEP)

func get_quantity(upgrades: Dictionary, upgrade_id: String) -> int:
	if not upgrades.has(upgrade_id):
		return 0
	return int(upgrades[upgrade_id]['quantity'])

func on_ability_upgrade_added(upgrade: AbilityUpgrade, current_upgrades: Dictionary) -> void:
	match upgrade.id:
		'sword_range':
			attack_range = BASE_RANGE * (1 + get_quantity(current_upgrades, 'sword_range') * RANGE_BONUS_PER_LEVEL) * GameEvents.get_stats_multiplier(current_upgrades)
			damage = compute_damage(current_upgrades)
		'sword_damage', 'axe_damage', 'protein', 'nine_dragons':
			attack_range = BASE_RANGE * (1 + get_quantity(current_upgrades, 'sword_range') * RANGE_BONUS_PER_LEVEL) * GameEvents.get_stats_multiplier(current_upgrades)
			damage = compute_damage(current_upgrades)

## 铁砧可能在其它强化已经加过点之后才拿到，这里按当前状态补一次。
func refresh_from_state() -> void:
	var manager := get_upgrade_manager()
	if manager == null:
		return
	var upgrades: Dictionary = manager.current_upgrades
	attack_range = BASE_RANGE * (1 + get_quantity(upgrades, 'sword_range') * RANGE_BONUS_PER_LEVEL) * GameEvents.get_stats_multiplier(upgrades)
	damage = compute_damage(upgrades)

func get_upgrade_manager() -> UpgradeManager:
	var scene := get_tree().current_scene
	if scene == null:
		return null
	return scene.find_child("UpgradeManager", true, false) as UpgradeManager
