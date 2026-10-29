extends PanelContainer

## 选择成功后发出，由 class_menu 负责退回上一界面
signal class_selected(class_id)

const LOCKED_TINT := Color(0.62, 0.62, 0.68, 1.0)

@onready var name_label: Label = %NameLabel
@onready var description_label: Label = %DescriptionLabel
@onready var select_button: Button = %SelectButton
@onready var texture: TextureRect = %Texture

var player_class: PlayerClass
var _chosen: bool = false
## 该职业当前是否不可选（例如默认锁住的游侠）
var _locked: bool = false

func _ready() -> void:
	select_button.pressed.connect(on_select_pressed)

func play_in(delay: float = 0) -> void:
	modulate = Color.TRANSPARENT
	await get_tree().create_timer(delay).timeout
	modulate = LOCKED_TINT if _locked else Color.WHITE
	$AnimationPlayer.play('in')

func update_progress():
	pass

func set_class_card(class_id):
	self.player_class = load(ClassManager.PLAYER_CLASSES[class_id])
	name_label.text = player_class.title
	texture.texture = load(player_class.texture_path)
	description_label.text = player_class.description
	_locked = ClassManager.is_class_locked(class_id)
	# 不可选的职业整体压暗，一眼能看出是灰的
	modulate = LOCKED_TINT if _locked else Color.WHITE
	_update_button_state()

## 当前正在使用的职业，按钮直接标出来；锁住的职业显示“不可选”
func _update_button_state() -> void:
	if _locked:
		select_button.text = "不可选"
		select_button.disabled = true
		return
	if _chosen:
		select_button.text = "已选择"
		select_button.disabled = true
		return
	var is_current := ClassManager.current_class != null and ClassManager.current_class.id == player_class.id
	select_button.text = "当前职业" if is_current else "选择"
	select_button.disabled = false

## 刷新按钮文案（外部在职业变化后调用，让“当前职业”标记同步）
func refresh_state() -> void:
	_update_button_state()

func on_select_pressed():
	if player_class == null or _chosen or _locked:
		return

	ClassManager.set_class(player_class.id)
	_chosen = true
	_update_button_state()

	# 反馈：卡片弹一下 + 播放选中动画
	$AnimationPlayer.play('selected')
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector2(1.06, 1.06), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "scale", Vector2.ONE, 0.12)

	class_selected.emit(player_class.id)
