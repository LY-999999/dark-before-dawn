extends AudioStreamPlayer
## 音乐总监（Autoload：MusicPlayer）
##
## 三段音乐：
##   1) 菜单 / 城镇：沿用本节点原有的 "Hear What They Say"（stream 写在 tscn 里）
##   2) 竞技场前 5 分钟：慢节奏《黎明之前》CALM_TRACK
##   3) 赫岚登场后：快节奏《蚀雾使》BOSS_TRACK
##
## 切换由两处驱动：
##   场景变化 → 自动进出竞技场曲（不用改任何菜单脚本）
##   EnemyManager.boss_spawned → main.gd 调用 enter_boss()

const CALM_TRACK := "res://assets/audio/bgm/bgm_calm_dawn.wav"
const BOSS_TRACK := "res://assets/audio/bgm/bgm_boss_heran.wav"
const ARENA_SCENE := "res://scenes/main/main.tscn"

## 竞技场两首曲子的音量（MUSIC 总线上的相对音量，压得比音效低一档）
@export var calm_volume_db: float = -14.0
@export var boss_volume_db: float = -11.0
## 进竞技场 / 离开竞技场的淡变时长
@export var fade_in_time: float = 2.5
@export var fade_out_time: float = 2.0
## Boss 登场的交叉淡变（短一点，让鼓点砸在吼叫/落地的那一刻）
@export var boss_fade_time: float = 1.2

enum Mode { MENU, ARENA_CALM, ARENA_BOSS }

@onready var timer: Timer = $Timer
@onready var calm_player: AudioStreamPlayer = $CalmPlayer
@onready var boss_player: AudioStreamPlayer = $BossPlayer

var _mode: int = Mode.MENU
## 菜单曲在 tscn 里的原始音量，淡出后按这个值还原
var _menu_volume_db: float = 0.0
## 每个播放器的淡变 Tween，避免两条淡变互相打架
var _tweens: Dictionary = {}


func _ready() -> void:
	finished.connect(on_finished)
	timer.timeout.connect(on_timer_timeout)
	_menu_volume_db = volume_db
	_setup_loop_player(calm_player, CALM_TRACK, calm_volume_db)
	_setup_loop_player(boss_player, BOSS_TRACK, boss_volume_db)
	_mode = Mode.MENU


func _process(_delta: float) -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var in_arena: bool = scene.scene_file_path == ARENA_SCENE
	if in_arena and _mode == Mode.MENU:
		enter_arena()
	elif not in_arena and _mode != Mode.MENU:
		leave_arena()


# --- 对外接口 ---------------------------------------------------------------

## 进入竞技场：淡出菜单曲，淡入慢节奏曲
func enter_arena() -> void:
	if _mode == Mode.ARENA_BOSS:
		return
	_mode = Mode.ARENA_CALM
	_stop_menu(fade_in_time)
	_fade_in(calm_player, calm_volume_db, fade_in_time)


## Boss 登场：慢节奏曲淡出，快节奏曲淡入（交叉淡变）
func enter_boss() -> void:
	if _mode == Mode.ARENA_BOSS:
		return
	_mode = Mode.ARENA_BOSS
	_stop_menu(boss_fade_time)
	_fade_out(calm_player, boss_fade_time)
	_fade_in(boss_player, boss_volume_db, boss_fade_time)


## 战斗收尾（死亡 / 击败 Boss）：只把竞技场音乐淡出，结算界面自己放 jingle
func fade_out_arena(time: float = 1.2) -> void:
	_fade_out(calm_player, time)
	_fade_out(boss_player, time)


## 离开竞技场：停掉竞技场音乐，恢复菜单曲
func leave_arena() -> void:
	_mode = Mode.MENU
	_fade_out(calm_player, fade_out_time)
	_fade_out(boss_player, fade_out_time)
	_play_menu(fade_out_time)


# --- 菜单曲（保留原来的“放完歇一会儿再放”逻辑） ---------------------------

func on_finished():
	if _mode != Mode.MENU:
		return
	timer.start()

func on_timer_timeout():
	if _mode != Mode.MENU:
		return
	stop()
	play()


func _play_menu(time: float) -> void:
	timer.stop()
	if not playing:
		volume_db = -60.0
		play()
	_fade_to(self, _menu_volume_db, time)


func _stop_menu(time: float) -> void:
	if not playing:
		return
	timer.stop()
	_fade_out(self, time)


# --- 淡变工具 ---------------------------------------------------------------

func _fade_in(player: AudioStreamPlayer, target_db: float, time: float) -> void:
	if player == null or player.stream == null:
		return
	if not player.playing:
		player.volume_db = -60.0
		player.play()
	_fade_to(player, target_db, time)


func _fade_out(player: AudioStreamPlayer, time: float) -> void:
	if player == null or not player.playing:
		return
	_fade_to(player, -60.0, time, true)


func _fade_to(player: AudioStreamPlayer, target_db: float, time: float, stop_after: bool = false) -> void:
	var running := _tweens.get(player) as Tween
	if running != null and running.is_valid():
		running.kill()
	if time <= 0.0:
		player.volume_db = target_db
		if stop_after:
			player.stop()
		return
	var tween: Tween = create_tween()
	tween.tween_property(player, "volume_db", target_db, time)
	if stop_after:
		tween.tween_callback(player.stop)
	_tweens[player] = tween


# --- 资源准备 ---------------------------------------------------------------

## 载入 WAV 并打开循环（WAV 的 loop 在导入设置里默认关着，这里在运行时补上，
## 这样不用手改 .import，也不会影响其它音频资源）
func _setup_loop_player(player: AudioStreamPlayer, path: String, target_db: float) -> void:
	if not ResourceLoader.exists(path):
		push_warning("BGM 资源缺失：%s（用编辑器打开一次工程会自动导入）" % path)
		return
	var stream := load(path)
	if stream == null:
		return
	if stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		if wav.loop_mode == AudioStreamWAV.LOOP_DISABLED:
			var frames := _get_wav_frames(wav)
			if frames > 0:
				wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
				wav.loop_begin = 0
				wav.loop_end = frames
	player.stream = stream
	player.volume_db = target_db


## 帧数：QOA / ADPCM 这类压缩流的 data 不是裸 PCM，按 data 大小算会得到 0，
## 所以优先用「时长 × 采样率」推算，算不出来再退回按位深估算。
func _get_wav_frames(wav: AudioStreamWAV) -> int:
	var by_length: int = int(round(wav.get_length() * float(wav.mix_rate)))
	if by_length > 0:
		return by_length

	var frame_bytes: int = 1 if not wav.stereo else 2   # 8bit
	if wav.format == AudioStreamWAV.FORMAT_16_BITS:
		frame_bytes = 2 if not wav.stereo else 4
	elif wav.format != AudioStreamWAV.FORMAT_8_BITS:
		return 0
	return int(wav.data.size() / float(frame_bytes))


## 退出时主动释放播放实例与音频资源，避免 "Leaked instance: AudioStreamPlaybackMP3"
func _exit_tree() -> void:
	if timer != null:
		timer.stop()
	if calm_player != null:
		calm_player.stop()
		calm_player.stream = null
	if boss_player != null:
		boss_player.stop()
		boss_player.stream = null
	stop()
	stream = null

## 窗口关闭 / 主动退出时也先停掉音频，让混音线程有时间回收 playback
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		stop()
		stream = null
