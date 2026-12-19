extends SceneTree

const SCENE = preload("res://sandboxes/tactics/fleet_tactics.tscn")
const Sandbox = preload("res://sandboxes/tactics/fleet_tactics.gd")
var shots := 0


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Run with a rendered window.")
		quit(1)
		return
	var scene: Sandbox = SCENE.instantiate()
	root.add_child(scene)
	print("GPU ", RenderingServer.get_video_adapter_name(), " window ", root.size,
		" vsync ", DisplayServer.window_get_vsync_mode(), " CPU ", OS.get_processor_name())
	var capture := "--capture" in OS.get_cmdline_user_args()
	if capture:
		for number in [2, 3, 11]:
			scene.play_case(number)
			await create_timer(0.65).timeout
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://.godot/tactics%d.png" % number)
	for number in [9, 10]:
		scene.play_case(number)
		var initial := scene.units.size()
		for ship: CombatShip in scene.units:
			ship.fired.connect(func(_origin, _hit, _side): shots += 1)
		await create_timer(1.0).timeout
		shots = 0
		var intervals: Array[int] = []
		var start := Time.get_ticks_usec()
		var last := start
		while last - start < 3000000:
			await process_frame
			var now := Time.get_ticks_usec()
			intervals.append(now - last)
			last = now
		intervals.sort()
		var fps := intervals.size() * 1e6 / (last - start)
		var p95 := intervals[ceili(0.95 * intervals.size()) - 1] / 1000.0
		print("TACTICS N=%d remaining=%d shots=%d FPS=%.1f p95=%.3fms samples=%d" % [
			initial, scene.units.size(), shots, fps, p95, intervals.size()])
		if shots == 0 or intervals.is_empty():
			quit(1)
			return
		if capture:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://.godot/tactics%d.png" % number)
	quit()
