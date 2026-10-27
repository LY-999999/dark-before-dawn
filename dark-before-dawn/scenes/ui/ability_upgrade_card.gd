extends PanelContainer

signal selected

@onready var name_label: Label = $%NameLabel
@onready var description_label: Label = $%DescriptionLabel
@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var hover_animation_player: AnimationPlayer = $HoverAnimationPlayer
@onready var rarity_border: Panel = $RarityBorder

var disabled = false

func _ready() -> void:
	gui_input.connect(on_gui_input)
	mouse_entered.connect(on_mouse_entered)

func play_in(delay: float = 0) -> void:
	modulate = Color.TRANSPARENT
	await get_tree().create_timer(delay).timeout
	modulate = Color.WHITE
	animation_player.play('in')

func play_discard() -> void:
	animation_player.play('discard')

func select_card() -> void:
	disabled = true
	animation_player.play('selected')
	for other_card in get_tree().get_nodes_in_group('upgrade_card'):
		if other_card == self:
			continue
		other_card.play_discard()
		
	await animation_player.animation_finished
	selected.emit()

## 稀有度对应的卡片边框颜色：普通白、稀有蓝、罕见紫
const RARITY_COLORS := {
	AbilityUpgrade.Rarity.COMMON: Color(0.95, 0.95, 0.95),
	AbilityUpgrade.Rarity.RARE: Color(0.30, 0.62, 1.0),
	AbilityUpgrade.Rarity.EPIC: Color(0.72, 0.40, 1.0),
}

func set_ability_upgrade(upgrade: AbilityUpgrade):
	name_label.text = upgrade.name
	description_label.text = get_display_description(upgrade)
	_apply_rarity_style(upgrade.rarity)

## 用一圈彩色描边标出稀有度
func _apply_rarity_style(rarity: int) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0)
	style.draw_center = false
	style.border_width_left = 3
	style.border_width_top = 3
	style.border_width_right = 3
	style.border_width_bottom = 3
	style.border_color = RARITY_COLORS.get(rarity, Color.WHITE)
	rarity_border.add_theme_stylebox_override("panel", style)

## 描述随“是否已经拥有铁砧”变化：
##   - 剑/斧伤害卡在拥有铁砧后，追加一行对铁砧的加成（1/3：剑 15% → 5%，斧 10% → 3.3%）
##   - 攻击范围卡在拥有铁砧后，才说明同时强化铁砧
func get_display_description(upgrade: AbilityUpgrade) -> String:
	var has_anvil := has_anvil_upgrade()
	match upgrade.id:
		'sword_damage':
			if has_anvil:
				return "%s\n（铁砧伤害 +5%%）" % upgrade.description
		'axe_damage':
			if has_anvil:
				return "%s\n（铁砧伤害 +3.3%%）" % upgrade.description
		'sword_range':
			if has_anvil:
				return "剑击与铁砧的攻击距离提升 15%。"
			return "剑击攻击距离提升 15%。"
	return upgrade.description

func has_anvil_upgrade() -> bool:
	var manager := find_upgrade_manager()
	return manager != null and manager.current_upgrades.has('anvil')

func find_upgrade_manager() -> Node:
	var node := get_parent()
	while node != null:
		if node.name == "UpgradeManager":
			return node
		node = node.get_parent()
	return null

func on_gui_input(event: InputEvent):
	if disabled: return
	if event.is_action_pressed("left_click"): select_card()

func on_mouse_entered():
	if disabled: return
	hover_animation_player.play('hover')
