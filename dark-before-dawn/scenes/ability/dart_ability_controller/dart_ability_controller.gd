extends Node

## 「飞镖」：每隔一段时间朝「最近的敌人」丢出一把飞镖
const INTERVAL: float = 2.0
const DART_DAMAGE: float = 3.0
## 没有敌人时退化成朝鼠标方向
const SEEK_RANGE: float = 420.0
## 飞镖同样继承 1/3 的剑伤加成
const DAMAGE_INHERIT := 1.0 / 3.0

@export var dart_scene: PackedScene

@onready var timer: Timer = $Timer

var sword_damage_bonus: float = 0.0
## 最近一次的强化表（武器大师要用）
var current_upgrades: Dictionary = {}

func _ready() -> void:
	timer.wait_time = INTERVAL
	timer.timeout.connect(on_timer_timeout)
	GameEvents.ability_upgrade_added.connect(on_ability_upgrade_added)
	refresh_from_state()

func on_timer_timeout() -> void:
	# 城镇等安全区里不出手
	if get_tree().get_first_node_in_group('safe_zone') != null:
		return

	var player = get_tree().get_first_node_in_group('player') as Node2D
	if player == null or dart_scene == null:
		return
	var foreground_layer = get_tree().get_first_node_in_group('foreground_layer')
	if foreground_layer == null:
		return

	var direction: Vector2 = get_aim_direction(player)

	var dart = dart_scene.instantiate()
	dart.direction = direction
	dart.damage = DART_DAMAGE * get_damage_multiplier() * GameEvents.all_stats_multiplier * GameEvents.damage_multiplier
	foreground_layer.add_child(dart)
	dart.global_position = player.global_position + direction * 10.0


## 伤害倍率：默认继承 1/3 剑伤；有「武器大师」时改成剑伤/斧伤各按 45% 传递过来
func get_damage_multiplier() -> float:
	if GameEvents.has_weapon_master(current_upgrades):
		return GameEvents.get_weapon_multiplier(current_upgrades, 0.0)
	return 1.0 + sword_damage_bonus * DAMAGE_INHERIT


## 自动锁定最近的敌人；范围内没有敌人时才退回鼠标方向
func get_aim_direction(player: Node2D) -> Vector2:
	var nearest: Node2D = null
	var best_distance: float = SEEK_RANGE * SEEK_RANGE
	for node in get_tree().get_nodes_in_group('enemy'):
		var enemy := node as Node2D
		if enemy == null or not is_instance_valid(enemy):
			continue
		if enemy.has_meta('knocked_out'):
			continue
		var distance: float = player.global_position.distance_squared_to(enemy.global_position)
		if distance < best_distance:
			best_distance = distance
			nearest = enemy
	if nearest != null:
		var to_target: Vector2 = nearest.global_position - player.global_position
		if to_target.length_squared() > 1.0:
			return to_target.normalized()

	var mouse_offset: Vector2 = player.get_global_mouse_position() - player.global_position
	if mouse_offset.length_squared() > 4.0:
		return mouse_offset.normalized()
	return AimTargeting.get_aim_direction(player)


func on_ability_upgrade_added(upgrade: AbilityUpgrade, current_upgrades: Dictionary) -> void:
	self.current_upgrades = current_upgrades
	if upgrade.id == 'sword_damage':
		sword_damage_bonus = current_upgrades['sword_damage']['quantity'] * .15
## 武器可能在剑伤已经加过点之后才拿到，这里补一次初始值
func refresh_from_state() -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var manager := scene.find_child('UpgradeManager', true, false) as UpgradeManager
	if manager == null:
		return
	var upgrades: Dictionary = manager.current_upgrades
	current_upgrades = upgrades
	if upgrades.has('sword_damage'):
		sword_damage_bonus = int(upgrades['sword_damage']['quantity']) * .15
