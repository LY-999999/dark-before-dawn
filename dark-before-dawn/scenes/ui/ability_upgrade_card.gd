extends PanelContainer

signal selected

@onready var name_label: Label = $%NameLabel
@onready var description_label: Label = $%DescriptionLabel
@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var hover_animation_player: AnimationPlayer = $HoverAnimationPlayer
@onready var rarity_border: Panel = $RarityBorder

var disabled = false
## 卡片默认显示风味描述，鼠标悬停时切换成具体效果
var flavor_text: String = ""
var effect_text: String = ""

func _ready() -> void:
	gui_input.connect(on_gui_input)
	mouse_entered.connect(on_mouse_entered)
	mouse_exited.connect(on_mouse_exited)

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
	AbilityUpgrade.Rarity.COMMON: Color(1.0, 1.0, 1.0),
	AbilityUpgrade.Rarity.RARE: Color(0.25, 0.72, 1.0),
	AbilityUpgrade.Rarity.EPIC: Color(0.85, 0.42, 1.0),
}

func set_ability_upgrade(upgrade: AbilityUpgrade):
	name_label.text = upgrade.name
	flavor_text = upgrade.description
	effect_text = get_display_effect(upgrade)
	_apply_rarity_style(upgrade.rarity)
	_set_description(flavor_text)
	_fit_description_height.call_deferred()

## 用一圈彩色描边标出稀有度
func _apply_rarity_style(rarity: int) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0)
	style.draw_center = false
	style.border_width_left = 4
	style.border_width_top = 4
	style.border_width_right = 4
	style.border_width_bottom = 4
	style.border_color = RARITY_COLORS.get(rarity, Color.WHITE)
	rarity_border.add_theme_stylebox_override("panel", style)

## 悬停时显示的效果文本；「同时强化铁砧」这类条件补充也放这里
func get_display_effect(upgrade: AbilityUpgrade) -> String:
	var text: String = upgrade.effect_description
	if text.is_empty():
		text = upgrade.description
	var has_anvil := has_anvil_upgrade()
	match upgrade.id:
		'sword_damage', 'axe_damage':
			if has_anvil:
				return "%s\n同时强化铁砧。" % text
		'sword_range':
			if has_anvil:
				return "剑击与铁砧的攻击距离提升 15%。"
	return text

func _set_description(text: String) -> void:
	description_label.text = text
	_fit_description_height()

## 按当前文字的实际换行高度把卡片撑高，避免长描述被裁掉
func _fit_description_height() -> void:
	var font: Font = description_label.get_theme_font("font")
	var font_size: int = description_label.get_theme_font_size("font_size")
	if font == null:
		return
	var width: float = description_label.size.x
	if width <= 10.0:
		width = maxf(size.x - 16.0, 100.0)
	var needed: float = font.get_multiline_string_size(
		description_label.text, HORIZONTAL_ALIGNMENT_LEFT, width, font_size
	).y
	description_label.custom_minimum_size.y = needed + 6.0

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
	_set_description(effect_text)

func on_mouse_exited():
	if disabled: return
	_set_description(flavor_text)
