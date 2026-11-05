extends Node
class_name UpgradeManager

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

## 后期（5 分钟后）稀有度倾斜，让构筑成型
const RARITY_WEIGHTS_LATE := {
	AbilityUpgrade.Rarity.COMMON: 55,
	AbilityUpgrade.Rarity.RARE: 35,
	AbilityUpgrade.Rarity.EPIC: 10,
}
const LATE_GAME_TIME: float = 300.0

## 每局可以重掷几次升级选项
const REROLL_COUNT: int = 3

## 铁砧在稀有池里的权重（和别的稀有卡一样，不再压权重）
const ANVIL_WEIGHT: int = 10

## 飞斧 / 铁砧 系的强化：拿到对应武器之后才会进入卡池
const AXE_RETURN_WEIGHT: int = 8
const AXE_DOUBLE_WEIGHT: int = 8
const AXE_HOMING_WEIGHT: int = 8
const ANVIL_HEAVY_WEIGHT: int = 8
const ANVIL_SCOPE_WEIGHT: int = 8
const SLIME_ANVIL_WEIGHT: int = 6
## 斧 + 砧 都拿到之后才会进池的联动卡
const QUENCH_WEIGHT: int = 8
const AXE_ANVIL_WEIGHT: int = 8
## 斧 + 砧 + 飞镖 三件齐全才会进池
const WEAPON_MASTER_WEIGHT: int = 6

## 「回复」（小血包）：出现概率随已损失血量上升
const HEAL_NO_DROP_MISSING: float = 0.2   # 损失血量 ≤20% 时完全不出现
const HEAL_GUARANTEE_HP: float = 0.3      # 剩余血量 ≤30% 时必定出现
const HEAL_BASE_WEIGHT: int = 6           # 刚过门槛时的权重
const HEAL_MAX_WEIGHT: int = 120          # 接近保底时的权重

## 「脑白金」（经验加成）：只在前中期值钱，权重随时间线性下降
const XP_BASE_WEIGHT: int = 14            # 开局权重
const XP_LATE_WEIGHT: int = 2             # XP_DECAY_TIME 之后的权重
const XP_DECAY_TIME: float = 300.0        # 5 分钟后降到最低

## 影子系强化：拿到「影子」之后才会进入卡池
const SHADOW_MULTI_WEIGHT: int = 8
const SHADOW_FOLLOW_WEIGHT: int = 8
const SHADOW_EMBRACE_WEIGHT: int = 10
const SHADOW_BOUNCE_WEIGHT: int = 8
const SHADOW_DEEP_WEIGHT: int = 8
const SHADOW_BLAST_WEIGHT: int = 10
const SHADOW_STEP_WEIGHT: int = 10
## 「影斧」：影子 + 飞斧 都要有才进池
const SHADOW_AXE_WEIGHT: int = 8

## 构筑聚焦（软互斥）：已经押注某一条线之后，另一条线的卡权重打折（不归零，混搭仍可行）。
## 目的不是禁止混搭，而是避免「两条线都在抽、谁都没成型」的窘境。
const FOCUS_LINE_BOOST_MULT: float = 1.25   # 已押注那条线的卡
const FOCUS_DAMP_MULT: float = 0.35         # 另一条线的卡
const FOCUS_ENTRY_DAMP_MULT: float = 0.60   # 另一条线的入门卡（影子 / 飞斧 / 铁砧）
## 判定“押注”的门槛：影子系要拿到影子 + 至少 2 张影子系强化
const FOCUS_SHADOW_CARDS: int = 2

@export var experience_manager: ExperienceManager
@export var upgrade_screen_scene: PackedScene

