class_name CombatShip
extends "res://game/ships/ship_3d.gd"

signal fired(origin: Vector3, hit: Vector3, side: Team)

enum State { IDLE, MOVING, ENGAGING, DESTROYED }
enum Mode { PASSIVE, AGGRESSIVE, HOLD_POSITION }

@export var mode := Mode.AGGRESSIVE

var cooldown_left := 0.0
var state := State.IDLE
var reason := "Spawned"
var order := Order.NONE
var order_reason := "Spawned"
var goal: Vector3
var target: CombatTarget:
	get:
		return _aim.locked(self, order == Order.ATTACK)

var _aim := preload("res://game/combat/targeting.gd").new()
var _until_scan := 0.0
var _direct_move := false
var _approaching := false


func _ready() -> void:
	super()
	_aim.begin_route(global_position)


func join_battle(grid: Grid, phase: float) -> void:
	join_grid(grid)
	_until_scan = phase / stats.decision_hz


func _tactical() -> bool:
	return order == Order.ATTACK or order == Order.ATTACK_MOVE


func _chase_limit() -> float:
	if order == Order.ATTACK:
		return stats.attack_chase_limit
	return stats.chase_limit if order == Order.ATTACK_MOVE or mode == Mode.AGGRESSIVE else 0.0


func _pinned() -> bool:
	return super() or (mode == Mode.HOLD_POSITION and not moving and not _tactical()) \
		or state == State.DESTROYED


func _flexible_goal() -> bool:
	return state == State.ENGAGING


func _limit_position(point: Vector3) -> Vector3:
	if state == State.ENGAGING and not _pinned():
		var radius := maxf(_chase_limit(), global_position.distance_to(_aim.anchor))
		if point.distance_squared_to(_aim.anchor) > radius * radius:
			return _aim.anchor + (point - _aim.anchor).limit_length(radius)
	return point


func _transition(next: State, why: String) -> void:
	if state != next:
		state = next
		reason = why


func _set_order(next: Order, why: String) -> void:
	order = next
	order_reason = why
	_aim.lock_on(null)
	_approaching = false
	_direct_move = false


# 先验证再替换任务。无效的指定目标不能解开 STOP 或取消上一条命令。
func execute(command: Order, point := Vector3.ZERO, focus: CombatTarget = null) -> void:
	if not is_alive():
		return
	match command:
		Order.ATTACK:
			if not is_instance_valid(focus) or not focus.can_be_attacked_by(self) \
					or not _aim.reachable(self, focus, global_position, stats.attack_chase_limit, true):
				return
			_set_order(command, "Focus " + str(focus.name))
			_locked = false
			_halt()
			_aim.begin_route(global_position)
			_aim.lock_on(focus)
			_transition(State.ENGAGING, "Player target")
		Order.ATTACK_MOVE:
			_navigate(command, point)
		_:
			super(command, point, focus)


func move_to(point: Vector3) -> void:
	_navigate(Order.MOVE, point)


func _navigate(command: Order, point: Vector3) -> void:
	if not is_alive() or not point.is_finite():
		return
	var withdraw := command == Order.MOVE and (state == State.ENGAGING or _direct_move or _tactical())
	_set_order(command, "Withdraw" if withdraw else "New " + str(Order.keys()[command]))
	_direct_move = withdraw
	goal = Vector3(point.x, flight_height, point.z)
	_aim.begin_route(global_position)
	_resume(order_reason)


func move_marker() -> Variant:
	return goal if order == Order.MOVE or order == Order.ATTACK_MOVE else null


func stop() -> void:
	if not is_alive():
		return
	_set_order(Order.STOP, "Player stop")
	super.stop()
	_aim.begin_route(global_position)
	_transition(State.IDLE, "Stop order")


func set_mode(next: Mode) -> void:
	if not is_alive():
		return
	mode = next
	if _tactical():
		return
	_locked = false
	if order == Order.STOP:
		_set_order(Order.NONE, "Mode unlocked stop")
	_aim.lock_on(null)
	_aim.begin_route(global_position)
	_resume("Mode changed")


