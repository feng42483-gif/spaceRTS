extends CharacterBody2D

@export_range(1.0, 2000.0, 1.0, "or_greater", "suffix:px/s") var speed: float = 240.0

var target_position: Vector2
var is_moving := false


# 所有调用者都传入全局坐标。新指令直接覆盖旧目标。
func move_to(destination: Vector2) -> void:
	target_position = destination
	if target_position == global_position:
		stop()
		return
	is_moving = true


func stop() -> void:
	is_moving = false
	velocity = Vector2.ZERO


func _physics_process(delta: float) -> void:
	if not is_moving:
		return

	var offset := target_position - global_position
	if offset != Vector2.ZERO:
		global_rotation = offset.angle()

	# 空场景的最后一步只走剩余距离，避免越过目标后折返。
	if offset.length() <= speed * delta:
		global_position = target_position
		stop()
		return

	# velocity 的单位是像素/秒，move_and_slide 内部会处理时间步长。
	velocity = offset.normalized() * speed
	move_and_slide()
