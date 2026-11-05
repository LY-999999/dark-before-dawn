extends CharacterBody2D
class_name Player

@export var arena_time_manager: ArenaTimeManager
@export var hurtbox_area: Area2D
@export var town_mode: bool = false

@onready var player_texture: PlayerTexture = %PlayerTexture
@onready var damage_interval_timer = $DamageIntervalTimer as Timer
@onready var health_component = $HealthComponent as HealthComponent
@onready var health_bar = $HealthBar
@onready var abilities = $Abilities
@onready var animation_player = $AnimationPlayer
@onready var visuals = $Visuals
@onready var velocity_component: VelocityComponent = $VelocityComponent
@onready var dash_component: DashComponent = $DashComponent 

var number_colliding_bodies: int = 0
## 当前贴在身上的实体（进出成对记账，冲刺时也保留）
var _colliding_bodies: Array[Node2D] = []
## 「回复」卡回血比例
const HEAL_RATIO: float = 0.3
## 「蛋白粉」/「九龙之力」：全属性提升比例
const PROTEIN_BONUS: float = 0.05
const NINE_DRAGONS_BONUS: float = 0.15
## 「血橙」：每层按基础血量提高的生命上限
const BLOOD_ORANGE_HP: float = 0.12
## 「drink me!」：体型缩放
const DRINK_ME_SCALE: float = 0.85
## 「献祭」：最大生命 -20%，全部伤害 +40%
const SACRIFICE_HP_LOSS: float = 0.8
const SACRIFICE_DAMAGE: float = 1.4
## 「黑暗之拥」：最大生命 -50%（换来影子概率与伤害）
const SHADOW_EMBRACE_HP_LOSS: float = 0.5
## 「脑白金」：每层拾取经验值提升比例
const XP_GAIN_BONUS: float = 0.1

var base_speed: float = 0.0
var base_max_health: float = 0.0
var base_hurtbox_radius: float = 0.0
var base_body_radius: float = 0.0
## 当前体型倍率（drink me! 会改小）与朝向，两者一起决定 visuals.scale
var body_scale: float = 1.0
var _facing_sign: float = 1.0

@onready var hurtbox_shape: CollisionShape2D = $CollisionArea2D/CollisionShape2D
@onready var body_shape: CollisionShape2D = $Collision

func _ready() -> void:
	player_texture.set_player_skin(ClassManager.current_class.texture_path)
	
	health_bar.visible = !town_mode
	if not town_mode:
		# 开新一局：把 autoload 里的跨局状态清干净
		GameEvents.reset_run_state()
		arena_time_manager.arena_difficulty_increased.connect(on_arena_difficulty_increased)
		
	
	base_speed = velocity_component.max_speed
	base_max_health = health_component.max_health
	# 复制一份碰撞形状，改成自己专属的实例后再调整大小
	hurtbox_shape.shape = hurtbox_shape.shape.duplicate()
	body_shape.shape = body_shape.shape.duplicate()
	var hurtbox_circle := hurtbox_shape.shape as CircleShape2D
	var body_circle := body_shape.shape as CircleShape2D
	if hurtbox_circle != null:
		base_hurtbox_radius = hurtbox_circle.radius
	if body_circle != null:
		base_body_radius = body_circle.radius
	
	hurtbox_area.body_entered.connect(on_body_entered)
	hurtbox_area.body_exited.connect(on_body_exited)
	damage_interval_timer.timeout.connect(on_damage_interval_timer_timeout)
	health_component.health_decreased.connect(on_health_decreased)
	health_component.health_changed.connect(on_health_changed)
	GameEvents.ability_upgrade_added.connect(on_ability_upgrade_added)
	health_bar.set_value(health_component.get_health_percent())


func _process(delta: float) -> void:
	var movement_vector = get_movement_vector()
	var direction = movement_vector.normalized()

	if dash_component.dashing:
		velocity_component.accelerate_in_direction(
			Vector2(sign(movement_vector.x), movement_vector.y).normalized(),
			dash_component.speed,
			dash_component.acceleration
		)
	else:
		velocity_component.accelerate_in_direction(direction) 
	
	velocity_component.move(self)
	play_animation(movement_vector)

func play_animation(direction: Vector2) -> void:
	if not dash_component.dashing:
		if (direction.x != 0 || direction.y != 0):
			animation_player.play('walk')
		else: 
			animation_player.play('idle')
	
	var move_sign = sign(direction.x)
	if move_sign != 0:
		_facing_sign = move_sign
	# 朝向与体型乘在一起，不要互相覆盖
	visuals.scale = Vector2(_facing_sign * body_scale, body_scale)

func get_movement_vector() -> Vector2:
	var x_movement = Input.get_action_strength('move_right') - Input.get_action_strength('move_left')
	var y_movement = Input.get_action_strength('move_down') - Input.get_action_strength('move_up')
	
	return Vector2(x_movement, y_movement)

func check_deal_damage() -> void:
	if number_colliding_bodies == 0 || !damage_interval_timer.is_stopped(): return
	
	health_component.damage(1)
	damage_interval_timer.start()

func update_health_display():
	health_bar.value = health_component.get_health_percent()
	
func on_body_entered(body: Node2D) -> void:
	# 用集合记着，冲刺时也照样计数，避免进出一边漏一边漏导致计数漂移
	if _colliding_bodies.has(body):
		return
	_colliding_bodies.append(body)
	number_colliding_bodies = _colliding_bodies.size()
	if dash_component.dashing:
		return
	check_deal_damage()