var current_upgrades = {}
var upgrade_pool: WeightedTable = WeightedTable.new()
## 影子系强化是否已经进池（拿到影子后只加一次）
var shadow_chain_added: bool = false
## 飞斧 / 铁砧 / 联动卡 是否已经进池（都是只加一次）
var axe_chain_added: bool = false
var anvil_chain_added: bool = false
var axe_anvil_added: bool = false
var weapon_master_added: bool = false
var shadow_axe_added: bool = false
## 下一次升级是否享受“击败精英/Boss”的稀有度加成
var pity_pending: bool = false
## 当前这组卡（offer）是否带保底：跟着 offer 走，重掷仍然生效
var pity_for_offer: bool = false
## 本局剩余的重掷次数
var rerolls_left: int = REROLL_COUNT
var _current_screen: Node = null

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
var upgrade_shadow_multi = preload('res://resources/upgrades/shadow_multi.tres')
var upgrade_shadow_follow = preload('res://resources/upgrades/shadow_follow.tres')
var upgrade_shadow_embrace = preload('res://resources/upgrades/shadow_embrace.tres')
var upgrade_shadow_bounce = preload('res://resources/upgrades/shadow_bounce.tres')
var upgrade_shadow_deep = preload('res://resources/upgrades/shadow_deep.tres')
var upgrade_shadow_blast = preload('res://resources/upgrades/shadow_blast.tres')
var upgrade_shadow_step = preload('res://resources/upgrades/shadow_step.tres')
var upgrade_shadow_axe = preload('res://resources/upgrades/shadow_axe.tres')
var upgrade_heal = preload('res://resources/upgrades/heal.tres')
var upgrade_dart = preload('res://resources/upgrades/dart.tres')
var upgrade_bleed = preload('res://resources/upgrades/bleed.tres')
var upgrade_protein = preload('res://resources/upgrades/protein.tres')
var upgrade_nine_dragons = preload('res://resources/upgrades/nine_dragons.tres')
var upgrade_blood_orange = preload('res://resources/upgrades/blood_orange.tres')
var upgrade_drink_me = preload('res://resources/upgrades/drink_me.tres')
var upgrade_echo = preload('res://resources/upgrades/echo.tres')
var upgrade_sacrifice = preload('res://resources/upgrades/sacrifice.tres')
var upgrade_xp_gain = preload('res://resources/upgrades/xp_gain.tres')
var upgrade_axe_return = preload('res://resources/upgrades/axe_return.tres')
var upgrade_axe_double = preload('res://resources/upgrades/axe_double.tres')
var upgrade_axe_homing = preload('res://resources/upgrades/axe_homing.tres')
var upgrade_anvil_heavy = preload('res://resources/upgrades/anvil_heavy.tres')
var upgrade_anvil_scope = preload('res://resources/upgrades/anvil_scope.tres')
var upgrade_slime_anvil = preload('res://resources/upgrades/slime_anvil.tres')
var upgrade_quench = preload('res://resources/upgrades/quench.tres')
var upgrade_axe_anvil = preload('res://resources/upgrades/axe_anvil.tres')
var upgrade_weapon_master = preload('res://resources/upgrades/weapon_master.tres')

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
	upgrade_pool.add_item(upgrade_protein, 10)
	upgrade_pool.add_item(upgrade_nine_dragons, 10)
	upgrade_pool.add_item(upgrade_blood_orange, 8)
	upgrade_pool.add_item(upgrade_drink_me, 8)
	upgrade_pool.add_item(upgrade_echo, 10)
	upgrade_pool.add_item(upgrade_sacrifice, 10)
	upgrade_pool.add_item(upgrade_xp_gain, XP_BASE_WEIGHT)
	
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
		if current_quantity >= upgrade.max_quantity:
			upgrade_pool.remove_item(upgrade)
	
	update_upgrade_pool(upgrade)
	GameEvents.emit_ability_upgrade_added(upgrade, current_upgrades)

func update_upgrade_pool(chosen_upgrade: AbilityUpgrade) -> void:
	if chosen_upgrade.id == upgrade_shadow.id:
		add_shadow_upgrades()
	refresh_weapon_chains()


