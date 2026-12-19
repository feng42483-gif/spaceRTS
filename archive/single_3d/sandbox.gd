extends Node3D
const Rig = preload("res://game/world/camera_rig.gd")
const Ship = preload("res://game/ships/ship_3d.gd")

@onready var rig: Rig = $CameraRig
@onready var ship: Ship = $Ship
@onready var marker: MeshInstance3D = $Target
@onready var status: Label = $HUD/Panel/Status


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		var hit = rig.project_to_plane(event.position, ship.flight_height)
		if hit != null:
			ship.move_to(hit)
	elif event is InputEventKey and event.pressed and event.keycode == KEY_SPACE:
		ship.stop()


func _process(_delta: float) -> void:
	marker.visible = ship.moving
	marker.global_position = ship.destination
	var p := ship.global_position
	status.text = "ORBIT   /   01      •      %s\nX %6.1f     Y %5.1f     Z %6.1f      |      View %.1f" % [
		"TRANSIT" if ship.moving else "IDLE", p.x, p.y, p.z, rig.camera.size
	]
