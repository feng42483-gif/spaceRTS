extends "res://sandboxes/fleet/fleet.gd"

const CombatOverlay = preload("res://sandboxes/combat/combat_overlay.gd")
const PRESETS := [1, 5, 20, 50]

@export var player_mode := CombatShip.Mode.AGGRESSIVE
@export var enemy_mode := CombatShip.Mode.AGGRESSIVE
@export_range(5.0, 80.0) var front_gap := 16.0
var serial := 0
var aiming := false:
	set(value):
		aiming = value
		(overlay as CombatOverlay).aiming = value


func _spawn_fleets() -> void:
	serial = 0
	_spawn_side(Ship.Team.PLAYER, player_count, 1.0)
	_spawn_side(Ship.Team.ENEMY, enemy_count, -1.0)
	var rows := ceili(sqrt(maxi(player_count, enemy_count)))
	rig.position = Vector3.ZERO
	rig.rotation.y = 0.0
	rig.max_size = 140.0
	rig.camera.size = clampf((front_gap + 2 * (rows - 1) * spacing) * 1.22, 40, rig.max_size)
	(overlay as CombatOverlay).reset_battle(player_count, enemy_count)


func _spawn_side(side: Ship.Team, count: int, direction: float) -> void:
	var points := Formation.slots(count, Vector3.ZERO, spacing)
	if points.is_empty():
		return
	var front := points[0].z
	for point in points:
		point.z = direction * (front_gap * 0.5 + point.z - front)
		spawn_ship(side, point)


func spawn_ship(team: Ship.Team, point: Vector3) -> Ship:
	var ship := super(team, point) as CombatShip
	serial += 1
	ship.name = "%s-%03d" % [Ship.Team.keys()[team], serial]
	ship.mode = player_mode if team == Ship.Team.PLAYER else enemy_mode
	# 非整数相位增量，连续生成的舰船分散到不同物理步。
	ship.join_battle(grid, fmod(serial * 0.61803398875, 1.0))
	ship.fired.connect((overlay as CombatOverlay).show_shot)
	return ship


func restart(count := 0) -> void:
	aiming = false
	cancel_selection()
	if count > 0:
		player_count = count
		enemy_count = count
	for ship in units.duplicate():
		ships.remove_child(ship)
		ship.queue_free()
	_spawn_fleets()


func _pick_enemy(pixel: Vector2) -> CombatTarget:
	var best := maxf(7.0, pick_radius * overlay.pixels_per_unit())
	var picked: CombatTarget
	for other: CombatTarget in ships.get_children():
		if other.team != Ship.Team.ENEMY or not other.is_alive() \
				or not rig.camera.is_position_in_frustum(other.global_position):
			continue
		var distance := rig.camera.unproject_position(other.global_position).distance_to(pixel)
		if distance <= best:
			picked = other
			best = distance
	return picked


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_X:
				cancel_selection()
				aiming = not aiming and not selection.selected.is_empty()
				return
			KEY_ESCAPE, KEY_S, KEY_P, KEY_A, KEY_H:
				aiming = false
	if event is InputEventMouseButton and event.pressed and not rig.dragging and not selecting:
		if aiming and event.button_index == MOUSE_BUTTON_LEFT:
			aiming = false
			_command_position(event.position, Ship.Order.ATTACK_MOVE)
			return
		if event.button_index == MOUSE_BUTTON_RIGHT:
			aiming = false
			var enemy := _pick_enemy(event.position)
			if enemy:
				Formation.issue(selection.selected, Ship.Team.PLAYER, Ship.Order.ATTACK,
					Vector3.ZERO, spacing, enemy)
				return
	super(event)
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var hud := overlay as CombatOverlay
	match event.keycode:
		KEY_1, KEY_2, KEY_3, KEY_4:
			restart(PRESETS[event.keycode - KEY_1])
		KEY_R:
			restart()
		KEY_SPACE:
			hud.paused = not hud.paused
			ships.process_mode = Node.PROCESS_MODE_DISABLED if hud.paused else Node.PROCESS_MODE_INHERIT
		KEY_D:
			hud.debug = not hud.debug
		KEY_G:
			hud.show_grid = not hud.show_grid
		KEY_P, KEY_A, KEY_H:
			var modes := {KEY_P: CombatShip.Mode.PASSIVE, KEY_A: CombatShip.Mode.AGGRESSIVE,
				KEY_H: CombatShip.Mode.HOLD_POSITION}
			for ship: CombatShip in selection.selected:
				ship.set_mode(modes[event.keycode])
