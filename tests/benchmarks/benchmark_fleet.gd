extends SceneTree

const Fleet = preload("res://sandboxes/fleet/fleet.gd")
const SCENE = preload("res://sandboxes/fleet/fleet.tscn")


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Run this benchmark in a rendered window.")
		quit(1)
		return
	print("GPU ", RenderingServer.get_video_adapter_name(), " window ", root.size,
		" vsync ", DisplayServer.window_get_vsync_mode())
	for count in [1, 10, 20, 100]:
		var scene: Fleet = SCENE.instantiate()
		scene.player_count = count
		scene.enemy_count = 0
		root.add_child(scene)
		scene.rig.position.z = 5
		scene.rig.rotation.y = 0
		scene.rig.camera.size = 60
		scene.selection.selected.assign(scene.units)
		await process_frame
		var target := Vector3(15, 0, 5)
		scene.command_move(scene.rig.camera.unproject_position(target))
		await create_timer(1.0).timeout
		var times: Array[int] = []
		var start := Time.get_ticks_usec()
		var last := start
		var next_order := start
		var order_us := 0
		var orders := 0
		while last - start < 3000000:
			if last >= next_order:
				target.x *= -1
				var t := Time.get_ticks_usec()
				scene.command_move(scene.rig.camera.unproject_position(target))
				order_us += Time.get_ticks_usec() - t
				orders += 1
				next_order += 1000000
			await process_frame
			var now := Time.get_ticks_usec()
			times.append(now - last)
			last = now
		times.sort()
		var fps := times.size() * 1000000.0 / (last - start)
		var p95 := times[ceili(0.95 * times.size()) - 1] / 1000.0
		var calls := Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		var moving := scene.units.filter(func(ship): return ship.moving).size()
		print("N=%d moving=%d FPS=%.1f p95=%.2fms draws=%.0f order=%.1fus samples=%d" % [
			count, moving, fps, p95, calls, float(order_us) / orders, times.size()])
		if moving != count:
			quit(1)
			return
		scene.queue_free()
		await process_frame
	quit()
