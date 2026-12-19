extends SceneTree

const Sandbox = preload("res://sandboxes/tactics/fleet_tactics.gd")
const SCENE = preload("res://sandboxes/tactics/fleet_tactics.tscn")
const Order = CombatShip.Order
const State = CombatShip.State
const Mode = CombatShip.Mode
const Team = CombatShip.Team
var scene: Sandbox
var checks := 0
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	checks += 1
	print("PASS " if ok else "FAIL ", label)
	if not ok:
		failures += 1


func step(count: int) -> void:
	for i in count:
		await physics_frame


func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event, true)


func click(point: Vector3, button := MOUSE_BUTTON_RIGHT) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = scene.rig.camera.unproject_position(point)
		event.global_position = event.position
		event.button_index = button
		event.pressed = down
		root.push_input(event, true)


func start(number: int) -> CombatShip:
	scene.play_case(number)
	return scene.units[0] as CombatShip


func run() -> void:
	scene = SCENE.instantiate()
	root.add_child(scene)
	await physics_frame
	await controls()
	await focus_fire()
	await invalidation()
	await attack_move()
	await overrides()
	await static_target()
	await skirmishes()
	scene.queue_free()
	await process_frame
	print("Checks: ", checks, " Failures: ", failures)
	quit(1 if failures else 0)


func controls() -> void:
	key(KEY_SPACE)
	var a := start(1)
	var b := scene.units[1] as CombatShip
	click(b.global_position)
	check(a.order == Order.ATTACK and a.target == b and a.state == State.ENGAGING,
		"right click issues explicit target while paused")
	await process_frame
	await process_frame
	var info: Label = scene.get_node("HUD/Telemetry/Info")
	check(info.text.contains("ATTACK") and info.text.contains("PLAYER") and info.text.contains(b.name)
		and info.text.contains("Goal") and info.text.contains("Waypoint") and info.text.contains("Focus"),
		"HUD exposes lock, target, goal, waypoint and order reason")
	key(KEY_D)
	await process_frame
	await process_frame
	check(not info.is_visible_in_tree(), "hide tactical details")
	key(KEY_D)
	key(KEY_X)
	key(KEY_ESCAPE)
	check(not scene.aiming and a.target == b, "cancel aim without replacing task")
	key(KEY_X)
	var goal := Vector3(10, 0, -12)
	click(goal, MOUSE_BUTTON_LEFT)
	check(not scene.aiming and a.order == Order.ATTACK_MOVE and a.goal.distance_to(goal) < 0.001
		and a.target == null and scene.selection.selected == [a], "attack move consumes click without selecting")
	key(KEY_X)
	key(KEY_S)
	check(not scene.aiming and a.order == Order.STOP and a.move_marker() == null, "stop cancels aim and task")
	key(KEY_X)
	var panel := InputEventMouseButton.new()
	panel.button_index = MOUSE_BUTTON_LEFT
	panel.position = Vector2(45, 35)
	panel.pressed = true
	root.push_input(panel, true)
	panel.pressed = false
	root.push_input(panel, true)
	check(scene.aiming and a.order == Order.STOP, "UI click cannot issue pending attack move")
	key(KEY_A)
	check(a.mode == Mode.AGGRESSIVE and a.order == Order.NONE, "original A binding unlocks stop")
	click(b.global_position)
	click(goal)
	check(a.order == Order.MOVE and a.target == null and a.goal.distance_to(goal) < 0.001,
		"right-click empty space replaces focus with move")
	key(KEY_BRACKETLEFT)
	check(scene.scenario == 12, "previous wraps")
	key(KEY_BRACKETRIGHT)
	key(KEY_R)
	check(scene.scenario == 1 and scene.units.size() == 2 and scene.selection.selected == [scene.units[0]],
		"reset and next clear stale units")
	key(KEY_SPACE)


