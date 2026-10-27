extends Node

const PLAYER_CLASSES = {
	'knight': 'res://resources/player_classes/knight.tres',
	'archer': 'res://resources/player_classes/archer.tres',
	'default': 'res://resources/player_classes/default.tres',
	'skeleton': 'res://resources/player_classes/skeleton.tres'
}

## 角色面板里的显示顺序：骑士、游侠在上排前两个，其余排在下排
const CLASS_ORDER := ['knight', 'archer', 'default', 'skeleton']

## 默认隐藏的职业（在管理员模式里打开“其它职业”后才显示）
const HIDDEN_CLASSES := ['default', 'skeleton']

## 是否把隐藏职业也列出来（切到管理员模式开关时广播，角色面板会实时重建）
signal class_visibility_changed

var show_hidden_classes: bool = false:
	set(value):
		if show_hidden_classes == value:
			return
		show_hidden_classes = value
		class_visibility_changed.emit()

var current_class: PlayerClass = preload('res://resources/player_classes/knight.tres')

func set_class(class_id: String) -> void:
	current_class = load(PLAYER_CLASSES[class_id])

## 按显示顺序返回当前应该展示的职业 id 列表
func get_visible_class_ids() -> Array:
	var ids: Array = []
	for class_id in CLASS_ORDER:
		if not PLAYER_CLASSES.has(class_id):
			continue
		if HIDDEN_CLASSES.has(class_id) and not show_hidden_classes:
			continue
		ids.append(class_id)
	return ids