## 飞斧 / 铁砧 / 联动卡 的进池门槛：
##   飞斧系      → 拿到「飞斧」
##   铁砧系      → 拿到「铁砧」
##   淬火 / 斧砧 → 飞斧 + 铁砧
##   武器大师    → 飞斧 + 铁砧
##   影斧        → 影子 + 飞斧
func refresh_weapon_chains() -> void:
	var has_axe: bool = current_upgrades.has('axe')
	var has_anvil: bool = current_upgrades.has('anvil')
	var has_shadow: bool = current_upgrades.has('shadow')

	if has_axe and not axe_chain_added:
		axe_chain_added = true
		upgrade_pool.add_item(upgrade_axe_damage, 10)
		upgrade_pool.add_item(upgrade_axe_return, AXE_RETURN_WEIGHT)
		upgrade_pool.add_item(upgrade_axe_double, AXE_DOUBLE_WEIGHT)
		upgrade_pool.add_item(upgrade_axe_homing, AXE_HOMING_WEIGHT)

	if has_anvil and not anvil_chain_added:
		anvil_chain_added = true
		upgrade_pool.add_item(upgrade_anvil_heavy, ANVIL_HEAVY_WEIGHT)
		upgrade_pool.add_item(upgrade_anvil_scope, ANVIL_SCOPE_WEIGHT)
		upgrade_pool.add_item(upgrade_slime_anvil, SLIME_ANVIL_WEIGHT)

	if has_axe and has_anvil and not axe_anvil_added:
		axe_anvil_added = true
		upgrade_pool.add_item(upgrade_quench, QUENCH_WEIGHT)
		upgrade_pool.add_item(upgrade_axe_anvil, AXE_ANVIL_WEIGHT)

	if has_axe and has_anvil and not weapon_master_added:
		weapon_master_added = true
		upgrade_pool.add_item(upgrade_weapon_master, WEAPON_MASTER_WEIGHT)

	if has_axe and has_shadow and not shadow_axe_added:
		shadow_axe_added = true
		upgrade_pool.add_item(upgrade_shadow_axe, SHADOW_AXE_WEIGHT)


## 「影子」到手之后，影子系强化（重影 / 如影随形 / 黑暗之拥 / 子影 / 深影 / 影爆 / 影步）才会进卡池
func add_shadow_upgrades() -> void:
	if shadow_chain_added:
		return
	shadow_chain_added = true
	upgrade_pool.add_item(upgrade_shadow_multi, SHADOW_MULTI_WEIGHT)
	upgrade_pool.add_item(upgrade_shadow_follow, SHADOW_FOLLOW_WEIGHT)
	upgrade_pool.add_item(upgrade_shadow_embrace, SHADOW_EMBRACE_WEIGHT)
	upgrade_pool.add_item(upgrade_shadow_bounce, SHADOW_BOUNCE_WEIGHT)
	upgrade_pool.add_item(upgrade_shadow_deep, SHADOW_DEEP_WEIGHT)
	upgrade_pool.add_item(upgrade_shadow_blast, SHADOW_BLAST_WEIGHT)
	upgrade_pool.add_item(upgrade_shadow_step, SHADOW_STEP_WEIGHT)
	
	
## 5 分钟之后提高稀有/罕见权重，让后期构筑成型
func get_rarity_weights() -> Dictionary:
	var manager := get_arena_time_manager() as ArenaTimeManager
	if manager != null and manager.get_time_elapsed() >= LATE_GAME_TIME:
		return RARITY_WEIGHTS_LATE
	return RARITY_WEIGHTS


func get_arena_time_manager() -> Node:
	var scene := get_tree().current_scene
	if scene == null:
		return null
	return scene.find_child('ArenaTimeManager', true, false)


