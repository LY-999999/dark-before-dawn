extends CanvasLayer

## 秘密管理员模式（测试用）。
##
## 开启：任意构建（包括正式发布版）里在战斗中按 F10，输入密码后出现面板；
##       再次按 F10 收起/展开，解锁状态在本次运行内一直保留。
## 生效范围：只有存在 EnemyManager 的战斗场景才会响应，主菜单/城镇里按 F10 无反应。
##
## 说明：密码写死在这里只是“防误触/防随手打开”，导出后脚本仍可被逆向，别当作安全边界。

const PASSWORD := "darkdawn"

## 每次点击生成的数量（OptionButton 的选项）。
const SPAWN_STEPS := [1, 5, 10]

## 局内升级资源目录：面板启动时自动扫描，新加的 .tres 会自己出现在列表里。
const UPGRADE_DIR := "res://resources/upgrades/"

## 这些 id 的资源虽然放在升级目录里，但游戏没有接入效果，列表里跳过。
const EXCLUDED_UPGRADE_IDS := ["dash"]

## max_quantity 为 0（无上限）的升级，“全部拉满”时推到几层。
const UNLIMITED_FILL_TARGET := 10

## 无上限升级在面板里手动加点时的安全上限。
const UNLIMITED_MAX_QUANTITY := 20

## 21 亿血的测试人偶，用来量伤害、试构筑。
const TRAINING_DUMMY_SCENE := preload("res://scenes/game_object/training_dummy/training_dummy.tscn")

@onready var panel: PanelContainer = %Panel
@onready var close_button: Button = %CloseButton
@onready var spawn_count_option: OptionButton = %SpawnCount
@onready var spawn_slime_button: Button = %SpawnSlime
@onready var spawn_wizard_button: Button = %SpawnWizard
@onready var spawn_bat_button: Button = %SpawnBat
@onready var spawn_elite_button: Button = %SpawnElite
@onready var spawn_boss_button: Button = %SpawnBoss
@onready var spawn_dummy_button: Button = %SpawnDummy
@onready var clear_button: Button = %ClearButton
@onready var toggle_spawn_button: Button = %ToggleSpawnButton
@onready var toggle_hidden_classes_button: Button = %ToggleHiddenClassesButton
@onready var god_button: Button = %GodButton
@onready var level_up_button: Button = %LevelUpButton
@onready var open_upgrades_button: Button = %OpenUpgradesButton
@onready var enemy_count_label: Label = %EnemyCountLabel

@onready var upgrade_panel: PanelContainer = %UpgradePanel
@onready var upgrade_back_button: Button = %UpgradeBackButton
@onready var upgrade_list: VBoxContainer = %UpgradeList
@onready var upgrade_max_button: Button = %UpgradeMaxButton
@onready var upgrade_reset_button: Button = %UpgradeResetButton

@onready var password_prompt: Control = %PasswordPrompt
@onready var password_edit: LineEdit = %PasswordEdit
@onready var password_hint: Label = %PasswordHint
@onready var password_confirm: Button = %PasswordConfirm
@onready var password_cancel: Button = %PasswordCancel

var _unlocked: bool = false
var _was_paused: bool = false
var _upgrades: Array = []
var _level_labels: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	panel.hide()
	upgrade_panel.hide()
	password_prompt.hide()

	for step in SPAWN_STEPS:
		spawn_count_option.add_item("×%d" % step)
	spawn_count_option.select(0)

	close_button.pressed.connect(_on_close_pressed)
	spawn_slime_button.pressed.connect(_spawn.bind("basic"))
	spawn_wizard_button.pressed.connect(_spawn.bind("wizard"))
	spawn_bat_button.pressed.connect(_spawn.bind("bat"))
	spawn_elite_button.pressed.connect(_spawn.bind("elite"))
	spawn_boss_button.pressed.connect(_spawn.bind("boss"))
	spawn_dummy_button.pressed.connect(_spawn_training_dummy)
	clear_button.pressed.connect(_clear_enemies)
	toggle_spawn_button.pressed.connect(_toggle_spawning)
	toggle_hidden_classes_button.pressed.connect(_toggle_hidden_classes)
	god_button.pressed.connect(_toggle_god)
	level_up_button.pressed.connect(_level_up)
	open_upgrades_button.pressed.connect(_open_upgrade_panel)
	upgrade_back_button.pressed.connect(_close_upgrade_panel)
	upgrade_max_button.pressed.connect(_fill_all_upgrades)
	upgrade_reset_button.pressed.connect(_reset_all_upgrades)
	password_confirm.pressed.connect(_submit_password)
	password_cancel.pressed.connect(_cancel_password)
	password_edit.text_submitted.connect(_on_password_text_submitted)

	_build_upgrade_rows()


