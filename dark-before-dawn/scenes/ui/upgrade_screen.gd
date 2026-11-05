extends CanvasLayer

signal upgrade_selected(upgrade: AbilityUpgrade)
signal reroll_requested

@export var upgrade_card_scene: PackedScene
@onready var card_container: HBoxContainer = $%CardContainer
@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var reroll_button: Button = $%RerollButton

## 剩余重掷次数（由 UpgradeManager 设置）
var rerolls_left: int = 0
## 已经选过卡了：动画/收尾期间连点第二张不再生效
var _selecting: bool = false
## 打开前是否已经处于暂停（比如从暂停菜单里点「立即升级」）
var _was_paused: bool = false

func _ready() -> void:
	_was_paused = get_tree().paused
	get_tree().paused = true
	reroll_button.pressed.connect(on_reroll_pressed)
	update_reroll_button()

func set_ability_upgrades(upgrades: Array[AbilityUpgrade]) -> void:
	# 重掷时要先清掉旧卡
	for child in card_container.get_children():
		card_container.remove_child(child)
		child.queue_free()

	var delay = 0
	for upgrade in upgrades:
		var card_instance = upgrade_card_scene.instantiate()
		card_container.add_child(card_instance)
		card_instance.set_ability_upgrade(upgrade)
		card_instance.play_in(delay)
		card_instance.selected.connect(on_upgrade_selected.bind(upgrade))
		delay += 0.2

func set_rerolls_left(value: int) -> void:
	rerolls_left = value
	update_reroll_button()

func update_reroll_button() -> void:
	reroll_button.text = "重掷（剩 %d 次）" % rerolls_left
	reroll_button.disabled = rerolls_left <= 0

func on_reroll_pressed() -> void:
	if rerolls_left <= 0 or _selecting:
		return
	reroll_requested.emit()

func on_upgrade_selected(upgrade: AbilityUpgrade) -> void:
	# 选卡有 0.2~0.3 秒的收尾动画，期间把其它卡和重掷都锁掉，
	# 否则连点会让一次升级变成两次
	if _selecting:
		return
	_selecting = true
	for child in card_container.get_children():
		child.set_process_input(false)
		if child is Control:
			(child as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	reroll_button.disabled = true
	upgrade_selected.emit(upgrade)
	animation_player.play('out')
	await animation_player.animation_finished
	# 恢复成打开前的状态：从暂停菜单里点进来的话，暂停菜单还开着
	get_tree().paused = _was_paused
	queue_free()
