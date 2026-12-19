extends RefCounted

const CELL_SIZE := 10.0

# 只记录当前场景见过的最大半径，允许移除后保守多查，清场时归零。
var max_radius := 0.0
var _cells: Dictionary[Vector2i, Array] = {}
var _membership: Dictionary[CombatTarget, Vector2i] = {}


func _cell(point: Vector3) -> Vector2i:
	return Vector2i(floori(point.x / CELL_SIZE), floori(point.z / CELL_SIZE))


func update(ship: CombatTarget) -> void:
	var key := _cell(ship.global_position)
	var radius := maxf(ship.stats.collision_radius, ship.stats.separation_radius)
	max_radius = maxf(max_radius, radius)
	if _membership.has(ship):
		if _membership[ship] == key:
			return
		remove(ship)
		max_radius = maxf(max_radius, radius)
	if not _cells.has(key):
		_cells[key] = []
	_cells[key].append(ship)
	_membership[ship] = key


func remove(ship: CombatTarget) -> void:
	if not _membership.has(ship):
		return
	var key := _membership[ship]
	_cells[key].erase(ship)
	if _cells[key].is_empty():
		_cells.erase(key)
	_membership.erase(ship)
	if _membership.is_empty():
		max_radius = 0.0


# 舰船与静态目标共用 XZ 索引。阵营与攻击许可由战斗层判断。
func scan(observer: CombatTarget, radius: float) -> Array[CombatTarget]:
	var nearby: Array[CombatTarget] = []
	var center := observer.global_position
	var low := _cell(center - Vector3.ONE * radius)
	var high := _cell(center + Vector3.ONE * radius)
	for x in range(low.x, high.x + 1):
		for z in range(low.y, high.y + 1):
			var key := Vector2i(x, z)
			if not _cells.has(key):
				continue
			for ship: CombatTarget in _cells[key]:
				if ship == observer or ship.is_queued_for_deletion():
					continue
				var offset := ship.global_position - center
				offset.y = 0
				if offset.length_squared() <= radius * radius:
					nearby.append(ship)
	return nearby
