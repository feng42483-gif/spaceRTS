extends Control

const Ship = preload("res://game/ships/ship_3d.gd")
const CYAN := Color("54f4ff")
const GOLD := Color("ffc368")

@onready var readout: Label = $"../Panel/Readout"
@onready var targets: Button = $"../Tools/Targets"
@onready var slots: Button = $"../Tools/Slots"

var camera: Camera3D
var units: Array[Ship]
var selected: Array[Ship]
var centers: Dictionary[Ship, Vector3] = {}
var box: Rect2


func pixels_per_unit() -> float:
	return get_viewport_rect().size.y / camera.size


func _process(_delta: float) -> void:
	readout.text = "SELECTED   %02d      /      UNITS   %02d      /      %d FPS" % [
		selected.size(), units.size(), Engine.get_frames_per_second()]
	for ship in centers.keys():
		if ship.move_marker() == null:
			centers.erase(ship)
	queue_redraw()


func _draw() -> void:
	var radius := pixels_per_unit() * 2.6
	for ship in selected:
		if camera.is_position_in_frustum(ship.global_position):
			var p := camera.unproject_position(ship.global_position)
			draw_set_transform(p, 0, Vector2(1, absf(camera.global_basis.z.y)))
			draw_arc(Vector2.ZERO, radius, 0, TAU, 48, CYAN, 2.0, true)
	draw_set_transform(Vector2.ZERO)
	if targets.button_pressed:
		var drawn := {}
		for center in centers.values():
			if not drawn.has(center) and camera.is_position_in_frustum(center):
				var p := camera.unproject_position(center)
				draw_circle(p, 11, GOLD, false, 2.0, true)
				draw_circle(p, 2.5, GOLD)
				drawn[center] = true
	if slots.button_pressed:
		for ship in units:
			var marker = ship.move_marker()
			if marker != null and camera.is_position_in_frustum(marker):
				var p := camera.unproject_position(marker)
				draw_line(p - Vector2(6, 0), p + Vector2(6, 0), CYAN, 2.0)
				draw_line(p - Vector2(0, 6), p + Vector2(0, 6), CYAN, 2.0)
	if box.has_area():
		draw_rect(box, Color(CYAN, 0.1))
		draw_rect(box, CYAN, false, 1.5)
