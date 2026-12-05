class_name RaceManager
extends Node3D
## Race framework: registration, countdown, checkpoints, laps, AI opponents,
## live positions, results and rewards. AI uses the same vehicle physics.

enum State { IDLE, COUNTDOWN, RACING, FINISHED }

const VehicleScene = preload("res://scenes/vehicles/vehicle.tscn")

var player: Node3D
var world: Node
var vehicle_provider: Callable
var state: State = State.IDLE
var race_id := ""
var checkpoints: Array[Vector3] = []
var race_laps := 2
var player_index := 0
var player_lap := 0
var race_time := 0.0
var countdown := 0.0
var final_position := 0

var _player_vehicle: Node = null
var _ai: Array[Dictionary] = []
var _rings: Array[MeshInstance3D] = []
var _entry_fee := 0
var _reward := 0
var _rep := 0
var _hud_timer := 0.0

func setup(target: Node3D, w: Node) -> void:
	player = target
	world = w

func is_racing() -> bool:
	return state == State.RACING or state == State.COUNTDOWN

func current_checkpoints() -> Array:
	return checkpoints

func current_index() -> int:
	return player_index

func _process(delta: float) -> void:
	match state:
		State.COUNTDOWN:
			countdown -= delta
			_update_hud()
			if countdown <= 0.0:
				_start_racing()
		State.RACING:
			race_time += delta
			_update_player()
			_update_ai(delta)
			_update_hud()
			_hud_timer += delta
			if _hud_timer > 8.0 and state == State.FINISHED:
				_update_hud()
		State.FINISHED:
			_hud_timer += delta
			if _hud_timer > 8.0:
				state = State.IDLE
				_clear_hud()
				_dispose_ai()
				_clear_rings()

func start_race(id: String) -> bool:
	if is_racing():
		Game.notify("Finish the current race first.", "error")
		return false
	var def = Data.race_def(id)
	if def == null:
		return false
	# A finished race leaves its opponents and rings behind; clear them before
	# a replay so nothing is duplicated.
	_dispose_ai()
	_clear_rings()
	var now_vehicle = _active_player_vehicle()
	if now_vehicle == null:
		Game.notify("Get in your car before registering.", "error")
		return false
	if Game.level < int(def["min_level"]):
		Game.notify("Requires level %d." % int(def["min_level"]), "error")
		return false
	_entry_fee = int(def["entry_fee"])
	if _entry_fee > 0 and not Game.spend(_entry_fee, "Race entry: %s" % def["name"]):
		return false
	race_id = id
	checkpoints = []
	for c in def["checkpoints"]:
		checkpoints.append(c)
	race_laps = int(def["laps"])
	_reward = int(def["reward"])
	_rep = int(def["rep"])
	_player_vehicle = now_vehicle
	player_index = 0
	player_lap = 0
	race_time = 0.0
	final_position = 0
	_hud_timer = 0.0
	_spawn_rings()

	var start: Vector3 = def["start"]
	var start_dir: Vector3 = def["start_dir"]
	var yaw := atan2(-start_dir.x, -start_dir.z)
	_player_vehicle.freeze = true
	_player_vehicle.global_position = start + Vector3(0, 1.0, 0)
	_player_vehicle.rotation.y = yaw
	_player_vehicle.linear_velocity = Vector3.ZERO
	_player_vehicle.angular_velocity = Vector3.ZERO
	_spawn_ai(start, start_dir, yaw)
	state = State.COUNTDOWN
	countdown = 3.2
	Game.add_stat("races_run")
	Game.notify("Race registered: %s. Get ready." % def["name"], "info")
	EventBus.race_started.emit(id)
	_update_hud()
	return true

