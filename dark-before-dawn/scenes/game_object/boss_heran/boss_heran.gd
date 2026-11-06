extends CharacterBody2D

const ArenaBounds := preload("res://scripts/arena_bounds.gd")

## 终局 Boss「赫岚」
##   入场：冻结全场 → 吼叫（波纹）→ 从屏幕外坠落（镜头拉近跟拍）→ 落地冲击波把全场小怪弹出（不掉经验）
##   之后循环四种行为：跟随 / 跳跃 / 冲撞 / 吼叫召唤
enum State { INTRO, IDLE, CHASE, JUMP, CHARGE, ROAR, DEAD }

const MAX_HEALTH := 800.0
const MOVE_SPEED := 34.0

## 行为权重：跟随 35 / 跳跃 30 / 冲撞 25 / 吼叫 10
const WEIGHT_CHASE := 35
const WEIGHT_JUMP := 30
const WEIGHT_CHARGE := 25
const WEIGHT_ROAR := 10

const ACTION_INTERVAL := 1.1
const CHASE_TIME := 2.4
const JUMP_TIME := 0.5
const JUMP_HOP_HEIGHT := 34.0
const CHARGE_SPEED := 320.0
const CHARGE_MAX_TIME := 1.6
const CHARGE_HIT_RADIUS := 30.0
const STUN_TIME := 1.4

## 前摇时间（跳跃小幅加长、冲撞大幅加长）
const JUMP_WINDUP_TIME := 0.3
const JUMP_STRETCH_TIME := 0.22
const CHARGE_WINDUP_TIME := 0.8
## 冲撞前最后一瞬变红
const CHARGE_FLASH_TIME := 0.12
const CHARGE_FLASH_TINT := Color(1.0, 0.32, 0.32, 1.0)
## 撞墙疲惫时变灰
const EXHAUST_TINT := Color(0.55, 0.55, 0.62, 1.0)

const MINION_COUNT := 6
const MINION_HEALTH := 20.0
const MINION_RADIUS := 44.0
## 召唤时两个碰撞体中心的最小距离（Boss 半径 + 小怪半径 + 余量）
const MINION_BOSS_CLEARANCE := 26.0
## 两只召唤小怪中心之间的期望间距
const MINION_SPACING := 12.0
## 圆环落点不合法时按这个步长向两侧扩展搜索（弧度），最多转半圈
const MINION_SPAWN_ANGLE_STEP := 0.26
const MINION_SPAWN_ANGLE_STEPS := 12

const INTRO_ZOOM := 1.3
const INTRO_FALL_HEIGHT := 340.0
const SOUND_WAVE_SCENE := preload('res://scenes/effects/sound_wave/sound_wave.tscn')
const VIAL_SCENE := preload('res://scenes/game_object/experience_vial/experience_vial.tscn')
const MINION_SCENE := preload('res://scenes/game_object/basic_enemy/basic_enemy.tscn')
const MINION_WIZARD_SCENE := preload('res://scenes/game_object/wizard_enemy/wizard_enemy.tscn')

@onready var visuals: Node2D = $Visuals
@onready var velocity_component: VelocityComponent = $VelocityComponent
@onready var hurtbox_component: HurtboxComponent = $HurtboxComponent
@onready var health_component: HealthComponent = $HealthComponent
@onready var hit_random_audio_player: RandomStreamPlayer2DComponent = $HitRandomAudioPlayerComponent

var _state: int = State.INTRO
var _facing: float = 1.0
var _squash: Vector2 = Vector2.ONE
var _dead: bool = false
## 入场演出是否还在进行（用于 _exit_tree 兜底恢复暂停）
var _intro_running: bool = false
## 角斗场围墙内侧矩形（世界坐标），第一次用到时缓存
var _arena_inner_rect := Rect2()


func _ready() -> void:
	# 先算好角斗场边界，后面所有直接改坐标的演出（入场 / 跳跃 / 召唤）都用它夹住
	_arena_inner_rect = ArenaBounds.compute_inner_rect(self)
	health_component.max_health = MAX_HEALTH
	health_component.current_health = MAX_HEALTH
	velocity_component.max_speed = MOVE_SPEED
	hurtbox_component.hit.connect(on_hit)
	health_component.died.connect(on_died)
	if GameEvents.skip_boss_intro:
		# 管理员手动刷出来的 Boss 不放入场演出；玩家贴墙时也要把它拉回场内
		global_position = clamp_target_inside_arena(get_arena_center())
		_state = State.IDLE
		run_loop.call_deferred()
		return
	global_position = get_arena_center() + Vector2(0, -INTRO_FALL_HEIGHT)
	start_intro.call_deferred()


