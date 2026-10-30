extends Node

@export var axe_ability_scene: PackedScene

@onready var timer: Timer = $Timer

## 飞斧：基础 6 伤害 / 3 秒，并继承 1/3 的剑伤加成
const ATTACK_INTERVAL := 3.0
const DAMAGE_INHERIT := 1.0 / 3.0

var base_damage = 6
var additional_damage_percent = 1
var sword_damage_bonus: float = 0.0

func _ready() -> void:
	timer.wait_time = ATTACK_INTERVAL
	timer.timeout.connect(on_timer_timeout)
	GameEvents.ability_upgrade_added.connect(on_ability_upgrade_added)
	refresh_from_state()
	
func on_timer_timeout() -> void:
	# 城镇等安全区里不进行攻击
	if get_tree().get_first_node_in_group('safe_zone') != null:
		return
	var player = get_tree().get_first_node_in_group('player') as Node2D
	if player == null: return
	
	var foreground = get_tree().get_first_node_in_group('foreground_layer') as Node2D
	if foreground == null: return
	
	var axe_instance = axe_ability_scene.instantiate() as Node2D
	axe_instance.start_direction = AimTargeting.get_aim_direction(player)
	foreground.add_child(axe_instance)
	
	axe_instance.global_position = player.global_position
	var inherit: float = 1.0 + sword_damage_bonus * DAMAGE_INHERIT
	axe_instance.hitbox_component.damage = base_damage * additional_damage_percent * inherit * GameEvents.all_stats_multiplier * GameEvents.damage_multiplier

func on_ability_upgrade_added(upgrade: AbilityUpgrade, current_upgrades: Dictionary) -> void:
	match upgrade.id:
		'axe_damage':
			additional_damage_percent = 1 + (current_upgrades['axe_damage']['quantity'] * .1)
		'sword_damage':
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
	if upgrades.has('sword_damage'):
		sword_damage_bonus = int(upgrades['sword_damage']['quantity']) * .15
