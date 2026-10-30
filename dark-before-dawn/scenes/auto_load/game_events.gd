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

## 根据当前升级计算「全属性」倍率（蛋白粉 +5% / 九龙之力 +15%，乘算）
func get_stats_multiplier(current_upgrades: Dictionary) -> float:
	var mult := 1.0
	if current_upgrades.has('protein'):
		mult *= pow(1.05, int(current_upgrades['protein']['quantity']))
	if current_upgrades.has('nine_dragons'):
		mult *= pow(1.15, int(current_upgrades['nine_dragons']['quantity']))
	return mult