func _process(_delta: float) -> void:
	if panel.visible:
		_update_enemy_count()


func _unhandled_input(event: InputEvent) -> void:
	if password_prompt.visible:
		if event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			_cancel_password()
			return
		if _is_toggle_key(event):
			get_viewport().set_input_as_handled()
			_cancel_password()
		return

	if not _is_toggle_key(event):
		return
	get_viewport().set_input_as_handled()

	if not _unlocked:
		_open_password_prompt()
		return

	var any_visible := panel.visible or upgrade_panel.visible
	upgrade_panel.hide()
	panel.visible = not any_visible
	if panel.visible:
		_refresh()


func _is_toggle_key(event: InputEvent) -> bool:
	var key_event := event as InputEventKey
	if key_event == null or not key_event.pressed or key_event.echo:
		return false
	return key_event.keycode == KEY_F10 or key_event.physical_keycode == KEY_F10


func _in_combat() -> bool:
	return _enemy_manager() != null


# --- 场景查找 -------------------------------------------------------------

func _enemy_manager() -> Node:
	var scene := get_tree().current_scene
	if scene == null:
		return null
	return scene.find_child("EnemyManager", true, false)


func _upgrade_manager() -> Node:
	var scene := get_tree().current_scene
	if scene == null:
		return null
	return scene.find_child("UpgradeManager", true, false)


func _experience_manager() -> Node:
	var scene := get_tree().current_scene
	if scene == null:
		return null
	return scene.find_child("ExperienceManager", true, false)


func _player() -> Player:
	return get_tree().get_first_node_in_group("player") as Player


# --- 密码 -----------------------------------------------------------------

func _open_password_prompt() -> void:
	password_edit.text = ""
	password_hint.text = ""
	password_prompt.show()
	_was_paused = get_tree().paused
	get_tree().paused = true
	password_edit.grab_focus()


func _close_password_prompt() -> void:
	password_prompt.hide()
	get_tree().paused = _was_paused


func _submit_password() -> void:
	if password_edit.text.strip_edges().to_lower() == PASSWORD.to_lower():
		_unlocked = true
		_close_password_prompt()
		panel.show()
		upgrade_panel.hide()
		_refresh()
	else:
		password_hint.text = "密码错误"
		password_edit.text = ""
		password_edit.grab_focus()


func _on_password_text_submitted(_text: String) -> void:
	_submit_password()


func _cancel_password() -> void:
	_close_password_prompt()


# --- 主面板 ---------------------------------------------------------------

func _on_close_pressed() -> void:
	panel.hide()
	upgrade_panel.hide()


func _spawn(kind: String) -> void:
	var manager := _enemy_manager()
	if manager == null:
		return

	var count: int = SPAWN_STEPS[spawn_count_option.selected]
	for _i in count:
		match kind:
			"basic":
				manager.spawn_enemy(manager.basic_enemy_scene)
			"wizard":
				manager.spawn_enemy(manager.wizard_enemy_scene)
			"bat":
				manager.spawn_enemy(manager.bat_enemy_scene)
			"elite":
				manager.spawn_elite(1)
			"boss":
				GameEvents.skip_boss_intro = true
				manager.spawn_boss()
				GameEvents.skip_boss_intro = false
	_refresh()


## 生成一个 21 亿血的测试人偶（无限血），用来量伤害、试构筑。
## 不受“每次生成”倍数影响，一次只放一只。
func _spawn_training_dummy() -> void:
	var player := _player()
	var entities := get_tree().get_first_node_in_group("entities_layer") as Node2D
	if player == null or entities == null:
		return
	var dummy = TRAINING_DUMMY_SCENE.instantiate() as Node2D
	entities.add_child(dummy)
	dummy.global_position = player.global_position + Vector2.RIGHT.rotated(randf() * TAU) * randf_range(36.0, 52.0)
	_refresh()


func _clear_enemies() -> void:
	var manager := _enemy_manager()
	for enemy in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(enemy):
			continue
		# Boss 走静默移除：按击杀处理会触发胜利结算，测试时容易把这一局结束掉
		if enemy.has_meta("arena_enemy_tier") and enemy.get_meta("arena_enemy_tier") == "boss":
			(enemy as Node).queue_free()
			continue
		var health_component := enemy.get_node_or_null("HealthComponent") as HealthComponent
		if health_component != null:
			health_component.damage(999999.0)
		else:
			(enemy as Node).queue_free()
	# Boss 被清掉之后，自动刷怪要恢复
	if manager != null:
		manager.boss_active = false
	_refresh()


