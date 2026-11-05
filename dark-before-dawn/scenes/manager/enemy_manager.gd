extends Node
class_name EnemyManager

const SPAWN_RADIUS: int = 150
const ELITE_HEALTH_MULTIPLIER := 5.0
const ELITE_SCALE := Vector2(1.35, 1.35)

## 敌人血量随难度（每 5 秒 +1）成长：前期慢、后期快，跟上玩家的强化速度
const HEALTH_GROWTH_LINEAR := 0.045
const HEALTH_GROWTH_QUAD := 0.00055

signal elite_spawned(minute: int, elite: Node2D)
signal boss_spawned(boss: Node2D)
signal boss_reveal_requested(localization_key: String)

@export var basic_enemy_scene: PackedScene
@export var wizard_enemy_scene: PackedScene
@export var bat_enemy_scene: PackedScene
@export var boss_scene: PackedScene
@export var arena_time_manager: ArenaTimeManager

@onready var timer = $Timer

var base_spawn_time = 0
var enemy_table = WeightedTable.new()

## 管理员模式可以关掉自动刷怪（普通刷怪、整分钟精英、黎明 Boss 一起停）
var spawn_enabled: bool = true
## Boss 战期间停止一切自动刷怪
var boss_active: bool = false

func _ready() -> void:
	enemy_table.add_item(basic_enemy_scene, 10)
	base_spawn_time = timer.wait_time
	timer.timeout.connect(on_timer_timeout)
	arena_time_manager.arena_difficulty_increased.connect(on_arena_difficulty_increased)
	arena_time_manager.minute_elapsed.connect(on_minute_elapsed)
	arena_time_manager.dawn_reached.connect(on_dawn_reached)

func get_spawn_position() -> Vector2:
	var player = get_tree().get_first_node_in_group('player') as Node2D
	if player == null:
		# 找不到玩家时不要退回 (0,0)，那会在原点刷怪
		return Vector2.ZERO

	var spawn_position: Vector2 = Vector2.ZERO
	var random_direction = Vector2.RIGHT.rotated(randf_range(0, TAU))
	for i in 4:
		spawn_position = player.global_position + (random_direction * SPAWN_RADIUS)
		var additional_check_offset = random_direction * 20
		
		var query_parameters = PhysicsRayQueryParameters2D.create(
			player.global_position,
			spawn_position + additional_check_offset,
			1 #Layer Mask Bit
		)
		
		var result = get_tree().root.world_2d.direct_space_state.intersect_ray(query_parameters)
	
		if result.is_empty(): break
		else: random_direction = random_direction.rotated(deg_to_rad(90))
		
	return spawn_position


func on_timer_timeout() -> void:
	timer.start()
	
	if not spawn_enabled or boss_active:
		return
	# 没有玩家时（切场景/读档中）不要刷怪
	var player = get_tree().get_first_node_in_group('player') as Node2D
	if player == null:
		return
	
	var enemy_scene = enemy_table.pick_item()
	var enemy = enemy_scene.instantiate() as Node2D
	var entities_layer = get_tree().get_first_node_in_group('entities_layer')
	entities_layer.add_child(enemy)
	
	enemy.global_position = get_spawn_position()

func on_arena_difficulty_increased(arena_difficulty: int) -> void:
	var time_off = (.1 / 12) * arena_difficulty
	time_off = min(time_off, .7)
	
	timer.wait_time = base_spawn_time - time_off
	
	if arena_difficulty == 6:
		enemy_table.add_item(wizard_enemy_scene, 4)
	if arena_difficulty == 18:
		enemy_table.add_item(bat_enemy_scene, 10)

func on_minute_elapsed(minute: int) -> void:
	if not spawn_enabled:
		return
	if boss_active:
		return
	if arena_time_manager.has_reached_dawn:
		return
	spawn_elite(minute)

