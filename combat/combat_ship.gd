class_name CombatShip
extends "res://prototype/ship_3d.gd"

signal fired(origin: Vector3, hit: Vector3, side: Team)

const Grid = preload("res://combat/spatial_grid.gd")
enum State { IDLE, MOVING, ENGAGING, DESTROYED }
enum Mode { PASSIVE, AGGRESSIVE, HOLD_POSITION }

@export var stats: ShipStats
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

var _grid: Grid
var _until_scan := 0.0
var _enemy_ids: Array[int] = []
var _target_id := 0
var _anchor: Vector3
var _direct_move := false


func _ready() -> void:
	super()
	hp = stats.max_hp
	speed = stats.speed
	turn_degrees = stats.turn_degrees
	_anchor = global_position


func join_battle(grid: Grid, phase: float) -> void:
	_grid = grid
	_grid.update(self)
	_until_scan = phase / stats.decision_hz


func _exit_tree() -> void:
	if _grid:
		_grid.remove(self)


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
	super.stop()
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
	if _grid:
		_grid.update(self)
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
	if offset.length_squared() > stats.weapon_range ** 2:
		# 锚点随玩家航线前进。自主追击和换靶都不会刷新追击额度。
		var intercept := enemy.global_position - offset.normalized() * stats.weapon_range * 0.99
		_steer_to(_anchor + (intercept - _anchor).limit_length(stats.chase_limit))
		return
	moving = false
	if not offset.is_zero_approx():
		heading = atan2(-offset.x, -offset.z)
	if cooldown_left <= 0.000001:
		cooldown_left = stats.cooldown
		fired.emit(global_position, enemy.global_position, team)
		enemy.take_damage(stats.damage)
		if enemy.state == State.DESTROYED:
			_disengage()
