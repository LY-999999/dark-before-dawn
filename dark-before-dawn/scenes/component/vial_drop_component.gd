extends Node
class_name VialDropComponent

@export_range(0, 1) var drop_percent: float = .5
## 这只会掉多少经验的瓶子：越高级的怪填得越高
@export var experience_value: int = 1
@export var health_component: Node
@export var vial_scene: PackedScene

func _ready():
	(health_component as HealthComponent).died.connect(on_died)

func on_died() -> void:
	var adjusted_drop_percent = drop_percent
	var experience_gain_upgrade_count = MetaProgression.get_upgrade_count('experience_gain')
	
	if experience_gain_upgrade_count > 0:
		adjusted_drop_percent += .1 * experience_gain_upgrade_count
	
	if randf() > adjusted_drop_percent: return
	if vial_scene == null: return
	if not owner is Node2D: return
	
	var spawn_position = (owner as Node2D).global_position
	var vial_instance = vial_scene.instantiate() as Node2D
	# 经验值必须在入树前写进去：经验瓶的 _ready() 会按它调整显示大小
	if vial_instance.get('experience_value') != null:
		vial_instance.set('experience_value', float(experience_value))
	
	var entities_layer = get_tree().get_first_node_in_group('entities_layer')
	entities_layer.add_child(vial_instance)
	vial_instance.global_position = spawn_position
