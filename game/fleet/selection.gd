extends RefCounted

const Ship = preload("res://game/ships/ship_3d.gd")

var selected: Array[Ship] = []


func pick(units: Array[Ship], camera: Camera3D, pixel: Vector2, additive: bool, radius: float) -> void:
	var closest: Ship
	var best := radius
	for ship in units:
		if not selectable(ship, camera):
			continue
		var distance := camera.unproject_position(ship.global_position).distance_to(pixel)
		if distance <= best:
			closest = ship
			best = distance
	if not additive:
		selected.clear()
	if closest != null:
		if selected.has(closest):
			selected.erase(closest)
		else:
			selected.append(closest)


func box(units: Array[Ship], camera: Camera3D, rect: Rect2, additive: bool) -> void:
	if not additive:
		selected.clear()
	for ship in units:
		if selectable(ship, camera) and rect.has_point(camera.unproject_position(ship.global_position)):
			if not selected.has(ship):
				selected.append(ship)


func selectable(ship: Ship, camera: Camera3D) -> bool:
	return ship.team == Ship.Team.PLAYER and not ship.is_queued_for_deletion() \
		and not camera.is_position_behind(ship.global_position) \
		and camera.is_position_in_frustum(ship.global_position)
