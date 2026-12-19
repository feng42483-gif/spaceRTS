extends SceneTree

const Sandbox = preload("res://sandboxes/steering/ship_steering.gd")
const SCENE = preload("res://sandboxes/steering/ship_steering.tscn")
const Phase = CombatShip.Steering.Phase
const Team = CombatShip.Team
const Order = CombatShip.Order
const Mode = CombatShip.Mode
const Formation = preload("res://game/fleet/formation.gd")
var scene: Sandbox
var checks := 0
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
	print("PASS " if ok else "FAIL ", label)


func step(count: int) -> void:
	for i in count:
		await physics_frame


func run() -> void:
	scene = SCENE.instantiate()
	root.add_child(scene)
	await physics_frame
	for number in range(1, 17):
		await exercise(number)
	await navigation()
	await combat()
	await controls()
	scene.queue_free()
	await process_frame
	print("Checks: ", checks, " Failures: ", failures)
	quit(1 if failures else 0)


func exercise(number: int) -> void:
	scene.play_case(number)
	var first := scene.units[0] as CombatShip
	var initial := scene.units.size()
	var stopped: Transform3D
	var stationary: Vector3
	if number in [5, 14]:
		stationary = scene.units[1].global_position
	var valid := true
	var avoided := false
	var slowing := false
	var locked := false
	var min_distance := INF
	var last_conflict := -1
	var reversals := 0
	var prev := Vector3.ZERO
	var fired := {}
	var overlap := {}
	var longest := 0
	var settled := {}
	var steady := true
	for i in 480:
		await physics_frame
		var next_overlap := {}
		if number == 11 and scene.triggered:
			if not locked:
				locked = true
				stopped = first.transform
			valid = valid and stopped == first.transform and first.motion.actual == Vector3.ZERO
		if number in [5, 14]:
			valid = valid and scene.units[1].global_position == stationary
		if number != 9:
			var m := first.motion
			avoided = avoided or m.phase == Phase.AVOID
			slowing = slowing or m.slowing
			if prev.dot(m.actual) < -0.01:
				reversals += 1
			prev = m.actual
		for unit: CombatShip in scene.units:
			valid = valid and unit.global_position.is_finite() and unit.global_position.y == 0 \
				and unit.motion.actual.is_finite() and unit.motion.desired.is_finite() \
				and unit.motion.actual.length() <= unit.speed + 0.001 \
				and unit.motion.desired.length() <= unit.speed + 0.001
			if number in [1, 2, 3, 4, 6, 7, 8, 16] and not unit.moving:
				if not settled.has(unit):
					settled[unit] = unit.global_position
				steady = steady and settled[unit] == unit.global_position
			if unit.motion.conflict:
				last_conflict = i
			if number == 10 and unit.team == Team.PLAYER and unit.cooldown_left > 0:
				fired[unit] = true
			if initial <= 10 or number == 9:
				for other in scene.grid.scan(unit, 5.0):
					var dist := unit.global_position.distance_to(other.global_position)
					min_distance = minf(min_distance, dist)
					if number == 9 and dist < 3.4 and unit.get_index() < other.get_index():
						var pair := str(unit.name, "/", other.name)
						next_overlap[pair] = overlap.get(pair, 0) + 1
						longest = maxi(longest, next_overlap[pair])
		overlap = next_overlap
	print("Case ", number, " min center within 5=", min_distance if min_distance < INF else "n/a", " last conflict tick=", last_conflict,
		" reversals=", reversals)
	check(valid, "finite XZ, bounded speed and pinned positions %02d" % number)
	if number not in [9, 10, 15]:
		var arrived := true
		for unit: CombatShip in scene.units:
			if unit.order != Order.STOP and unit.mode != Mode.HOLD_POSITION:
				arrived = arrived and unit.order == Order.NONE and unit.global_position == unit.goal
			arrived = arrived and not unit.moving and unit.motion.actual == Vector3.ZERO
		check(arrived and steady, "stable arrival %02d" % number)
	match number:
		1, 2:
			check(slowing and reversals == 0 and first.motion.phase == Phase.IDLE, "brakes without reversal")
		3, 4, 5, 14:
			check(avoided and min_distance >= 3.4 and reversals == 0, "clean pass %02d" % number)
		6, 7, 8, 16:
			var slots := {}
			for unit in scene.units:
				slots[unit.global_position] = true
			check(slots.size() == initial and last_conflict < 60, "unique settled slots %02d" % number)
		9:
			print("Longest overlapping pair in 20v20: ", longest, " ticks")
			check(initial == 40 and scene.units.size() < initial and min_distance > 3.2,
				"20v20 exchanges fire without deep penetration")
		10:
			var stable := fired.size() == 5 and min_distance >= 3.4
			for i in 5:
				var unit := scene.units[i] as CombatShip
				stable = stable and unit.target == scene.units[5] and not unit.moving \
					and unit.global_position.length() <= unit.stats.weapon_range
			check(stable, "all five hold firing positions")
		11:
			check(locked and first.order == Order.STOP and first.target == null, "latched emergency stop")
		12:
			check(scene.triggered and first.goal == Vector3(-9, 0, 10), "override avoidance")
		13:
			check(scene.triggered and scene.units.size() == 1 and first.motion.neighbors == 0
				and scene.grid.scan(first, 100).is_empty(), "destroyed obstacle is gone")
		15:
			check(last_conflict >= 0 and last_conflict < 60 and first.motion.actual.is_zero_approx()
				and first.global_position.distance_to(scene.units[1].global_position) >= 3.4,
				"bounded recovery of coincident spawn")


