extends RefCounted

const Ship = preload("res://game/ships/ship_3d.gd")
enum Phase { IDLE, CRUISE, BRAKE, AVOID, SEPARATE, BLOCKED, STOPPED }

# 每舰一份。velocity 是加减速后的巡航速度，actual 是约束后的实际位移速度。
var velocity := Vector3.ZERO
var desired := Vector3.ZERO
var actual := Vector3.ZERO
var separation := Vector3.ZERO
var avoidance := Vector3.ZERO
var neighbors := 0
var slowing := false
var conflict := false
var phase := Phase.IDLE
var _obstacle := 0
var _side := 1.0
var _slide := 0.0
var _slide_side := 1.0


func reset(locked := false) -> void:
	velocity = Vector3.ZERO
	actual = Vector3.ZERO
	desired = Vector3.ZERO
	separation = Vector3.ZERO
	avoidance = Vector3.ZERO
	slowing = false
	conflict = false
	_obstacle = 0
	_slide = 0.0
	phase = Phase.STOPPED if locked else Phase.IDLE


func seek(offset: Vector3, speed: float, stats: ShipStats) -> Vector3:
	offset.y = 0
	var distance := offset.length()
	if distance <= 0.000001:
		return Vector3.ZERO
	# v² ≤ 2ad。外圈也按距离平滑限速，避免低减速度时刹车太晚。
	var cap := minf(speed, sqrt(2.0 * stats.deceleration * distance))
	cap = minf(cap, speed * sqrt(distance / maxf(stats.slowdown_radius, 0.001)))
	slowing = cap < speed
	return offset * (cap / distance)


func solve(ship: Ship, nearby: Array, delta: float, pinned: bool) -> Vector3:
	var stats := ship.stats
	var offset := ship.destination - ship.global_position
	var distance := offset.length()
	slowing = false
	desired = seek(offset, ship.speed, stats) if ship.moving else Vector3.ZERO
	neighbors = nearby.size()
	separation = Vector3.ZERO
	avoidance = Vector3.ZERO
	conflict = false
	var check_contact := false
	var urgent := INF
	var threat := 0
	var chosen_side := _side
	var blocked := false
	var push := Vector3.ZERO
	_slide = maxf(0.0, _slide - delta)
	var across := Vector3(-desired.z, 0, desired.x).normalized()
	for other: CombatTarget in nearby:
		var mobile := other as Ship
		var stationary := not mobile or not mobile.moving
		var p := other.global_position - ship.global_position
		p.y = 0
		var d := p.length()
		var hull := stats.collision_radius + other.stats.collision_radius
		var safe := maxf(hull, stats.separation_radius + other.stats.separation_radius)
		if d <= hull + ship.speed * delta + 0.02:
			check_contact = true
		# 同坐标也要得到一对方向相反、可复现的法向量。
		var normal := p / d if d > 0.00001 else _tie(ship, other)
		if d < hull:
			conflict = true
			push -= normal * minf((hull - d + 0.005) / delta, ship.speed * 0.45)
		if not ship.moving or pinned:
			continue
		# 最后一段若整条线段都有足够的硬净空，可穿入软间距并精确停靠。
		if stationary and distance <= safe and (offset - p).length() >= hull:
			var closest := offset * clampf(p.dot(offset) / maxf(0.000001, offset.length_squared()), 0, 1)
			if (p - closest).length_squared() >= hull * hull:
				continue
		if d < safe:
			var pressure := clampf((safe - d) / maxf(0.01, safe - hull), 0, 1)
			separation -= normal * pressure * ship.speed * 0.5
		# 目标被静止舰占用时保留命令，等它让开，避免无限绕圈。
		if stationary and (offset - p).length() < hull:
			if ship._flexible_goal():
				# 战斗航点可沿邻舰侧面滑开。保持同一侧一小段时间，避免左右试探。
				if _slide <= 0.0:
					_slide_side = -1.0 if p.dot(across) > 0 else 1.0
				_slide = 0.45
			elif d <= safe + 0.04:
				blocked = true
			continue
		if d < 0.001 or d > stats.avoidance_radius or stats.avoidance_weight <= 0:
			continue
		var relative := desired - (mobile.motion.actual if mobile else Vector3.ZERO)
		var closing := relative.length()
		if closing < 0.01:
			continue
		var forward := relative / closing
		var t := p.dot(forward) / closing
		if t <= 0.0 or t > minf(1.15, distance / maxf(0.01, desired.length()) + 0.05):
			continue
		var lateral := Vector3(-forward.z, 0, forward.x)
		var miss := p.dot(lateral)
		var margin := hull + 0.32
		var id := other.get_instance_id()
		var priority := t * (0.72 if _obstacle == id else 1.0)
		if absf(miss) >= margin or priority >= urgent:
			continue
		# 只修正最紧迫的一对。沿相对速度碰撞锥的切线绕行，迎头时各向自身右侧。
		var turn := _side if _obstacle == id else (-signf(miss) if absf(miss) > 0.12 else 1.0)
		var angle := asin(minf(margin / d, 1.0)) + turn * asin(clampf(miss / d, -1, 1))
		var tangent := forward * cos(angle) + lateral * (turn * sin(angle))
		var share := 1.0 if stationary else 0.55
		avoidance = (tangent - forward) * closing * share * stats.avoidance_weight
		threat = id
		chosen_side = turn
		urgent = priority
	_obstacle = threat
	_side = chosen_side
	if pinned:
		velocity = Vector3.ZERO
		return Vector3.ZERO
	_accelerate(ship, across, delta)
	if blocked:
		phase = Phase.BLOCKED
		velocity = Vector3.ZERO
	if conflict:
		phase = Phase.SEPARATE
		separation = push.limit_length(ship.speed * 0.5)
		return separation
	if check_contact:
		return _limit_contact(ship, nearby, delta)
	return velocity.limit_length(ship.speed)


