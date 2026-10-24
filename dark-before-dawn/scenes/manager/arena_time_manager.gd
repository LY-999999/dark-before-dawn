extends Node
class_name ArenaTimeManager

signal arena_difficulty_increased(arena_difficulty: int)
signal dawn_progress(progress: float)
signal minute_elapsed(minute: int)
signal dawn_reached

const DIFFICULTY_INTERVAL = 5

@export var end_screen_scene: PackedScene
@onready var timer: Timer = $Timer

var arena_difficulty = 0
var previous_time = 0
var last_elapsed_minute = 0
var has_reached_dawn = false

func _ready() -> void:
	previous_time = timer.wait_time
	timer.timeout.connect(on_timer_timeout)
	dawn_progress.emit(0.0)

func _process(_delta: float) -> void:
	if has_reached_dawn:
		return

	dawn_progress.emit(get_dawn_progress())
	var elapsed_minute = int(get_time_elapsed() / 60.0)
	while last_elapsed_minute < elapsed_minute:
		last_elapsed_minute += 1
		minute_elapsed.emit(last_elapsed_minute)

	var next_time_target = timer.wait_time - ((arena_difficulty + 1) * DIFFICULTY_INTERVAL)
	if timer.time_left <= next_time_target:
		arena_difficulty += 1
		arena_difficulty_increased.emit(arena_difficulty)

func get_time_elapsed() -> float:
	return timer.wait_time - timer.time_left

func get_dawn_progress() -> float:
	if timer.wait_time <= 0.0:
		return 1.0
	return clamp(get_time_elapsed() / timer.wait_time, 0.0, 1.0)

func on_timer_timeout() -> void:
	if has_reached_dawn:
		return
	has_reached_dawn = true
	dawn_progress.emit(1.0)
	dawn_reached.emit()

func complete_arena() -> void:
	var end_screen_instance = end_screen_scene.instantiate()
	add_child(end_screen_instance)
	end_screen_instance.play_jingle()
	SaveManager.save()