## 抽 2 张卡：先按稀有度权重摇出等级，再在该稀有度里按单项权重抽一张。
## 保底（击败精英/Boss 后）跟着「本次 offer」走：权重上移，且第一张必定是稀有或罕见，
## 重掷同一组卡时依然生效；玩家选定后由 on_upgrade_selected 清掉。
func pick_upgrades() -> Array[AbilityUpgrade]:
	var chosen_upgrades: Array[AbilityUpgrade] = []
	var weights: Dictionary = RARITY_WEIGHTS_BOOSTED if pity_for_offer else get_rarity_weights()

	for i in 2:
		if chosen_upgrades.size() >= upgrade_pool.items.size():
			break

		var upgrade: AbilityUpgrade = null

		# 保底：精英/Boss 之后的第一张一定是稀有或罕见（在稀有以上里按权重摇）
		if pity_for_offer and i == 0:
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
	# 这一组卡已经消费掉了，保底不再继承到下一次升级
	pity_for_offer = false


## 当前玩家血量比例（0~1）；找不到玩家时视为满血
func get_player_health_ratio() -> float:
	var player = get_tree().get_first_node_in_group('player')
	if player == null:
		return 1.0
	var health := player.get_node_or_null('HealthComponent') as HealthComponent
	if health == null:
		return 1.0
	return health.get_health_percent()


func is_heal_in_pool() -> bool:
	for entry in upgrade_pool.items:
		if entry['item'] == upgrade_heal:
			return true
	return false


func is_heal_maxed() -> bool:
	if upgrade_heal.max_quantity <= 0:
		return false
	if not current_upgrades.has(upgrade_heal.id):
		return false
	return int(current_upgrades[upgrade_heal.id]['quantity']) >= upgrade_heal.max_quantity


## 每次升级前按血量刷新「回复」的权重：
##   损失 ≤20%      -> 完全不出现在池子里
##   剩余 ≤30%      -> 权重拉满（再由 ensure_heal_card 保底）
##   中间           -> 权重随损失线性上升
func refresh_heal_weight() -> void:
	var in_pool := is_heal_in_pool()

	if is_heal_maxed():
		if in_pool:
			upgrade_pool.remove_item(upgrade_heal)
		return

	var missing: float = 1.0 - get_player_health_ratio()
	var guarantee_missing: float = 1.0 - HEAL_GUARANTEE_HP

	if missing <= HEAL_NO_DROP_MISSING:
		if in_pool:
			upgrade_pool.remove_item(upgrade_heal)
		return

	if not in_pool:
		upgrade_pool.add_item(upgrade_heal, HEAL_BASE_WEIGHT)

	var weight := HEAL_MAX_WEIGHT
	if missing < guarantee_missing:
		var t: float = clampf(
			(missing - HEAL_NO_DROP_MISSING) / (guarantee_missing - HEAL_NO_DROP_MISSING),
			0.0, 1.0
		)
		# 用平方曲线，前期涨得慢、接近保底时涨得快
		weight = int(round(lerpf(float(HEAL_BASE_WEIGHT), float(HEAL_MAX_WEIGHT), t * t)))
	upgrade_pool.set_item_weight(upgrade_heal, weight)


## 血量 ≤30% 时保证这次升级的选项里一定有「回复」
func ensure_heal_card(chosen: Array[AbilityUpgrade]) -> Array[AbilityUpgrade]:
	if is_heal_maxed():
		return chosen
	if get_player_health_ratio() > HEAL_GUARANTEE_HP:
		return chosen
	for upgrade in chosen:
		if upgrade != null and upgrade.id == upgrade_heal.id:
			return chosen
	if not is_heal_in_pool():
		return chosen
	if chosen.is_empty():
		chosen.append(upgrade_heal)
	else:
		# 替换最后一张，尽量保留前面已经摇到的稀有卡
		chosen[chosen.size() - 1] = upgrade_heal
	return chosen


## 「脑白金」权重：随时间线性下降（0 秒 14 → 300 秒 2）
func calc_xp_gain_weight(elapsed: float) -> int:
	var t: float = clampf(elapsed / XP_DECAY_TIME, 0.0, 1.0)
	return maxi(int(round(lerpf(float(XP_BASE_WEIGHT), float(XP_LATE_WEIGHT), t))), XP_LATE_WEIGHT)


