extends "res://fleet/fleet.gd"

const Grid = preload("res://combat/spatial_grid.gd")
const CombatOverlay = preload("res://combat/combat_overlay.gd")
const PRESETS := [1, 5, 20, 50]

@export var player_mode := CombatShip.Mode.AGGRESSIVE
@export var enemy_mode := CombatShip.Mode.AGGRESSIVE
@export_range(5.0, 80.0) var front_gap := 16.0
var grid := Grid.new()
var serial := 0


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
	cancel_selection()
	if count > 0:
		player_count = count
		enemy_count = count
	for ship in units.duplicate():
		ships.remove_child(ship)
		ship.queue_free()
	_spawn_fleets()


func _unhandled_input(event: InputEvent) -> void:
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
		KEY_P, KEY_A, KEY_H:
			var modes := {KEY_P: CombatShip.Mode.PASSIVE, KEY_A: CombatShip.Mode.AGGRESSIVE,
				KEY_H: CombatShip.Mode.HOLD_POSITION}
			for ship: CombatShip in selection.selected:
				ship.set_mode(modes[event.keycode])
