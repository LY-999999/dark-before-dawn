extends Node2D

## 角斗场氛围（纯视觉，不影响碰撞与数值）：
##   1. 给 TileMap 套上黄昏调色 shader（琥珀地面 / 青灰石墙 / 暗角）
##   2. 在场地内铺一层缓慢上浮的暖色尘埃
##   3. 在场地中央画一圈低透明度的旧仪式刻纹
##
## 放在 main.tscn 的 TileMap 之后、Entities 之前，装饰会位于角色身后。

const ArenaBounds := preload("res://scripts/arena_bounds.gd")
const GRADE_SHADER := preload("res://assets/shaders/arena_grade.gdshader")

const DUST_AMOUNT := 56
const DUST_LIFETIME := 11.0
const DUST_COLOR := Color(1.0, 0.86, 0.64, 0.18)
const DUST_EDGE_INSET := 12.0

## 场地中央的旧仪式圆环：画在地面纹理之上、角色之下
const SIGIL_FILL := Color(0.34, 0.16, 0.08, 0.10)
const SIGIL_LINE := Color(0.30, 0.13, 0.06, 0.22)
const SIGIL_MARK := Color(0.42, 0.20, 0.10, 0.28)
const SIGIL_RADIUS := 118.0
const SIGIL_SEGMENTS := 28
const SIGIL_TICK_COUNT := 4

var _arena_rect := Rect2()


func _ready() -> void:
	_arena_rect = ArenaBounds.compute_inner_rect(self)
	_apply_grade()
	_spawn_dust(_arena_rect)
	queue_redraw()


func _draw() -> void:
	if _arena_rect.size.x <= 0.0 or _arena_rect.size.y <= 0.0:
		return
	var center := _arena_rect.get_center()
	# 内盘：浅浅压暗一块圆形场地，像被踩旧的中心区域
	draw_circle(center, SIGIL_RADIUS, SIGIL_FILL)
	# 外圈做成断续的刻线，避免像 UI 准星
	var step := TAU / float(SIGIL_SEGMENTS)
	for i in SIGIL_SEGMENTS:
		var start := step * float(i)
		draw_arc(center, SIGIL_RADIUS, start, start + step * 0.60, 4,
			SIGIL_LINE, 2.0, false)
	# 内侧细圈
	draw_arc(center, SIGIL_RADIUS - 12.0, 0.0, TAU, 40, SIGIL_LINE, 1.0, false)
	# 四个菱形刻记（上下左右）
	for i in SIGIL_TICK_COUNT:
		var direction := Vector2.RIGHT.rotated(TAU * float(i) / float(SIGIL_TICK_COUNT))
		var tip := center + direction * (SIGIL_RADIUS + 8.0)
		var side := direction.orthogonal() * 3.5
		var forward := direction * 4.5
		draw_colored_polygon(PackedVector2Array([
			tip + forward, tip + side, tip - forward, tip - side,
		]), SIGIL_MARK)


## 给地图加上调色材质。找不到 TileMap 时静默跳过，不影响游戏。
func _apply_grade() -> void:
	var tilemap := ArenaBounds.find_tilemap(self)
	if tilemap == null:
		return
	var grade := ShaderMaterial.new()
	grade.shader = GRADE_SHADER
	tilemap.material = grade


## 用 1~2px 的暖色粒子做空气里的尘埃，粒子落在围墙内侧。
func _spawn_dust(arena: Rect2) -> void:
	if arena.size.x <= 0.0 or arena.size.y <= 0.0:
		return
	var dust := CPUParticles2D.new()
	dust.name = "DustMotes"
	dust.amount = DUST_AMOUNT
	dust.lifetime = DUST_LIFETIME
	dust.preprocess = DUST_LIFETIME
	dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	dust.emission_rect_extents = arena.size * 0.5 - Vector2(DUST_EDGE_INSET, DUST_EDGE_INSET)
	dust.position = arena.get_center()
	dust.direction = Vector2.UP
	dust.spread = 180.0
	dust.gravity = Vector2(0.0, -1.6)
	dust.initial_velocity_min = 1.0
	dust.initial_velocity_max = 5.0
	dust.scale_amount_min = 0.6
	dust.scale_amount_max = 1.7
	dust.color = DUST_COLOR
	# 用 2x2 白点做粒子贴图：像素风的尘埃，不依赖额外资源
	var dot := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	dot.fill(Color.WHITE)
	dust.texture = ImageTexture.create_from_image(dot)
	add_child(dust)
