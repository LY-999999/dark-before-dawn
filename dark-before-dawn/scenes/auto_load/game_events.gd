extends Node

signal experience_vial_collected(number)
signal ability_upgrade_added(upgrade: AbilityUpgrade, current_upgrades: Dictionary)
signal player_damaged
## 精英怪被击败（升级管理器用它给“下一次升级”提升稀有度）
signal elite_defeated
## Boss 被击败（同样给下一次升级提升稀有度）
signal boss_defeated

### 管理员模式手动刷 Boss 时跳过入场演出
var skip_boss_intro: bool = false

## 「蛋白粉 / 九龙之力」的全属性倍率（由玩家在拿到卡时更新）
var all_stats_multiplier: float = 1.0

## 「献祭」等只影响伤害的倍率
var damage_multiplier: float = 1.0

## 「脑白金」：拾取经验瓶时的经验倍率（由玩家在拿到卡时更新）
var experience_gain_multiplier: float = 1.0

# 「流血了」：玩家拿到后命中会附加持续伤害
var bleed_enabled: bool = false
## 每跳伤害 = 本次命中伤害 × 该比例
var bleed_ratio: float = 0.15
## 流血跳数
var bleed_ticks: int = 4
## 每跳间隔（秒）
var bleed_interval: float = 0.5

func emit_experience_vial_collected(number: float) -> void:
	experience_vial_collected.emit(number)

func emit_ability_upgrade_added(upgrade: AbilityUpgrade, current_upgrades: Dictionary) -> void:
	ability_upgrade_added.emit(upgrade, current_upgrades)

func emit_player_damaged():
	player_damaged.emit()

func emit_elite_defeated() -> void:
	elite_defeated.emit()

func emit_boss_defeated() -> void:
	boss_defeated.emit()

## 开新一局时把这些跨局状态清干净（它们是 autoload，会活过重开）
func reset_run_state() -> void:
	skip_boss_intro = false
	all_stats_multiplier = 1.0
	damage_multiplier = 1.0
	experience_gain_multiplier = 1.0
	bleed_enabled = false
	bleed_ratio = 0.15
	bleed_ticks = 4
	bleed_interval = 0.5

# --- 武器伤害加成 -----------------------------------------------------------
## 剑击伤害 / 磨刀石（斧伤）每层的加成
const SWORD_DAMAGE_PER_LEVEL: float = 0.15
const AXE_DAMAGE_PER_LEVEL: float = 0.12
## 「武器大师」：别的武器的伤害加成按这个比例传递给本武器
const WEAPON_MASTER_INHERIT: float = 0.45

func has_weapon_master(current_upgrades: Dictionary) -> bool:
	if not current_upgrades.has('weapon_master'):
		return false
	return int(current_upgrades['weapon_master']['quantity']) > 0

## 某张伤害卡提供的加成总量（没有这张卡就是 0）
func get_weapon_damage_bonus(current_upgrades: Dictionary, upgrade_id: String, per_level: float) -> float:
	if not current_upgrades.has(upgrade_id):
		return 0.0
	return float(int(current_upgrades[upgrade_id]['quantity'])) * per_level

## 武器伤害倍率：有「武器大师」时，其它武器的伤害加成按 45% 生效。
## own_bonus 传本武器自己的伤害加成（剑传剑伤、斧传斧伤，飞镖/铁砧传 0）。
## 注意用乘算：(1 + 自己) * (1 + 其它 * 45%)。
## 早先写成 1 + 自己 + 其它*45% 会在加成堆高后比「飞斧自带的 1/3 剑伤继承」还低，
## 导致拿了武器大师反而掉伤害（斧伤 10 层 + 剑伤 10 层时 2.875 < 3.3）。
func get_weapon_multiplier(current_upgrades: Dictionary, own_bonus: float) -> float:
	if not has_weapon_master(current_upgrades):
		return 1.0 + own_bonus
	var sword := get_weapon_damage_bonus(current_upgrades, 'sword_damage', SWORD_DAMAGE_PER_LEVEL)
	var axe := get_weapon_damage_bonus(current_upgrades, 'axe_damage', AXE_DAMAGE_PER_LEVEL)
	var others := (sword + axe) - own_bonus
	return (1.0 + own_bonus) * (1.0 + others * WEAPON_MASTER_INHERIT)

## 根据当前升级计算「全属性」倍率（蛋白粉 +5% / 九龙之力 +15%，乘算）
func get_stats_multiplier(current_upgrades: Dictionary) -> float:
	var mult := 1.0
	if current_upgrades.has('protein'):
		mult *= pow(1.05, int(current_upgrades['protein']['quantity']))
	if current_upgrades.has('nine_dragons'):
		mult *= pow(1.15, int(current_upgrades['nine_dragons']['quantity']))
	return mult
