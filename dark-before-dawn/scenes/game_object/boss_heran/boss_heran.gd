extends CharacterBody2D

## 终局 Boss。音乐与文案由 boss_reveal_requested 信号的订阅方接入。
const MAX_HEALTH := 250.0
const MOVE_SPEED := 28

@onready var visuals: Node2D = $Visuals
@onready var velocity_component: VelocityComponent = $VelocityComponent
@onready var hurtbox_component: HurtboxComponent = $HurtboxComponent
@onready var health_component: HealthComponent = $HealthComponent
@onready var hit_random_audio_player: RandomStreamPlayer2DComponent = $HitRandomAudioPlayerComponent

func _ready() -> void:
	health_component.max_health = MAX_HEALTH
	health_component.current_health = MAX_HEALTH
	velocity_component.max_speed = MOVE_SPEED
	hurtbox_component.hit.connect(on_hit)

func _process(_delta: float) -> void:
	velocity_component.accelerate_to_player()
	velocity_component.move(self)
	var move_sign = sign(velocity.x)
	if move_sign != 0:
		visuals.scale = Vector2(-move_sign, 1)

func on_hit() -> void:
	hit_random_audio_player.play_random()
