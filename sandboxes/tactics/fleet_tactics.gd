extends "res://sandboxes/combat/fleet_combat.gd"

const Team = Ship.Team
const Mode = CombatShip.Mode
const Order = Ship.Order
const CASES := [
	"Right-click the red ship", "Focus fire", "Fleet attack move", "Eliminate target",
	"Resume route", "Withdraw after shot", "Stop after shot", "Ignore closer enemy",
	"20 vs 20", "50 vs 50", "Static target", "Rapid orders"
]

@export_range(1, 12) var scenario := 1
var _scripted := false
var _ticks := 0
var dummy: CombatTarget


func _ready() -> void:
	super()
	$HUD/Controls.text = ("[  ]   Case     R   Replay     Space   Pause     D   Details     G   Grid     LMB   Select     RMB   Move / Attack     X + LMB   Attack move     S   Stop\n" +
		"P / A / H   Passive / Aggressive / Hold      Esc   Cancel aim      Arrows / MMB   Pan      Q E   Rotate      Wheel   Zoom      T / F   Markers")


func play_case(number: int) -> void:
	scenario = wrapi(number - 1, 0, CASES.size()) + 1
	restart()


func restart(count := 0) -> void:
	if is_instance_valid(dummy):
		dummy.free()
	super(count)


func _spawn_fleets() -> void:
	_ticks = 0
	_scripted = scenario in [6, 7, 12]
	serial = 0
	player_mode = Mode.PASSIVE
	enemy_mode = Mode.PASSIVE
	rig.position = Vector3.ZERO
	rig.rotation.y = 0
	rig.max_size = 150
	rig.camera.size = 44
	var hud := overlay as CombatOverlay
	if scenario in [9, 10]:
		player_count = 20 if scenario == 9 else 50
		enemy_count = player_count
		enemy_mode = Mode.AGGRESSIVE
		super()
		_select_players()
		_issue_position(Order.ATTACK_MOVE, Vector3(0, 0, -18))
	else:
		var count := 5 if scenario in [2, 3] else 1
		for i in count:
			spawn_ship(Team.PLAYER, Vector3((i - (count - 1) * 0.5) * spacing, 0, 12))
		_select_players()
		var enemy: CombatTarget
		if scenario == 11:
			dummy = _static_target()
			hud.dummy = dummy
			enemy = dummy
		else:
			enemy = spawn_ship(Team.ENEMY, Vector3(0, 0, -8))
		match scenario:
			1:
				pass
			3, 5:
				enemy.global_position = Vector3(5, 0, -4)
				grid.update(enemy)
				enemy.hp = 24
				_issue_position(Order.ATTACK_MOVE, Vector3(0, 0, -18))
			_:
				if scenario == 4:
					enemy.hp = 12
				if scenario == 8:
					spawn_ship(Team.ENEMY, Vector3(-6, 0, 8))
					(units[0] as CombatShip).set_mode(Mode.AGGRESSIVE)
				_focus(enemy)
	hud.reset_battle(0, 0)
	hud.case_group = "TACTICS"
	hud.case_name = "%02d / %02d     %s" % [scenario, CASES.size(), CASES[scenario - 1]]


func _select_players() -> void:
	for unit in units:
		if unit.team == Team.PLAYER:
			selection.selected.append(unit)


func _focus(enemy: CombatTarget) -> void:
	Formation.issue(selection.selected, Team.PLAYER, Order.ATTACK, Vector3.ZERO, spacing, enemy)


func _static_target() -> CombatTarget:
	var dummy := CombatTarget.new()
	dummy.name = "Beacon"
	dummy.team = Team.ENEMY
	dummy.position = Vector3(0, 0, -8)
	var model := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(2.4, 2.4, 2.4)
	model.mesh = box
	model.material_override = enemy_material
	dummy.add_child(model)
	ships.add_child(dummy)
	dummy.join_grid(grid)
	return dummy


func _physics_process(_delta: float) -> void:
	if not _scripted or (overlay as CombatOverlay).paused or units.size() < 2:
		return
	var leader := units[0] as CombatShip
	if scenario == 12:
		_ticks += 1
		if _ticks % 6 != 0:
			return
		match _ticks % 24:
			6: leader.stop()
			12: leader.execute(Order.ATTACK_MOVE, Vector3(12, 0, -12))
			18: leader.execute(Order.ATTACK, Vector3.ZERO, units[1])
			0: leader.move_to(Vector3(15, 0, 8))
		_scripted = _ticks < 96
	elif leader.cooldown_left > 0:
		_scripted = false
		if scenario == 6:
			leader.move_to(Vector3(15, 0, 10))
		else:
			leader.stop()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_BRACKETLEFT, KEY_BRACKETRIGHT:
				play_case(scenario + (1 if event.keycode == KEY_BRACKETRIGHT else -1))
				return
			KEY_1, KEY_2, KEY_3, KEY_4:
				return
			KEY_X, KEY_S, KEY_P, KEY_A, KEY_H:
				_scripted = false
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		_scripted = false
	super(event)
