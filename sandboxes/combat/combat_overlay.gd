extends "res://sandboxes/fleet/overlay.gd"

const RED := Color("ff756b")
const SENSOR := Color("53d9ff")
const INK := Color("071727")
const FLASH_TIME := 0.14

@onready var telemetry: Label = $"../Telemetry/Info"
@onready var banner: Label = $"../Banner"
var paused := false
var debug := true
var show_grid := false
var case_name := ""
var case_group := "STEERING"
var aiming := false
var dummy: CombatTarget
const DESIRED := Color("86f0ae")
const ACTUAL := Color("64cfff")
const SEPARATE := Color("ff897a")
const EVADE := Color("cf9eff")
var _shots: Array[Dictionary] = []
var _setup: String
var _refresh := 0.0
var _display_id := 0


func reset_battle(players: int, enemies: int) -> void:
	_setup = "%d v %d" % [players, enemies]
	_shots.clear()


func show_shot(origin: Vector3, hit: Vector3, side: Ship.Team) -> void:
	_shots.append({"from": origin, "to": hit, "side": side, "life": FLASH_TIME})


func _process(delta: float) -> void:
	super(delta)
	if not paused:
		for i in range(_shots.size() - 1, -1, -1):
			_shots[i].life -= delta
			if _shots[i].life <= 0:
				_shots.remove_at(i)
	var blue := 0
	var red := 0
	for ship in units:
		if ship.team == Ship.Team.PLAYER:
			blue += 1
		elif ship.team == Ship.Team.ENEMY:
			red += 1
	readout.text = "FLEET COMBAT    /    %s       BLUE  %02d     RED  %02d       %d FPS" % [
		_setup, blue, red, Engine.get_frames_per_second()]
	banner.text = "PAUSED" if paused else ""
	if not case_name.is_empty():
		readout.text = "%s      %s       /       %d ships       %d FPS" % [
			case_group, case_name, units.size(), Engine.get_frames_per_second()]
	elif blue == 0 or red == 0:
		banner.text = ("BLUE" if blue > 0 else "RED") + " WINS    /    R  Restart"
	if aiming:
		banner.text = "ATTACK MOVE   /   Click destination"
	telemetry.get_parent().visible = debug
	if not debug:
		return
	if selected.is_empty():
		_display_id = 0
		telemetry.text = "NO SELECTION\nClick or drag over blue ships"
		return
	var unit := selected[0] as CombatShip
	_refresh -= delta
	if _refresh > 0 and _display_id == unit.get_instance_id() and not paused:
		return
	_display_id = unit.get_instance_id()
	_refresh = 0.08
	var enemy := unit.target
	var command: String = Ship.Order.keys()[unit.order]
	var lock := "FREE"
	if enemy:
		lock = "PLAYER" if unit.order == Ship.Order.ATTACK else "AUTO"
	var slot := _xz(unit.goal) if unit.move_marker() != null else "—"
	telemetry.text = ("%s     /     %d selected\n%s     %d / %d HP\nOrder     %s\nMode     %s\n" +
		"Target    %s   /   %s\nGoal       %s\nOrder change    %s\nScan      %.1f     Gun   %.1f\nLast       %s") % [
		unit.name, selected.size(), CombatShip.State.keys()[unit.state], unit.hp, unit.stats.max_hp,
		command, CombatShip.Mode.keys()[unit.mode], enemy.name if enemy else "—", lock, slot, unit.order_reason,
		unit.stats.sensor_range, unit.stats.weapon_range, unit.reason]
	var m := unit.motion
	var goal := _xz(unit.destination) if unit.moving else "—"
	telemetry.text += ("\n\nMOTION    %s\nWaypoint    %s\nSpeed     %.2f  /  %.1f\n" +
		"Desired    %s\nActual      %s\nSeparate  %s\nAvoid       %s\n" +
		"Near   %d     Brake   %s     Clash   %s\nHull   %.2f   Safe   %.2f   Avoid   %.1f") % [
		Ship.Steering.Phase.keys()[m.phase], goal, m.velocity.length(), unit.speed,
		_xz(m.desired), _xz(m.actual), _xz(m.separation), _xz(m.avoidance),
		m.neighbors, "Y" if m.slowing else "N", "Y" if m.conflict else "N",
		unit.stats.collision_radius, unit.stats.separation_radius, unit.stats.avoidance_radius]


func _xz(v: Vector3) -> String:
	return "%+.2f, %+.2f" % [v.x, v.z]


func _arrow(origin: Vector3, value: Vector3, color: Color, length_scale: float) -> void:
	if value.length_squared() < 0.001:
		return
	var a := camera.unproject_position(origin)
	var b := camera.unproject_position(origin + value * length_scale)
	var dir := a.direction_to(b)
	draw_line(a, b, color, 2.0, true)
	for side in [-1, 1]:
		draw_line(b, b - dir.rotated(0.55 * side) * 7, color, 2.0, true)


