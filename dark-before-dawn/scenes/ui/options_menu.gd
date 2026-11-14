extends CanvasLayer

signal back_pressed

@onready var window_button: Button = %WindowButton
@onready var decimal_button: Button = %DecimalButton
@onready var float_opacity_button: Button = %FloatOpacityButton
@onready var float_scale_button: Button = %FloatScaleButton
@onready var sfx_slider: HSlider = %SfxSlider
@onready var music_slider: HSlider = %MusicSlider
@onready var back_button: Button = %BackButton

## 伤害飘字可选的透明度与大小档位（点一下切下一档）
const OPACITY_STEPS := [1.0, 0.85, 0.7, 0.55, 0.4, 0.25]
const SCALE_STEPS := [1.0, 1.2, 1.4, 1.6, 0.8]

## 正在把存档里的值同步到滑块，此时不要反过来写存档
var _syncing: bool = false

func _ready() -> void:
	back_button.pressed.connect(on_back_pressed)
	window_button.pressed.connect(on_window_button_pressed)
	decimal_button.pressed.connect(on_decimal_button_pressed)
	float_opacity_button.pressed.connect(on_float_opacity_pressed)
	float_scale_button.pressed.connect(on_float_scale_pressed)
	sfx_slider.value_changed.connect(on_audio_slider_changed.bind("SFX"))
	music_slider.value_changed.connect(on_audio_slider_changed.bind("MUSIC"))
	update_display()

func update_display():
	window_button.text = "窗口化"
	
	if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN:
		window_button.text = "全屏"
	
	# 先恢复上次保存的音量，再同步到滑块
	_syncing = true
	set_bus_volume_percent('SFX', float(SaveManager.get_setting('volume_sfx', 1.0)))
	set_bus_volume_percent('MUSIC', float(SaveManager.get_setting('volume_music', 1.0)))
	sfx_slider.value = get_bus_volume_percent('SFX')
	music_slider.value = get_bus_volume_percent('MUSIC')
	_syncing = false
	update_decimal_button()
	update_float_buttons()

func update_float_buttons() -> void:
	var opacity: float = clampf(float(SaveManager.get_setting('damage_text_opacity', 1.0)), 0.15, 1.0)
	var size_scale: float = clampf(float(SaveManager.get_setting('damage_text_scale', 1.0)), 0.5, 2.5)
	float_opacity_button.text = "%d%%" % roundi(opacity * 100.0)
	float_scale_button.text = "%d%%" % roundi(size_scale * 100.0)

func on_float_opacity_pressed() -> void:
	var current: float = float(SaveManager.get_setting('damage_text_opacity', 1.0))
	SaveManager.set_setting('damage_text_opacity', _next_step(OPACITY_STEPS, current))
	update_float_buttons()

func on_float_scale_pressed() -> void:
	var current: float = float(SaveManager.get_setting('damage_text_scale', 1.0))
	SaveManager.set_setting('damage_text_scale', _next_step(SCALE_STEPS, current))
	update_float_buttons()

## 在档位表里找最接近的下一档（找不到就用第一档）
func _next_step(steps: Array, current: float) -> float:
	for i in steps.size():
		if is_equal_approx(float(steps[i]), current):
			return float(steps[(i + 1) % steps.size()])
	return float(steps[0])

func update_decimal_button() -> void:
	var show_decimals: bool = SaveManager.get_setting('show_decimal_damage', false)
	decimal_button.text = "显示小数：%s" % ("开" if show_decimals else "关")

func on_decimal_button_pressed() -> void:
	var show_decimals: bool = SaveManager.get_setting('show_decimal_damage', false)
	SaveManager.set_setting('show_decimal_damage', not show_decimals)
	update_decimal_button()

func get_bus_volume_percent(bus_name: String):
	var bus_index = AudioServer.get_bus_index(bus_name)
	var volume_db = AudioServer.get_bus_volume_db(bus_index)
	return db_to_linear(volume_db)

func set_bus_volume_percent(bus_name: String, percent: float) -> void:
	var bus_index = AudioServer.get_bus_index(bus_name)
	if bus_index < 0:
		return
	# 0 增益用线性 0 会得到 -inf dB，夹一下避免滑块被顶飞
	var clamped := clampf(percent, 0.0, 1.0)
	var volume_db = linear_to_db(maxf(clamped, 0.0001))
	AudioServer.set_bus_volume_db(bus_index, volume_db)

func on_window_button_pressed():
	var mode = DisplayServer.window_get_mode()
	if mode != DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	
	update_display()

func on_audio_slider_changed(value: float, bus_name: String) -> void: 
	set_bus_volume_percent(bus_name, value)
	# 音量要落盘，否则重启就回到默认；同步存档值时不反写
	if not _syncing:
		SaveManager.set_setting('volume_%s' % bus_name.to_lower(), value)

func on_back_pressed():
	back_pressed.emit()
