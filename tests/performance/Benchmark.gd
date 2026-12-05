extends Node
## Frame-time benchmark on the real city scene.
##
## Run windowed:
##   godot --path . res://tests/performance/Benchmark.tscn -- --preset=1 --res=1280x720
## Optional: --frames=240
## Vsync is disabled so the numbers measure the renderer, not the display cap.

const WorldScene = preload("res://scenes/world/world.tscn")

var _samples: Array[float] = []

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var preset := _arg_int(args, "--preset=", Settings.graphics_preset)
	var res_text := _arg_str(args, "--res=", "1600x900")
	var frames := _arg_int(args, "--frames=", 240)

	Settings.graphics_preset = clampi(preset, 0, 3)
	Settings.shadow_distance = Settings.preset_shadow_distance()
	Game.new_game()

	if DisplayServer.get_name() != "headless":
		var parts := res_text.split("x")
		if parts.size() == 2:
			DisplayServer.window_set_size(Vector2i(int(parts[0]), int(parts[1])))
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		get_viewport().msaa_3d = Settings.preset_msaa()
	Engine.max_fps = 0

	var world = WorldScene.instantiate()
	add_child(world)
	world.apply_graphics_settings()

	for i in 60:
		await get_tree().process_frame

	var prev := Time.get_ticks_usec()
	for i in frames:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		_samples.append(float(now - prev) / 1000.0)
		prev = now

	_report(preset, res_text, frames)
	get_tree().quit()

func _report(preset: int, res_text: String, frames: int) -> void:
	if _samples.is_empty():
		print("[BENCH] no samples collected")
		return
	var sorted_samples := _samples.duplicate()
	sorted_samples.sort()
	var total := 0.0
	for s in _samples:
		total += s
	var avg := total / float(_samples.size())
	var p95: float = sorted_samples[clampi(int(sorted_samples.size() * 0.95), 0, sorted_samples.size() - 1)]
	var low_count := maxi(1, int(sorted_samples.size() * 0.01))
	var low_total := 0.0
	for i in range(sorted_samples.size() - low_count, sorted_samples.size()):
		low_total += sorted_samples[i]
	var low_avg := low_total / float(low_count)
	var draws := Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	var prims := Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	var objects := Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
	var mem_mb := Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
	var physics_ms := Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	print("[BENCH] preset=%d res=%s frames=%d avg_ms=%.2f p95_ms=%.2f avg_fps=%.1f low1pct_fps=%.1f physics_ms=%.2f draws=%d prims=%d objects=%d static_mb=%.1f" % [
		preset, res_text, frames, avg, p95, 1000.0 / maxf(avg, 0.001), 1000.0 / maxf(low_avg, 0.001),
		physics_ms, int(draws), int(prims), int(objects), mem_mb,
	])

func _arg_str(args: PackedStringArray, prefix: String, fallback: String) -> String:
	for a in args:
		if a.begins_with(prefix):
			return a.substr(prefix.length())
	return fallback

func _arg_int(args: PackedStringArray, prefix: String, fallback: int) -> int:
	for a in args:
		if a.begins_with(prefix):
			return int(a.substr(prefix.length()))
	return fallback
