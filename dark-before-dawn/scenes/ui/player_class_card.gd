extends PanelContainer

## 选择成功后发出，由 class_menu 负责退回上一界面
signal class_selected(class_id)

@onready var name_label: Label = %NameLabel
@onready var description_label: Label = %DescriptionLabel
@onready var select_button: Button = %SelectButton
@onready var texture: TextureRect = %Texture

var player_class: PlayerClass
var _chosen: bool = false

func _ready() -> void:
	select_button.pressed.connect(on_select_pressed)

func play_in(delay: float = 0) -> void:
	modulate = Color.TRANSPARENT
	await get_tree().create_timer(delay).timeout
	modulate = Color.WHITE
	$AnimationPlayer.play('in')

func update_progress():
	pass

func set_class_card(class_id):
	self.player_class = load(ClassManager.PLAYER_CLASSES[class_id])
	name_label.text = player_class.title
	texture.texture = load(player_class.texture_path)
	description_label.text = player_class.description
	_update_button_state()

## 当前正在使用的职业，按钮直接标出来
func _update_button_state() -> void:
	if _chosen:
		select_button.text = "已选择"
		select_button.disabled = true
		return
	var is_current := ClassManager.current_class != null and ClassManager.current_class.id == player_class.id
	select_button.text = "当前职业" if is_current else "选择"

## 刷新按钮文案（外部在职业变化后调用，让“当前职业”标记同步）
func refresh_state() -> void:
	_update_button_state()

func on_select_pressed():
	if player_class == null or _chosen:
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
