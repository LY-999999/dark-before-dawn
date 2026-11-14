extends Node
class_name ExperienceManager

signal experience_updated(current_experience: float, target_experience: float)
signal level_up(new_level: int)

## 每升一级目标经验的增量：小一点升级更快（配合不同怪掉更多经验）
const TARGET_EXPERIENCE_GROWTH = 4

var current_experience = 0
var current_level = 1
var target_experience = 1

func _ready():
	GameEvents.experience_vial_collected.connect(on_experience_vial_collected)
	
func increment_experience(number: float):
	current_experience += number
	# 多出来的经验要留到下一级，别被 min() 吃掉（金坷垃会让一瓶变成 1.1 / 1.5 点）
	while current_experience >= target_experience:
		current_experience -= target_experience
		current_level += 1
		target_experience += TARGET_EXPERIENCE_GROWTH
		experience_updated.emit(current_experience, target_experience)
		level_up.emit(current_level)
	experience_updated.emit(current_experience, target_experience)

func on_experience_vial_collected(number: float):
	increment_experience(number)
