extends Area2D
class_name HurtboxComponent

signal hit

@export var health_component: HealthComponent

var floating_text_scene = preload('res://scenes/ui/floating_text.tscn')

func _ready() -> void:
	area_entered.connect(on_area_entered)
	
func on_area_entered(area: Area2D) -> void:
	if not area is HitboxComponent: return
	if health_component == null: return
	
	var hitbox_component = area as HitboxComponent
	health_component.damage(hitbox_component.damage)
	apply_bleed(hitbox_component.damage)
	
	var foreground_layer = get_tree().get_first_node_in_group('foreground_layer')
	if foreground_layer == null:
		hit.emit()
		return
	var floating_text = floating_text_scene.instantiate() as Node2D
	foreground_layer.add_child(floating_text)
	
	floating_text.global_position = global_position+ (Vector2.UP * 16)
	
	floating_text.start(format_damage(hitbox_component.damage))
	hit.emit()

## 「流血了」：命中后给敌人挂上持续伤害（已存在则刷新）
func apply_bleed(hit_damage: float) -> void:
	if not GameEvents.bleed_enabled or hit_damage <= 0.0:
		return
	var target := get_parent()
	if target == null or not is_instance_valid(target):
		return
	var effect := target.get_node_or_null('BleedEffect') as BleedEffect
	if effect == null:
		effect = BleedEffect.new()
		effect.name = 'BleedEffect'
		target.add_child(effect)
	effect.refresh(
		hit_damage * GameEvents.bleed_ratio,
		GameEvents.bleed_ticks,
		GameEvents.bleed_interval,
		health_component
	)

## 伤害飘字：默认取整；开启“伤害小数”后，只有真带小数的才显示一位小数。
func format_damage(amount: float) -> String:
	var value := snappedf(amount, 0.1)
	var show_decimals: bool = SaveManager.get_setting('show_decimal_damage', false)
	if not show_decimals or is_equal_approx(value, roundf(value)):
		return "%d" % int(roundf(value))
	return "%0.1f" % value
