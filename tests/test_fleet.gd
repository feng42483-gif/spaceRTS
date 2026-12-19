extends SceneTree

const Fleet = preload("res://sandboxes/fleet/fleet.gd")
const Ship = preload("res://game/ships/ship_3d.gd")
const Formation = preload("res://game/fleet/formation.gd")
var scene: Fleet
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok:
		failures += 1


func mouse(point: Vector2, button: MouseButton, down: bool, shift := false) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.global_position = point
	if down:
		event.button_mask = 1 << (button - 1)
	event.button_index = button
	event.pressed = down
	event.shift_pressed = shift
	root.push_input(event, true)


func gesture(start: Vector2, end: Vector2, shift := false) -> void:
	mouse(start, MOUSE_BUTTON_LEFT, true, shift)
	var motion := InputEventMouseMotion.new()
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	motion.position = end
	motion.relative = end - start
	root.push_input(motion, true)
	mouse(end, MOUSE_BUTTON_LEFT, false, shift)


func click(point: Vector2, shift := false) -> void:
	gesture(point, point, shift)


func move_to(point: Vector3) -> void:
	var pixel := scene.rig.camera.unproject_position(point)
	mouse(pixel, MOUSE_BUTTON_RIGHT, true)
	mouse(pixel, MOUSE_BUTTON_RIGHT, false)