func _exit_tree() -> void:
	# 入场演出中途被清场 / 切场景时，协程会在 await 处静默终止，
	# 这里兜底把「全场暂停」和镜头权限还回去，否则游戏会永久卡住
	if not _intro_running:
		return
	_intro_running = false
	if is_inside_tree() and get_tree() != null:
		get_tree().paused = false
	var camera := get_camera()
	if is_instance_valid(camera):
		camera.release_focus()
		camera.clear_arena_limits()


func _process(_delta: float) -> void:
	if _dead:
		return
	match _state:
		State.CHASE:
			velocity_component.accelerate_to_player()
			velocity_component.move(self)
			update_facing(velocity.x)
			clamp_inside_arena()
		State.IDLE:
			velocity_component.decelerate()
			velocity_component.move(self)
			update_facing(velocity.x)
			clamp_inside_arena()


# --- 入场演出 -------------------------------------------------------------

func start_intro() -> void:
	if _dead or not is_inside_tree():
		return
	_state = State.INTRO
	# 入场演出期间全场暂停，只有 boss 自己还在动
	process_mode = Node.PROCESS_MODE_ALWAYS
	_intro_running = true
	get_tree().paused = true
	clear_battle_effects()

	var center := clamp_target_inside_arena(get_arena_center())
	global_position = center + Vector2(0, -INTRO_FALL_HEIGHT)
	_squash = Vector2(0.9, 1.15)
	apply_visual_scale()

	# 吼叫阶段：镜头留在场上（只拉近），波纹出现在屏幕中心正上方
	var player := get_tree().get_first_node_in_group('player') as Node2D
	var camera := get_camera()
	if camera != null and player != null:
		# 限制镜头不要越出竞技场，避免看到地图外的空白
		var arena_rect := get_camera_bounds()
		if arena_rect.size != Vector2.ZERO:
			camera.set_arena_limits(arena_rect)
		camera.focus_on(player, INTRO_ZOOM)

	# 1) 吼叫：屏幕中心正上方扩散波纹
	play_roar_sound()
	spawn_sound_wave(center + Vector2(0, -150), 200.0, 1.15, 3)
	await wait(1.0, true)

	# 2) 从屏幕外坠落（镜头跟随 boss）
	if is_instance_valid(camera):
		camera.focus_on(self, INTRO_ZOOM)
	var fall := make_tween(true)
	fall.tween_property(self, "global_position", center, 0.4).set_ease(Tween.EASE_IN)
	fall.parallel().tween_method(set_squash_amount, 0.0, 1.0, 0.4)
	await fall.finished
	clamp_inside_arena()

	# 3) 落地：压扁 + 冲击波 + 把全场小怪弹出（不掉经验）
	_set_squash_now(Vector2(1.4, 0.6))
	spawn_sound_wave(center + Vector2(0, -6), 170.0, 0.85, 2)
	knock_out_all_enemies(false)
	await squash_back(0.38, 1.0, true)

	await wait(0.5, true)
	if is_instance_valid(camera):
		camera.release_focus()
		camera.clear_arena_limits()
	_intro_running = false
	get_tree().paused = false
	# 演出结束：恢复正常的暂停行为（按 ESC 时 boss 也要停手）
	process_mode = Node.PROCESS_MODE_INHERIT
	# 演出途中就被打死了就别把状态改回 IDLE，也不会再进行为循环
	if _dead:
		return
	_state = State.IDLE
	run_loop()


# --- 行为循环 -------------------------------------------------------------

func run_loop() -> void:
	while is_inside_tree() and not _dead:
		await wait(ACTION_INTERVAL)
		if _dead or _state != State.IDLE:
			continue
		match pick_action():
			State.JUMP:
				await do_jump()
			State.CHARGE:
				await do_charge()
			State.ROAR:
				await do_roar()
			_:
				await do_chase()


