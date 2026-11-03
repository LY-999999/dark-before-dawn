extends Node2D

@onready var label: Label = $Label

func _ready():
	pass

func start(text: String, font_size: int = 0) -> void:
	label.text = text
	if font_size > 0:
		label.add_theme_font_size_override("font_size", font_size)
	
	var tween = create_tween()
	tween.set_parallel()
	
	tween.tween_property(
		self, 'global_position', global_position + (Vector2.UP * 16), .3
	).set_ease(
		Tween.EASE_OUT
	).set_trans(
		Tween.TRANS_CUBIC
	)
	
	tween.chain()
	
	tween.tween_property(
		self, 'global_position', global_position + (Vector2.UP * 48), .5
	).set_ease(
		Tween.EASE_IN
	).set_trans(
		Tween.TRANS_CUBIC
	)
	
	tween.tween_property(
		self, 'scale', Vector2.ZERO, .5
	).set_ease(
		Tween.EASE_IN
	).set_trans(
		Tween.TRANS_CUBIC
	)
	
	tween.chain()
	
	tween.tween_callback(queue_free)
	
	var scale_tween = create_tween()
	
	scale_tween.tween_property(
		self, 'scale', Vector2.ONE * 1.5, .15
	).set_ease(
		Tween.EASE_OUT
	).set_trans(
		Tween.TRANS_CUBIC
	)
	
	scale_tween.tween_property(
		self, 'scale', Vector2.ONE, .15
	).set_ease(
		Tween.EASE_IN
	).set_trans(
		Tween.TRANS_CUBIC
	)