func key(code: Key, down := true) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func run() -> void:
	scene = load("res://sandboxes/fleet/fleet.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	await physics_frame
	var units := scene.units
	var selected := scene.selection.selected
	var camera := scene.rig.camera
	var a := units[0]
	var b := units[1]
	var enemy := units[20]
	check(units.size() == 25 and enemy.team == Ship.Team.ENEMY, "20 + 5 spawn")
	var all_pickable := true
	for i in 20:
		click(camera.unproject_position(units[i].global_position))
		all_pickable = all_pickable and selected == [units[i]]
	check(all_pickable, "each player independently selectable")
	var p := camera.unproject_position(a.global_position)
	var q := camera.unproject_position(b.global_position)
	gesture(p, p + Vector2(3, 2))
	check(selected == [a], "small motion counts as click")
	click(q, true)
	check(selected == [a, b], "shift add")
	click(p, true)
	check(selected == [b], "shift toggle off")
	gesture(p + Vector2(10, 10), p - Vector2(10, 10), true)
	check(selected.has(a) and selected.has(b), "reverse shift drag")
	gesture(p - Vector2(10, 10), p + Vector2(10, 10), true)
	check(selected.size() == 2, "shift drag is idempotent")
	click(Vector2(60, 300))
	check(selected.is_empty(), "clear on empty")
	click(camera.unproject_position(enemy.global_position))
	check(selected.is_empty(), "enemy click")
	Formation.issue([enemy, a, a], Ship.Team.PLAYER, Ship.Order.MOVE, Vector3.ONE)
	check(not enemy.moving and a.destination == Vector3(1, 0, 1), "dispatch filters team and duplicates")
	a.stop()
	click(p)
	var panel := Vector2(45, 35)
	click(panel)
	mouse(panel, MOUSE_BUTTON_RIGHT, true)
	mouse(panel, MOUSE_BUTTON_RIGHT, false)
	var size_before := camera.size
	mouse(panel, MOUSE_BUTTON_WHEEL_UP, true)
	mouse(panel, MOUSE_BUTTON_WHEEL_UP, false)
	check(selected == [a] and not a.moving and camera.size == size_before, "UI intercepts click, order and wheel")
	gesture(p, panel)
	await process_frame
	check(not scene.selecting and selected == [a], "release over UI cancels drag")
	mouse(p, MOUSE_BUTTON_LEFT, true)
	mouse(p, MOUSE_BUTTON_MIDDLE, true)
	mouse(q, MOUSE_BUTTON_LEFT, false)
	mouse(q, MOUSE_BUTTON_MIDDLE, false)
	check(not scene.selecting and not scene.rig.dragging and selected == [a], "middle button cancels selection gesture")
	var target_button := scene.overlay.targets.get_global_rect().get_center()
	var hover := InputEventMouseMotion.new()
	hover.position = target_button
	root.push_input(hover, true)
	mouse(target_button, MOUSE_BUTTON_LEFT, true)
	mouse(target_button, MOUSE_BUTTON_LEFT, false)
	check(not scene.overlay.targets.button_pressed and selected == [a], "target button consumes click")
	key(KEY_T)
	key(KEY_F)
	check(scene.overlay.targets.button_pressed and not scene.overlay.slots.button_pressed, "independent debug keys")
	key(KEY_T, false)
	key(KEY_F, false)
	var corner := root.get_visible_rect().end - Vector2(60, 20)
	gesture(corner, Vector2(90, 80))
	check(selected.size() == 20 and not selected.has(enemy), "box excludes enemies")
	var behind := scene.spawn_ship(Ship.Team.PLAYER, Vector3.ZERO)
	behind.global_position = camera.global_position + camera.global_basis.z * 3
	gesture(Vector2(90, 80), corner)
	check(camera.is_position_behind(behind.global_position) and not selected.has(behind), "exclude behind camera")
	behind.queue_free()
	await process_frame
	scene.rig.navigate(Vector2(1, -1), 1, 0.24)
	mouse(Vector2(500, 300), MOUSE_BUTTON_WHEEL_UP, true)
	p = camera.unproject_position(a.global_position)
	q = camera.unproject_position(b.global_position)
	click(q)
	check(selected == [b], "click after pan, yaw and zoom")
	gesture(p.min(q) - Vector2(8, 8), p.max(q) + Vector2(8, 8))
	check(selected.size() == 2 and selected.has(a) and selected.has(b), "box after camera changes")
	var goal := Vector3(6, 0, 0)
	var other_start := units[2].global_position
	move_to(goal)
	await physics_frame
	check(a.moving and b.moving and (a.destination + b.destination).distance_to(2 * goal) < 0.001,
		"order center after camera changes")
	check(a.destination.x < b.destination.x and is_equal_approx(a.destination.distance_to(b.destination), scene.spacing),
		"keep left-right order and spacing")
	check(not units[2].moving and units[2].global_position == other_start and not enemy.moving, "only selected move")
	var rig_start := scene.rig.position
	key(KEY_S)
	var stopped := a.global_position
	await process_frame
	await process_frame
	await physics_frame
	key(KEY_S, false)
	check(not a.moving and not b.moving and a.global_position == stopped and scene.rig.position == rig_start,
		"S stops all without panning")
	key(KEY_DOWN)
	await process_frame
	await process_frame
	key(KEY_DOWN, false)
	check(scene.rig.position != rig_start, "arrow pan")
	move_to(goal)
	await physics_frame
	selected.reverse()
	# 原来的 Z=2 与两艘静止船冲突。先检查保留受阻目标，再改令到空旷阵位。
	goal = Vector3(-4, 0, 2)
	move_to(goal)
	var reserved := b.destination
	for i in 150:
		await physics_frame
	check(b.moving and b.destination == reserved and b.global_position != reserved
		and b.motion.phase == Ship.Steering.Phase.BLOCKED, "occupied goal waits without losing order")
	goal = Vector3(-4, 0, -9)
	move_to(goal)
	check(a.destination.x < b.destination.x and (a.destination + b.destination).distance_to(2 * goal) < 0.001,
		"retarget reversed selection")
	for i in 150:
		await physics_frame
	check(not a.moving and not b.moving and a.global_position == a.destination and b.global_position == b.destination
		and a.global_position != b.global_position and a.global_position.y == 0, "distinct arrival on XZ")
	move_to(Vector3.ZERO)
	a.queue_free()
	await process_frame
	check(selected == [b] and units.size() == 24 and scene.overlay.centers.size() == 1, "remove selected moving ship")
	Formation.issue([enemy], Ship.Team.ENEMY, Ship.Order.MOVE, Vector3.ZERO)
	check(enemy.moving, "same order interface for AI")
	for count in [1, 5, 10, 20, 100]:
		var slots := Formation.slots(count, goal, scene.spacing)
		var sum := Vector3.ZERO
		var unique := {}
		for slot in slots:
			sum += slot
			unique[slot] = true
		check(unique.size() == count and (sum / count).distance_to(goal) < 0.001, "unique centered slots %d" % count)
	scene.queue_free()
	await process_frame
	for count in [1, 10, 20, 100]:
		await verify_arrival(count)
	print("Failures: ", failures)
	quit(1 if failures else 0)


func verify_arrival(count: int) -> void:
	var fleet: Fleet = load("res://sandboxes/fleet/fleet.tscn").instantiate()
	fleet.player_count = count
	fleet.enemy_count = 0
	root.add_child(fleet)
	fleet.selection.selected.assign(fleet.units)
	fleet.command_move(fleet.rig.camera.unproject_position(Vector3(2, 0, 5)))
	await physics_frame
	var level := true
	# 2/v + 加速损失 v/(2a) + 减速区额外时间 R/v，另留两步离散取整。
	var stats := fleet.units[0].stats
	var deadline := (2.0 + stats.slowdown_radius) / stats.speed + stats.speed / (2 * stats.acceleration)
	for i in ceili(deadline * Engine.physics_ticks_per_second) + 2:
		await physics_frame
		for ship in fleet.units:
			level = level and ship.global_position.y == 0
	var arrived := {}
	for ship in fleet.units:
		if not ship.moving and ship.global_position == ship.destination:
			arrived[ship.global_position] = true
	check(level and arrived.size() == count, "fleet arrives on distinct XZ points %d" % count)
	fleet.queue_free()
	await process_frame
