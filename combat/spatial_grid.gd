extends RefCounted

const Ship = preload("res://prototype/ship_3d.gd")
const CELL_SIZE := 20.0

var _cells: Dictionary[Vector2i, Array] = {}
var _membership: Dictionary[Ship, Vector2i] = {}


func _cell(point: Vector3) -> Vector2i:
	return Vector2i(floori(point.x / CELL_SIZE), floori(point.z / CELL_SIZE))


func update(ship: Ship) -> void:
	var key := _cell(ship.global_position)
	if _membership.has(ship):
		if _membership[ship] == key:
			return
		remove(ship)
	if not _cells.has(key):
		_cells[key] = []
	_cells[key].append(ship)
	_membership[ship] = key


func remove(ship: Ship) -> void:
	if not _membership.has(ship):
		return
	var key := _membership[ship]
	_cells[key].erase(ship)
	if _cells[key].is_empty():
		_cells.erase(key)
	_membership.erase(ship)


# 只返回感知圆内的其他舰船，网格边界以外的格子无需访问。
func scan(observer: Ship, radius: float) -> Array[Ship]:
	var nearby: Array[Ship] = []
	var center := observer.global_position
	var low := _cell(center - Vector3.ONE * radius)
	var high := _cell(center + Vector3.ONE * radius)
	for x in range(low.x, high.x + 1):
		for z in range(low.y, high.y + 1):
			var key := Vector2i(x, z)
			if not _cells.has(key):
				continue
			for ship: Ship in _cells[key]:
				if ship != observer and not ship.is_queued_for_deletion() \
						and center.distance_squared_to(ship.global_position) <= radius * radius:
					nearby.append(ship)
	return nearby