func on_body_exited(body: Node2D) -> void:
	_colliding_bodies.erase(body)
	number_colliding_bodies = _colliding_bodies.size()

func on_damage_interval_timer_timeout() -> void:
	check_deal_damage()

func on_health_decreased() -> void:
	GameEvents.emit_player_damaged()
	update_health_display()
	$HitRandomStreamPlayer.play_random()

func on_health_changed() -> void:
	update_health_display()

func on_ability_upgrade_added(ability_upgrade: AbilityUpgrade, current_upgrades: Dictionary) -> void:
	if ability_upgrade is Ability:
		var ability = ability_upgrade as Ability
		var controller: Node = ability.ability_controller_scene.instantiate()
		# 打上来源标记，管理员模式按标记移除对应能力
		controller.set_meta("ability_upgrade_id", ability_upgrade.id)
		abilities.add_child(controller)
	elif ability_upgrade.id == 'heal':
		health_component.heal(health_component.max_health * HEAL_RATIO)

	apply_stat_upgrades(current_upgrades)

	# 「流血了」：拥有该卡（层数 > 0）时命中附加流血
	GameEvents.bleed_enabled = current_upgrades.has('bleed') \
		and int(current_upgrades['bleed']['quantity']) > 0


## 按当前升级刷新：全属性倍率、生命上限、移动速度、体型
func apply_stat_upgrades(current_upgrades: Dictionary) -> void:
	var all_mult := get_all_stats_multiplier(current_upgrades)
	GameEvents.all_stats_multiplier = all_mult

	# 「献祭」：最大生命 -20%，全部伤害 +40%
	var sacrificed: bool = current_upgrades.has('sacrifice') \
		and int(current_upgrades['sacrifice']['quantity']) > 0
	GameEvents.damage_multiplier = SACRIFICE_DAMAGE if sacrificed else 1.0
	var sacrifice_hp: float = SACRIFICE_HP_LOSS if sacrificed else 1.0

	# 「脑白金」：拾取经验值倍率
	var xp_level := 0
	if current_upgrades.has('xp_gain'):
		xp_level = int(current_upgrades['xp_gain']['quantity'])
	GameEvents.experience_gain_multiplier = 1.0 + XP_GAIN_BONUS * xp_level

	# 「黑暗之拥」：最大生命 -50%，换来影子必定出现与更高影子伤害
	var embrace: bool = current_upgrades.has('shadow_embrace') \
		and int(current_upgrades['shadow_embrace']['quantity']) > 0
	var embrace_hp: float = SHADOW_EMBRACE_HP_LOSS if embrace else 1.0

	# --- 生命上限：基础值 × (1 + 12% × 血橙层数) × 全属性倍率 × 献祭 × 黑暗之拥 ---
	var orange_level := 0
	if current_upgrades.has('blood_orange'):
		orange_level = int(current_upgrades['blood_orange']['quantity'])
	var new_max: float = base_max_health * (1.0 + BLOOD_ORANGE_HP * orange_level) * all_mult * sacrifice_hp * embrace_hp
	var old_max: float = health_component.max_health
	# 上限变化时，当前血量按比例缩放（并至少留 1 点，避免拿卡当场暴毙）
	if old_max > 0.0 and not is_equal_approx(new_max, old_max):
		var health_ratio: float = new_max / old_max
		var new_current: float = clampf(health_component.current_health * health_ratio, 1.0, new_max)
		health_component.max_health = new_max
		health_component.current_health = new_current
		health_component.health_changed.emit()

	# --- 移动速度 ---
	var speed_level := 0
	if current_upgrades.has('player_speed'):
		speed_level = int(current_upgrades['player_speed']['quantity'])
	velocity_component.max_speed = base_speed * (1.0 + speed_level * 0.1) * all_mult

	# --- 体型（drink me!） ---
	var small: bool = current_upgrades.has('drink_me') \
		and int(current_upgrades['drink_me']['quantity']) > 0
	body_scale = DRINK_ME_SCALE if small else 1.0
	# 朝向翻转交给 play_animation，这里只记体型，避免两套逻辑互抢 scale
	visuals.scale = Vector2(_facing_sign * body_scale, body_scale)
	set_shape_radius(hurtbox_shape, base_hurtbox_radius * body_scale)
	set_shape_radius(body_shape, base_body_radius * body_scale)


func get_all_stats_multiplier(current_upgrades: Dictionary) -> float:
	var mult := 1.0
	if current_upgrades.has('protein'):
		mult *= pow(1.0 + PROTEIN_BONUS, int(current_upgrades['protein']['quantity']))
	if current_upgrades.has('nine_dragons'):
		mult *= pow(1.0 + NINE_DRAGONS_BONUS, int(current_upgrades['nine_dragons']['quantity']))
	return mult


func set_shape_radius(shape_node: CollisionShape2D, radius: float) -> void:
	var circle := shape_node.shape as CircleShape2D
	if circle != null:
		circle.radius = radius

func on_arena_difficulty_increased(difficulty: int):
	var health_regeneration_quantity = MetaProgression.get_upgrade_count('health_regeneration')
	if health_regeneration_quantity > 0:
		var is_thirty_second_interval = (difficulty % 6) == 0
		if is_thirty_second_interval:
			health_component.heal(health_regeneration_quantity)