func focus_fire() -> void:
	var a := start(1)
	var b := scene.units[1] as CombatShip
	a.set_mode(Mode.HOLD_POSITION)
	b.global_position.z = -28
	click(Vector3(9, 0, 1))
	a.execute(Order.ATTACK, Vector3.ZERO, b)
	await step(20)
	check(a.target == b and a.moving and a.candidates().is_empty() and b.hp == 120,
		"manual pursuit beyond sensors has no remote damage")
	await step(250)
	check(b.hp < 120 and not a.moving and a.global_position.distance_to(b.global_position) <= 10,
		"close to gun range and stop")
	var here := a.global_position
	await step(55)
	check(a.global_position == here and a.mode == Mode.HOLD_POSITION, "in-range target needs no extra approach")
	b.take_damage(b.hp)
	await step(15)
	check(a.order == Order.NONE and a.target == null and not a.moving and a.mode == Mode.HOLD_POSITION,
		"hold restored after ally kill")
	a = start(2)
	b = scene.units[5]
	await step(15)
	var waypoints := {}
	for unit: CombatShip in scene.selection.selected:
		waypoints[unit.destination] = true
	check(waypoints.size() == 5 and scene.selection.selected.all(func(u):
		return u.target == b and u.order == Order.ATTACK and u.destination != b.global_position),
		"five independent approaches, one shared focus")
	await step(160)
	check(scene.selection.selected.all(func(u): return u.cooldown_left > 0 and not u.moving)
		and b.hp < 120, "all five contribute fire in range")
	a = start(4)
	await step(120)
	check(scene.units.size() == 1 and a.target == null and a.order == Order.NONE
		and a.state == State.IDLE and a.mode == Mode.PASSIVE, "killing shot ends explicit task")
	a = start(8)
	b = scene.units[1]
	var close := scene.units[2] as CombatShip
	await step(120)
	check(a.target == b and a.candidates().has(close) and close.hp == 120 and b.hp < 120,
		"nearer hostile cannot steal player target across scans")
	a.set_mode(Mode.PASSIVE)
	check(a.target == b and a.order == Order.ATTACK and a.mode == Mode.PASSIVE,
		"mode change leaves explicit lock intact")
	a.set_mode(Mode.AGGRESSIVE)
	b.take_damage(999)
	await step(20)
	check(a.order == Order.NONE and a.target == close and a.mode == Mode.AGGRESSIVE,
		"autonomy restored after focus loss")


func invalidation() -> void:
	var a := start(1)
	var b := scene.units[1] as CombatShip
	var neutral := scene.spawn_ship(Team.NEUTRAL, Vector3.RIGHT * 8) as CombatShip
	var ally := scene.spawn_ship(Team.PLAYER, Vector3.LEFT * 8) as CombatShip
	a.stop()
	for invalid in [null, a, ally, neutral]:
		a.execute(Order.ATTACK, Vector3.ZERO, invalid)
	check(a.order == Order.STOP and not a.target, "invalid, friendly, neutral and self preserve stop")
	a.stats = a.stats.duplicate()
	a.stats.attack_chase_limit = 5
	a.execute(Order.ATTACK, Vector3.ZERO, b)
	check(a.order == Order.STOP, "outside configured chase limit cannot unlock stop")
	var origin := a.global_position
	b.global_position.z = -2
	a.execute(Order.ATTACK, Vector3.ZERO, b)
	await step(60)
	check(a.target == b and b.hp < 120 and a.global_position.distance_to(origin) <= 5.001,
		"explicit pursuit bounded after steering")
	b.global_position.z = -6
	await step(2)
	check(a.order == Order.NONE and not a.target and not a.moving, "escaped focus ends mission")
	b.global_position.z = 0
	for revoked in ["friendly", "neutral", "protected"]:
		a.execute(Order.ATTACK, Vector3.ZERO, b)
		check(a.target == b, "lock before " + revoked)
		match revoked:
			"friendly": b.team = Team.PLAYER
			"neutral": b.team = Team.NEUTRAL
			"protected": b.attackable = false
		var hp := b.hp
		await step(2)
		check(not a.target and a.order == Order.NONE and hp == b.hp, "release on " + revoked)
		b.team = Team.ENEMY
		b.attackable = true
	a.execute(Order.ATTACK, Vector3.ZERO, b)
	b.free()
	check(not a.target and scene.grid.scan(a, 50).size() == 2, "weak lock and grid after immediate free")
	await step(2)
	check(a.state == State.IDLE and a.order == Order.NONE, "freed focus releases task next step")
	b = scene.spawn_ship(Team.ENEMY, Vector3.ZERO)
	a.execute(Order.ATTACK, Vector3.ZERO, b)
	scene.ships.remove_child(b)
	await step(2)
	check(not a.target and a.order == Order.NONE and not scene.grid.scan(a, 100).has(b),
		"detached live node invalidates both lock and grid")
	b.free()
	b = scene.spawn_ship(Team.ENEMY, Vector3.ZERO)
	a.execute(Order.ATTACK, Vector3.ZERO, b)
	b.queue_free()
	a.stop()
	a.execute(Order.ATTACK, Vector3.ZERO, b)
	check(a.order == Order.STOP and not a.target and not scene.grid.scan(a, 50).has(b),
		"queued target cannot be ordered or scanned")
	a.take_damage(999)
	a.execute(Order.ATTACK_MOVE, Vector3.ONE)
	a.execute(Order.ATTACK, Vector3.ZERO, b)
	a.stop()
	check(a.state == State.DESTROYED and a.order == Order.NONE and not a.moving
		and not scene.grid.scan(ally, 50).has(a), "destroyed ignores all orders and exits grid immediately")
	await step(2)


