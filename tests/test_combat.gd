extends SceneTree

const Battle = preload("res://sandboxes/combat/fleet_combat.gd")
const SCENE = preload("res://sandboxes/combat/fleet_combat.tscn")
const Team = CombatShip.Team
const State = CombatShip.State
const Mode = CombatShip.Mode
const Order = CombatShip.Order

var battle: Battle
var failures := 0
var checks := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	checks += 1
	print("PASS " if ok else "FAIL ", label)
	if not ok:
		failures += 1


func steps(count: int) -> void:
	for i in count:
		await physics_frame


func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event, true)


func duel(gap: float) -> CombatShip:
	battle.front_gap = gap
	battle.enemy_mode = Mode.PASSIVE
	battle.restart(1)
	return battle.units[0] as CombatShip


func run() -> void:
	battle = SCENE.instantiate()
	root.add_child(battle)
	await physics_frame
	await controls()
	await sensing()
	await orders()
	await destruction()
	await pursuit()
	await skirmishes()
	battle.queue_free()
	await process_frame
	print("Checks: ", checks, " Failures: ", failures)
	quit(1 if failures else 0)


func controls() -> void:
	key(KEY_SPACE)
	var counts := [1, 5, 20, 50]
	for i in counts.size():
		key(KEY_1 + i)
		check(battle.units.size() == 2 * counts[i], "preset key %d" % [i + 1])
	key(KEY_2)
	var ship := battle.units[0] as CombatShip
	var pixel := battle.rig.camera.unproject_position(ship.global_position)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = pixel
		event.pressed = down
		root.push_input(event, true)
	await process_frame
	await process_frame
	var info: Label = battle.get_node("HUD/Telemetry/Info")
	check(battle.selection.selected == [ship] and info.text.contains(ship.name), "click and inspect paused unit")
	key(KEY_D)
	await process_frame
	await process_frame
	check(not info.is_visible_in_tree(), "debug toggle")
	key(KEY_D)
	key(KEY_R)
	await steps(15)
	check(battle.selection.selected.is_empty() and battle.units.size() == 10
		and battle.units[0].state == State.IDLE, "restart clears selection and keeps pause")
	key(KEY_SPACE)


func sensing() -> void:
	var a := duel(9)
	var b := battle.units[1] as CombatShip
	check(a.stats == b.stats and a.speed == a.stats.speed and a.turn_degrees == a.stats.turn_degrees,
		"same class config and movement settings")
	var neutral := battle.spawn_ship(Team.NEUTRAL, Vector3.ZERO) as CombatShip
	neutral.set_mode(Mode.AGGRESSIVE)
	var ally := battle.spawn_ship(Team.PLAYER, Vector3.RIGHT) as CombatShip
	ally.set_mode(Mode.PASSIVE)
	a.stats = a.stats.duplicate()
	a.stats.sensor_range = 8
	await steps(16)
	check(battle.grid.scan(a, 8).size() == 2 and a.candidates().is_empty()
		and neutral.candidates().is_empty(), "friendly and neutral contacts excluded")
	check(a.state == State.IDLE and b.hp == b.stats.max_hp, "gun cannot see past sensor range")
	a.stats.sensor_range = 9
	await steps(13)
	check(a.candidates() == [b] and a.target == b and b.hp == 108 and a.hp == 120 and ally.hp == 120,
		"inclusive sensor boundary, isolated HP, passive target")
	var first := b.hp
	await steps(24)
	check(b.hp == first and a.cooldown_left > 0 and b.cooldown_left == 0, "per-unit cooldown")
	await steps(24)
	check(b.hp == first - a.stats.damage, "repeat fire after cooldown")
	b.global_position.z -= 0.1
	await steps(1)
	check(a.target == null and a.candidates().is_empty() and a.state == State.IDLE, "lost contact before rescan")
	b.global_position.z += 0.1
	await steps(14)
	check(a.target == b, "reacquire on scan")
	b.team = Team.PLAYER
	await steps(1)
	check(a.target == null and a.candidates().is_empty(), "team change revokes lock")
	a = duel(6)
	a.stats = a.stats.duplicate()
	a.stats.decision_hz = 2.0
	a.join_battle(battle.grid, 1.0)
	await steps(25)
	check(a.state == State.IDLE, "configured scan interval delays detection")
	await steps(6)
	check(a.state == State.ENGAGING, "configured scan runs at 2 Hz")


