extends Node2D

## 塔镇夜市氛围（纯视觉，不影响交互与数值）：
##   1. 给地面套月光调色 shader（冷青灰石板 / 深蓝砖地 / 保留木器暖棕）
##   2. 关掉原场景的青光 PointLight2D，改用叠加光晕：暖橙摊灯 + 冷蓝传送门 + 月光
##   3. 在商店前铺一块暗红金边的市场地毯
##   4. 在夜市上空加一层青绿色萤火虫
##
## 和角斗场的区分：角斗场是暖橙露天场地 + 暗角 + 尘埃 + 仪式圆环；
## 塔镇是冷青石屋 + 暖橙灯火 + 暗红地毯 + 萤火虫，没有圆环。

const GRADE_SHADER := preload("res://assets/shaders/town_grade.gdshader")
const GLOW_TEXTURE := preload("res://assets/effects/light.png")
const TILE_ATLAS := preload("res://assets/environment/tilemap_packed.png")

const TILE_SIZE := 16

## 柱边少量货箱，给冷石大厅增加一点生活气，不挡住商店和玩家
const PROP_DEFS := [
	{"atlas": Vector2i(0, 1), "pos": Vector2(14, 70)},
	{"atlas": Vector2i(0, 1), "pos": Vector2(106, 70)},
]

## 商店前的市场地毯（世界坐标）
const CARPET_RECT := Rect2(46.0, 88.0, 32.0, 20.0)
const CARPET_BASE := Color(0.30, 0.09, 0.11, 0.55)
const CARPET_TRIM := Color(0.66, 0.44, 0.22, 0.45)
const CARPET_PATTERN := Color(0.72, 0.50, 0.26, 0.22)

## 摊位暖光：位置、缩放、透明度
const SHOP_GLOWS := [
	{"pos": Vector2(34, 68), "scale": Vector2(0.22, 0.16), "alpha": 0.30},
	{"pos": Vector2(64, 69), "scale": Vector2(0.22, 0.16), "alpha": 0.30},
	{"pos": Vector2(91, 68), "scale": Vector2(0.22, 0.16), "alpha": 0.30},
	{"pos": Vector2(22, 22), "scale": Vector2(0.14, 0.11), "alpha": 0.16},
]

## 侧墙漫出来的暖光（没有实体灯，像墙上的火把光晕）
const WALL_GLOWS := [
	{"pos": Vector2(-3, 54), "scale": Vector2(0.18, 0.14), "alpha": 0.22},
	{"pos": Vector2(115, 54), "scale": Vector2(0.18, 0.14), "alpha": 0.22},
	{"pos": Vector2(-3, 102), "scale": Vector2(0.18, 0.14), "alpha": 0.18},
	{"pos": Vector2(115, 102), "scale": Vector2(0.18, 0.14), "alpha": 0.18},
]

const DOOR_GLOW := {"pos": Vector2(79, 22), "scale": Vector2(0.20, 0.18), "alpha": 0.22}

const FIREFLY_COLOR := Color(0.58, 1.0, 0.74, 0.55)
const FIREFLY_AMOUNT := 18

var _flicker_glows: Array[Sprite2D] = []
var _flicker_alphas: Array[float] = []
var _time := 0.0
var _additive_material: CanvasItemMaterial


func _ready() -> void:
	_additive_material = CanvasItemMaterial.new()
	_additive_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_apply_grade()
	_disable_legacy_lights()
	_brighten_actors()
	_spawn_props()
	_spawn_glows()
	_spawn_fireflies()
	queue_redraw()


## 压暗的夜景里让商店和玩家比环境稍亮一档，避免变成剪影。
func _brighten_actors() -> void:
	var town := get_parent()
	if town == null:
		return
	var shops := town.get_node_or_null("Shops") as Node2D
	if shops != null:
		shops.modulate = Color(1.12, 1.10, 1.06, 1.0)
		var meta_shop := shops.get_node_or_null("MetaShop") as Node2D
		if meta_shop != null:
			# 永久强化商店的假面用淡紫色，和普通摊位区分开
			meta_shop.modulate = Color(0.72, 0.60, 1.0, 1.0)
	var player := town.get_node_or_null("Player") as Node2D
	if player != null:
		player.modulate = Color(1.08, 1.05, 1.02, 1.0)


func _process(delta: float) -> void:
	_time += delta
	for i in _flicker_glows.size():
		var glow := _flicker_glows[i]
		if not is_instance_valid(glow):
			continue
		var flicker := 1.0 + sin(_time * 6.3 + float(i) * 1.7) * 0.10 \
			+ sin(_time * 11.0 + float(i) * 2.3) * 0.05
		glow.modulate.a = _flicker_alphas[i] * flicker