## 「脑白金」随时间贬值：开局最重，之后线性降到最低
func refresh_xp_gain_weight() -> void:
	var in_pool := false
	for entry in upgrade_pool.items:
		if entry['item'] == upgrade_xp_gain:
			in_pool = true
			break
	if not in_pool:
		return

	var elapsed := 0.0
	var manager := get_arena_time_manager() as ArenaTimeManager
	if manager != null:
		elapsed = manager.get_time_elapsed()
	upgrade_pool.set_item_weight(upgrade_xp_gain, calc_xp_gain_weight(elapsed))


## 「构筑聚焦」：已经押注一条线之后，另一条线的卡权重打折（不会归零，混搭仍然可行）。
## 目的不是禁止混搭，而是避免「两条线都在抽、谁都没成型」的窘境。
##  - 押注的那条线：线内卡 ×1.25
##  - 另一条线：线内卡 ×0.35、入门卡（影子/飞斧/铁砧）×0.6（还能转，但很难被硬塞）
##  - 两条线都成型：双方都加成，鼓励真正成型后的混搭
func refresh_focus_weights() -> void:
	var shadow_commit := is_shadow_commit()
	var weapon_commit := is_weapon_commit()

	var shadow_mult: float = 1.0
	var weapon_mult: float = 1.0
	if shadow_commit and not weapon_commit:
		shadow_mult = FOCUS_LINE_BOOST_MULT
		weapon_mult = FOCUS_DAMP_MULT
	elif weapon_commit and not shadow_commit:
		weapon_mult = FOCUS_LINE_BOOST_MULT
		shadow_mult = FOCUS_DAMP_MULT
	elif shadow_commit and weapon_commit:
		shadow_mult = FOCUS_LINE_BOOST_MULT
		weapon_mult = FOCUS_LINE_BOOST_MULT

	_apply_line_weights(get_shadow_line_cards(), shadow_mult)
	_apply_line_weights(get_weapon_line_cards(), weapon_mult)

	# 入门卡：押了武器就别再频繁塞「影子」，押了影子就别再频繁塞「飞斧/铁砧」
	var shadow_entry_mult: float = FOCUS_ENTRY_DAMP_MULT if weapon_commit and not shadow_commit else 1.0
	var weapon_entry_mult: float = FOCUS_ENTRY_DAMP_MULT if shadow_commit and not weapon_commit else 1.0
	_apply_line_weights([{ 'item': upgrade_shadow, 'weight': 10 }], shadow_entry_mult)
	_apply_line_weights([
		{ 'item': upgrade_axe, 'weight': 10 },
		{ 'item': upgrade_anvil, 'weight': ANVIL_WEIGHT },
	], weapon_entry_mult)


## 只剩池子里的卡才改权重：已经抽满被移出池子的卡不能被重新塞回来
func _apply_line_weights(entries: Array, mult: float) -> void:
	for entry in entries:
		var item = entry['item']
		if not is_in_upgrade_pool(item):
			continue
		var weight: int = maxi(int(round(float(entry['weight']) * mult)), 1)
		upgrade_pool.set_item_weight(item, weight)


func is_in_upgrade_pool(target_item) -> bool:
	for entry in upgrade_pool.items:
		if entry['item'] == target_item:
			return true
	return false


## 影子系额外点了几次（影子本体不算）
func get_shadow_extra_picks() -> int:
	var total := 0
	for id in ['shadow_multi', 'shadow_follow', 'shadow_embrace', 'shadow_bounce', 'shadow_deep', 'shadow_blast', 'shadow_step']:
		total += get_upgrade_quantity(id)
	return total


func get_upgrade_quantity(upgrade_id: String) -> int:
	if not current_upgrades.has(upgrade_id):
		return 0
	return int(current_upgrades[upgrade_id]['quantity'])


