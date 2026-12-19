extends RefCounted

# 感知是上一次扫描的快照，锁定是弱引用。读取时重新检查阵营、生命周期和距离。
var _contacts: Array[int] = []
var _lock: WeakRef
var anchor: Vector3
var _route_start: Vector3


func scan(observer: CombatTarget, grid: CombatTarget.Grid) -> void:
	_contacts.clear()
	for other in grid.scan(observer, observer.stats.sensor_range):
		if other.team != observer.team and other.can_be_attacked_by(observer):
			_contacts.append(other.get_instance_id())


func _visible(observer: CombatTarget, other: CombatTarget) -> bool:
	return other != null and other.can_be_attacked_by(observer) and \
		observer.global_position.distance_squared_to(other.global_position) <= observer.stats.sensor_range ** 2


func candidates(observer: CombatTarget) -> Array[CombatTarget]:
	var result: Array[CombatTarget] = []
	for id in _contacts:
		var other := instance_from_id(id) as CombatTarget
		if _visible(observer, other):
			result.append(other)
	return result


func lock_on(other: CombatTarget) -> void:
	_lock = weakref(other) if other else null


func locked(observer: CombatTarget, designated: bool) -> CombatTarget:
	if not _lock:
		return null
	var other := _lock.get_ref() as CombatTarget
	if not other:
		return null
	if designated:
		return other if other.can_be_attacked_by(observer) else null
	return other if _visible(observer, other) else null


func begin_route(point: Vector3) -> void:
	_route_start = point
	anchor = point


# 攻击移动只按原航线上实际取得的进度推进锚点，追击、侧移和换靶都不重置它。
func advance_route(previous: Vector3, position: Vector3, goal: Vector3) -> void:
	var forward := _route_start.direction_to(goal)
	# 只计恢复航行后的本步前进量。不能把刚才追击走过的距离一次性补进锚点。
	var progress := minf((position - previous).dot(forward), (position - anchor).dot(forward))
	if progress > 0:
		anchor = anchor.move_toward(goal, progress)


func reachable(observer: CombatTarget, enemy: CombatTarget, origin: Vector3, limit: float,
		designated := false) -> bool:
	var stats := observer.stats
	var reach := minf(stats.weapon_range, stats.sensor_range) if designated else stats.weapon_range
	if observer.global_position.distance_squared_to(enemy.global_position) <= reach ** 2:
		return true
	if reach <= stats.collision_radius + enemy.stats.collision_radius + 0.002:
		return false
	return limit > 0.0 and origin.distance_to(enemy.global_position) <= limit + reach


func choose(observer: CombatTarget, limit: float) -> CombatTarget:
	var current := locked(observer, false)
	if current and reachable(observer, current, anchor, limit):
		return current
	var best: CombatTarget
	var nearest := INF
	for enemy in candidates(observer):
		var distance := observer.global_position.distance_squared_to(enemy.global_position)
		if distance < nearest and reachable(observer, enemy, anchor, limit):
			best = enemy
			nearest = distance
	return best
