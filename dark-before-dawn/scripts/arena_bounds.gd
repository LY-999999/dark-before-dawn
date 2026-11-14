extends RefCounted

## 角斗场边界工具。
##
## 围墙由 TileMap 里「带碰撞多边形的瓦片」组成。这里不写死坐标：
## 先找出所有带碰撞的瓦片，再从四边量出围墙厚度，得到围墙内侧的矩形。
## 之后用实体自己的碰撞形状（含 scale / offset）把它夹在这个矩形里，
## 这样 Boss 跳劈、小怪召唤都不会落到墙外，也不会被物理挤进墙里。

## 量围墙厚度时的安全上限，避免地图数据异常时死循环
const MAX_WALL_THICKNESS := 64


## 找到关卡里的 TileMap：优先当前场景，找不到再从整棵树里找
static func find_tilemap(context: Node) -> TileMap:
	if context == null or not context.is_inside_tree():
		return null
	var tree := context.get_tree()
	if tree == null:
		return null
	var scene := tree.current_scene
	if scene != null:
		var found := scene.find_child("TileMap", true, false) as TileMap
		if found != null:
			return found
	return tree.root.find_child("TileMap", true, false) as TileMap


## 围墙内侧的世界坐标矩形（即可活动区域）。找不到地图时返回空 Rect2。
static func compute_inner_rect(context: Node) -> Rect2:
	var tilemap := find_tilemap(context)
	if tilemap == null or tilemap.tile_set == null:
		return Rect2()
	if tilemap.get_layers_count() <= 0:
		return Rect2()
	var cell := Vector2(tilemap.tile_set.tile_size)
	if cell.x <= 0.0 or cell.y <= 0.0:
		return Rect2()

	var min_x := 1 << 30
	var min_y := 1 << 30
	var max_x := -(1 << 30)
	var max_y := -(1 << 30)
	var walls := {}
	for coords in tilemap.get_used_cells(0):
		var source_id := tilemap.get_cell_source_id(0, coords)
		if source_id < 0:
			continue
		var source := tilemap.tile_set.get_source(source_id) as TileSetAtlasSource
		if source == null:
			continue
		var tile_data := source.get_tile_data(
			tilemap.get_cell_atlas_coords(0, coords),
			tilemap.get_cell_alternative_tile(0, coords)
		)
		if tile_data == null or tile_data.get_collision_polygons_count(0) <= 0:
			continue
		walls[coords] = true
		min_x = mini(min_x, coords.x)
		min_y = mini(min_y, coords.y)
		max_x = maxi(max_x, coords.x)
		max_y = maxi(max_y, coords.y)

	if walls.is_empty():
		return Rect2()

	# 在每条边的中点量围墙厚度（本关顶墙 2 格、其它 3 面 1 格）
	var mid_x := int((min_x + max_x) * 0.5)
	var mid_y := int((min_y + max_y) * 0.5)
	var left := _wall_thickness(walls, Vector2i(min_x, mid_y), Vector2i.RIGHT)
	var right := _wall_thickness(walls, Vector2i(max_x, mid_y), Vector2i.LEFT)
	var top := _wall_thickness(walls, Vector2i(mid_x, min_y), Vector2i.DOWN)
	var bottom := _wall_thickness(walls, Vector2i(mid_x, max_y), Vector2i.UP)
	if left + right >= max_x - min_x + 1 or top + bottom >= max_y - min_y + 1:
		return Rect2()

	var inner_min := Vector2i(min_x + left, min_y + top)
	var inner_max := Vector2i(max_x - right, max_y - bottom)
	# 用节点的世界变换把「格子矩形」换算到世界坐标：TileMap 在 main.tscn 里
	# 被整体放大过（用来扩大战斗场地），这里必须跟着缩放走，不能直接用格子数 × tile_size。
	var local_rect := Rect2(
		Vector2(inner_min) * cell,
		Vector2(inner_max - inner_min + Vector2i.ONE) * cell
	)
	var xform := tilemap.global_transform
	var p1 := xform * local_rect.position
	var p2 := xform * local_rect.end
	return Rect2(p1.min(p2), (p2 - p1).abs())


static func _wall_thickness(walls: Dictionary, start: Vector2i, step: Vector2i) -> int:
	var thickness := 0
	var cursor := start
	while walls.has(cursor) and thickness < MAX_WALL_THICKNESS:
		thickness += 1
		cursor += step
	return thickness


## 节点直属碰撞形状在局部空间的并集
static func get_local_hit_rect(body: Node) -> Rect2:
	var rect := Rect2()
	var found := false
	for child in body.get_children():
		var shape_node := child as CollisionShape2D
		if shape_node == null or shape_node.disabled or shape_node.shape == null:
			continue
		var shape_rect: Rect2 = shape_node.shape.get_rect()
		shape_rect.position += shape_node.position
		if found:
			rect = rect.merge(shape_rect)
		else:
			rect = shape_rect
			found = true
	return rect


## 碰撞形状相对节点原点的世界 AABB（含 parent scale / offset）
static func get_relative_hit_rect(body: Node2D) -> Rect2:
	var local := get_local_hit_rect(body)
	var xform := body.global_transform
	xform.origin = Vector2.ZERO
	var p1 := xform * local.position
	var p2 := xform * local.end
	return Rect2(p1.min(p2), (p2 - p1).abs())


## 把 desired 夹到「整个碰撞体都落在 inner 内」的位置
static func clamp_desired_position(body: Node2D, desired: Vector2, inner: Rect2) -> Vector2:
	if inner.size.x <= 0.0 or inner.size.y <= 0.0:
		return desired
	var relative := get_relative_hit_rect(body)
	var low := inner.position - relative.position
	var high := inner.end - relative.end
	var result := desired
	if low.x <= high.x:
		result.x = clampf(desired.x, low.x, high.x)
	if low.y <= high.y:
		result.y = clampf(desired.y, low.y, high.y)
	return result


## 直接把节点夹回 inner 内；返回是否真的挪动过
static func clamp_body_now(body: Node2D, inner: Rect2) -> bool:
	if body == null or not is_instance_valid(body):
		return false
	if inner.size.x <= 0.0 or inner.size.y <= 0.0:
		return false
	var current := body.global_position
	var clamped := clamp_desired_position(body, current, inner)
	if clamped.is_equal_approx(current):
		return false
	body.global_position = clamped
	return true