func _spawn_ai(start: Vector3, dir: Vector3, yaw: float) -> void:
	var specs := ["coupe", "sports", "muscle", "sports"]
	var right := dir.cross(Vector3.UP).normalized()
	var slots := [
		start - dir * 7.0 + right * 4.0,
		start - dir * 7.0 - right * 4.0,
		start - dir * 14.0 + right * 2.0,
	]
	for i in 3:
		var spec: VehicleSpec = Data.vehicle_spec(specs[i])
		var stats := {
			"power": spec.engine_power * (1.05 + i * 0.03), "top_speed": spec.top_speed_kmh,
			"grip": spec.grip * 1.02, "brake": spec.brake_force, "mass": spec.mass,
			"steering": spec.steering_degrees, "shift_time": 1.0, "damage": 0.0, "paint": "c22a1a",
		}
		var v = VehicleScene.instantiate()
		v.configure(spec, stats, Color(0.62, 0.12, 0.1).lerp(Color(0.2, 0.3, 0.6), i * 0.3), "")
		add_child(v)
		v.global_position = slots[i] + Vector3(0, 1.0, 0)
		v.rotation.y = yaw
		v.freeze = true
		v.set_ai_driven(true)
		v.add_to_group("race_ai")
		_ai.append({"node": v, "index": 0, "lap": 0, "skill": 0.92 + i * 0.04, "name": ["Vega", "Rusk", "Nine"][i], "stuck": 0.0})

func _start_racing() -> void:
	state = State.RACING
	if _player_vehicle and is_instance_valid(_player_vehicle):
		_player_vehicle.freeze = false
	for a in _ai:
		if is_instance_valid(a["node"]):
			a["node"].freeze = false
	Game.notify("GO!", "success")

func _update_player() -> void:
	if _player_vehicle == null or not is_instance_valid(_player_vehicle):
		abort("Vehicle lost.")
		return
	if checkpoints.is_empty():
		return
	var target := checkpoints[player_index]
	var dist: float = _player_vehicle.global_position.distance_to(target)
	if dist < 17.0:
		player_index += 1
		if player_index >= checkpoints.size():
			player_index = 0
			player_lap += 1
			if player_lap >= race_laps:
				_finish_race()
				return
	_update_rings()

func _update_ai(delta: float) -> void:
	if checkpoints.is_empty():
		return
	for a in _ai:
		var v = a["node"]
		if not is_instance_valid(v):
			continue
		var idx: int = a["index"]
		var target: Vector3 = checkpoints[idx]
		var to_target: Vector3 = target - v.global_position
		to_target.y = 0
		if to_target.length() < 21.0:
			idx += 1
			if idx >= checkpoints.size():
				idx = 0
				a["lap"] = int(a["lap"]) + 1
				if int(a["lap"]) >= race_laps:
					a["finished"] = true
			a["index"] = idx
			if a.get("finished", false):
				v.set_ai_input(0.0, 0.0, 0.8)
				continue
			target = checkpoints[idx]
			to_target = target - v.global_position
			to_target.y = 0
		var fwd: Vector3 = -v.global_transform.basis.z
		var ang := fwd.signed_angle_to(to_target.normalized(), Vector3.UP) if to_target.length() > 1.0 else 0.0
		var steer := clampf(-ang * 1.7, -1.0, 1.0)
		var throttle: float = float(a["skill"])
		var brake := 0.0
		if absf(ang) > 0.7:
			throttle = 0.45
			brake = 0.35
		if absf(ang) > 1.35:
			throttle = 0.15
			brake = 0.8
		if v.get_speed_kph() > 170.0 and absf(ang) < 0.3:
			throttle = 0.55
		# Avoid rear-ending other racers.
		var ahead: Vector3 = v.global_position - v.global_transform.basis.z * 8.0
		var q := PhysicsRayQueryParameters3D.create(v.global_position + Vector3.UP * 0.7, ahead + Vector3.UP * 0.7, 4 | 1)
		var hit = v.get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			throttle = 0.0
			brake = 0.8
		v.set_ai_input(throttle, steer, brake)

func _player_progress() -> float:
	if checkpoints.is_empty():
		return 0.0
	var target := checkpoints[player_index]
	var dist: float = _player_vehicle.global_position.distance_to(target) if _player_vehicle else 100.0
	var frac := clampf(1.0 - dist / 200.0, 0.0, 1.0)
	return player_lap * checkpoints.size() + player_index + frac

func _ai_progress(a: Dictionary) -> float:
	var v = a["node"]
	if not is_instance_valid(v):
		return -100.0
	var idx: int = a["index"]
	var target: Vector3 = checkpoints[idx] if idx < checkpoints.size() else Vector3.ZERO
	var dist: float = v.global_position.distance_to(target)
	var frac := clampf(1.0 - dist / 200.0, 0.0, 1.0)
	return int(a["lap"]) * checkpoints.size() + idx + frac

