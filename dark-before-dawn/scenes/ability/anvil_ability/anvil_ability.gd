extends Node2D
class_name AnvilAbility

## 铁砧本体：播放下落/砸地动画，命中判定交给场景里的 HitboxComponent。
## 史莱姆砧：落地瞬间（动画砸到地面的时间点）在周围三角区域分裂三个小铁砧。
const ANVIL_SCENE := preload('res://scenes/ability/anvil_ability/anvil_ability.tscn')
## 从生成到砸到地面的时间，和 anvil_ability.tscn 里 default 动画的落点时间一致
const LAND_TIME: float = 0.2

@onready var hitbox_component: Area2D = $HitboxComponent

## 以下是「史莱姆砧」用的参数，由控制器在 add_child 之前写入
var split_on_land: bool = false
var split_damage: float = 0.0
var split_scale: float = 0.45
var split_spread: float = 22.0
var split_count: int = 3

func _ready() -> void:
	if split_on_land:
		_split_after_landing()

func _split_after_landing() -> void:
	await get_tree().create_timer(LAND_TIME).timeout
	if not is_instance_valid(self) or not is_inside_tree():
		return
	_spawn_split()

func _spawn_split() -> void:
	var parent := get_parent()
	if parent == null:
		return
	var base_angle := randf() * TAU
	for i in split_count:
		var shard := ANVIL_SCENE.instantiate() as AnvilAbility
		# 小铁砧不再分裂，避免无限增殖
		shard.split_on_land = false
		parent.add_child(shard)
		var angle: float = base_angle + TAU * float(i) / float(split_count)
		shard.global_position = global_position + Vector2.RIGHT.rotated(angle) * split_spread
		shard.scale = scale * split_scale
		shard.hitbox_component.damage = split_damage

func start_queue_free_timer():
	await get_tree().create_timer(5).timeout
	
	queue_free()
