extends Node
## Headless verification for master-plan tasks #4 (vehicles), #8 (racing) and
## the world-side support behind #12 (multiplayer): measures the compact car's
## 0-100 km/h time, then runs a full race, closes the results modal and replays
## the same race to prove opponents and checkpoint rings are rebuilt without
## duplicates.
##
## Run: godot --headless --path . res://tests/integration/DrivingTest.tscn

const WorldScene = preload("res://scenes/world/world.tscn")
const ACCEL_CAP_S := 30.0
const TARGET_KPH := 100.0
const WATCHDOG_S := 90.0

var _passed := 0
var _failed := 0
var _failures: Array[String] = []
var _done := false
var _world: Node = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	print("=== OUTLAW CITY / driving + race replay test ===")
	_watchdog()
	Game.new_game()
	_world = WorldScene.instantiate()
	add_child(_world)
	await get_tree().create_timer(1.2).timeout

	print("MONEY_START: %d" % Game.money)
	_check("world booted with a race manager", _world.race != null)
	var vehicle = _world.player_vehicle
	_check("player vehicle spawned", vehicle != null)
	if vehicle == null:
		_finish()
		return

	var spec = vehicle.spec
	if spec != null:
		print("ACCEL_CAR: id=%s mass=%.0f kg power=%.0f kW top=%.0f km/h" % [
			str(spec.id), spec.mass, spec.engine_power, spec.top_speed_kmh])
	else:
		print("ACCEL_CAR: spec missing")
	print("ACCEL_EFFECTIVE: mass=%.0f power=%.0f top=%.0f grip=%.2f" % [
		float(vehicle.stats.get("mass", -1.0)), float(vehicle.stats.get("power", -1.0)),
		float(vehicle.stats.get("top_speed", -1.0)), float(vehicle.stats.get("grip", -1.0))])
	print("ACCEL_DAMP: body_linear_damp=%.3f damp_mode=%d server_linear_damp=%.3f project_default=%.3f" % [
		vehicle.linear_damp, int(vehicle.linear_damp_mode),
		float(PhysicsServer3D.body_get_param(vehicle.get_rid(), PhysicsServer3D.BODY_PARAM_LINEAR_DAMP)),
		float(ProjectSettings.get_setting("physics/3d/default_linear_damp", -1.0))])

	# Ambient traffic would randomly collide with a straight-line acceleration
	# run; pause the traffic manager and clear its cars for a clean measurement.
	if _world.traffic:
		for c in _world.traffic.cars.duplicate():
			if is_instance_valid(c):
				c.queue_free()
		_world.traffic.set_process(false)
		_world.traffic.set_physics_process(false)
		await get_tree().create_timer(0.4).timeout

	# --- 1. 0-100 km/h -------------------------------------------------------
	vehicle.freeze = false
	vehicle.set_ai_driven(true)
	vehicle.set_ai_input(1.0, 0.0, 0.0)
	var origin: Vector3 = vehicle.global_position
	var t_begin := Time.get_ticks_msec()
	var reached := false
	var accel_time := 0.0
	var peak := 0.0
	var next_sample := 1.0
	var next_diag := 10.0
	while not _done:
		await get_tree().physics_frame
		if not is_instance_valid(vehicle):
			break
		vehicle.set_ai_input(1.0, 0.0, 0.0)
		accel_time = float(Time.get_ticks_msec() - t_begin) / 1000.0
		peak = maxf(peak, vehicle.get_speed_kph())
		if accel_time >= next_diag:
			var comps := []
			for w in vehicle._wheels:
				comps.append(snappedf(float(w["compression"]), 0.001))
			print("ACCEL_DIAG: t=%.1f pitch=%.4f comps=%s angv=%s" % [
				accel_time, vehicle.rotation.x, str(comps), str(vehicle.angular_velocity.snappedf(0.01))])
			next_diag += 10.0
		if accel_time >= next_sample:
			var grounded := 0
			for w in vehicle._wheels:
				if bool(w["grounded"]):
					grounded += 1
			print("ACCEL_SAMPLE: t=%.2fs speed=%.1f kph throttle=%.2f gear=%d grounded=%d pos=(%.1f,%.2f,%.1f) vel=%s crashes=%d" % [
				accel_time, vehicle.get_speed_kph(), vehicle._throttle, vehicle.get_gear(), grounded,
				vehicle.global_position.x, vehicle.global_position.y, vehicle.global_position.z,
				str(vehicle.linear_velocity.snappedf(0.1)), int(Game.stats.get("crashes", 0))])
			next_sample += 1.0
		if vehicle.get_speed_kph() >= TARGET_KPH:
			reached = true
			break
		if accel_time >= ACCEL_CAP_S:
			break
	var accel_dist: float = origin.distance_to(vehicle.global_position)
	print("ACCEL_RESULT: reached=%s time=%.2fs peak=%.1f kph distance=%.1f m" % [
		str(reached), accel_time, peak, accel_dist])
	_check("0-100 km/h within %.0f s (measured %.2f s)" % [ACCEL_CAP_S, accel_time], reached)

	# --- 2. Race, result modal and replay -----------------------------------
	# Put the car back on its spawn road and hand it back to the player.
	vehicle.set_ai_input(0.0, 0.0, 1.0)
	vehicle.set_ai_driven(false)
	vehicle.linear_velocity = Vector3.ZERO
	vehicle.angular_velocity = Vector3.ZERO
	vehicle.global_position = Vector3(1250.0, 0.9, 1318.0)
	vehicle.rotation = Vector3.ZERO
	await get_tree().create_timer(0.3).timeout

	_world.player.teleport(vehicle.global_position + Vector3(2.0, 0.3, 0.0), 0.0)
	await get_tree().create_timer(0.3).timeout
	vehicle.request_enter(_world.player)
	await get_tree().create_timer(0.3).timeout
	_check("player is driving the car", _world.player.current_vehicle == vehicle)

	var money_before: int = Game.money
	var started: bool = _world.race.start_race("downtown_loop")
	_check("race registers", started)
	_check("race enters countdown", _world.race.state == _world.race.State.COUNTDOWN)
	_check("four checkpoints built", _world.race.current_checkpoints().size() == 4)
	await get_tree().create_timer(4.0).timeout
	_check("countdown expires into RACING", _world.race.state == _world.race.State.RACING)

	var laps: int = _world.race.race_laps
	for lap in laps:
		for i in _world.race.current_checkpoints().size():
			var cp: Vector3 = _world.race.current_checkpoints()[i]
			vehicle.global_position = cp + Vector3(0, 0.8, 0)
			vehicle.linear_velocity = Vector3.ZERO
			vehicle.angular_velocity = Vector3.ZERO
			await get_tree().create_timer(0.12).timeout
	await get_tree().create_timer(0.8).timeout

	var results_shown: bool = _world.ui != null and _world.ui.results != null
	_check("race results modal is shown on finish", results_shown)
	_check("race reaches FINISHED", _world.race.state == _world.race.State.FINISHED)
	var money_after: int = Game.money
	print("MONEY: before=%d after=%d delta=%d" % [money_before, money_after, money_after - money_before])
	_check("race pays a reward", money_after > money_before)

	if _world.ui and _world.ui.results:
		_world.ui.close_results()
		await get_tree().create_timer(0.4).timeout
	_check("results modal closed and tree unpaused", results_shown and _world.ui != null and _world.ui.results == null and not get_tree().paused)

	var replay_ok: bool = _world.race.start_race("downtown_loop")
	_check("race replay registers", replay_ok)
	_check("replay enters COUNTDOWN", _world.race.state == _world.race.State.COUNTDOWN)
	_check("replay has 3 AI opponents (no duplicates)", _world.race._ai.size() == 3)
	_check("replay rebuilt 4 checkpoint rings", _world.race._rings.size() == 4)
	var rings_live := true
	for r in _world.race._rings:
		rings_live = rings_live and is_instance_valid(r) and r.is_inside_tree()
	_check("all replay rings are live in the scene", rings_live)
	await get_tree().create_timer(0.3).timeout
	_check("race_ai group holds exactly 3", get_tree().get_nodes_in_group("race_ai").size() == 3)
	if _world.race:
		_world.race.abort("driving test complete")

	_finish()

func _watchdog() -> void:
	await get_tree().create_timer(WATCHDOG_S, true, false, true).timeout
	if _done:
		return
	_done = true
	print("FAIL: watchdog timeout after %.0f s" % WATCHDOG_S)
	get_tree().quit(1)

func _check(name: String, condition: bool) -> void:
	if condition:
		_passed += 1
		print("OK: " + name)
	else:
		_failed += 1
		_failures.append(name)
		print("FAIL: " + name)

func _finish() -> void:
	if _done:
		return
	_done = true
	if _world and is_instance_valid(_world):
		_world.queue_free()
	print("=== RESULT: %d passed, %d failed ===" % [_passed, _failed])
	for f in _failures:
		print("FAILED: " + f)
	get_tree().quit(1 if _failed > 0 else 0)
