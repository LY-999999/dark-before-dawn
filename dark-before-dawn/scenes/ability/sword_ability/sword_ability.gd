extends Node2D
class_name SwordAbility

## 「执剑」的英灵剑式：
##   - 判定从原来的方块改成角色身前的扇形（顶点在角色身上）
##   - 剑身用原素材拉长，剑柄贴在角色身上、剑尖朝外
##   - 挥砍期间一直挂在角色身上（跟随移动），剑刃在扇形里扫过去
const SPIRIT_BLADE_SCALE := Vector2(2.0, 4.2)
const SPIRIT_SWEEP_TIME: float = 0.3
const SPIRIT_SEGMENTS: int = 12

@onready var hitbox_component: HitboxComponent = $HitboxComponent
@onready var texture: Sprite2D = $Texture
@onready var collision: CollisionShape2D = $HitboxComponent/Collision
@onready var animation_player: AnimationPlayer = $AnimationPlayer

## 下面这些由控制器在 add_child 之前设置
var spirit_sword: bool = false
var follow_target: Node2D
var sweep_angle: float = 0.0
var sweep_radius: float = 70.0
var sweep_half_angle: float = 0.87

var _age: float = 0.0

func _ready() -> void:
	if spirit_sword:
		_setup_spirit_sword()

## 挥砍期间：剑挂在角色身上、朝向实时跟着鼠标、剑刃在扇形里扫过
func _process(delta: float) -> void:
	if not spirit_sword:
		return

	_age += delta

	if is_instance_valid(follow_target):
		global_position = follow_target.global_position
		var mouse_dir: Vector2 = follow_target.get_global_mouse_position() - global_position
		if mouse_dir.length_squared() > 1.0:
			rotation = mouse_dir.angle()

	# 横扫：朝右时从上往下扫，朝左时也一样从上往下（挥砍方向镜像）
	var progress: float = clampf(_age / SPIRIT_SWEEP_TIME, 0.0, 1.0)
	var eased: float = smoothstep(0.0, 1.0, progress)
	var sweep_sign: float = 1.0 if cos(rotation) >= 0.0 else -1.0
	texture.rotation = PI * 0.5 + sweep_sign * lerpf(-sweep_half_angle, sweep_half_angle, eased)

func _setup_spirit_sword() -> void:
	# 不再用原来的旋转/缩放动画，改由脚本控制
	if animation_player != null:
		animation_player.stop()
		animation_player.queue_free()

	_age = 0.0
	rotation = sweep_angle
	if is_instance_valid(follow_target):
		global_position = follow_target.global_position

	# 拉长剑身：素材是 16x16，纵向拉伸；offset 让剑柄（底端）落在角色身上
	var half_height: float = texture.texture.get_height() * 0.5
	texture.scale = SPIRIT_BLADE_SCALE
	texture.offset = Vector2(0, -half_height)
	# 起始边：朝右从上方那侧起手，朝左从上方那侧起手（镜像）
	var sweep_sign: float = 1.0 if cos(rotation) >= 0.0 else -1.0
	texture.rotation = PI * 0.5 - sweep_sign * sweep_half_angle

	# 扇形判定框（跟着节点一起转，所以扇形始终朝着鼠标）
	var sector := ConvexPolygonShape2D.new()
	sector.points = build_sector_points()
	collision.position = Vector2.ZERO
	collision.shape = sector
	collision.disabled = false

	await get_tree().create_timer(SPIRIT_SWEEP_TIME + 0.05).timeout
	queue_free()

## 以角色所在点（原点）为顶点、朝 +X 张开的扇形
func build_sector_points() -> PackedVector2Array:
	var points := PackedVector2Array([Vector2.ZERO])
	for i in SPIRIT_SEGMENTS + 1:
		var angle := -sweep_half_angle + (2.0 * sweep_half_angle) * (float(i) / float(SPIRIT_SEGMENTS))
		points.append(Vector2(cos(angle), sin(angle)) * sweep_radius)
	return points
