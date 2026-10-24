extends CanvasLayer

@export var arena_time_manager: ArenaTimeManager
@onready var label: Label = $%Label
@onready var dawn_progress_bar: ProgressBar = $%DawnProgressBar

func _process(delta) -> void:
	if arena_time_manager == null:
		return
	
	var time_elapsed = arena_time_manager.get_time_elapsed()
	label.text = format_seconds_to_string(time_elapsed)
	dawn_progress_bar.value = arena_time_manager.get_dawn_progress() * 100.0

func format_seconds_to_string(seconds: float) -> String:
	var minutes = floor(seconds / 60)
	var remaining_seconds = seconds - (minutes * 60)
	
	return str(minutes) + ":" + ("%02d" % floor(remaining_seconds))
