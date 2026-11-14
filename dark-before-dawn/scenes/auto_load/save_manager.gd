extends Node

const SAVE_FILE_PATH = 'user://game.save'

## 默认设置（旧存档里没有 settings 字段时按这里的值走）
const DEFAULT_SETTINGS := {
	'show_decimal_damage': false,
	'damage_text_opacity': 1.0,
	'damage_text_scale': 1.0,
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
		'damage_text_opacity': 1.0,
		'damage_text_scale': 1.0,
	}
}

func _ready():
	_ensure_user_dirs()
	load_save_file()

## 导出版第一次运行时 user:// 目录还不存在，FileAccess 不会自动建父目录，
## 这里先递归建好（同时把 Godot 写日志用的 logs 子目录一起建出来）。
func _ensure_user_dirs() -> void:
	var user_dir := ProjectSettings.globalize_path('user://')
	DirAccess.make_dir_recursive_absolute(user_dir.path_join('logs'))
	if not DirAccess.dir_exists_absolute(user_dir):
		push_warning('无法创建存档目录: %s' % user_dir)

func load_save_file():
	if not FileAccess.file_exists(SAVE_FILE_PATH):
		return
	
	var file = FileAccess.open(SAVE_FILE_PATH, FileAccess.READ)
	if file == null:
		push_warning('存档打开失败，使用默认档')
		return
	var loaded = file.get_var()
	# 坏档（null / 非字典 / 缺 player）直接回落默认档，别让后面 .has() 崩掉
	if not loaded is Dictionary:
		push_warning('存档内容损坏，使用默认档')
		return
	var data := loaded as Dictionary
	if not data.has('player') or not data['player'] is Dictionary:
		push_warning('存档缺少 player 字段，使用默认档')
		return
	save_data = data
	_ensure_settings()

func save() -> void:
	# 先写临时文件再替换，避免写到一半崩溃把存档写成坏档
	var temp_path := SAVE_FILE_PATH + '.tmp'
	var file = FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		push_warning('存档写入失败：%s' % temp_path)
		return
	file.store_var(save_data)
	file.close()
	var dir := DirAccess.open('user://')
	if dir != null:
		dir.rename(temp_path, SAVE_FILE_PATH)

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
