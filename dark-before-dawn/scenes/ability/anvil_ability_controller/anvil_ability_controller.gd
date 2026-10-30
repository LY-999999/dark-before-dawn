extends Node
class_name AnvilAbilityController

## 铁砧：砸向“攻击范围内最近的敌人”；范围内没有敌人时，随机落在攻击范围内。
##
## 强度控制：
##   - 爆炸半径 20，伤害 3，射程 52（比挥剑小一圈）
##   - 追踪落点带 38 的散布，比爆炸+受击半径大，所以会砸偏
##   - 本身不吃剑/斧的伤害加成（改成「武器大师」这张罕见卡来接管）
##   - 「攻击范围」强化对剑和铁砧同时生效
## 斧砧（axe_anvil）拿到之后：铁砧不再单独落地，伤害改由飞斧带出，这个控制器只负责算伤害值。
const BASE_RANGE: float = 52.0
const BASE_DAMAGE: float = 3.0
## 铁砧爆炸半径（场景里 CircleShape2D 的基准值）
const BASE_BLAST_RADIUS: float = 20.0
const RANGE_BONUS_PER_LEVEL: float = 0.15
## 伤害保留一位小数
const DAMAGE_STEP: float = 0.1
## 追踪落点的随机偏移半径（越大越容易砸偏）
const TRACK_SCATTER: float = 38.0
## 随机落点的最近距离（占射程比例），避免每次都砸在自己脚边
const RANDOM_MIN_RATIO: float = 0.4

## 重砧：伤害 +15% / 爆炸半径 +1 每层
const HEAVY_DAMAGE_PER_LEVEL: float = 0.15
const HEAVY_RADIUS_PER_LEVEL: float = 1.0
## 砧用瞄准镜：落点散布缩小到一半
const SCOPE_SCATTER_MULT: float = 0.5
## 史莱姆砧：落地分裂三个小铁砧
const SLIME_SPLIT_COUNT: int = 3
const SLIME_SPLIT_RATIO: float = 0.45
const SLIME_SPLIT_SPREAD: float = 22.0
## 淬火：飞斧每次命中的充能
const QUENCH_PER_HIT: float = 0.10
const QUENCH_MAX: float = 0.80

@export var anvil_ability_scene: PackedScene

@onready var timer: Timer = $Timer 

var attack_range: float = BASE_RANGE
var damage: float = BASE_DAMAGE
## 各强化带来的状态
var heavy_level: int = 0
var scope_owned: bool = false
var slime_owned: bool = false
var quench_owned: bool = false
var merged: bool = false
## 淬火攒下来的下一发加成（0 ~ 0.8）
var quench_charge: float = 0.0

func _ready() -> void:
	timer.timeout.connect(on_timer_timeout)
	GameEvents.ability_upgrade_added.connect(on_ability_upgrade_added)
	refresh_from_state()

func on_timer_timeout() -> void:
	# 城镇等安全区里不进行攻击
	if get_tree().get_first_node_in_group('safe_zone') != null:
		return
	# 斧砧：铁砧已经绑到斧刃上，不再单独落地
	if merged:
		return
	var player = get_tree().get_first_node_in_group('player') as Node2D
	if player == null: return

	var spawn_position = get_landing_position(player)

	var anvil_ability := anvil_ability_scene.instantiate() as AnvilAbility
	var foreground_layer = get_tree().get_first_node_in_group('foreground_layer')
	if foreground_layer == null:
		return

	var drop_damage: float = damage * (1.0 + quench_charge)
	# 史莱姆砧：落地后分裂三块小铁砧
	anvil_ability.split_on_land = slime_owned
	anvil_ability.split_damage = drop_damage * SLIME_SPLIT_RATIO
	anvil_ability.split_scale = SLIME_SPLIT_RATIO
	anvil_ability.split_spread = SLIME_SPLIT_SPREAD

	foreground_layer.add_child(anvil_ability)
	anvil_ability.global_position = spawn_position
	anvil_ability.hitbox_component.damage = drop_damage
	# 攻击范围越大，铁砧本身（连同爆炸判定圈）一起放大
	anvil_ability.scale = Vector2.ONE * get_range_scale()
	set_blast_radius(anvil_ability, BASE_BLAST_RADIUS + HEAVY_RADIUS_PER_LEVEL * float(heavy_level))
	# 淬火充能只在这一次落地生效
	quench_charge = 0.0