func _accelerate(ship: Ship, across: Vector3, delta: float) -> void:
	var stats := ship.stats
	phase = Phase.IDLE
	if ship.moving:
		phase = Phase.BRAKE if slowing else Phase.CRUISE
		if _slide > 0 and ship._flexible_goal():
			avoidance = (across * _slide_side - desired.normalized() * 0.65) * ship.speed * 0.85
		if not avoidance.is_zero_approx():
			phase = Phase.AVOID
		separation = (separation * stats.separation_weight).limit_length(ship.speed * 0.6)
		var wish := (desired + avoidance).limit_length(ship.speed)
		# 给分离预留速度预算。仅在软间距内偏移，不改变阵位。
		wish = (wish + separation).limit_length(ship.speed)
		var rate := stats.deceleration if velocity.dot(wish - velocity) < 0.0 else stats.acceleration
		velocity = velocity.move_toward(wish, rate * delta)
	else:
		velocity = Vector3.ZERO


func _limit_contact(ship: Ship, nearby: Array, delta: float) -> Vector3:
	var stats := ship.stats
	var result := velocity
	# 向内速度上限由剩余净空决定。即使完全刹停也不强推 STOP / 坚守舰。
	for other: CombatTarget in nearby:
		var p := other.global_position - ship.global_position
		p.y = 0
		var hull := stats.collision_radius + other.stats.collision_radius
		if p.length_squared() > (hull + ship.speed * delta + 0.02) ** 2:
			continue
		var normal := p.normalized()
		var excess := result.dot(normal) - maxf(0.0, (p.length() - hull - 0.002) / delta)
		if excess > 0:
			result -= normal * excess
	return result.limit_length(ship.speed)


func _tie(a: Ship, b: CombatTarget) -> Vector3:
	return Vector3.RIGHT if a.get_index() < b.get_index() else Vector3.LEFT
