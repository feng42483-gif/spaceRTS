extends Node3D

@export_range(15.0, 85.0) var tilt := 42.0
@export_range(1.0, 100.0) var pan_speed := 18.0
@export_range(1.0, 180.0) var yaw_speed := 75.0
@export_range(2.0, 100.0) var min_size := 10.0
@export_range(2.0, 150.0) var max_size := 60.0
@export_range(0.01, 0.5) var zoom_step := 0.12
@export var arrow_pan := false

@onready var camera: Camera3D = $Camera3D
var dragging := false


func _ready() -> void:
	camera.rotation.x = -deg_to_rad(tilt)
	camera.position = camera.basis.z * 90.0
	zoom(0.0)


func _process(delta: float) -> void:
	if get_viewport().gui_get_focus_owner() != null:
		return
	var axes := Vector2(
		int(Input.is_physical_key_pressed(KEY_RIGHT if arrow_pan else KEY_D))
			- int(Input.is_physical_key_pressed(KEY_LEFT if arrow_pan else KEY_A)),
		int(Input.is_physical_key_pressed(KEY_DOWN if arrow_pan else KEY_S))
			- int(Input.is_physical_key_pressed(KEY_UP if arrow_pan else KEY_W))
	)
	var yaw := int(Input.is_physical_key_pressed(KEY_Q)) - int(Input.is_physical_key_pressed(KEY_E))
	navigate(axes, yaw, delta)


func navigate(axes: Vector2, yaw: float, delta: float) -> void:
	rotate_y(deg_to_rad(yaw_speed) * yaw * delta)
	position += basis * Vector3(axes.x, 0, axes.y).limit_length() * pan_speed * delta


func zoom(steps: float) -> void:
	camera.size = clampf(camera.size * pow(1.0 + zoom_step, steps), min_size, maxf(min_size, max_size))


func project_to_plane(pixel: Vector2, height: float) -> Variant:
	return Plane(Vector3.UP, height).intersects_ray(
		camera.project_ray_origin(pixel), camera.project_ray_normal(pixel)
	)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		dragging = false


func _input(event: InputEvent) -> void:
	# 即使在 UI 上松开中键，也要结束平移。
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_MIDDLE and not event.pressed:
		dragging = false


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_MIDDLE:
			dragging = true
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom(-1.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom(1.0)
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
		if not dragging:
			return
		var previous = project_to_plane(event.position - event.relative, 0.0)
		var current = project_to_plane(event.position, 0.0)
		if previous != null and current != null:
			global_position += previous - current
