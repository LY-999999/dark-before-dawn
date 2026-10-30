extends Node

@export var end_screen_scene: PackedScene

@onready var player: Player = %Player
@onready var enemy_manager: EnemyManager = $EnemyManager

var pause_menu_scene = preload('res://scenes/ui/pause_menu.tscn')

func _ready():
	player.health_component.died.connect(on_player_died)
	# 竞技场：前 5 分钟慢节奏，Boss 出场后换快节奏（音乐由 MusicPlayer 统一管理）
	MusicPlayer.enter_arena()
	enemy_manager.boss_spawned.connect(on_boss_spawned)
	GameEvents.boss_defeated.connect(on_boss_defeated)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed('pause'):
		add_child(pause_menu_scene.instantiate())
		get_tree().root.set_input_as_handled()

func on_boss_spawned(_boss: Node2D) -> void:
	MusicPlayer.enter_boss()

func on_boss_defeated() -> void:
	# 结算界面会播 jingle，这里先把战斗音乐淡出
	MusicPlayer.fade_out_arena(1.5)

func on_player_died():
	MusicPlayer.fade_out_arena(1.0)
	var end_screen_instance = end_screen_scene.instantiate()
	add_child(end_screen_instance)
	end_screen_instance.set_defeat()
	SaveManager.save()