func position_of_player() -> int:
	var mine := _player_progress()
	var ahead := 0
	for a in _ai:
		if _ai_progress(a) > mine:
			ahead += 1
	return ahead + 1

func _finish_race() -> void:
	state = State.FINISHED
	_hud_timer = 0.0
	final_position = position_of_player()
	var def = Data.race_def(race_id)
	if final_position == 1:
		Game.add_stat("races_won")
		var wins = Game.stats.get("race_wins", [])
		if wins is Array and not wins.has(race_id):
			wins.append(race_id)
		Game.stats["race_wins"] = wins
		Game.earn(_reward, "Race win: %s" % def["name"])
		Game.add_reputation("racing", _rep)
		Game.add_xp(320)
		Game.notify("WINNER: %s  ·  %s" % [def["name"], _format_time(race_time)], "success")
	else:
		var consolation := int(_reward * 0.25)
		Game.earn(consolation, "Race finish: %s" % def["name"])
		Game.add_reputation("racing", maxi(1, _rep / 3))
		Game.notify("Finished P%d  ·  %s" % [final_position, _format_time(race_time)], "info")
	Game.missions.evaluate()
	EventBus.race_finished.emit(race_id, final_position, race_time)
	NetMgr.submit_race_result(race_id, race_time, final_position)
	_update_hud()

func _format_time(t: float) -> String:
	var m := int(t / 60.0)
	var s := int(t) % 60
	var ms := int(fmod(t, 1.0) * 100.0)
	return "%02d:%02d.%02d" % [m, s, ms]

func _update_hud() -> void:
	if world == null or not is_instance_valid(world):
		return
	var ui = world.get("ui")
	if ui == null or not is_instance_valid(ui):
		return
	var text := ""
	var show := true
	match state:
		State.COUNTDOWN:
			text = "GET READY  ·  %d" % int(ceil(countdown))
		State.RACING:
			text = "P%d/%d  ·  LAP %d/%d  ·  %s" % [position_of_player(), _ai.size() + 1, player_lap + 1, race_laps, _format_time(race_time)]
		State.FINISHED:
			text = "FINISHED  ·  P%d  ·  %s" % [final_position, _format_time(race_time)]
		_:
			show = false
	ui.hud.set_race_text(text, show)

func _clear_hud() -> void:
	if world and is_instance_valid(world):
		var ui = world.get("ui")
		if ui:
			ui.hud.set_race_text("", false)

func _update_rings() -> void:
	for i in _rings.size():
		if not is_instance_valid(_rings[i]):
			continue
		var mat := _rings[i].material_override as StandardMaterial3D
		if mat == null:
			continue
		var active := i == player_index
		mat.emission_energy_multiplier = 5.0 if active else 1.2
		mat.albedo_color = Color(0.2, 0.9, 1.0) if active else Color(0.2, 0.45, 0.55)

func _spawn_rings() -> void:
	_clear_rings()
	for i in checkpoints.size():
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 4.5
		torus.outer_radius = 5.2
		torus.rings = 24
		ring.mesh = torus
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.2, 0.45, 0.55)
		mat.emission_enabled = true
		mat.emission = Color(0.2, 0.85, 1.0)
		mat.emission_energy_multiplier = 1.2
		ring.material_override = mat
		ring.position = checkpoints[i] + Vector3(0, 0.4, 0)
		add_child(ring)
		_rings.append(ring)

func _clear_rings() -> void:
	for r in _rings:
		if is_instance_valid(r):
			r.queue_free()
	_rings.clear()

func _active_player_vehicle() -> Node:
	if player is PlayerController and player.current_vehicle != null:
		return player.current_vehicle
	return null

func abort(reason := "Race aborted.") -> void:
	if state == State.IDLE:
		return
	var failed_id := race_id
	if _player_vehicle and is_instance_valid(_player_vehicle):
		_player_vehicle.freeze = false
	_dispose_ai()
	_clear_rings()
	state = State.IDLE
	race_id = ""
	_clear_hud()
	Game.notify(reason, "warning")
	EventBus.race_failed.emit(failed_id)

func _dispose_ai() -> void:
	for a in _ai:
		if is_instance_valid(a["node"]):
			a["node"].queue_free()
	_ai.clear()