func pick_action() -> int:
	var total: int = WEIGHT_CHASE + WEIGHT_JUMP + WEIGHT_CHARGE + WEIGHT_ROAR
	var roll := randi_range(1, total)
	if roll <= WEIGHT_CHASE:
		return State.CHASE
	roll -= WEIGHT_CHASE
	if roll <= WEIGHT_JUMP:
		return State.JUMP
	roll -= WEIGHT_JUMP
	if roll <= WEIGHT_CHARGE:
		return State.CHARGE
	return State.ROAR


## 1) 跟随玩家
func do_chase() -> void:
	_state = State.CHASE
	var elapsed := 0.0
	while elapsed < CHASE_TIME and not _dead and is_inside_tree():
		await get_tree().process_frame
		if get_tree().paused:
			continue
		elapsed += get_process_delta_time()
	if _state == State.CHASE:
		_state = State.IDLE


## 2) 跳跃：压缩 → 拉伸 → 扑向玩家 → 落地（弹出小怪并掉经验）
func do_jump() -> void:
	_state = State.JUMP

	var prep := make_tween()
	prep.tween_method(set_squash_amount, 0.0, 0.85, JUMP_WINDUP_TIME)
	prep.tween_method(set_squash_amount, 0.85, -0.45, JUMP_STRETCH_TIME)
	await prep.finished

	var start := global_position
	# 落点必须让 Boss 的碰撞体完整留在围墙内：玩家贴墙时直接落到玩家身上，
	# 会把 Boss 塞进墙里，随后物理去穿透可能把它挤到墙外
	var target := clamp_target_inside_arena(get_player_position())
	var hop := make_tween()
	hop.tween_method(func(p: Vector2) -> void: global_position = p, start, target, JUMP_TIME)
	hop.parallel().tween_property(visuals, "position:y", -JUMP_HOP_HEIGHT, JUMP_TIME * 0.5).set_ease(Tween.EASE_OUT)
	hop.chain().tween_property(visuals, "position:y", 0.0, JUMP_TIME * 0.5).set_ease(Tween.EASE_IN)
	await hop.finished
	visuals.position.y = 0.0
	clamp_inside_arena()

	# 落地（boss 落地动画）
	_set_squash_now(Vector2(1.35, 0.65))
	spawn_sound_wave(global_position + Vector2(0, -8), 130.0, 0.7, 2)
	knock_out_all_enemies(true)
	await squash_back(0.3)
	_state = State.IDLE


## 3) 冲撞：上下压缩蓄力 → 临射前变红 → 冲刺 → 撞墙变灰疲惫
func do_charge() -> void:
	_state = State.CHARGE

	# 前摇：上下压缩
	var wind := make_tween()
	wind.tween_method(set_wide_amount, 0.0, 1.0, CHARGE_WINDUP_TIME)
	await wind.finished

	# 蓄力最后一瞬变红
	modulate = CHARGE_FLASH_TINT
	await wait(CHARGE_FLASH_TIME)
	modulate = Color.WHITE

	# 冲出去时恢复成正常贴图（冲刺途中不拉伸）
	_set_squash_now(Vector2.ONE)
	# 前摇期间可能被小怪挤歪，出发前先回到墙内
	clamp_inside_arena()

	var dir: Vector2 = (get_player_position() - global_position).normalized()
	if dir == Vector2.ZERO:
		dir = Vector2.RIGHT
	_facing = 1.0 if dir.x >= 0.0 else -1.0
	apply_visual_scale()

	var elapsed := 0.0
	var hit_wall := false
	while elapsed < CHARGE_MAX_TIME and not _dead and is_inside_tree():
		if get_tree().paused:
			await get_tree().process_frame
			continue
		velocity = dir * CHARGE_SPEED
		move_and_slide()
		knock_out_nearby_enemies(CHARGE_HIT_RADIUS, true)
		elapsed += get_process_delta_time()
		if is_on_wall():
			hit_wall = true
			break
		# 兜底：物理没拦住（被挤进墙 / 出生点异常）时，强制拉回围墙内并当成撞墙
		if clamp_inside_arena():
			hit_wall = true
			break
		await get_tree().process_frame

	velocity = Vector2.ZERO
	if hit_wall:
		# 撞墙：左右压缩做碰撞动画，回弹后恢复
		var impact := Vector2(0.66, 1.3)
		_set_squash_now(impact)
		await squash_from(impact, 0.14)
		# 疲惫：变灰、动不了
		modulate = EXHAUST_TINT
		await wait(STUN_TIME)
		modulate = Color.WHITE
	_state = State.IDLE


