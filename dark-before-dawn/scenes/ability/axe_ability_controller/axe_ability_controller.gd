extends Node

@export var axe_ability_scene: PackedScene

@onready var timer: Timer = $Timer

var base_damage = 10
var additional_damage_percent = 1

func _ready() -> void:
	timer.timeout.connect(on_timer_timeout)
	GameEvents.ability_upgrade_added.connect(on_ability_upgrade_added)
	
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
	axe_instance.hitbox_component.damage = base_damage * additional_damage_percent * GameEvents.all_stats_multiplier

func on_ability_upgrade_added(upgrade: AbilityUpgrade, current_upgrades: Dictionary) -> void:
	match upgrade.id:
		'axe_damage':
			additional_damage_percent = 1 + (current_upgrades['axe_damage']['quantity'] * .1)
	
