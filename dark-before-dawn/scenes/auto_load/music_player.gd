extends AudioStreamPlayer

@onready var timer: Timer = $Timer

func _ready() -> void:
	finished.connect(on_finished)
	timer.timeout.connect(on_timer_timeout)

func on_finished():
	timer.start()

func on_timer_timeout():
	stop()
	play()

## 退出时主动释放播放实例与音频资源，避免 "Leaked instance: AudioStreamPlaybackMP3"
func _exit_tree() -> void:
	if timer != null:
		timer.stop()
	stop()
	stream = null

## 窗口关闭 / 主动退出时也先停掉音频，让混音线程有时间回收 playback
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		stop()
		stream = null