## 4) 吼叫：原地抽搐 + 小波纹 + 召唤小弟
func do_roar() -> void:
	_state = State.ROAR
	for _i in 3:
		_set_squash_now(Vector2(1.06, 0.94))
		await wait(0.06)
		_set_squash_now(Vector2.ONE)
		await wait(0.06)

	play_roar_sound()
	spawn_sound_wave(global_position + Vector2(0, -18), 125.0, 0.8, 2)
	summon_minions()
	await wait(0.45)
	_state = State.IDLE


# --- 小怪弹出 -------------------------------------------------------------

## 在 Boss 周围找一个既在围墙内、又不和 Boss / 已生成小怪叠在一起的落点。
## 优先用原始圆环角度；贴墙被夹得太近时向两侧扩展搜索，避免小怪被夹在
## Boss 和墙之间，随后被物理去穿透挤进墙里。
func pick_minion_spawn_position(minion: Node2D, base_angle: float, used_centers: Array[Vector2]) -> Vector2:
	var arena := get_arena_inner_rect()
	var minion_rel := ArenaBounds.get_relative_hit_rect(minion)
	var boss_center := get_collision_center()
	var best := ArenaBounds.clamp_desired_position(minion, global_position, arena)
	var best_score := -INF
	for k in range(0, MINION_SPAWN_ANGLE_STEPS + 1):
		# 先试原角度，再按 ±15°、±30°… 向两侧扩展，尽量保持圆环分布
		var directions: Array = [1.0] if k == 0 else [1.0, -1.0]
		for direction in directions:
			var angle: float = base_angle + float(k) * MINION_SPAWN_ANGLE_STEP * float(direction)
			var desired: Vector2 = global_position \
				+ Vector2.RIGHT.rotated(angle) * MINION_RADIUS
			var candidate := ArenaBounds.clamp_desired_position(minion, desired, arena)
			var center: Vector2 = candidate + minion_rel.position + minion_rel.size * 0.5
			var gap := center.distance_to(boss_center)
			var crowd := INF
			for used in used_centers:
				crowd = minf(crowd, center.distance_to(used))
			if gap >= MINION_BOSS_CLEARANCE and crowd >= MINION_SPACING:
				return candidate
			var score := minf(gap, MINION_BOSS_CLEARANCE) + minf(crowd, MINION_SPACING)
			if score > best_score:
				best_score = score
				best = candidate
	return best


## 节点碰撞体中心的世界坐标（Boss 的碰撞形状有 y 偏移，不能拿节点原点当中心）
func get_collision_center() -> Vector2:
	var relative := ArenaBounds.get_relative_hit_rect(self)
	return global_position + relative.position + relative.size * 0.5


func knock_out_all_enemies(drop_xp: bool) -> void:
	var victims: Array = []
	for node in get_tree().get_nodes_in_group('enemy'):
		var enemy := node as Node2D
		if enemy == null or enemy == self or enemy.has_meta('knocked_out'):
			continue
		victims.append(enemy)
	for enemy in victims:
		knock_out_enemy(enemy, drop_xp)


func knock_out_nearby_enemies(radius: float, drop_xp: bool) -> void:
	for node in get_tree().get_nodes_in_group('enemy'):
		var enemy := node as Node2D
		if enemy == null or enemy == self or enemy.has_meta('knocked_out'):
			continue
		if enemy.global_position.distance_to(global_position) > radius:
			continue
		knock_out_enemy(enemy, drop_xp)


