extends Node2D

## 伤害飘字。
## 位置推进和弹出动画各用一个 tween，互不抢属性；
## 支持设置里的「飘字透明度」与「飘字大小」。

@onready var label: Label = $Label

const RISE_FAST := 16.0
const RISE_FAST_TIME := 0.26
const RISE_SLOW := 48.0
const RISE_SLOW_TIME := 0.42
const FADE_TIME := 0.3
const POP_SCALE := 1.4

func _ready():
	pass

func start(text: String, font_size: int = 0) -> void:
	label.text = text
	if font_size > 0:
		label.add_theme_font_size_override("font_size", font_size)
	apply_settings()

	# 物理插值会把新加入的节点从上一帧的变换插值过来，看起来像瞬移，这里重置一次
	reset_physics_interpolation()

	var rise := create_tween()
	rise.tween_property(
		self, 'position', position + (Vector2.UP * RISE_FAST), RISE_FAST_TIME
	).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	rise.tween_property(
		self, 'position', position + (Vector2.UP * RISE_SLOW), RISE_SLOW_TIME
	).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	rise.tween_property(self, 'modulate:a', 0.0, FADE_TIME)
	rise.tween_callback(queue_free)

	var pop := create_tween()
	pop.tween_property(
		self, 'scale', Vector2.ONE * POP_SCALE, 0.12
	).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	pop.tween_property(
		self, 'scale', Vector2.ONE, 0.12
	).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)

## 透明度作用在整个节点，大小作用在 Label 上（不跟弹出动画抢 scale）
func apply_settings() -> void:
	var opacity: float = clampf(float(SaveManager.get_setting('damage_text_opacity', 1.0)), 0.15, 1.0)
	modulate = Color(1.0, 1.0, 1.0, opacity)
	var size_scale: float = clampf(float(SaveManager.get_setting('damage_text_scale', 1.0)), 0.5, 2.5)
	label.pivot_offset = label.size * 0.5
	label.scale = Vector2.ONE * size_scale
