extends RefCounted

const Ship = preload("res://game/ships/ship_3d.gd")


# 末行单独水平居中，Z 方向按实际舰数加权，让所有槽位的平均位置等于点击点。
static func slots(count: int, center: Vector3, spacing: float) -> Array[Vector3]:
	var result: Array[Vector3] = []
	if count == 0:
		return result
	var columns := ceili(sqrt(count))
	var row_sum := 0
	for i in count:
		var row := floori(float(i) / columns)
		var width := mini(columns, count - row * columns)
		var x := (i % columns) - (width - 1) * 0.5
		result.append(center + Vector3(x, 0, row) * spacing)
		row_sum += row
	var z_offset := spacing * row_sum / count
	for i in count:
		result[i].z -= z_offset
	return result


# 先按世界 Z 分行，再对每行按 X 排序，避免选择顺序反转时整队交叉。
static func issue(units: Array[Ship], team: Ship.Team, order: Ship.Order,
		center := Vector3.ZERO, spacing := 5.6, focus: CombatTarget = null) -> void:
	var ships: Array[Ship] = []
	var seen := {}
	var minimum := 0.1
	for ship in units:
		if is_instance_valid(ship) and ship.is_inside_tree() and not ship.is_queued_for_deletion() \
				and ship.team == team and not seen.has(ship):
			ships.append(ship)
			var radius := maxf(ship.stats.collision_radius, ship.stats.separation_radius)
			minimum = maxf(minimum, radius * 2.0 + 0.1)
			seen[ship] = true
	if order == Ship.Order.STOP or order == Ship.Order.ATTACK:
		for ship in ships:
			ship.execute(order, Vector3.ZERO, focus)
		return
	if ships.is_empty() or order not in [Ship.Order.MOVE, Ship.Order.ATTACK_MOVE] or not center.is_finite():
		return
	ships.sort_custom(func(a: Ship, b: Ship):
		if a.global_position.z == b.global_position.z:
			return a.global_position.x < b.global_position.x
		return a.global_position.z < b.global_position.z)
	var targets := slots(ships.size(), center, maxf(spacing, minimum))
	var columns := ceili(sqrt(ships.size()))
	for start in range(0, ships.size(), columns):
		var row := ships.slice(start, start + columns)
		row.sort_custom(func(a: Ship, b: Ship): return a.global_position.x < b.global_position.x)
		for i in row.size():
			row[i].execute(order, targets[start + i])