func is_shadow_commit() -> bool:
	if not current_upgrades.has('shadow'):
		return false
	return get_shadow_extra_picks() >= FOCUS_SHADOW_CARDS


func is_weapon_commit() -> bool:
	return current_upgrades.has('axe') and current_upgrades.has('anvil')


func get_shadow_line_cards() -> Array:
	return [
		{ 'item': upgrade_shadow_multi, 'weight': SHADOW_MULTI_WEIGHT },
		{ 'item': upgrade_shadow_follow, 'weight': SHADOW_FOLLOW_WEIGHT },
		{ 'item': upgrade_shadow_embrace, 'weight': SHADOW_EMBRACE_WEIGHT },
		{ 'item': upgrade_shadow_bounce, 'weight': SHADOW_BOUNCE_WEIGHT },
		{ 'item': upgrade_shadow_deep, 'weight': SHADOW_DEEP_WEIGHT },
		{ 'item': upgrade_shadow_blast, 'weight': SHADOW_BLAST_WEIGHT },
		{ 'item': upgrade_shadow_step, 'weight': SHADOW_STEP_WEIGHT },
		{ 'item': upgrade_shadow_axe, 'weight': SHADOW_AXE_WEIGHT },
	]


func get_weapon_line_cards() -> Array:
	return [
		{ 'item': upgrade_axe_damage, 'weight': 10 },
		{ 'item': upgrade_axe_return, 'weight': AXE_RETURN_WEIGHT },
		{ 'item': upgrade_axe_double, 'weight': AXE_DOUBLE_WEIGHT },
		{ 'item': upgrade_axe_homing, 'weight': AXE_HOMING_WEIGHT },
		{ 'item': upgrade_anvil_heavy, 'weight': ANVIL_HEAVY_WEIGHT },
		{ 'item': upgrade_anvil_scope, 'weight': ANVIL_SCOPE_WEIGHT },
		{ 'item': upgrade_slime_anvil, 'weight': SLIME_ANVIL_WEIGHT },
		{ 'item': upgrade_quench, 'weight': QUENCH_WEIGHT },
		{ 'item': upgrade_axe_anvil, 'weight': AXE_ANVIL_WEIGHT },
		{ 'item': upgrade_weapon_master, 'weight': WEAPON_MASTER_WEIGHT },
	]


func on_level_up(current_level: int):
	# 已经有一组卡开着了（管理员连点「立即升级」会走到这里）就别再叠一层
	if _current_screen != null and is_instance_valid(_current_screen):
		return
	refresh_heal_weight()
	refresh_xp_gain_weight()
	refresh_focus_weights()
	# 保底跟着这一组卡走，重掷依然生效
	pity_for_offer = pity_pending
	pity_pending = false
	var chosen_upgrades = ensure_heal_card(pick_upgrades())
	if chosen_upgrades.is_empty():
		# 池子被抽空时不弹一个选不了任何东西的界面
		pity_for_offer = false
		return
	_current_screen = upgrade_screen_scene.instantiate()
	add_child(_current_screen)
	_current_screen.reroll_requested.connect(on_reroll_requested)
	_current_screen.set_rerolls_left(rerolls_left)
	_current_screen.set_ability_upgrades(chosen_upgrades as Array[AbilityUpgrade])
	_current_screen.upgrade_selected.connect(on_upgrade_selected)


## 重掷：消耗一次机会，重新抽一组卡
func on_reroll_requested() -> void:
	if rerolls_left <= 0:
		return
	if _current_screen == null or not is_instance_valid(_current_screen):
		return
	rerolls_left -= 1
	var chosen_upgrades = pick_upgrades()
	chosen_upgrades = ensure_heal_card(chosen_upgrades)
	_current_screen.set_ability_upgrades(chosen_upgrades as Array[AbilityUpgrade])
	_current_screen.set_rerolls_left(rerolls_left)
