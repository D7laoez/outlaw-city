class_name PoliceManager
extends Node3D
## Wanted-level response: spawns pursuit cars behind the player, chases with the
## same vehicle physics as the player, and feeds line-of-sight back to the
## wanted system.

const VehicleScene = preload("res://scenes/vehicles/vehicle.tscn")

var player: Node3D
var world: Node
var units: Array[Node] = []
var _spawn_timer := 0.0
var _check_timer := 0.0

func setup(target: Node3D, w: Node) -> void:
	player = target
	world = w

func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	_check_timer -= delta
	if _check_timer <= 0.0:
		_check_timer = 1.0
		_cleanup()
	var level: int = Game.wanted.level
	if level <= 0:
		return
	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn_timer = 4.0
		var want: int = mini(Game.wanted.level, 3)
		if units.size() < want:
			_spawn_unit()

func _spawn_unit() -> void:
	var spec: VehicleSpec = Data.vehicle_spec("sedan")
	if spec == null:
		return
	var p := player.global_position
	var angle := randf() * TAU
	var spawn := Data.nearest_road_point(Vector3(clampf(p.x + cos(angle) * 120.0, 30.0, 2470.0), 0, clampf(p.z + sin(angle) * 120.0, 30.0, 2470.0)))
	var v = VehicleScene.instantiate()
	var stats := {
		"power": 190.0, "top_speed": 235.0, "grip": 1.05, "brake": 24.0, "mass": 1500.0,
		"steering": 34.0, "shift_time": 1.0, "damage": 0.0, "paint": "141b2c",
	}
	v.configure(spec, stats, Color(0.05, 0.07, 0.12), "")
	add_child(v)
	v.global_position = spawn + Vector3(0, 1.0, 0)
	v.rotation.y = randf() * TAU
	v.add_to_group("police")
	v.set_ai_driven(true)
	units.append(v)
	_add_lightbar(v)

func _add_lightbar(v: Node) -> void:
	var bar := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.1, 0.12, 0.28)
	bar.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.5, 0.02, 0.02)
	mat.emission_enabled = true
	mat.emission = Color(1, 0.05, 0.05)
	mat.emission_energy_multiplier = 4.0
	bar.material_override = mat
	bar.position = Vector3(0, 0.9, 0.1)
	v.add_child(bar)
	var light := OmniLight3D.new()
	light.light_color = Color(1, 0.1, 0.1)
	light.omni_range = 10.0
	light.light_energy = 2.0
	light.shadow_enabled = false
	light.position = Vector3(0, 1.0, 0.1)
	v.add_child(light)
	var blink := func() -> void:
		if not is_instance_valid(light):
			return
		light.light_color = Color(0.1, 0.3, 1.0) if light.light_color.r > 0.5 else Color(1, 0.1, 0.1)
		light.light_energy = 2.4 if light.light_energy < 1.0 else 1.0
	var tw := create_tween().set_loops()
	tw.tween_interval(0.28)
	tw.tween_callback(blink)

func _physics_process(_delta: float) -> void:
	if player == null:
		return
	var any_close := false
	for v in units:
		if not is_instance_valid(v):
			continue
		var to_player: Vector3 = player.global_position - v.global_position
		var dist := to_player.length()
		to_player.y = 0
		var fwd: Vector3 = -v.global_transform.basis.z
		var ang := fwd.signed_angle_to(to_player.normalized(), Vector3.UP) if to_player.length() > 0.5 else 0.0
		var steer := clampf(-ang * 1.9, -1.0, 1.0)
		var throttle := 0.9
		var brake := 0.0
		if absf(ang) > 0.9:
			throttle = 0.35
			brake = 0.4
		if dist < 12.0:
			throttle = 0.0
			brake = 1.0
		if dist < 55.0:
			any_close = true
		v.set_ai_input(throttle, steer, brake)
	# Aggregate line-of-sight once per tick: one far unit must not cancel a
	# close pursuit, and one close unit must not cancel heat cooldown.
	Game.wanted.set_seen(any_close)

func _cleanup() -> void:
	var keep: int = mini(Game.wanted.level, 3)
	for i in range(units.size() - 1, -1, -1):
		var v = units[i]
		if not is_instance_valid(v) or keep == 0 or v.global_position.distance_to(player.global_position) > 420.0:
			if is_instance_valid(v):
				v.queue_free()
			units.remove_at(i)
	if keep == 0:
		units.clear()

func unit_count() -> int:
	return units.size()