func attack_move() -> void:
	var a := start(5)
	var b := scene.units[1] as CombatShip
	var goal := a.goal
	await step(25)
	check(a.order == Order.ATTACK_MOVE and a.state == State.ENGAGING and a.target == b
		and a.move_marker() == goal and a.destination != goal and a.mode == Mode.PASSIVE,
		"attack move authorizes combat and retains slot")
	await step(110)
	check(not is_instance_valid(b) and a.order == Order.ATTACK_MOVE and a.destination == goal
		and a.state == State.MOVING, "resume original route after kill")
	await step(260)
	check(a.global_position == goal and not a.moving and a.state == State.IDLE
		and a.order == Order.NONE and a.mode == Mode.PASSIVE, "arrival clears mission and temporary authority")
	a.execute(Order.ATTACK_MOVE, goal + Vector3.UP)
	check(a.order == Order.NONE and a.move_marker() == null, "zero XZ attack move")
	a = start(3)
	var goals := {}
	var center := Vector3.ZERO
	for unit: CombatShip in scene.selection.selected:
		goals[unit] = unit.goal
		center += unit.goal
	check(goals.size() == 5 and (center / 5).distance_to(Vector3(0, 0, -18)) < 0.001,
		"attack move uses centered formation")
	await step(470)
	check(scene.selection.selected.all(func(u): return u.global_position == goals[u] and u.order == Order.NONE),
		"group resumes and reaches original slots")
	a = start(1)
	b = scene.units[1]
	a.stats = a.stats.duplicate()
	a.stats.chase_limit = 5
	var origin := a.global_position
	b.global_position = origin + Vector3.RIGHT * 14
	goal = origin + Vector3.FORWARD * 60
	a.execute(Order.ATTACK_MOVE, goal)
	await step(60)
	check(a.target == b and a.global_position.x > 3, "off-route contact reached")
	var next := scene.spawn_ship(Team.ENEMY, origin + Vector3.RIGHT * 18) as CombatShip
	b.free()
	await step(30)
	check(a.target == null and a.candidates().has(next) and a.destination == goal
		and a.global_position.x < 5 and a.order == Order.ATTACK_MOVE, "switch cannot ratchet lateral chase anchor")
	next.free()
	await step(540)
	check(a.global_position == goal and a.order == Order.NONE, "continue beyond initial leash on clear route")
	a = start(1)
	b = scene.units[1]
	a.set_mode(Mode.HOLD_POSITION)
	a.stats = a.stats.duplicate()
	a.stats.chase_limit = 5
	origin = a.global_position
	b.global_position = origin + Vector3.FORWARD * 14
	goal = origin + Vector3.FORWARD * 60
	a.execute(Order.ATTACK_MOVE, goal)
	await step(60)
	check(a.target == b and a.mode == Mode.HOLD_POSITION and b.hp < 120, "hold temporarily authorized to pursue")
	next = scene.spawn_ship(Team.ENEMY, origin + Vector3.FORWARD * 18) as CombatShip
	b.free()
	await step(14)
	check(not a.target and a.destination == goal and a.candidates().has(next),
		"first resumed step cannot transfer forward pursuit distance to anchor")
	await step(45)
	check(a.target == next and a.goal == goal, "real route progress authorizes next engagement")
	next.free()
	await step(520)
	check(a.global_position == goal and a.mode == Mode.HOLD_POSITION and a.order == Order.NONE,
		"hold restored at attack-move destination")