func _toggle_god() -> void:
	var player := _player()
	if player == null:
		return
	player.health_component.invincible = not player.health_component.invincible
	_update_god_button()


func _level_up() -> void:
	var experience_manager := _experience_manager()
	if experience_manager == null:
		return
	experience_manager.increment_experience(experience_manager.target_experience)
	# 收起面板，免得挡住三选一卡片；选完按 F10 再打开
	panel.hide()
	upgrade_panel.hide()


# --- 局内强化面板 ---------------------------------------------------------

func _open_upgrade_panel() -> void:
	panel.hide()
	upgrade_panel.show()
	_refresh_upgrade_rows()


func _close_upgrade_panel() -> void:
	upgrade_panel.hide()
	panel.show()
	_refresh()


## 扫描升级目录，构建“名称 / 等级 / − / +”的行。新加的升级资源会自动出现。
func _build_upgrade_rows() -> void:
	for child in upgrade_list.get_children():
		child.queue_free()
	_level_labels.clear()
	_upgrades = _collect_upgrades()

	for upgrade in _upgrades:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)

		var name_label := Label.new()
		name_label.text = upgrade.name
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(name_label)

		var level_label := Label.new()
		level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		level_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		level_label.custom_minimum_size = Vector2(46, 0)
		level_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(level_label)

		var minus_button := _make_small_button("−")
		minus_button.pressed.connect(_on_upgrade_minus.bind(upgrade))
		row.add_child(minus_button)

		var plus_button := _make_small_button("+")
		plus_button.pressed.connect(_on_upgrade_plus.bind(upgrade))
		row.add_child(plus_button)

		upgrade_list.add_child(row)
		_level_labels[upgrade.id] = level_label


## 面板里的小按钮统一不吃焦点，避免玩家按空格冲刺时误触。
func _make_small_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(26, 22)
	return button


func _collect_upgrades() -> Array:
	var upgrades: Array = []
	var dir := DirAccess.open(UPGRADE_DIR)
	if dir == null:
		return upgrades

	dir.list_dir_begin()
	var file_name := dir.get_next()
	while file_name != "":
		if not dir.current_is_dir() and file_name.ends_with(".tres"):
			var resource = load(UPGRADE_DIR + file_name)
			if resource is AbilityUpgrade and not EXCLUDED_UPGRADE_IDS.has(resource.id):
				upgrades.append(resource)
		file_name = dir.get_next()
	dir.list_dir_end()

	# 武器类（Ability）排前面，其余按 id 排序，顺序稳定
	upgrades.sort_custom(func(a, b) -> bool:
		var a_is_ability := a is Ability
		var b_is_ability := b is Ability
		if a_is_ability != b_is_ability:
			return a_is_ability
		return a.id < b.id
	)
	return upgrades


func _on_upgrade_plus(upgrade: AbilityUpgrade) -> void:
	var manager := _upgrade_manager()
	if manager == null:
		return
	var current := _get_quantity(manager, upgrade)
	if current >= _max_quantity_for(upgrade):
		return
	manager.apply_upgrade(upgrade)
	_refresh_upgrade_rows()


func _on_upgrade_minus(upgrade: AbilityUpgrade) -> void:
	var manager := _upgrade_manager()
	var player := _player()
	if manager == null or player == null:
		return
	var current := _get_quantity(manager, upgrade)
	if current <= 0:
		return

	# 数量保留在字典里（写成 0 而不是删掉），否则监听方按 key 取数量会报错
	manager.current_upgrades[upgrade.id]["quantity"] = current - 1
	if upgrade is Ability:
		# 能力类靠节点本身生效，直接移除一个运行时节点即可；
		# 不能走 GameEvents，player 收到通知会再添加一个，反而抵消掉撤销
		_free_ability_controller(player, upgrade.id, 1)
	else:
		GameEvents.emit_ability_upgrade_added(upgrade, manager.current_upgrades)
	_refresh_upgrade_rows()


func _fill_all_upgrades() -> void:
	var manager := _upgrade_manager()
	if manager == null:
		return
	for upgrade in _upgrades:
		var target: int = upgrade.max_quantity if upgrade.max_quantity > 0 else UNLIMITED_FILL_TARGET
		while _get_quantity(manager, upgrade) < target:
			manager.apply_upgrade(upgrade)
	_refresh_upgrade_rows()