func _draw() -> void:
	# 暗红金边的市场地毯：给冷色石屋补一块暖色区域
	draw_rect(CARPET_RECT, CARPET_BASE)
	draw_rect(CARPET_RECT.grow(-0.5), CARPET_TRIM, false, 1.0, false)
	draw_rect(CARPET_RECT.grow(-2.5), CARPET_PATTERN, false, 1.0, false)
	var center := CARPET_RECT.get_center()
	for offset in [-8.0, 0.0, 8.0]:
		var diamond := center + Vector2(offset, 0)
		draw_colored_polygon(PackedVector2Array([
			diamond + Vector2(0, -4), diamond + Vector2(3, 0),
			diamond + Vector2(0, 4), diamond + Vector2(-3, 0),
		]), CARPET_PATTERN)


## 地面调色；找不到 TileMap 时静默跳过。
func _apply_grade() -> void:
	var town := get_parent()
	if town == null:
		return
	var tilemap := town.find_child("TileMap", true, false) as TileMap
	if tilemap == null:
		return
	var grade := ShaderMaterial.new()
	grade.shader = GRADE_SHADER
	tilemap.material = grade


## 原场景的 4 盏青光灯会把整个房间染蓝、叠加后过曝；直接关掉，
## 改用叠加光晕来营造暖色摊位光。
func _disable_legacy_lights() -> void:
	var town := get_parent()
	if town == null:
		return
	for light_name in ["Light", "Light2", "Light3", "Light4"]:
		var light := town.get_node_or_null(light_name) as PointLight2D
		if light != null:
			light.enabled = false
			light.energy = 0.0
			light.visible = false


func _spawn_glows() -> void:
	var glows := Node2D.new()
	glows.name = "LightGlows"
	add_child(glows)

	for definition in SHOP_GLOWS:
		var glow := _make_glow(definition["pos"] as Vector2,
			definition["scale"] as Vector2,
			Color(1.0, 0.52, 0.20, definition["alpha"] as float))
		glows.add_child(glow)
		_register_flicker(glow, definition["alpha"] as float)

	for definition in WALL_GLOWS:
		var glow := _make_glow(definition["pos"] as Vector2,
			definition["scale"] as Vector2,
			Color(1.0, 0.55, 0.22, definition["alpha"] as float))
		glows.add_child(glow)
		_register_flicker(glow, definition["alpha"] as float)

	# 竞技场入口的冷蓝色传送光，和暖色摊位形成冷暖对比
	var door_glow := _make_glow(DOOR_GLOW["pos"] as Vector2,
		DOOR_GLOW["scale"] as Vector2,
		Color(0.38, 0.62, 1.0, DOOR_GLOW["alpha"] as float))
	glows.add_child(door_glow)


func _make_glow(glow_position: Vector2, glow_scale: Vector2, color: Color) -> Sprite2D:
	var glow := Sprite2D.new()
	glow.texture = GLOW_TEXTURE
	glow.position = glow_position
	glow.scale = glow_scale
	glow.modulate = color
	glow.material = _additive_material
	return glow


func _register_flicker(glow: Sprite2D, base_alpha: float) -> void:
	_flicker_glows.append(glow)
	_flicker_alphas.append(base_alpha)


func _spawn_props() -> void:
	var props := Node2D.new()
	props.name = "MarketProps"
	add_child(props)
	for definition in PROP_DEFS:
		var sprite := Sprite2D.new()
		sprite.texture = _atlas_texture(definition["atlas"] as Vector2i)
		sprite.position = definition["pos"] as Vector2
		sprite.modulate = Color(0.55, 0.48, 0.46, 1.0)
		props.add_child(sprite)


func _atlas_texture(atlas_coords: Vector2i) -> AtlasTexture:
	var texture := AtlasTexture.new()
	texture.atlas = TILE_ATLAS
	texture.region = Rect2(
		atlas_coords.x * TILE_SIZE,
		atlas_coords.y * TILE_SIZE,
		TILE_SIZE,
		TILE_SIZE
	)
	return texture


func _spawn_fireflies() -> void:
	var fireflies := CPUParticles2D.new()
	fireflies.name = "Fireflies"
	fireflies.amount = FIREFLY_AMOUNT
	fireflies.lifetime = 10.0
	fireflies.preprocess = 10.0
	fireflies.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	fireflies.emission_rect_extents = Vector2(46.0, 38.0)
	fireflies.position = Vector2(61.0, 88.0)
	fireflies.direction = Vector2.UP
	fireflies.spread = 180.0
	fireflies.gravity = Vector2.ZERO
	fireflies.initial_velocity_min = 1.5
	fireflies.initial_velocity_max = 5.0
	fireflies.radial_accel_min = 1.0
	fireflies.radial_accel_max = 3.0
	fireflies.tangential_accel_min = -2.0
	fireflies.tangential_accel_max = 2.0
	fireflies.damping_min = 0.5
	fireflies.damping_max = 1.5
	fireflies.scale_amount_min = 0.6
	fireflies.scale_amount_max = 1.2
	fireflies.color = FIREFLY_COLOR
	var dot := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	dot.fill(Color.WHITE)
	fireflies.texture = ImageTexture.create_from_image(dot)
	add_child(fireflies)
