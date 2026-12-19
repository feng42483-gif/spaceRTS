extends CombatTarget

const Steering = preload("res://game/movement/steering.gd")
enum Order { MOVE, STOP, NONE, ATTACK, ATTACK_MOVE }

@export var flight_height := 0.0
@export_range(0.1, 80.0) var speed := 8.0
@export_range(1.0, 720.0) var turn_degrees := 220.0

var destination: Vector3
var moving := false
var heading := 0.0
var motion := Steering.new()
var _locked := false
var _indexed_at: Vector3
var _idle_tick := 0


func _ready() -> void:
	if stats:
		speed = stats.speed
		turn_degrees = stats.turn_degrees
	else:
		# 保留单舰原型 Inspector 的 Speed 和 Turn Degrees。
		stats = ShipStats.new()
		stats.speed = speed
		stats.turn_degrees = turn_degrees
	super()
	global_position.y = flight_height
	destination = global_position
	heading = global_rotation.y


func join_grid(grid: Grid) -> void:
	super(grid)
	_indexed_at = global_position
	_idle_tick = get_index() % 6


func execute(order: Order, point := Vector3.ZERO, _focus: CombatTarget = null) -> void:
	match order:
		Order.MOVE:
			move_to(point)
		Order.STOP:
			stop()


func move_to(point: Vector3) -> void:
	_steer_to(point)


func _steer_to(point: Vector3) -> void:
	_locked = false
	destination = Vector3(point.x, flight_height, point.z)
	moving = global_position != destination
	if not moving:
		_halt()


func move_marker() -> Variant:
	return destination if moving else null


func stop() -> void:
	_locked = true
	_halt()


func _halt() -> void:
	moving = false
	heading = global_rotation.y
	motion.reset(_locked)


func _pinned() -> bool:
	return _locked


func _flexible_goal() -> bool:
	return false


func _limit_position(point: Vector3) -> Vector3:
	return point


func _physics_process(delta: float) -> void:
	var start := global_position
	start.y = flight_height
	if _grid and _indexed_at != start:
		_grid.update(self)
		_indexed_at = start
	# 空闲舰错峰复查。航行舰每步查询全部阵营，紧急分离期间也逐步执行。
	if not moving and not motion.conflict and motion.actual == Vector3.ZERO:
		_idle_tick = (_idle_tick + 1) % 6
		if _idle_tick != 0:
			if global_position != start:
				global_position = start
			_turn(delta)
			return
	var nearby := []
	if _grid:
		var own_radius := maxf(stats.collision_radius, stats.separation_radius)
		if own_radius > _grid.max_radius:
			_grid.update(self)
		var radius := maxf(stats.avoidance_radius, own_radius + _grid.max_radius)
		nearby = _grid.scan(self, radius)
	destination.y = flight_height
	var v := motion.solve(self, nearby, delta, _pinned())
	var point := start + v * delta
	var remaining := start.distance_to(destination)
	var arrived := moving and not motion.conflict and motion.phase != Steering.Phase.BLOCKED \
		and remaining <= minf(speed * delta, maxf(stats.arrival_radius, v.length() * delta)) \
		and motion.avoidance.is_zero_approx() and motion.separation.is_zero_approx()
	if arrived:
		point = destination
	point = _limit_position(point)
	point.y = flight_height
	# 所有命令与自主行为最终只在这里提交 XZ 位置。
	if global_position != point:
		global_position = point
		if _grid:
			_grid.update(self)
			_indexed_at = point
	motion.actual = (point - start) / delta
	if moving and motion.actual.length_squared() > 0.0001:
		heading = atan2(-motion.actual.x, -motion.actual.z)
	if arrived and point == destination:
		moving = false
		motion.reset()
	_turn(delta)


func _turn(delta: float) -> void:
	if not is_equal_approx(global_rotation.y, heading):
		global_rotation.y = rotate_toward(global_rotation.y, heading, deg_to_rad(turn_degrees) * delta)
