extends Node
class_name AxeAbilityController

## 飞斧：基础 6 伤害 / 3 秒，螺旋外飞两圈。
## 强化：
##   磨刀石（axe_damage）—— 斧伤每层 +12%
##   双斧（axe_double）—— 一次多丢一把
##   回旋斧（axe_return）—— 到最大半径后收回，返回段 60%/层
##   自瞄（axe_homing）—— 前半程朝附近敌人缓慢转向
##   武器大师（weapon_master）—— 别的武器的伤害加成按 45% 传递过来
##   斧砧（axe_anvil）—— 铁砧绑到斧刃上：整体放大 1.42 倍、斧与砧伤害各 ×1.45
##   淬火（quench）—— 每次命中给下一发铁砧充能
const ATTACK_INTERVAL := 3.0
## 没有「武器大师」时，飞斧继承 1/3 的剑伤加成
const SWORD_INHERIT := 1.0 / 3.0
const BASE_DAMAGE := 6.0
## 双斧：每层多一把（目前 1 层 → 2 把）
const EXTRA_AXES_PER_LEVEL: int = 1
## 回旋斧：返回段伤害比例，每层 +60%
const RETURN_RATIO_PER_LEVEL: float = 0.6
## 斧砧：伤害加成与整体放大分开调，避免又大又疼
const MERGE_DAMAGE_BONUS: float = 1.45
const MERGE_SCALE: float = 1.42
const MERGE_SCOPE_SCALE: float = 1.25
const MERGE_ANVIL_OVERLAY: float = 0.55
## 斧砧分裂的小斧伤害比例
const MERGE_SPLIT_RATIO: float = 0.45
## 「影斧」：飞斧命中敌人时留下影子的概率
const SHADOW_AXE_CHANCE: float = 0.25
## 影斧要把影子交给挥剑控制器生成，用脚本类型认人（常驻的剑控制器没有元数据）
const SWORD_CONTROLLER_SCRIPT := preload('res://scenes/ability/sword_ability_controller/sword_ability_controller.gd')

@export var axe_ability_scene: PackedScene

@onready var timer: Timer = $Timer

var upgrades: Dictionary = {}
var axe_level: int = 0
var return_level: int = 0
var double_level: int = 0
var homing_owned: bool = false
var merged: bool = false
var scope_owned: bool = false
var slime_owned: bool = false
var quench_owned: bool = false
var shadow_axe_owned: bool = false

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

	var count: int = 1 + EXTRA_AXES_PER_LEVEL * double_level
	var base_direction: Vector2 = AimTargeting.get_aim_direction(player)
	var hit_damage: float = get_hit_damage()
	var hit_callback: Callable = get_hit_callback()

	for i in count:
		var axe_instance := axe_ability_scene.instantiate() as AxeAbility
		var direction: Vector2 = base_direction
		if count > 1:
			direction = base_direction.rotated(TAU * float(i) / float(count))
		axe_instance.start_direction = direction
		axe_instance.forward_damage = hit_damage
		axe_instance.return_ratio = RETURN_RATIO_PER_LEVEL * float(return_level)
		axe_instance.homing_enabled = homing_owned
		axe_instance.on_hit = hit_callback
		# 斧砧：铁砧贴图叠到斧刃上，整体放大
		axe_instance.carry_anvil = merged
		axe_instance.anvil_overlay_scale = MERGE_ANVIL_OVERLAY
		axe_instance.size_multiplier = get_merge_scale() if merged else 1.0
		# 斧砧 + 史莱姆砧：第一次接触敌人分裂三把小斧
		axe_instance.split_on_first_hit = merged and slime_owned
		axe_instance.split_damage = hit_damage * MERGE_SPLIT_RATIO
		# 影斧：命中时按概率在斧的位置留下影子
		axe_instance.shadow_chance = SHADOW_AXE_CHANCE if shadow_axe_owned else 0.0
		axe_instance.shadow_spawner = get_shadow_spawner()

		foreground.add_child(axe_instance)
		axe_instance.global_position = player.global_position

	# 斧砧 + 淬火：铁砧不再单独落地，改为这次投掷吃掉攒下的充能
	if merged and quench_owned:
		var anvil := get_anvil_controller()
		if anvil != null:
			anvil.consume_quench()