## 把小怪「弹出场外」：翻滚旋转飞出 + 淡出删除（可选掉落经验瓶）
func knock_out_enemy(enemy: Node2D, drop_xp: bool) -> void:
	if enemy == null or not is_instance_valid(enemy) or enemy.has_meta('knocked_out'):
		return
	enemy.set_meta('knocked_out', true)
	enemy.remove_from_group('enemy')
	enemy.set_process(false)
	enemy.set_physics_process(false)

	var hurtbox := enemy.get_node_or_null('HurtboxComponent')
	if hurtbox != null:
		hurtbox.set_deferred('monitoring', false)
		hurtbox.set_deferred('monitorable', false)
	var health := enemy.get_node_or_null('HealthComponent') as HealthComponent
	if health != null:
		health.invincible = true

	if drop_xp:
		drop_vial(enemy.global_position)

	var direction: Vector2 = enemy.global_position - global_position
	if direction == Vector2.ZERO:
		direction = Vector2.RIGHT
	direction = direction.normalized()
	var target: Vector2 = enemy.global_position + direction * randf_range(340.0, 480.0) \
		+ Vector2(0, randf_range(80.0, 170.0))

	var tween := make_tween()
	tween.set_parallel(true)
	tween.tween_property(enemy, 'global_position', target, 0.75).set_ease(Tween.EASE_OUT)
	tween.tween_property(enemy, 'rotation', randf_range(8.0, 14.0) * (1.0 if randf() > 0.5 else -1.0), 0.75)
	tween.tween_property(enemy, 'modulate:a', 0.0, 0.45).set_delay(0.3)
	tween.chain().tween_callback(enemy.queue_free)


func drop_vial(position: Vector2) -> void:
	var entities = get_tree().get_first_node_in_group('entities_layer')
	if entities == null:
		return
	var vial = VIAL_SCENE.instantiate()
	entities.add_child(vial)
	vial.global_position = position + Vector2(randf_range(-10.0, 10.0), randf_range(-10.0, 10.0))


func summon_minions() -> void:
	var entities = get_tree().get_first_node_in_group('entities_layer')
	if entities == null:
		return
	var spawned: Array = []
	var used_centers: Array[Vector2] = []
	for i in MINION_COUNT:
		var minion = MINION_SCENE.instantiate()
		entities.add_child(minion)
		var angle: float = TAU * float(i) / float(MINION_COUNT)
		# 贴墙吼叫时，直接按圆环算会把小怪生成到墙外；这里逐个挑安全的落点
		minion.global_position = pick_minion_spawn_position(minion, angle, used_centers)
		var relative := ArenaBounds.get_relative_hit_rect(minion)
		used_centers.append(minion.global_position + relative.position + relative.size * 0.5)
		var health := minion.get_node_or_null('HealthComponent') as HealthComponent
		if health != null:
			health.max_health = MINION_HEALTH
			health.current_health = MINION_HEALTH
		var texture := minion.get_node_or_null('Visuals/Texture') as Sprite2D
		if texture != null:
			texture.modulate = Color(0.78, 0.66, 1.0)
		spawned.append(minion)

	# 把离玩家最远的那只换成法师
	replace_farthest_minion_with_wizard(spawned)


## 召唤出来的小怪里，离玩家最远的一只变成法师
func replace_farthest_minion_with_wizard(minions: Array) -> void:
	var player := get_tree().get_first_node_in_group('player') as Node2D
	if player == null or minions.is_empty():
		return

	var farthest: Node2D = null
	var best_distance: float = -1.0
	for node in minions:
		var minion := node as Node2D
		if minion == null or not is_instance_valid(minion):
			continue
		var distance: float = player.global_position.distance_squared_to(minion.global_position)
		if distance > best_distance:
			best_distance = distance
			farthest = minion
	if farthest == null:
		return

	var spawn_position: Vector2 = farthest.global_position
	farthest.queue_free()

	var entities = get_tree().get_first_node_in_group('entities_layer')
	if entities == null:
		return
	var wizard = MINION_WIZARD_SCENE.instantiate()
	entities.add_child(wizard)
	wizard.global_position = spawn_position
	ArenaBounds.clamp_body_now(wizard, get_arena_inner_rect())
	var health := wizard.get_node_or_null('HealthComponent') as HealthComponent
	if health != null:
		health.max_health = MINION_HEALTH
		health.current_health = MINION_HEALTH
	var texture := wizard.get_node_or_null('Visuals/Texture') as Sprite2D
	if texture != null:
		texture.modulate = Color(0.78, 0.66, 1.0)


# --- 工具 ----------------------------------------------------------------

func make_tween(process_while_paused: bool = false) -> Tween:
	var tween := create_tween()
	if process_while_paused:
		tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	return tween


## 默认的等待会被 ESC 暂停打断（process_always=false）
func wait(seconds: float, process_always: bool = false) -> void:
	await get_tree().create_timer(seconds, process_always).timeout


