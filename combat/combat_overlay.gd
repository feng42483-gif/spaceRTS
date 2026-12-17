extends "res://fleet/overlay.gd"

const RED := Color("ff756b")
const SENSOR := Color("53d9ff")
const INK := Color("071727")
const FLASH_TIME := 0.14

@onready var telemetry: Label = $"../Telemetry/Info"
@onready var banner: Label = $"../Banner"
var paused := false
var debug := true
var _shots: Array[Dictionary] = []
var _setup: String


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
	if blue == 0 or red == 0:
		banner.text = ("BLUE" if blue > 0 else "RED") + " WINS    /    R  Restart"
	telemetry.get_parent().visible = debug
	if selected.is_empty():
		telemetry.text = "NO SELECTION\nClick or drag over blue ships"
		return
	var unit := selected[0] as CombatShip
	var enemy := unit.target
	var command: String = Ship.Order.keys()[unit.order]
	if unit.order == Ship.Order.MOVE:
		command += "  %.1f, %.1f" % [unit.goal.x, unit.goal.z]
	telemetry.text = ("%s     /     %d selected\n%s     %d / %d HP\nOrder     %s\nMode     %s\n" +
		"Target    %s\nScan      %.1f     Gun   %.1f\nLast       %s") % [
		unit.name, selected.size(), CombatShip.State.keys()[unit.state], unit.hp, unit.stats.max_hp,
		command, CombatShip.Mode.keys()[unit.mode], enemy.name if enemy else "—",
		unit.stats.sensor_range, unit.stats.weapon_range, unit.reason]


func _draw() -> void:
	var scale_factor := pixels_per_unit()
	if debug and not selected.is_empty():
		var unit := selected[0] as CombatShip
		var center := camera.unproject_position(unit.global_position)
		draw_set_transform(center, 0, Vector2(1, absf(camera.global_basis.z.y)))
		draw_arc(Vector2.ZERO, unit.stats.sensor_range * scale_factor, 0, TAU, 128, Color(SENSOR, 0.6), 1.5, true)
		draw_arc(Vector2.ZERO, unit.stats.weapon_range * scale_factor, 0, TAU, 96, Color(GOLD, 0.8), 1.5, true)
		draw_set_transform(Vector2.ZERO)
	super()
	for shot in _shots:
		var start := camera.unproject_position(shot.from)
		var end := camera.unproject_position(shot.to)
		var color := CYAN if shot.side == Ship.Team.PLAYER else RED
		var opacity: float = shot.life / FLASH_TIME
		draw_line(start, end, Color(color, opacity * 0.38), 6, true)
		draw_line(start, end, Color(color, opacity), 2, true)
		draw_circle(end, 6.0 * opacity, Color.WHITE)
	var width := clampf(scale_factor * 2.8, 13, 48)
	for ship: CombatShip in units:
		if camera.is_position_in_frustum(ship.global_position):
			var p := camera.unproject_position(ship.global_position)
			p -= Vector2(width / 2, scale_factor * 2.05 + 6)
			var color := CYAN if ship.team == Ship.Team.PLAYER else RED
			if ship.team == Ship.Team.NEUTRAL:
				color = Color.SILVER
			draw_rect(Rect2(p - Vector2.ONE, Vector2(width + 2, 5)), INK)
			draw_rect(Rect2(p, Vector2(width * ship.hp / ship.stats.max_hp, 3)), color)