## 斧砧状态下飞斧的整体尺寸（拿到砧用瞄准镜再放大一圈）
func get_merge_scale() -> float:
	var value: float = MERGE_SCALE
	if scope_owned:
		value *= MERGE_SCOPE_SCALE
	return value

## 一次飞斧命中造成的伤害（斧砧时叠加铁砧那一份）
func get_hit_damage() -> float:
	var damage: float = get_axe_damage()
	if not merged:
		return damage
	var anvil := get_anvil_controller()
	if anvil == null:
		return damage * MERGE_DAMAGE_BONUS
	return damage * MERGE_DAMAGE_BONUS + anvil.get_current_damage() * MERGE_DAMAGE_BONUS

## 飞斧本体伤害：斧伤 ×（1 + 1/3 剑伤）；有武器大师时改为互相传递 45%
func get_axe_damage() -> float:
	var axe_bonus: float = GameEvents.get_weapon_damage_bonus(upgrades, 'axe_damage', GameEvents.AXE_DAMAGE_PER_LEVEL)
	var sword_bonus: float = GameEvents.get_weapon_damage_bonus(upgrades, 'sword_damage', GameEvents.SWORD_DAMAGE_PER_LEVEL)
	var mult: float
	if GameEvents.has_weapon_master(upgrades):
		mult = GameEvents.get_weapon_multiplier(upgrades, axe_bonus)
	else:
		mult = (1.0 + axe_bonus) * (1.0 + sword_bonus * SWORD_INHERIT)
	return BASE_DAMAGE * mult * GameEvents.all_stats_multiplier * GameEvents.damage_multiplier

## 命中回调：淬火充能交给铁砧控制器
func get_hit_callback() -> Callable:
	if not quench_owned:
		return Callable()
	var anvil := get_anvil_controller()
	if anvil == null:
		return Callable()
	return anvil.on_axe_hit

func get_anvil_controller() -> AnvilAbilityController:
	var parent := get_parent()
	if parent == null:
		return null
	for child in parent.get_children():
		if child.has_meta('ability_upgrade_id') and child.get_meta('ability_upgrade_id') == 'anvil':
			return child
	return null

## 「影斧」：影子本体归挥剑控制器管，这里拿到它的生成接口
func get_shadow_spawner() -> Callable:
	var sword := get_sword_controller()
	if sword == null:
		return Callable()
	return sword.spawn_shadow_at

func get_sword_controller() -> Node:
	var parent := get_parent()
	if parent == null:
		return null
	for child in parent.get_children():
		# 场景里常驻的挥剑控制器没有 ability_upgrade_id 元数据，所以按脚本类型兜底
		if child.get_script() == SWORD_CONTROLLER_SCRIPT:
			return child
		if child.has_meta('ability_upgrade_id') and child.get_meta('ability_upgrade_id') == 'sword':
			return child
	return null

func on_ability_upgrade_added(upgrade: AbilityUpgrade, current_upgrades: Dictionary) -> void:
	refresh_from_upgrades(current_upgrades)

func refresh_from_upgrades(current_upgrades: Dictionary) -> void:
	upgrades = current_upgrades
	axe_level = get_quantity(current_upgrades, 'axe_damage')
	return_level = get_quantity(current_upgrades, 'axe_return')
	double_level = get_quantity(current_upgrades, 'axe_double')
	homing_owned = get_quantity(current_upgrades, 'axe_homing') > 0
	merged = get_quantity(current_upgrades, 'axe_anvil') > 0
	scope_owned = get_quantity(current_upgrades, 'anvil_scope') > 0
	slime_owned = get_quantity(current_upgrades, 'slime_anvil') > 0
	quench_owned = get_quantity(current_upgrades, 'quench') > 0
	shadow_axe_owned = get_quantity(current_upgrades, 'shadow_axe') > 0

func get_quantity(current_upgrades: Dictionary, upgrade_id: String) -> int:
	if not current_upgrades.has(upgrade_id):
		return 0
	return int(current_upgrades[upgrade_id]['quantity'])

## 武器可能在强化已经加过点之后才拿到，这里补一次初始值
func refresh_from_state() -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var manager := scene.find_child('UpgradeManager', true, false) as UpgradeManager
	if manager == null:
		return
	refresh_from_upgrades(manager.current_upgrades)