func set_squash_amount(amount: float) -> void:
	_set_squash_now(Vector2(1.0 + amount * 0.35, 1.0 - amount * 0.32))


## 冲撞前摇：上下压缩（Y 压扁、X 变宽）
func set_wide_amount(amount: float) -> void:
	_set_squash_now(Vector2(1.0 + amount * 0.32, 1.0 - amount * 0.45))


func _set_squash_now(squash: Vector2) -> void:
	_squash = squash
	apply_visual_scale()


## 从某个形变弹性恢复到正常体型
func squash_from(from: Vector2, time: float, process_while_paused: bool = false) -> void:
	var tween := make_tween(process_while_paused)
	tween.tween_method(func(s: Vector2) -> void: _set_squash_now(s), from, Vector2.ONE, time) \
		.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	await tween.finished

func squash_back(time: float, amount: float = 1.0, process_while_paused: bool = false) -> void:
	var tween := make_tween(process_while_paused)
	tween.tween_method(set_squash_amount, amount, 0.0, time) \
		.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	await tween.finished


func apply_visual_scale() -> void:
	visuals.scale = Vector2(_facing * _squash.x, _squash.y)


func update_facing(horizontal_speed: float) -> void:
	if absf(horizontal_speed) < 1.0:
		return
	var new_facing: float = 1.0 if horizontal_speed > 0.0 else -1.0
	if not is_equal_approx(new_facing, _facing):
		_facing = new_facing
		apply_visual_scale()


func spawn_sound_wave(position: Vector2, radius: float, duration: float, rings: int) -> void:
	var layer = get_tree().get_first_node_in_group('foreground_layer')
	if layer == null:
		return
	var wave = SOUND_WAVE_SCENE.instantiate()
	wave.max_radius = radius
	wave.duration = duration
	wave.ring_count = rings
	layer.add_child(wave)
	wave.global_position = position


## 清除场上一切投射物与特效
func clear_battle_effects() -> void:
	var layer = get_tree().get_first_node_in_group('foreground_layer')
	if layer == null:
		return
	for child in layer.get_children():
		child.queue_free()


## 吼叫声占位：之后接真正的音效
func play_roar_sound() -> void:
	pass


func get_player_position() -> Vector2:
	var player = get_tree().get_first_node_in_group('player') as Node2D
	if player != null:
		return player.global_position
	return global_position


func get_arena_center() -> Vector2:
	return get_player_position()


## 入场跟拍时镜头可看的范围（保持原行为：包含围墙外的装饰地面，
## 这样 Boss 从画面上方坠落时镜头能跟上去，不会突然被锁在墙内）
func get_camera_bounds() -> Rect2:
	var scene := get_tree().current_scene
	if scene == null:
		return Rect2()
	var tilemap := scene.find_child('TileMap', true, false) as TileMap
	if tilemap == null or tilemap.tile_set == null:
		return Rect2()
	var used := tilemap.get_used_rect()
	var cell := Vector2(tilemap.tile_set.tile_size)
	return Rect2(Vector2(used.position) * cell, Vector2(used.size) * cell)


## 围墙内侧矩形（世界坐标）；算不出来时返回空 Rect2，所有夹取逻辑会退化为不处理
func get_arena_inner_rect() -> Rect2:
	if _arena_inner_rect.size.x <= 0.0 or _arena_inner_rect.size.y <= 0.0:
		_arena_inner_rect = ArenaBounds.compute_inner_rect(self)
	return _arena_inner_rect


## 把 Boss 的碰撞体整体夹回围墙内；返回是否真的挪动过
func clamp_inside_arena() -> bool:
	return ArenaBounds.clamp_body_now(self, get_arena_inner_rect())


## 返回一个让 Boss 碰撞体完整留在围墙内的落点
func clamp_target_inside_arena(target: Vector2) -> Vector2:
	return ArenaBounds.clamp_desired_position(self, target, get_arena_inner_rect())


func get_camera() -> Camera2D:
	var scene := get_tree().current_scene
	if scene == null:
		return null
	return scene.find_child('GameCamera', true, false) as Camera2D


func on_hit() -> void:
	hit_random_audio_player.play_random()


func on_died() -> void:
	_dead = true
	_state = State.DEAD
	get_tree().paused = false
	var camera := get_camera()
	if camera != null:
		camera.release_focus()
