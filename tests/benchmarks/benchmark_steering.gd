extends SceneTree

# 在基线和当前版本运行同一脚本。仅测试替换脚本和网格，运行时代码无需计时。
const SCENE = preload("res://sandboxes/combat/fleet_combat.tscn")
const Battle = preload("res://sandboxes/combat/fleet_combat.gd")
const Formation = preload("res://game/fleet/formation.gd")
const STEPS := 420
const HZ := 60.0
const PROBE_RADIUS := 9.0
const DIAMETER := 3.4

class TimedGrid extends "res://game/movement/spatial_grid.gd":
	var query_us := 0
	var local_us := 0
	func scan(observer: CombatTarget, radius: float) -> Array[CombatTarget]:
		var start := Time.get_ticks_usec()
		var result := super(observer, radius)
		var elapsed := Time.get_ticks_usec() - start
		query_us += elapsed
		if radius < 30.0:
			local_us += elapsed
		return result

class TimedShip extends CombatShip:
	static var decision_us := 0
	func _choose_target() -> CombatTarget:
		var start := Time.get_ticks_usec()
		var choice := super()
		decision_us += Time.get_ticks_usec() - start
		return choice

class EndStep extends Node:
	var start := 0
	var elapsed := 0
	func _physics_process(_delta: float) -> void:
		elapsed += Time.get_ticks_usec() - start

var timer := EndStep.new()
var scene: Battle
var samples: Array[PackedVector3Array] = []
var arrivals := PackedInt32Array()
var frames: Array[int] = []
var last := 0
var active := false


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	if DisplayServer.get_name() == "headless" or Engine.physics_ticks_per_second != int(HZ):
		push_error("Use a rendered window at 60 physics ticks/s.")
		quit(1)
		return
	timer.process_physics_priority = 100
	root.add_child(timer)
	physics_frame.connect(func(): timer.start = Time.get_ticks_usec())
	process_frame.connect(frame_time)
	print("GPU ", RenderingServer.get_video_adapter_name(), " window ", root.size,
		" vsync ", DisplayServer.window_get_vsync_mode(), " CPU ", OS.get_processor_name())
	var counts := [10, 20, 50, 100, 200]
	if "--stress" in OS.get_cmdline_user_args():
		counts.append(500)
	if "--only-500" in OS.get_cmdline_user_args():
		counts = [500]
	for n in counts:
		for debug in [false, true]:
			await trial(n, debug)
	quit()


func frame_time() -> void:
	if active:
		var now := Time.get_ticks_usec()
		if last:
			frames.append(now - last)
		last = now


func trial(n: int, debug: bool) -> void:
	scene = SCENE.instantiate()
	var grid := TimedGrid.new()
	scene.grid = grid
	scene.player_count = 0
	scene.enemy_count = 0
	scene.player_mode = CombatShip.Mode.PASSIVE
	var ship: CombatShip = scene.ship_scene.instantiate()
	var config := ship.stats
	ship.set_script(TimedShip)
	ship.stats = config
	scene.ship_scene = PackedScene.new()
	var result := scene.ship_scene.pack(ship)
	assert(result == OK)
	ship.free()
	root.add_child(scene)
	scene.rig.camera.size = maxf(46.0, ceili(sqrt(n)) * 6.0)
	for point in Formation.slots(n, Vector3(-16, 0, 0), 3.1 if n == 50 else 5.6):
		scene.spawn_ship(CombatShip.Team.PLAYER, point)
	scene.selection.selected.append(scene.units[n / 2])
	scene.overlay.debug = debug
	scene.ships.process_mode = Node.PROCESS_MODE_DISABLED
	await create_timer(0.6).timeout
	await physics_frame
	scene.ships.process_mode = Node.PROCESS_MODE_INHERIT
	Formation.issue(scene.units, CombatShip.Team.PLAYER, CombatShip.Order.MOVE, Vector3(16, 0, 0))
	if n == 10:
		for i in [0, 2, 4, 6]:
			scene.units[i].move_to(scene.units[i ^ 4].global_position)
	arrivals.resize(n)
	arrivals.fill(0)
	frames.clear()
	samples.clear()
	last = 0
	active = true
	grid.query_us = 0
	grid.local_us = 0
	timer.elapsed = 0
	TimedShip.decision_us = 0
	timer.start = Time.get_ticks_usec()
	for tick in range(1, STEPS + 1):
		await physics_frame
		var positions := PackedVector3Array()
		for i in n:
			var unit := scene.units[i] as CombatShip
			positions.append(unit.global_position)
			if arrivals[i] == 0 and not unit.moving and unit.global_position == unit.goal:
				arrivals[i] = tick
		samples.append(positions)
		timer.start = Time.get_ticks_usec()
	active = false
	frames.sort()
	var duration_us := 0
	for frame in frames:
		duration_us += frame
	var fps := frames.size() * 1e6 / duration_us
	var p95 := frames[ceili(0.95 * frames.size()) - 1] / 1000.0
	print("N=%d debug=%s fps=%.1f p95=%.3fms physics=%.3fms decision=%.2fus grid=%.2fus local=%.2fus frames=%d" % [
		n, debug, fps, p95, timer.elapsed / (1000.0 * STEPS), TimedShip.decision_us / float(STEPS),
		grid.query_us / float(STEPS), grid.local_us / float(STEPS), frames.size()])
	analyse(n)
	scene.queue_free()
	await process_frame
	await process_frame


# 离线按同一舰对统计连续穿透，以免 O(N²) 统计混入渲染或物理计时。
func analyse(n: int) -> void:
	var near := 0
	var depth := 0.0
	var streak := 0
	var runs := PackedInt32Array()
	runs.resize(n * n)
	for points in samples:
		for i in n:
			var a := points[i]
			for j in i:
				var d2 := a.distance_squared_to(points[j])
				if d2 <= PROBE_RADIUS * PROBE_RADIUS:
					near += 2
				var k := n * i + j
				if d2 < DIAMETER * DIAMETER:
					depth = maxf(depth, DIAMETER - sqrt(d2))
					runs[k] += 1
					streak = maxi(streak, runs[k])
				else:
					runs[k] = 0
	var total := 0
	for t in arrivals:
		total += t
	var missing := arrivals.count(0)
	print("neighbors=%.2f depth=%.4f duration=%.3fs mean_arrival=%.3fs missing=%d" % [
		near / float(n * STEPS), depth, streak / HZ, total / (HZ * maxi(1, n - missing)), missing])
