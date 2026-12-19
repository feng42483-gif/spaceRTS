extends "res://sandboxes/combat/fleet_combat.gd"

const Team = Ship.Team
const Mode = CombatShip.Mode
const CASES := [
	"Straight run", "Short arrival", "Head-on pass", "Crossing lanes",
	"Stationary obstacle", "Convergence", "20 ships", "100 ships",
	"20 vs 20", "Focus fire", "Stop during pass", "Redirect during pass",
	"Remove obstacle", "Hold position", "Coincident spawn", "Dense launch"
]

@export_range(1, 16) var scenario := 3
var triggered := false


func _ready() -> void:
	super()
	$HUD/Controls.text = ("[  ]   Previous / Next       R   Replay       Space   Pause       D   Details       G   Grid       LMB   Select       RMB   Move       S   Stop\n" +
		"P   Passive       A   Aggressive       H   Hold          Arrows / MMB   Pan       Q E   Rotate       Wheel   Zoom       T / F   Markers")


func play_case(number: int) -> void:
	scenario = wrapi(number - 1, 0, CASES.size()) + 1
	restart()


func _spawn_fleets() -> void:
	serial = 0
	triggered = false
	player_mode = Mode.PASSIVE
	enemy_mode = Mode.PASSIVE
	rig.position = Vector3.ZERO
	rig.rotation.y = 0
	rig.max_size = 150
	rig.camera.size = 35
	match scenario:
		1:
			_run(Vector3(-15, 0, 0), Vector3(15, 0, 0))
		2:
			rig.camera.size = 14
			_run(Vector3.ZERO, Vector3(0.12, 0, 0))
		3, 11, 12:
			_run(Vector3(-12, 0, 0), Vector3(12, 0, 0))
			_run(Vector3(12, 0, 0), Vector3(-12, 0, 0), Team.ENEMY)
		4:
			rig.camera.size = 45
			for i in [-1, 1]:
				_run(Vector3(-14, 0, i * 4), Vector3(14, 0, i * 4))
				_run(Vector3(i * 4, 0, -14), Vector3(i * 4, 0, 14), Team.ENEMY)
		5, 13, 14:
			_run(Vector3(-13, 0, 0), Vector3(13, 0, 0))
			var blocker := spawn_ship(Team.PLAYER if scenario == 14 else Team.NEUTRAL, Vector3.ZERO) as CombatShip
			if scenario == 14:
				blocker.set_mode(Mode.HOLD_POSITION)
			else:
				blocker.stop()
		6:
			rig.camera.size = 49
			for i in 8:
				var radial := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 8)
				_run(radial * 18, radial * 6)
		7, 8, 16:
			var count := 20 if scenario == 7 else (100 if scenario == 8 else 50)
			rig.camera.size = 90 if count == 100 else 64
			for p in Formation.slots(count, Vector3(-16, 0, 0), 3.1 if scenario == 16 else spacing):
				spawn_ship(Team.PLAYER, p)
			Formation.issue(units, Team.PLAYER, Ship.Order.MOVE, Vector3(16, 0, 0), spacing)
		9:
			player_count = 20
			enemy_count = 20
			player_mode = Mode.AGGRESSIVE
			enemy_mode = Mode.AGGRESSIVE
			super()
		10:
			rig.camera.size = 50
			rig.position.z = 12
			player_mode = Mode.AGGRESSIVE
			for i in 5:
				spawn_ship(Team.PLAYER, Vector3((i - 2) * 4.5, 0, 25))
			var target := spawn_ship(Team.ENEMY, Vector3.ZERO) as CombatShip
			target.stats = target.stats.duplicate()
			target.stats.max_hp = 1200
			target.hp = target.stats.max_hp
		15:
			spawn_ship(Team.PLAYER, Vector3.ZERO)
			spawn_ship(Team.PLAYER, Vector3.ZERO)
	selection.selected.append(units[0])
	var hud := overlay as CombatOverlay
	hud.reset_battle(0, 0)
	hud.case_name = "%02d / %02d     %s" % [scenario, CASES.size(), CASES[scenario - 1]]


func _run(from: Vector3, to: Vector3, team := Team.PLAYER) -> void:
	spawn_ship(team, from).execute(Ship.Order.MOVE, to)


func _physics_process(_delta: float) -> void:
	if (overlay as CombatOverlay).paused or triggered or units.size() < 2:
		return
	if units[0].motion.phase != Ship.Steering.Phase.AVOID:
		return
	match scenario:
		11:
			units[0].execute(Ship.Order.STOP)
		12:
			units[0].execute(Ship.Order.MOVE, Vector3(-9, 0, 10))
		13:
			(units[1] as CombatShip).take_damage(9999)
		_:
			return
	triggered = true


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_BRACKETLEFT, KEY_BRACKETRIGHT:
				play_case(scenario + (1 if event.keycode == KEY_BRACKETRIGHT else -1))
				return
			KEY_1, KEY_2, KEY_3, KEY_4:
				return
	super(event)
