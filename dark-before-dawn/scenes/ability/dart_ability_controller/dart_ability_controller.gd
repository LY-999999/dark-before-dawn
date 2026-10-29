extends Node

## 「飞镖」：每隔一段时间朝鼠标方向丢出一把飞镖
const INTERVAL: float = 2.0
const DART_DAMAGE: float = 3.0
## 飞镖同样继承 1/3 的剑伤加成
const DAMAGE_INHERIT := 1.0 / 3.0

@export var dart_scene: PackedScene

@onready var timer: Timer = $Timer

var sword_damage_bonus: float = 0.0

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

	var mouse_offset: Vector2 = player.get_global_mouse_position() - player.global_position
	var direction: Vector2 = mouse_offset.normalized() if mouse_offset.length_squared() > 4.0 \
		else AimTargeting.get_aim_direction(player)

	var dart = dart_scene.instantiate()
	dart.direction = direction
	dart.damage = DART_DAMAGE * (1.0 + sword_damage_bonus * DAMAGE_INHERIT) * GameEvents.all_stats_multiplier * GameEvents.damage_multiplier
	foreground_layer.add_child(dart)
	dart.global_position = player.global_position + direction * 10.0


func on_ability_upgrade_added(upgrade: AbilityUpgrade, current_upgrades: Dictionary) -> void:
	if upgrade.id == 'sword_damage':
		sword_damage_bonus = current_upgrades['sword_damage']['quantity'] * .15
## 武器可能在剑伤已经加过点之后才拿到，这里补一次初始值
func refresh_from_state() -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var manager := scene.find_child('UpgradeManager', true, false)
	if manager == null:
		return
	var upgrades: Dictionary = manager.current_upgrades
	if upgrades.has('sword_damage'):
		sword_damage_bonus = int(upgrades['sword_damage']['quantity']) * .15