func _draw_grid() -> void:
	var step := Ship.Grid.CELL_SIZE
	var center := camera.global_position - camera.global_basis.z * camera.global_position.y / camera.global_basis.z.y
	var radius := ceili(camera.size * 2.0 / step) + 1
	var origin := center.snapped(Vector3.ONE * step)
	for axis in [Vector3.RIGHT, Vector3.BACK]:
		for i in range(-radius, radius + 1):
			var p: Vector3 = origin + i * step * axis
			var extent: Vector3 = axis.cross(Vector3.UP) * radius * step
			draw_line(camera.unproject_position(p - extent), camera.unproject_position(p + extent),
				Color(SENSOR, 0.38), 1.5, true)


func _draw() -> void:
	var scale_factor := pixels_per_unit()
	if debug and show_grid:
		_draw_grid()
	if debug and not selected.is_empty():
		var unit := selected[0] as CombatShip
		var center := camera.unproject_position(unit.global_position)
		draw_set_transform(center, 0, Vector2(1, absf(camera.global_basis.z.y)))
		draw_arc(Vector2.ZERO, unit.stats.sensor_range * scale_factor, 0, TAU, 128, Color(SENSOR, 0.6), 1.5, true)
		draw_arc(Vector2.ZERO, unit.stats.weapon_range * scale_factor, 0, TAU, 96, Color(GOLD, 0.8), 1.5, true)
		draw_arc(Vector2.ZERO, unit.stats.collision_radius * scale_factor, 0, TAU, 48, SEPARATE, 1.5, true)
		draw_arc(Vector2.ZERO, unit.stats.separation_radius * scale_factor, 0, TAU, 48, DESIRED, 1.0, true)
		draw_arc(Vector2.ZERO, unit.stats.avoidance_radius * scale_factor, 0, TAU, 96, Color(EVADE, 0.6), 1.0, true)
		if unit.moving:
			draw_set_transform(camera.unproject_position(unit.destination), 0, Vector2(1, absf(camera.global_basis.z.y)))
			draw_arc(Vector2.ZERO, unit.stats.slowdown_radius * scale_factor, 0, TAU, 48, GOLD, 1.5, true)
		draw_set_transform(Vector2.ZERO)
		_arrow(unit.global_position, unit.motion.desired, DESIRED, 0.88)
		_arrow(unit.global_position, unit.motion.actual, ACTUAL, 0.68)
		_arrow(unit.global_position, unit.motion.separation, SEPARATE, 0.75)
		_arrow(unit.global_position, unit.motion.avoidance, EVADE, 0.75)
	super()
	if targets.button_pressed:
		_draw_orders()
	if is_instance_valid(dummy) and dummy.is_alive():
		_health(dummy, RED, scale_factor)
	for shot in _shots:
		var start := camera.unproject_position(shot.from)
		var end := camera.unproject_position(shot.to)
		var color := CYAN if shot.side == Ship.Team.PLAYER else RED
		var opacity: float = shot.life / FLASH_TIME
		draw_line(start, end, Color(color, opacity * 0.38), 6, true)
		draw_line(start, end, Color(color, opacity), 2, true)
		draw_circle(end, 6.0 * opacity, Color.WHITE)
	for ship: CombatShip in units:
		if camera.is_position_in_frustum(ship.global_position):
			var color := CYAN if ship.team == Ship.Team.PLAYER else RED
			if ship.team == Ship.Team.NEUTRAL:
				color = Color.SILVER
			_health(ship, color, scale_factor)


func _health(unit: CombatTarget, color: Color, scale_factor: float) -> void:
	var width := clampf(scale_factor * 2.8, 13, 48)
	var p := camera.unproject_position(unit.global_position) - Vector2(width / 2, scale_factor * 2.05 + 6)
	draw_rect(Rect2(p - Vector2.ONE, Vector2(width + 2, 5)), INK)
	draw_rect(Rect2(p, Vector2(width * unit.hp / unit.stats.max_hp, 3)), color)


func _draw_orders() -> void:
	var marked := {}
	var compact := pixels_per_unit() < 9
	for ship: CombatShip in selected:
		if ship.order == Ship.Order.ATTACK_MOVE:
			if not compact or ship == selected[0]:
				var direction := ship.goal - ship.global_position
				_arrow(ship.global_position, direction.limit_length(5.0), DESIRED, 1.0)
			if camera.is_position_in_frustum(ship.goal):
				draw_circle(camera.unproject_position(ship.goal), 4 if compact else 9, DESIRED, false, 1.5, true)
		elif ship.order == Ship.Order.ATTACK:
			var focus := ship.target
			if focus and not marked.has(focus) and camera.is_position_in_frustum(focus.global_position):
				marked[focus] = true
				var p := camera.unproject_position(focus.global_position)
				var radius := maxf(14, pixels_per_unit() * 2.6)
				for i in 4:
					draw_arc(p, radius, i * PI / 2 + 0.25, (i + 1) * PI / 2 - 0.25, 16, RED, 3, true)
