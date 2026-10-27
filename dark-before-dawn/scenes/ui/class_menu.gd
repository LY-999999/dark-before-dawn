extends CanvasLayer

var player_class_card_scene = preload('res://scenes/ui/player_class_card.tscn')

signal back_pressed

@onready var grid_container = %GridContainer
@onready var back_button: Button = %BackButton

var _is_leaving: bool = false

func _ready():
	back_button.pressed.connect(on_back_pressed)
	ClassManager.class_visibility_changed.connect(_rebuild_cards)
	_rebuild_cards()

## 按当前可见职业重建卡片（管理员切换“其它职业”时实时生效）
func _rebuild_cards() -> void:
	if _is_leaving:
		return
	for child in grid_container.get_children():
		child.queue_free()
	for player_class_id in ClassManager.get_visible_class_ids():
		var player_class_card_instance = player_class_card_scene.instantiate()
		grid_container.add_child(player_class_card_instance)
		player_class_card_instance.set_class_card(player_class_id)
		player_class_card_instance.class_selected.connect(on_class_selected)

## 选择职业后：让卡片反馈播完，再退回上一界面（主菜单）
func on_class_selected(_class_id: String) -> void:
	if _is_leaving:
		return
	# 其它卡片的“当前职业”标记同步刷新
	for card in grid_container.get_children():
		if card.has_method("refresh_state"):
			card.refresh_state()
	await get_tree().create_timer(0.4).timeout
	on_back_pressed()

func on_back_pressed():
	if _is_leaving:
		return
	_is_leaving = true
	ScreenTransition.transition_to_scene('res://scenes/ui/main_menu.tscn')
	await ScreenTransition.transitioned_halfway
	back_pressed.emit()
