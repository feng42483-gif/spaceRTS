extends Node3D

enum Team { PLAYER, ENEMY, NEUTRAL }
enum Order { MOVE, STOP, NONE }

@export var team := Team.PLAYER
@export var flight_height := 0.0
@export_range(0.1, 80.0) var speed := 8.0
@export_range(1.0, 720.0) var turn_degrees := 220.0

var destination: Vector3
var moving := false
var heading := 0.0


func _ready() -> void:
	global_position.y = flight_height
	destination = global_position
	heading = global_rotation.y


func execute(order: Order, point := Vector3.ZERO) -> void:
	match order:
		Order.MOVE:
			move_to(point)
		Order.STOP:
			stop()


func move_to(point: Vector3) -> void:
	_steer_to(point)


func _steer_to(point: Vector3) -> void:
	destination = Vector3(point.x, flight_height, point.z)
	moving = global_position.distance_squared_to(destination) > 0.000001
	if not moving:
		heading = global_rotation.y


func move_marker() -> Variant:
	return destination if moving else null


func stop() -> void:
	moving = false
	heading = global_rotation.y


func _physics_process(delta: float) -> void:
	global_position.y = flight_height
	if moving:
		destination.y = flight_height
		var offset := destination - global_position
		# 模型的舰首指向局部 -Z。平移与转向独立，短航程到站后仍能完成转向。
		if not offset.is_zero_approx():
			heading = atan2(-offset.x, -offset.z)
		global_position = global_position.move_toward(destination, speed * delta)
		moving = global_position != destination
	global_rotation.y = rotate_toward(global_rotation.y, heading, deg_to_rad(turn_degrees) * delta)
