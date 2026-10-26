extends Node

const SAVE_FILE_PATH = 'user://game.save'

## 默认设置（旧存档里没有 settings 字段时按这里的值走）
const DEFAULT_SETTINGS := {
	'show_decimal_damage': false,
}

var save_data: Dictionary = {
	'player': {
		'meta_upgrade_currency': 0,
		'meta_upgrades': {},
		'current_class': 'no_class',
		'classes': {},
	},
	'settings': {
		'show_decimal_damage': false,
	}
}

func _ready():
	load_save_file()

func load_save_file():
	if not FileAccess.file_exists(SAVE_FILE_PATH):
		return
	
	var file = FileAccess.open(SAVE_FILE_PATH, FileAccess.READ)
	save_data = file.get_var()
	_ensure_settings()

func save() -> void:
	var file = FileAccess.open(SAVE_FILE_PATH, FileAccess.WRITE)
	file.store_var(save_data)

## 旧存档没有 settings 时补齐，避免读设置时报错
func _ensure_settings() -> void:
	if not save_data.has('settings') or not save_data['settings'] is Dictionary:
		save_data['settings'] = {}
	for key in DEFAULT_SETTINGS:
		if not save_data['settings'].has(key):
			save_data['settings'][key] = DEFAULT_SETTINGS[key]

func get_setting(key: String, default_value = null):
	_ensure_settings()
	if default_value != null:
		return save_data['settings'].get(key, default_value)
	return save_data['settings'].get(key, DEFAULT_SETTINGS.get(key))

func set_setting(key: String, value) -> void:
	_ensure_settings()
	save_data['settings'][key] = value
	save()
