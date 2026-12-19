extends Node3D

const Grid = preload("res://game/movement/spatial_grid.gd")
const Ship = preload("res://game/ships/ship_3d.gd")
const Rig = preload("res://game/world/camera_rig.gd")
const Selection = preload("res://game/fleet/selection.gd")
const Formation = preload("res://game/fleet/formation.gd")
const Overlay = preload("res://sandboxes/fleet/overlay.gd")

@export var ship_scene: PackedScene = preload("res://game/ships/ship_3d.tscn")
@export_range(1, 500) var player_count := 20
@export_range(0, 500) var enemy_count := 5
@export_range(1.0, 20.0, 0.1) var spacing := 5.6
@export_range(2.0, 24.0, 1.0, "suffix:px") var drag_threshold := 6.0
@export_range(0.5, 4.0, 0.1) var pick_radius := 2.1
@export var enemy_material: Material

@onready var rig: Rig = $CameraRig
@onready var ships: Node3D = $Ships
@onready var overlay: Overlay = $HUD/Overlay

var grid := Grid.new()
var units: Array[Ship] = []
var selection := Selection.new()
var selecting := false
var pending_release := false
var dragging := false
var press_pixel: Vector2
var additive := false


func _ready() -> void:
	ships.child_exiting_tree.connect(_on_ship_exit)
	overlay.camera = rig.camera
	overlay.units = units
	overlay.selected = selection.selected
	_spawn_fleets()


func _spawn_fleets() -> void:
	for slot in Formation.slots(player_count, Vector3(0, 0, 5), spacing):
		spawn_ship(Ship.Team.PLAYER, slot)
	if enemy_count > 0:
		var enemies := Formation.slots(enemy_count, Vector3.ZERO, spacing)
		var offset := units[0].global_position.z - enemies[-1].z - spacing * 1.9
		for slot in enemies:
			spawn_ship(Ship.Team.ENEMY, slot + Vector3(0, 0, offset))


func spawn_ship(team: Ship.Team, point: Vector3) -> Ship:
	var ship: Ship = ship_scene.instantiate()
	ship.team = team
	ship.position = ships.to_local(point)
	if team == Ship.Team.ENEMY:
		ship.rotation.y = PI
		ship.get_node("Model/Hull").material_override = enemy_material
	ships.add_child(ship)
	ship.join_grid(grid)
	units.append(ship)
	return ship


func _on_ship_exit(ship: Node) -> void:
	# 静态靶标只登记到空间网格，不属于可选舰队。
	if not ship is Ship:
		return
	selection.selected.erase(ship)
	units.erase(ship)
	overlay.centers.erase(ship)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		cancel_selection()


func cancel_selection() -> void:
	selecting = false
	pending_release = false
	dragging = false
	if is_instance_valid(overlay):
		overlay.box = Rect2()


func _input(event: InputEvent) -> void:
	# UI 可能消费松键事件。立即收起选框，只有本次松键到达 _unhandled_input 才提交。
	pending_release = false
	if not selecting or not event is InputEventMouseButton:
		return
	if event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		selecting = false
		pending_release = true
		overlay.box = Rect2()
	elif event.button_index == MOUSE_BUTTON_MIDDLE and event.pressed:
		cancel_selection()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_S:
				Formation.issue(selection.selected, Ship.Team.PLAYER, Ship.Order.STOP)
			KEY_T:
				overlay.targets.button_pressed = not overlay.targets.button_pressed
			KEY_F:
				overlay.slots.button_pressed = not overlay.slots.button_pressed
	elif event is InputEventMouseMotion and selecting:
		update_box(event.position)
	elif event is InputEventMouseButton and not rig.dragging:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				press_pixel = event.position
				additive = event.shift_pressed
				selecting = true
				dragging = false
			elif pending_release:
				finish_selection(event.position)
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed and not selecting:
			command_move(event.position)


func finish_selection(pixel: Vector2) -> void:
	if get_viewport().gui_get_hovered_control() == null:
		update_box(pixel)
		if dragging:
			selection.box(units, rig.camera, overlay.box, additive)
		else:
			var radius := maxf(7.0, pick_radius * overlay.pixels_per_unit())
			selection.pick(units, rig.camera, press_pixel, additive, radius)
	cancel_selection()


func update_box(pixel: Vector2) -> void:
	if press_pixel.distance_to(pixel) >= drag_threshold:
		dragging = true
	if dragging:
		overlay.box = Rect2(press_pixel, pixel - press_pixel).abs()


func command_move(pixel: Vector2) -> void:
	_command_position(pixel, Ship.Order.MOVE)


func _command_position(pixel: Vector2, command: Ship.Order) -> void:
	var selected := selection.selected
	if selected.is_empty():
		return
	var center = rig.project_to_plane(pixel, selected[0].flight_height)
	if center == null:
		return
	_issue_position(command, center)


func _issue_position(command: Ship.Order, center: Vector3) -> void:
	Formation.issue(selection.selected, Ship.Team.PLAYER, command, center, spacing)
	for ship in selection.selected:
		overlay.centers[ship] = center
