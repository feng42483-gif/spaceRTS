extends Node2D

const Ship = preload("res://archive/single_2d/ship.gd")

@onready var ship: Ship = $Ship
@onready var readout: Label = $HUD/Readout


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		# 将本次点击的视口坐标转换为全局坐标。
		ship.move_to(get_canvas_transform().affine_inverse() * event.position)
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_S:
		ship.stop()


func _process(_delta: float) -> void:
	var state := "MOVING" if ship.is_moving else "IDLE"
	var target := str(ship.target_position.round()) if ship.is_moving else "--"
	readout.text = "SHIP   %s\nTARGET %s\nSTATE  %s\n\nRMB  Move    S  Stop" % [
		ship.global_position.round(), target, state
	]
	queue_redraw()


func _draw() -> void:
	if not ship.is_moving:
		return
	# 绘图使用本节点的局部坐标。
	var marker := to_local(ship.target_position)
	var amber := Color("#ffc669")
	draw_circle(marker, 10.0, amber, false, 2.0, true)
	draw_circle(marker, 2.0, amber)