func _resume(why: String) -> void:
	if move_marker() != null:
		_steer_to(goal)
		if moving:
			_transition(State.MOVING, why)
			return
		_set_order(Order.NONE, "Arrived")
	_halt()
	_transition(State.IDLE, why)


func _destroy() -> void:
	_transition(State.DESTROYED, "Hull destroyed")
	super.stop()
	_set_order(Order.NONE, reason)
	super()


func candidates() -> Array[CombatTarget]:
	return _aim.candidates(self)


func _choose_target() -> CombatTarget:
	if order == Order.ATTACK:
		return target
	if order == Order.STOP or _direct_move:
		return null
	if order != Order.ATTACK_MOVE and (mode == Mode.PASSIVE or \
			(mode == Mode.HOLD_POSITION and order == Order.MOVE)):
		return null
	return _aim.choose(self, _chase_limit())


func _physics_process(delta: float) -> void:
	if state == State.DESTROYED or is_queued_for_deletion():
		return
	cooldown_left = maxf(0.0, cooldown_left - delta)
	_until_scan -= delta
	if _grid and _until_scan <= 0.0:
		_until_scan += 1.0 / stats.decision_hz
		_aim.scan(self, _grid)
		var choice := _choose_target()
		if choice:
			if choice != target:
				_approaching = false
				_aim.lock_on(choice)
			_transition(State.ENGAGING, "Enemy acquired")
		elif state == State.ENGAGING:
			_disengage()
	if state == State.ENGAGING:
		var enemy := target
		if enemy and _aim.reachable(self, enemy, _aim.anchor, _chase_limit(), order == Order.ATTACK):
			_engage(enemy)
		else:
			_disengage()
	var before_motion := global_position
	super(delta)
	if state == State.MOVING:
		if order == Order.ATTACK_MOVE and moving:
			_aim.advance_route(before_motion, global_position, goal)
		else:
			_aim.anchor = global_position
		if not moving:
			_set_order(Order.NONE, "Arrived")
			_transition(State.IDLE, "Arrived")


func _disengage(why := "Target lost") -> void:
	if order == Order.ATTACK:
		# 锁定对象消失后从当前位置恢复自主警戒。越界脱战时保留边界，避免立刻续追。
		if not target:
			_aim.begin_route(global_position)
		_set_order(Order.NONE, why)
	else:
		_aim.lock_on(null)
	_resume("Resume move" if move_marker() != null else why)


func _engage(enemy: CombatTarget) -> void:
	var offset := enemy.global_position - global_position
	var distance := offset.length()
	var hull := stats.collision_radius + enemy.stats.collision_radius
	var reach := minf(stats.weapon_range, stats.sensor_range) if order == Order.ATTACK else stats.weapon_range
	var buffer := clampf((reach - hull) * 0.5, 0.002, 0.15)
	var stand_off := maxf(hull + buffer, reach * 0.86)
	var in_range := distance <= reach
	# 显式命令入射程即停。普通自主战斗沿用原接近缓冲。
	if not in_range:
		_approaching = true
	if _chase_limit() <= 0 or (in_range and (_tactical() or distance <= stand_off + 0.04 \
			or motion.phase == Steering.Phase.AVOID)):
		_approaching = false
	if _approaching:
		var intercept := enemy.global_position - offset.normalized() * stand_off
		_steer_to(_aim.anchor + (intercept - _aim.anchor).limit_length(_chase_limit()))
	elif moving:
		_halt()
	if not in_range:
		return
	if not moving and not offset.is_zero_approx():
		heading = atan2(-offset.x, -offset.z)
	if cooldown_left <= 0.000001:
		cooldown_left = stats.cooldown
		fired.emit(global_position, enemy.global_position, team)
		if target != enemy or not is_instance_valid(enemy):
			return
		enemy.take_damage(stats.damage)
		if not target:
			_disengage("Target destroyed")
