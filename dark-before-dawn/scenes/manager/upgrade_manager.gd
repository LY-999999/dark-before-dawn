extends Node

# --- 稀有度权重（之后可按需要调整） ---------------------------------------
## 普通 / 稀有 / 罕见 的常规出现权重
const RARITY_WEIGHTS := {
	AbilityUpgrade.Rarity.COMMON: 78,
	AbilityUpgrade.Rarity.RARE: 19,
	AbilityUpgrade.Rarity.EPIC: 3,
}

## 击败精英 / Boss 之后的下一次升级：稀有度整体上移，并且保底一张稀有以上
const RARITY_WEIGHTS_BOOSTED := {
	AbilityUpgrade.Rarity.COMMON: 25,
	AbilityUpgrade.Rarity.RARE: 50,
	AbilityUpgrade.Rarity.EPIC: 25,
}

## 铁砧在稀有池里的权重（比飞斧更少见）
const ANVIL_WEIGHT: int = 3

@export var experience_manager: ExperienceManager
@export var upgrade_screen_scene: PackedScene

var current_upgrades = {}
var upgrade_pool: WeightedTable = WeightedTable.new()
## 下一次升级是否享受“击败精英/Boss”的稀有度加成
var pity_pending: bool = false

var upgrade_anvil = preload('res://resources/upgrades/anvil.tres')
var upgrade_axe = preload('res://resources/upgrades/axe.tres')
var upgrade_axe_damage = preload('res://resources/upgrades/axe_damage.tres')
var upgrade_sword_rate = preload('res://resources/upgrades/sword_rate.tres')
var upgrade_sword_damage = preload('res://resources/upgrades/sword_damage.tres')
var upgrade_sword_range = preload('res://resources/upgrades/sword_range.tres')
var upgrade_player_speed = preload('res://resources/upgrades/player_speed.tres')
var upgrade_fast_blade = preload('res://resources/upgrades/fast_blade.tres')
var upgrade_sword_grip = preload('res://resources/upgrades/sword_grip.tres')
var upgrade_shadow = preload('res://resources/upgrades/shadow.tres')
var upgrade_heal = preload('res://resources/upgrades/heal.tres')
var upgrade_dart = preload('res://resources/upgrades/dart.tres')
var upgrade_bleed = preload('res://resources/upgrades/bleed.tres')

func _ready():
	upgrade_pool.add_item(upgrade_axe, 10)
	upgrade_pool.add_item(upgrade_anvil, ANVIL_WEIGHT)
	upgrade_pool.add_item(upgrade_sword_rate, 10)
	upgrade_pool.add_item(upgrade_sword_damage, 10)
	upgrade_pool.add_item(upgrade_sword_range, 10)
	upgrade_pool.add_item(upgrade_player_speed, 5)
	upgrade_pool.add_item(upgrade_fast_blade, 10)
	upgrade_pool.add_item(upgrade_sword_grip, 10)
	upgrade_pool.add_item(upgrade_shadow, 10)
	upgrade_pool.add_item(upgrade_heal, 8)
	upgrade_pool.add_item(upgrade_dart, 10)
	upgrade_pool.add_item(upgrade_bleed, 10)
	
	experience_manager.level_up.connect(on_level_up)
	GameEvents.elite_defeated.connect(on_high_value_enemy_defeated)
	GameEvents.boss_defeated.connect(on_high_value_enemy_defeated)

## 精英或 Boss 被击败：下一次升级的稀有度加成
func on_high_value_enemy_defeated() -> void:
	pity_pending = true


func apply_upgrade(upgrade: AbilityUpgrade) -> void:
	var has_upgrade = current_upgrades.has(upgrade.id)
	if !has_upgrade:
		current_upgrades[upgrade.id] = {
			'resource': upgrade,
			'quantity': 1
		}
	else:
		current_upgrades[upgrade.id]['quantity'] += 1
	
	if upgrade.max_quantity > 0:
		var current_quantity = current_upgrades[upgrade.id]['quantity']
		if current_quantity == upgrade.max_quantity:
			upgrade_pool.remove_item(upgrade)
	
	update_upgrade_pool(upgrade)
	GameEvents.emit_ability_upgrade_added(upgrade, current_upgrades)

func update_upgrade_pool(chosen_upgrade: AbilityUpgrade) -> void:
	if chosen_upgrade.id == upgrade_axe.id:
		upgrade_pool.add_item(upgrade_axe_damage, 10)
	
	