func overrides() -> void:
	var a := start(6)
	await step(115)
	check(a.order == Order.MOVE and a.target == null and a.goal == Vector3(15, 0, 10), "MOVE after shot")
	a = start(7)
	await step(115)
	var stopped := a.transform
	var b := scene.units[1] as CombatShip
	var hp := b.hp
	await step(100)
	check(a.order == Order.STOP and a.transform == stopped and a.target == null and hp == b.hp,
		"STOP after shot holds translation, rotation and fire")
	a.execute(Order.ATTACK_MOVE, Vector3.RIGHT * 20)
	await step(15)
	check(a.target == b and a.order == Order.ATTACK_MOVE, "new explicit task unlocks stop")
	a.set_mode(Mode.AGGRESSIVE)
	a.move_to(Vector3.RIGHT * 30)
	a.move_to(Vector3.LEFT * 24)
	await step(45)
	check(not a.target and a.order == Order.MOVE and a.goal == Vector3.LEFT * 24,
		"two withdrawal commands outrank AI")
	a = start(12)
	await step(110)
	check(a.order == Order.MOVE and a.goal == Vector3(15, 0, 8) and not a.target, "rapid changes leave last move")
	for i in 32:
		a.execute(Order.ATTACK, Vector3.ZERO, scene.units[1])
		a.execute(Order.ATTACK_MOVE, Vector3.RIGHT * i)
		a.move_to(Vector3.LEFT * i)
		a.stop()
	await step(20)
	check(a.order == Order.STOP and not a.target and not a.moving and not a.move_marker(),
		"128 same-frame orders leave only STOP")


func static_target() -> void:
	var a := start(11)
	var dummy := scene.dummy
	a.stop()
	click(dummy.global_position)
	check(a.target == dummy and not (dummy is CombatShip) and scene.units.size() == 1,
		"pick non-ship target")
	await step(110)
	check(a.candidates() == [dummy] and dummy.hp < dummy.stats.max_hp and not a.moving,
		"shared sensing and weapons for static target")
	a.stop()
	a.set_mode(Mode.AGGRESSIVE)
	await step(16)
	check(a.target == dummy and a.order == Order.NONE, "AI acquires static target independently")
	dummy.take_damage(999)
	await step(5)
	check(not is_instance_valid(dummy) and not a.target and scene.grid.scan(a, 100).is_empty(),
		"static death clears lock and index")
	start(11)
	key(KEY_R)
	check(scene.grid.scan(scene.units[0], 100) == [scene.dummy], "restart removes old static target")


func skirmishes() -> void:
	for number in [9, 10]:
		start(number)
		var n := 20 if number == 9 else 50
		var shots := [0, 0]
		var slots := {}
		for unit: CombatShip in scene.units:
			unit.fired.connect(func(_from, _to, side): shots[side] += 1)
			if unit.order == Order.ATTACK_MOVE:
				slots[unit.goal] = true
		check(scene.units.size() == n * 2 and slots.size() == n, "%d unique player attack slots" % n)
		await step(600)
		var valid := true
		for unit: CombatShip in scene.units:
			valid = valid and unit.is_alive() and unit.global_position.is_finite() and unit.global_position.y == 0 \
				and unit.motion.actual.length() <= unit.speed + 0.001
			if unit.target:
				valid = valid and unit.target.can_be_attacked_by(unit)
		print("TACTICS n=", n, " shots=", shots, " remaining=", scene.units.size())
		check(valid and shots[0] > 0 and shots[1] > 0 and scene.units.size() < n * 2,
			"two-way fire, losses and valid survivors %dv%d" % [n, n])
