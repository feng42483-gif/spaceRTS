class_name CombatShip
extends "res://game/ships/ship_3d.gd"

signal fired(origin: Vector3, hit: Vector3, side: Team)

enum State { IDLE, MOVING, ENGAGING, DESTROYED }
enum Mode { PASSIVE, AGGRESSIVE, HOLD_POSITION }

@export var mode := Mode.AGGRESSIVE

var hp: int
var cooldown_left := 0.0
var state := State.IDLE
var reason := "Spawned"
var order := Order.NONE
var goal: Vector3
var target: CombatShip:
	get:
		return _enemy(_target_id)

var _until_scan := 0.0
var _enemy_ids: Array[int] = []
var _target_id := 0
var _anchor: Vector3
var _direct_move := false
var _approaching := false


func _ready() -> void:
	super()
	hp = stats.max_hp
	_anchor = global_position


func join_battle(grid: Grid, phase: float) -> void:
	join_grid(grid)
	_until_scan = phase / stats.decision_hz


func _pinned() -> bool:
	return super() or (mode == Mode.HOLD_POSITION and not moving) or state == State.DESTROYED


func _flexible_goal() -> bool:
	return state == State.ENGAGING


func _limit_position(point: Vector3) -> Vector3:
	if state == State.ENGAGING and not _pinned():
		var radius := maxf(stats.chase_limit, global_position.distance_to(_anchor))
		if point.distance_squared_to(_anchor) > radius * radius:
			return _anchor + (point - _anchor).limit_length(radius)
	return point


func _transition(next: State, why: String) -> void:
	if state != next:
		state = next
		reason = why


# 只有外部命令改写长期任务。追击使用父类的短程导航。
func move_to(point: Vector3) -> void:
	if state == State.DESTROYED:
		return
	_direct_move = state == State.ENGAGING or _direct_move
	_target_id = 0
	goal = Vector3(point.x, flight_height, point.z)
	order = Order.MOVE
	_resume("New move")


func move_marker() -> Variant:
	return goal if order == Order.MOVE else null


func stop() -> void:
	if state == State.DESTROYED:
		return
	order = Order.STOP
	_direct_move = false
	_target_id = 0
	super.stop()
	_anchor = global_position
	_transition(State.IDLE, "Stop order")


func set_mode(next: Mode) -> void:
	if state == State.DESTROYED:
		return
	mode = next
	_locked = false
	if order == Order.STOP:
		order = Order.NONE
	_target_id = 0
	_anchor = global_position
	_resume("Mode changed")


func _resume(why: String) -> void:
	if order == Order.MOVE:
		_steer_to(goal)
		if moving:
			_transition(State.MOVING, why)
			return
		order = Order.NONE
		_direct_move = false
	_halt()
	_transition(State.IDLE, why)


func take_damage(amount: int) -> void:
	if state == State.DESTROYED or amount <= 0:
		return
	hp = maxi(0, hp - amount)
	if hp == 0:
		_transition(State.DESTROYED, "Hull destroyed")
		super.stop()
		order = Order.NONE
		_target_id = 0
		_enemy_ids.clear()
		set_physics_process(false)
		queue_free()


# 两次扫描之间只复核当前锁定目标。ID 不持有已销毁的节点。
func _enemy(id: int) -> CombatShip:
	if id == 0 or team == Team.NEUTRAL:
		return null
	var other := instance_from_id(id) as CombatShip
	if other == null or not other.is_inside_tree() or other.is_queued_for_deletion() \
			or other.team == team or other.team == Team.NEUTRAL:
		return null
	if global_position.distance_squared_to(other.global_position) > stats.sensor_range ** 2:
		return null
	return other


func candidates() -> Array[CombatShip]:
	var result: Array[CombatShip] = []
	for id in _enemy_ids:
		var enemy := _enemy(id)
		if enemy:
			result.append(enemy)
	return result


func _sense() -> void:
	_enemy_ids.clear()
	for other in _grid.scan(self, stats.sensor_range):
		if other.team != team and other.team != Team.NEUTRAL and team != Team.NEUTRAL:
			_enemy_ids.append(other.get_instance_id())


func _reachable(enemy: CombatShip) -> bool:
	if global_position.distance_squared_to(enemy.global_position) <= stats.weapon_range ** 2:
		return true
	# 射程短于可达的舰心间距时，不为无法开火的目标持续追击。
	if stats.weapon_range <= stats.collision_radius + enemy.stats.collision_radius + 0.002:
		return false
	return mode == Mode.AGGRESSIVE and stats.chase_limit > 0.0 \
		and _anchor.distance_to(enemy.global_position) <= stats.chase_limit + stats.weapon_range


# 决策边界。先保留可交战的旧目标，再从本次感知结果中选最近者。
func _choose_target() -> CombatShip:
	if order == Order.STOP or _direct_move or mode == Mode.PASSIVE:
		return null
	if mode == Mode.HOLD_POSITION and order == Order.MOVE:
		return null
	var current := target
	if current and _reachable(current):
		return current
	var best: CombatShip
	var nearest := INF
	for enemy in candidates():
		var distance := global_position.distance_squared_to(enemy.global_position)
		if distance < nearest and _reachable(enemy):
			best = enemy
			nearest = distance
	return best


func _physics_process(delta: float) -> void:
	if state == State.DESTROYED:
		return
	cooldown_left = maxf(0.0, cooldown_left - delta)
	_until_scan -= delta
	if _grid and _until_scan <= 0.0:
		_until_scan += 1.0 / stats.decision_hz
		_sense()
		var choice := _choose_target()
		if choice:
			if choice.get_instance_id() != _target_id:
				_approaching = false
			_target_id = choice.get_instance_id()
			_transition(State.ENGAGING, "Enemy acquired")
		elif state == State.ENGAGING:
			_disengage()
	if state == State.ENGAGING:
		var enemy := target
		if enemy and _reachable(enemy):
			_engage(enemy)
		else:
			_disengage()
	super(delta)
	if state == State.MOVING:
		_anchor = global_position
		if not moving:
			order = Order.NONE
			_direct_move = false
			_transition(State.IDLE, "Arrived")


func _disengage() -> void:
	_target_id = 0
	_resume("Resume move" if order == Order.MOVE else "Target lost")


func _engage(enemy: CombatShip) -> void:
	var offset := enemy.global_position - global_position
	var distance := offset.length()
	var hull := stats.collision_radius + enemy.stats.collision_radius
	var buffer := clampf((stats.weapon_range - hull) * 0.5, 0.002, 0.15)
	var stand_off := maxf(hull + buffer, stats.weapon_range * 0.86)
	var in_range := distance <= stats.weapon_range
	# 出射程才重新启动接近。已经进入射程时可边收尾边开火。
	if not in_range:
		_approaching = true
	if mode != Mode.AGGRESSIVE or (in_range and (distance <= stand_off + 0.04 \
			or motion.phase == Steering.Phase.AVOID)):
		_approaching = false
	if _approaching:
		var intercept := enemy.global_position - offset.normalized() * stand_off
		_steer_to(_anchor + (intercept - _anchor).limit_length(stats.chase_limit))
	elif moving:
		_halt()
	if not in_range:
		return
	if not moving and not offset.is_zero_approx():
		heading = atan2(-offset.x, -offset.z)
	if cooldown_left <= 0.000001:
		cooldown_left = stats.cooldown
		fired.emit(global_position, enemy.global_position, team)
		enemy.take_damage(stats.damage)
		if enemy.state == State.DESTROYED:
			_disengage()