## 抽 2 张卡：先按稀有度权重摇出等级，再在该稀有度里按单项权重抽一张。
## pity_pending 时（击败精英/Boss 后）：权重上移，且第一张必定是稀有或罕见；
## 如果稀有以上都已经拿完，就退回普通卡。
func pick_upgrades() -> Array[AbilityUpgrade]:
	var chosen_upgrades: Array[AbilityUpgrade] = []
	var weights: Dictionary = RARITY_WEIGHTS_BOOSTED if pity_pending else RARITY_WEIGHTS

	for i in 2:
		if chosen_upgrades.size() >= upgrade_pool.items.size():
			break

		var upgrade: AbilityUpgrade = null

		# 保底：精英/Boss 之后的第一张一定是稀有或罕见（在稀有以上里按权重摇）
		if pity_pending and i == 0:
			upgrade = pick_at_least(chosen_upgrades, AbilityUpgrade.Rarity.RARE, weights)

		if upgrade == null:
			upgrade = pick_by_rarity(chosen_upgrades, roll_rarity(weights))

		# 摇到的稀有度已经抽完：依次退回稀有 / 普通 / 罕见
		if upgrade == null:
			upgrade = pick_by_rarity(chosen_upgrades, AbilityUpgrade.Rarity.RARE)
		if upgrade == null:
			upgrade = pick_by_rarity(chosen_upgrades, AbilityUpgrade.Rarity.COMMON)
		if upgrade == null:
			upgrade = pick_by_rarity(chosen_upgrades, AbilityUpgrade.Rarity.EPIC)

		if upgrade == null:
			break
		chosen_upgrades.append(upgrade)

	return chosen_upgrades


## 只在“至少某稀有度”的可用项里按权重摇：保底用，稀有/罕见按各自权重出
func pick_at_least(exclude: Array, min_rarity: int, weights: Dictionary) -> AbilityUpgrade:
	var available_rarities: Array = []
	for entry in upgrade_pool.items:
		var upgrade: AbilityUpgrade = entry['item']
		if exclude.has(upgrade) or upgrade.rarity < min_rarity:
			continue
		if not available_rarities.has(upgrade.rarity):
			available_rarities.append(upgrade.rarity)
	if available_rarities.is_empty():
		return null

	var total := 0
	for rarity in available_rarities:
		total += weights.get(rarity, 0)
	if total <= 0:
		return pick_by_rarity(exclude, available_rarities[randi_range(0, available_rarities.size() - 1)])

	var roll := randi_range(1, total)
	var accumulated := 0
	for rarity in available_rarities:
		accumulated += weights.get(rarity, 0)
		if roll <= accumulated:
			return pick_by_rarity(exclude, rarity)
	return pick_by_rarity(exclude, available_rarities[0])


## 按权重摇一个稀有度
func roll_rarity(weights: Dictionary) -> int:
	var total := 0
	for key in weights:
		total += weights[key]
	if total <= 0:
		return AbilityUpgrade.Rarity.COMMON

	var roll := randi_range(1, total)
	var accumulated := 0
	for key in weights:
		accumulated += weights[key]
		if roll <= accumulated:
			return key
	return AbilityUpgrade.Rarity.COMMON


## 在某个稀有度里按单项权重抽一张（排除已选），没有可用的返回 null
func pick_by_rarity(exclude: Array, rarity: int) -> AbilityUpgrade:
	var candidates: Array = []
	var total_weight := 0
	for entry in upgrade_pool.items:
		var upgrade: AbilityUpgrade = entry['item']
		if exclude.has(upgrade) or upgrade.rarity != rarity:
			continue
		candidates.append(entry)
		total_weight += entry['weight']

	if candidates.is_empty() or total_weight <= 0:
		return null

	var roll := randi_range(1, total_weight)
	var accumulated := 0
	for entry in candidates:
		accumulated += entry['weight']
		if roll <= accumulated:
			return entry['item']
	return candidates[0]['item']


func on_upgrade_selected(upgrade: AbilityUpgrade) -> void:
	apply_upgrade(upgrade)


func on_level_up(current_level: int):
	var upgrade_screen_instance = upgrade_screen_scene.instantiate()
	add_child(upgrade_screen_instance)
	var chosen_upgrades = pick_upgrades()
	# 稀有度保底只作用于“下一次”升级
	pity_pending = false
	upgrade_screen_instance.set_ability_upgrades(chosen_upgrades as Array[AbilityUpgrade])
	upgrade_screen_instance.upgrade_selected.connect(on_upgrade_selected)