## 生成一只精英敌人。整分钟事件与管理员面板共用。
func spawn_elite(minute: int = 1) -> Node2D:
	var elite = spawn_enemy(basic_enemy_scene)
	if elite == null:
		return null
	elite.name = "Elite_%d" % minute
	elite.scale = ELITE_SCALE
	elite.set_meta("arena_enemy_tier", "elite")
	var health_component = elite.get_node_or_null("HealthComponent") as HealthComponent
	if health_component != null:
		health_component.max_health *= ELITE_HEALTH_MULTIPLIER
		health_component.current_health = health_component.max_health
		health_component.died.connect(on_elite_defeated)
	var velocity_component = elite.get_node_or_null("VelocityComponent") as VelocityComponent
	if velocity_component != null:
		velocity_component.max_speed = int(velocity_component.max_speed * 1.15)
	elite_spawned.emit(minute, elite)
	return elite

## 精英被击杀：广播出去，升级管理器会在下一次升级里提高铁砧的权重。
func on_elite_defeated() -> void:
	GameEvents.emit_elite_defeated()

func on_dawn_reached() -> void:
	if not spawn_enabled:
		return
	if boss_active:
		return
	spawn_boss()

## 生成终局 Boss。黎明事件与管理员面板共用。
func spawn_boss() -> Node2D:
	# 场上已经有一个 Boss 就不再刷第二只
	for node in get_tree().get_nodes_in_group('enemy'):
		if node is Node2D and node.has_meta('arena_enemy_tier') \
				and node.get_meta('arena_enemy_tier') == 'boss' and is_instance_valid(node):
			return node

	if boss_scene == null:
		if arena_time_manager != null:
			arena_time_manager.complete_arena()
		return null
	var boss = spawn_enemy(boss_scene, false)
	if boss == null:
		if arena_time_manager != null:
			arena_time_manager.complete_arena()
		return null
	boss_active = true
	# 不管 boss 是被打死、被清场还是切场景销毁，都要把标记放回去，
	# 否则自动刷怪会永久停摆
	boss.tree_exiting.connect(func(): boss_active = false)
	if arena_time_manager != null:
		print("[arena] Boss 出场，游戏时间 %.1f 秒" % arena_time_manager.get_time_elapsed())
	boss.name = "BossHeran"
	boss.set_meta("arena_enemy_tier", "boss")
	var health_component = boss.get_node_or_null("HealthComponent") as HealthComponent
	if health_component != null:
		health_component.died.connect(on_boss_defeated)
	boss_spawned.emit(boss)
	boss_reveal_requested.emit("boss.heran.reveal")
	return boss

func on_boss_defeated() -> void:
	boss_active = false
	GameEvents.emit_boss_defeated()
	arena_time_manager.complete_arena()

func spawn_enemy(enemy_scene: PackedScene, scale_health: bool = true) -> Node2D:
	if enemy_scene == null:
		return null
	var entities_layer = get_tree().get_first_node_in_group('entities_layer') as Node2D
	if entities_layer == null:
		return null
	var enemy = enemy_scene.instantiate() as Node2D
	entities_layer.add_child(enemy)
	if scale_health:
		apply_health_scaling(enemy)
	enemy.global_position = get_spawn_position()
	return enemy


## 当前难度下敌人的血量倍率
func get_health_multiplier() -> float:
	if arena_time_manager == null:
		return 1.0
	var difficulty := float(arena_time_manager.arena_difficulty)
	return 1.0 + HEALTH_GROWTH_LINEAR * difficulty + HEALTH_GROWTH_QUAD * difficulty * difficulty


## 按难度抬高敌人血量（Boss 与精英各有自己的倍率，不在这里处理）
func apply_health_scaling(enemy: Node2D) -> void:
	var health_component := enemy.get_node_or_null('HealthComponent') as HealthComponent
	if health_component == null:
		return
	var multiplier := get_health_multiplier()
	if multiplier <= 1.0:
		return
	health_component.max_health *= multiplier
	health_component.current_health = health_component.max_health

		