## 爆炸判定圈半径（节点会被 range_scale 整体放大，所以这里传的是局部值）
func set_blast_radius(anvil_ability: AnvilAbility, radius: float) -> void:
	var hitbox := anvil_ability.get_node_or_null('HitboxComponent')
	if hitbox == null:
		return
	var collision := hitbox.get_node_or_null('Collision') as CollisionShape2D
	if collision == null:
		return
	var circle := CircleShape2D.new()
	circle.radius = radius
	collision.shape = circle

## 以基础射程为 1 的缩放系数：1.0 / 1.15 / 1.3 / 1.45
func get_range_scale() -> float:
	return attack_range / BASE_RANGE

## 落点：范围内最近的敌人（带偏移，可能砸偏）；没有敌人就在攻击范围内随机挑一个位置。
func get_landing_position(player: Node2D) -> Vector2:
	var target := get_nearest_enemy(player)
	if target != null:
		return target.global_position + get_hit_scatter()
	return get_random_position(player)

## 追踪的散布：半径取平方根，让落点在圆内按面积均匀分布。
## 「砧用瞄准镜」把散布缩小一半。
func get_hit_scatter() -> Vector2:
	var scatter: float = TRACK_SCATTER
	if scope_owned:
		scatter *= SCOPE_SCATTER_MULT
	return get_random_direction() * sqrt(randf()) * scatter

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

## 铁砧伤害 = 基础 3 × 重砧（+15%/层）× 武器大师（别的武器加成 ×45%）× 全属性 × 献祭
func compute_damage(upgrades: Dictionary) -> float:
	var master_mult: float = 1.0
	if GameEvents.has_weapon_master(upgrades):
		master_mult = GameEvents.get_weapon_multiplier(upgrades, 0.0)
	var heavy_mult: float = 1.0 + HEAVY_DAMAGE_PER_LEVEL * float(heavy_level)
	return snappedf(
		BASE_DAMAGE * heavy_mult * master_mult * GameEvents.get_stats_multiplier(upgrades) * GameEvents.damage_multiplier,
		DAMAGE_STEP
	)

## 飞斧命中时调用（淬火充能）
## 斧砧合体后铁砧不再单独落地，充能改为由「下一次投掷」消耗（见 consume_quench）。
func on_axe_hit() -> void:
	if not quench_owned:
		return
	quench_charge = minf(quench_charge + QUENCH_PER_HIT, QUENCH_MAX)

## 斧砧合体后：斧砧飞出的一瞬间把充能清空（伤害已经在投掷时结算进去了）
func consume_quench() -> void:
	quench_charge = 0.0

## 斧砧要把铁砧伤害叠加到飞斧上时读这个值（含淬火充能）
func get_current_damage() -> float:
	return damage * (1.0 + quench_charge)

func get_quantity(upgrades: Dictionary, upgrade_id: String) -> int:
	if not upgrades.has(upgrade_id):
		return 0
	return int(upgrades[upgrade_id]['quantity'])

func refresh_from_upgrades(upgrades: Dictionary) -> void:
	heavy_level = get_quantity(upgrades, 'anvil_heavy')
	scope_owned = get_quantity(upgrades, 'anvil_scope') > 0
	slime_owned = get_quantity(upgrades, 'slime_anvil') > 0
	quench_owned = get_quantity(upgrades, 'quench') > 0
	merged = get_quantity(upgrades, 'axe_anvil') > 0
	attack_range = BASE_RANGE * (1 + get_quantity(upgrades, 'sword_range') * RANGE_BONUS_PER_LEVEL) * GameEvents.get_stats_multiplier(upgrades)
	damage = compute_damage(upgrades)

func on_ability_upgrade_added(upgrade: AbilityUpgrade, current_upgrades: Dictionary) -> void:
	refresh_from_upgrades(current_upgrades)

## 铁砧可能在其它强化已经加过点之后才拿到，这里按当前状态补一次。
func refresh_from_state() -> void:
	var manager := get_upgrade_manager()
	if manager == null:
		return
	refresh_from_upgrades(manager.current_upgrades)

func get_upgrade_manager() -> UpgradeManager:
	var scene := get_tree().current_scene
	if scene == null:
		return null
	return scene.find_child("UpgradeManager", true, false) as UpgradeManager