func orders() -> void:
	var a := duel(16)
	var b := battle.units[1] as CombatShip
	var start := a.global_position
	battle.selection.selected.append(a)
	key(KEY_P)
	await steps(20)
	check(a.mode == Mode.PASSIVE and a.state == State.IDLE and not a.target, "passive")
	key(KEY_H)
	await steps(20)
	check(a.mode == Mode.HOLD_POSITION and a.global_position == start and not a.target, "hold outside gun range")
	b.global_position.z = 0
	await steps(18)
	check(a.state == State.ENGAGING and b.hp < 120 and a.global_position == start, "hold fires in place")
	key(KEY_S)
	var hp := b.hp
	await steps(66)
	check(a.order == Order.STOP and a.target == null and not a.moving and b.hp == hp, "latched stop suppresses fire")
	key(KEY_A)
	await steps(14)
	check(a.mode == Mode.AGGRESSIVE and a.target == b and b.hp < hp, "explicit mode releases stop")
	var goal := Vector3(15, 0, 8)
	battle.command_move(battle.rig.camera.unproject_position(goal))
	await steps(20)
	check(a.state == State.MOVING and a.goal.distance_to(goal) < 0.001 and a.target == null,
		"move during combat overrides autonomous task")
	goal.x = -12
	a.execute(Order.MOVE, goal)
	await steps(40)
	check(a.state == State.MOVING and a.goal == goal and a.global_position.x < 0, "second redirect retains priority")
	var reached := false
	for i in 100:
		await physics_frame
		if a.global_position == goal:
			reached = true
			break
	check(reached and a.order == Order.NONE, "new destination completed")
	await steps(14)
	check(a.state == State.ENGAGING and a.moving, "aggression resumes after arrival")
	key(KEY_S)
	var stopped := a.transform
	await steps(25)
	check(a.transform == stopped and a.state == State.IDLE and a.move_marker() == null, "stop during pursuit")
	key(KEY_SPACE)
	a.execute(Order.MOVE, Vector3(20, 0, 0))
	await steps(15)
	check(a.transform == stopped, "pause freezes simulation")
	key(KEY_SPACE)
	await steps(1)
	check(a.moving and a.global_position != stopped.origin, "move releases stop after unpause")
	a = duel(17)
	a.set_mode(Mode.HOLD_POSITION)
	goal = Vector3(0, 0, -2)
	a.execute(Order.MOVE, goal)
	await steps(110)
	check(a.global_position == goal and a.state == State.ENGAGING and not a.moving,
		"hold follows move to designated post before firing")


func destruction() -> void:
	var a := duel(8)
	var b := battle.units[1] as CombatShip
	await steps(14)
	var c := battle.spawn_ship(Team.ENEMY, Vector3.ZERO) as CombatShip
	await steps(15)
	check(a.target == b and a.candidates().size() == 2, "closer newcomer does not steal lock")
	var ally := battle.spawn_ship(Team.PLAYER, b.global_position + Vector3.RIGHT) as CombatShip
	b.take_damage(b.hp - ally.stats.damage)
	var before := a.cooldown_left
	await steps(16)
	check(before > 16.0 / 60.0 and ally.cooldown_left > 0 and not is_instance_valid(b)
		and a.target == c and a.candidates() == [c], "ally kill and retarget")
	c.queue_free()
	await steps(16)
	check(a.target == null and a.candidates().is_empty() and a.state == State.IDLE, "external free while locked")
	battle.selection.selected.append(a)
	battle.command_move(Vector2(800, 320))
	a.take_damage(999)
	a.move_to(Vector3.ZERO)
	check(a.hp == 0 and a.state == State.DESTROYED and not a.moving, "destroyed is terminal")
	await process_frame
	await process_frame
	check(not is_instance_valid(a) and battle.units == [ally] and battle.selection.selected.is_empty()
		and battle.overlay.centers.is_empty() and battle.grid.scan(ally, 100).is_empty(), "cleanup all registries")


func pursuit() -> void:
	var a := duel(36)
	var b := battle.units[1] as CombatShip
	var goal := Vector3(10, 0, -24)
	a.execute(Order.MOVE, goal)
	b.take_damage(b.hp - a.stats.damage)
	await steps(20)
	check(a.state == State.MOVING and a.candidates().is_empty(), "start move without hidden knowledge")
	await steps(60)
	check(a.state == State.ENGAGING and a.moving and a.goal == goal and a.move_marker() == goal
		and a.destination != goal, "detect en route, preserve mission")
	await steps(140)
	check(not is_instance_valid(b) and a.state == State.MOVING and a.destination == goal, "automatic resume after kill")
	await steps(240)
	check(a.global_position == goal and a.order == Order.NONE and a.state == State.IDLE, "finish original mission")
	a = duel(14)
	b = battle.units[1] as CombatShip
	a.stats = a.stats.duplicate()
	a.stats.chase_limit = 5
	var origin := a.global_position
	await steps(50)
	check(a.target == b and a.global_position.distance_to(origin) <= 5 and b.hp < 120, "approach within leash")
	b.global_position.z -= 3
	await steps(80)
	check(a.target == null and a.global_position.distance_to(origin) <= 5 and a.candidates() == [b],
		"no repeated pursuit beyond leash")
	a = duel(60)
	b = battle.units[1] as CombatShip
	b.execute(Order.MOVE, Vector3(0, 0, 24))
	await steps(410)
	check(a.target == b and b.hp < b.stats.max_hp, "contact crosses negative and positive grid cells")


func skirmishes() -> void:
	battle.front_gap = 16
	battle.enemy_mode = Mode.AGGRESSIVE
	for n in [1, 5, 20, 50]:
		battle.restart(n)
		var fired := [0, 0]
		for ship: CombatShip in battle.units:
			ship.fired.connect(func(_a, _b, team): fired[team] += 1)
		await steps(3)
		var engaged := battle.units.filter(func(s): return s.state == State.ENGAGING).size()
		check(engaged > 0 and engaged < n * 2, "staggered start %dv%d" % [n, n])
		await steps(600)
		var valid := true
		var left := [0, 0]
		for ship: CombatShip in battle.units:
			left[ship.team] += 1
			valid = valid and ship.hp > 0 and ship.global_position.y == 0
			if ship.target:
				valid = valid and ship.candidates().has(ship.target)
		print("N=", n, " each, shots=", fired, " survivors=", left)
		check(valid and fired[0] > 0 and fired[1] > 0 and battle.units.size() < n * 2,
			"autonomous exchange and losses %dv%d" % [n, n])
		if n == 1:
			check(battle.units.size() == 1, "duel finishes")
