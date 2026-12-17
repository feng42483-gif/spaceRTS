extends SceneTree

const SCENE = preload("res://sandboxes/combat/fleet_combat.tscn")
const Battle = preload("res://sandboxes/combat/fleet_combat.gd")
var shots := 0


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Use a rendered window.")
		quit(1)
		return
	var battle: Battle = SCENE.instantiate()
	battle.player_count = 50
	battle.enemy_count = 50
	root.add_child(battle)
	battle.selection.selected.append(battle.units[49])
	var reinforced := "--reinforced" in OS.get_cmdline_user_args()
	var config := (battle.units[0] as CombatShip).stats.duplicate() as ShipStats
	if reinforced:
		config.max_hp *= 10
	for ship: CombatShip in battle.units:
		if reinforced:
			ship.stats = config
			ship.hp = config.max_hp
		ship.fired.connect(func(_a, _b, _team): shots += 1)
	print("GPU ", RenderingServer.get_video_adapter_name(), " window ", root.size,
		" vsync ", DisplayServer.window_get_vsync_mode())
	await create_timer(1.0).timeout
	shots = 0
	var times: Array[int] = []
	var start := Time.get_ticks_usec()
	var last := start
	while last - start < 3000000:
		await process_frame
		var now := Time.get_ticks_usec()
		times.append(now - last)
		last = now
	times.sort()
	var fps := times.size() * 1000000.0 / (last - start)
	var p95 := times[ceili(0.95 * times.size()) - 1] / 1000.0
	var calls := Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	var remaining := battle.units.size()
	print("N=100 HP=%d remaining=%d shots=%d FPS=%.1f p95=%.2fms draws=%.0f samples=%d" % [
		config.max_hp, remaining, shots, fps, p95, calls, times.size()])
	var passed := shots > 0 and (not reinforced or remaining == 100)
	if "--capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/combat100.png")
		battle.restart(5)
		battle.selection.selected.append(battle.units[2])
		await create_timer(0.48).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/combat10.png")
	quit(0 if passed else 1)