func _reset_all_upgrades() -> void:
	var manager := _upgrade_manager()
	var player := _player()
	if manager == null or player == null:
		return
	for upgrade in _upgrades:
		if upgrade is Ability:
			_free_ability_controller(player, upgrade.id, 99)
			if manager.current_upgrades.has(upgrade.id):
				manager.current_upgrades[upgrade.id]["quantity"] = 0
			continue
		# 只对真正应用过的强化做数值重算，避免监听方读到不存在的 key
		if manager.current_upgrades.has(upgrade.id):
			manager.current_upgrades[upgrade.id]["quantity"] = 0
			GameEvents.emit_ability_upgrade_added(upgrade, manager.current_upgrades)
	_refresh_upgrade_rows()


func _refresh_upgrade_rows() -> void:
	var manager := _upgrade_manager()
	for upgrade in _upgrades:
		var level_label: Label = _level_labels.get(upgrade.id)
		if level_label == null:
			continue
		var current := 0
		if manager != null:
			current = _get_quantity(manager, upgrade)
		var max_text := "∞" if upgrade.max_quantity <= 0 else str(upgrade.max_quantity)
		level_label.text = "%d/%s" % [current, max_text]


func _get_quantity(manager: Node, upgrade: AbilityUpgrade) -> int:
	if manager == null or not manager.current_upgrades.has(upgrade.id):
		return 0
	return int(manager.current_upgrades[upgrade.id]["quantity"])


func _max_quantity_for(upgrade: AbilityUpgrade) -> int:
	return upgrade.max_quantity if upgrade.max_quantity > 0 else UNLIMITED_MAX_QUANTITY


## 移除最多 count 个该强化对应的运行时能力节点（斧、铁砧等）。
func _free_ability_controller(player: Player, upgrade_id: String, count: int) -> void:
	var abilities := player.get_node_or_null("Abilities")
	if abilities == null:
		return
	var removed := 0
	for child in abilities.get_children():
		if removed >= count:
			return
		if child.get_meta("ability_upgrade_id", "") == upgrade_id:
			child.queue_free()
			removed += 1


# --- 状态刷新 -------------------------------------------------------------

func _refresh() -> void:
	_update_enemy_count()
	_update_god_button()
	_update_spawn_button()
	_update_hidden_classes_button()
	_update_availability()


## 战斗外（主菜单/角色/选项）只能动“其它职业”，其余按钮置灰；战斗中反过来。
func _update_availability() -> void:
	var in_combat := _in_combat()
	var combat_only: Array = [
		spawn_count_option,
		spawn_slime_button,
		spawn_wizard_button,
		spawn_bat_button,
		spawn_elite_button,
		spawn_boss_button,
		spawn_dummy_button,
		clear_button,
		toggle_spawn_button,
		god_button,
		level_up_button,
		open_upgrades_button,
	]
	for control in combat_only:
		control.disabled = not in_combat
	toggle_hidden_classes_button.disabled = in_combat


func _update_enemy_count() -> void:
	enemy_count_label.text = "场上敌人：%d" % get_tree().get_nodes_in_group("enemy").size()


## 停止/恢复自动刷怪（普通刷怪、整分钟精英、黎明 Boss 一起停）
func _toggle_spawning() -> void:
	var manager := _enemy_manager()
	if manager == null:
		return
	manager.spawn_enabled = not manager.spawn_enabled
	_update_spawn_button()


func _update_spawn_button() -> void:
	var manager := _enemy_manager()
	var enabled: bool = manager == null or manager.spawn_enabled
	toggle_spawn_button.text = "自动刷怪：%s" % ("开" if enabled else "关")


## 角色面板里是否显示被隐藏的职业（无职业 / 骷髅）
func _toggle_hidden_classes() -> void:
	var class_manager := get_tree().root.get_node_or_null("ClassManager")
	if class_manager == null:
		return
	class_manager.show_hidden_classes = not class_manager.show_hidden_classes
	_update_hidden_classes_button()


func _update_hidden_classes_button() -> void:
	var class_manager := get_tree().root.get_node_or_null("ClassManager")
	var shown: bool = class_manager != null and class_manager.show_hidden_classes
	toggle_hidden_classes_button.text = "其它职业：%s" % ("开" if shown else "关")


func _update_god_button() -> void:
	var player := _player()
	var enabled: bool = player != null and player.health_component.invincible
	god_button.text = "无敌：%s" % ("开" if enabled else "关")
