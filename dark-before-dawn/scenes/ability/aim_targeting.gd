class_name AimTargeting
extends RefCounted

static func get_aim_direction(origin: Node2D) -> Vector2:
	var mouse_direction = origin.get_global_mouse_position() - origin.global_position
	if mouse_direction.length_squared() > 4.0:
		return mouse_direction.normalized()

	var closest_enemy: Node2D
	var closest_distance_squared := INF
	for node in origin.get_tree().get_nodes_in_group("enemy"):
		var enemy := node as Node2D
		if enemy == null:
			continue
		var distance_squared := origin.global_position.distance_squared_to(enemy.global_position)
		if distance_squared < closest_distance_squared:
			closest_enemy = enemy
			closest_distance_squared = distance_squared
	if closest_enemy != null:
		return origin.global_position.direction_to(closest_enemy.global_position)
	return Vector2.RIGHT
