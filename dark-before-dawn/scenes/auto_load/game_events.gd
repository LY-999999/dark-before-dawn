extends Node

signal experience_vial_collected(number)
signal ability_upgrade_added(upgrade: AbilityUpgrade, current_upgrades: Dictionary)
signal player_damaged
## 精英怪被击败（升级管理器用它给“下一次升级”提升稀有度）
signal elite_defeated
## Boss 被击败（同样给下一次升级提升稀有度）
signal boss_defeated

## 「流血了」：玩家拿到后命中会附加持续伤害
var bleed_enabled: bool = false
## 每跳伤害 = 本次命中伤害 × 该比例
var bleed_ratio: float = 0.10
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