func navigation() -> void:
	scene.play_case(1)
	var a := scene.units[0] as CombatShip
	var start := a.global_position
	a.execute(Order.MOVE, start + Vector3.UP)
	await step(2)
	check(not a.moving and a.global_position == start and a.motion.desired == Vector3.ZERO, "zero distance")
	a.execute(Order.MOVE, Vector3.RIGHT * 14)
	await step(1)
	check(is_equal_approx(a.motion.velocity.length(), a.stats.acceleration / 60.0), "acceleration per tick")
	var obstacle := scene.spawn_ship(Team.NEUTRAL, Vector3.RIGHT * 14) as CombatShip
	obstacle.stats = obstacle.stats.duplicate()
	obstacle.stats.collision_radius = 3.0
	obstacle.stop()
	await step(300)
	check(a.motion.phase == Phase.BLOCKED and a.order == Order.MOVE
		and a.global_position.distance_to(obstacle.global_position) >= 4.7, "occupied by larger neutral hull")
	obstacle.queue_free()
	await step(90)
	check(a.global_position == a.goal and a.order == Order.NONE, "resume when unblocked")
	scene.play_case(15)
	a = scene.units[0]
	var b := scene.units[1] as CombatShip
	a.stop()
	b.stop()
	await step(60)
	check(a.global_position == b.global_position and a.motion.conflict and b.motion.conflict,
		"two stopped hulls stay pinned")
	b.move_to(Vector3.RIGHT * 8)
	await step(200)
	check(not b.moving and b.global_position == b.goal and a.global_position == Vector3.ZERO,
		"move releases a single pin")
	scene.play_case(7)
	for x in [-10, 22, 5, -20]:
		Formation.issue(scene.units, Team.PLAYER, Order.MOVE, Vector3(x, 0, -5))
		await step(20)
	await step(360)
	check(scene.units.all(func(u): return not u.moving and u.global_position == u.goal),
		"four rapid group redirects")
	scene.play_case(1)
	a = scene.units[0]
	a.stop()
	b = scene.spawn_ship(Team.PLAYER, Vector3(-20.2, 0, 0))
	b.stats = b.stats.duplicate()
	b.stats.collision_radius = 3.0
	Formation.issue(scene.units, Team.PLAYER, Order.MOVE, Vector3.ZERO, 1)
	check(a.goal.distance_to(b.goal) >= 6.0, "spacing uses larger hull")
	check(scene.grid.scan(a, 5.3) == [b] and scene.grid.scan(a, 5.1).is_empty(), "negative boundary scan")
	b.move_to(Vector3(25, 0, -12))
	await step(480)
	check(b.global_position == b.goal and scene.grid.scan(a, 50) == [b]
		and scene.grid.scan(a, 9).is_empty(), "move across multiple cells")
	scene.play_case(1)
	a = scene.units[0]
	a.move_to(Vector3(0, 0, 0))
	b = scene.spawn_ship(Team.NEUTRAL, Vector3(3.6, 0, 0))
	b.stop()
	await step(240)
	check(a.global_position == a.goal and not a.moving, "reachable goal inside soft margin")


func combat() -> void:
	scene.play_case(1)
	var a := scene.units[0] as CombatShip
	a.stop()
	a.stats = a.stats.duplicate()
	a.stats.sensor_range = 5.0
	a.set_mode(Mode.AGGRESSIVE)
	var b := scene.spawn_ship(Team.ENEMY, Vector3(-8, 0, 0)) as CombatShip
	await step(20)
	check(a.motion.neighbors == 1 and a.candidates().is_empty() and not a.target and b.hp == 120,
		"physical neighbor is not sensor intel")
	a.stats.sensor_range = 30
	a.stats.chase_limit = 8
	var start := a.global_position
	b.execute(Order.MOVE, Vector3(5, 0, 0))
	scene.spawn_ship(Team.NEUTRAL, Vector3(-10, 0, 0)).stop()
	var farthest := 0.0
	var tracked := false
	for i in 260:
		await physics_frame
		farthest = maxf(farthest, a.global_position.distance_to(start))
		tracked = tracked or (a.target == b and a.moving)
	check(tracked and farthest <= 8.0001 and a.target == null, "moving target, avoidance and pursuit leash")

	scene.play_case(1)
	a = scene.units[0]
	a.stop()
	a.set_mode(Mode.AGGRESSIVE)
	a.stats = a.stats.duplicate()
	a.stats.weapon_range = 3.0
	b = scene.spawn_ship(Team.ENEMY, Vector3(-9, 0, 0))
	await step(45)
	check(not a.moving and not a.target and b.hp == 120, "no pursuit for physically unreachable gun range")
	a.stats.weapon_range = 3.5
	await step(120)
	check(a.target == b and b.hp < 120 and a.global_position.distance_to(b.global_position) >= 3.4,
		"short gun range still usable above hull sum")


func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event, true)


func controls() -> void:
	scene.play_case(16)
	key(KEY_SPACE)
	key(KEY_BRACKETRIGHT)
	var hud := scene.overlay as Sandbox.CombatOverlay
	var first := scene.units[0]
	var here := first.global_position
	await step(6)
	check(scene.scenario == 1 and hud.paused and first.global_position == here, "case wraps while paused")
	key(KEY_G)
	await process_frame
	await process_frame
	check(hud.show_grid and hud.telemetry.text.contains("Waypoint") and hud.telemetry.text.contains("Avoid"),
		"selected motion details and grid")
	key(KEY_D)
	await process_frame
	await process_frame
	check(not hud.telemetry.is_visible_in_tree(), "details can be disabled")
	key(KEY_BRACKETLEFT)
	key(KEY_R)
	key(KEY_SPACE)
	await step(5)
	check(scene.scenario == 16 and scene.units.size() == 50 and scene.selection.selected.size() == 1,
		"reverse wrap and restart without stale units")
