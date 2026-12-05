class_name Vehicle
extends RigidBody3D
## Custom raycast-suspension vehicle. No third-party vehicle plugin: suspension,
## tyre forces, drivetrain, gears, damage and audio are implemented here.

const SUSPENSION_TRAVEL := 0.42
const WHEEL_MASK := 1 | 32
const DRIVE_FORCE_PER_KW := 34.0

var spec: VehicleSpec
var stats: Dictionary = {}
var paint := Color(0.7, 0.7, 0.72)
var vehicle_uid := ""
var driver: Node = null
var ai_driven := false

var _wheels: Array[Dictionary] = []
var _steer_current := 0.0
var _throttle := 0.0
var _steer_input := 0.0
var _brake := 0.0
var _handbrake := false
var _forward_speed := 0.0
var _gear := 1
var _rpm := 0.0
var _last_speed := 0.0
var _engine_audio: AudioStreamPlayer3D
var _night := false
var _headlights: Array[SpotLight3D] = []
var _chassis: MeshInstance3D
var _cabin_mesh: MeshInstance3D
var _car_model: Node3D
var _light_meshes: Array[MeshInstance3D] = []
var _wheel_root: Node3D
var _body_mat: StandardMaterial3D
var _ai_input := {"throttle": 0.0, "steer": 0.0, "brake": 0.0}

func configure(vehicle_spec: VehicleSpec, effective: Dictionary, paint_hex: Color, uid := "") -> void:
	spec = vehicle_spec
	stats = effective
	paint = paint_hex
	vehicle_uid = uid

func _ready() -> void:
	add_to_group("vehicles")
	collision_layer = 4
	collision_mask = 1 | 2 | 4 | 8 | 16 | 32
	mass = float(stats.get("mass", spec.mass if spec else 1200.0))
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, -0.22, 0)
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.02
	angular_damp = 0.9
	contact_monitor = true
	max_contacts_reported = 4
	body_entered.connect(_on_body_entered)
	_build_visual()
	_build_wheels()
	_build_car_model()
	_build_audio()
	if spec and spec.display_name != "":
		name = spec.display_name

func _build_visual() -> void:
	var size: Vector3 = spec.body_size if spec else Vector3(1.9, 0.75, 4.4)
	var cabin: Vector3 = spec.cabin_size if spec else Vector3(1.6, 0.55, 2.0)
	var body_shape := BoxShape3D.new()
	body_shape.size = Vector3(size.x, size.y, size.z)
	var col := CollisionShape3D.new()
	col.shape = body_shape
	col.position.y = 0.05
	add_child(col)

	_chassis = MeshInstance3D.new()
	var body_mesh := BoxMesh.new()
	body_mesh.size = size
	_body_mat = StandardMaterial3D.new()
	_body_mat.albedo_color = paint
	_body_mat.metallic = 0.55
	_body_mat.roughness = 0.32
	_body_mat.clearcoat_enabled = true
	_body_mat.clearcoat = 0.6
	_chassis.mesh = body_mesh
	_chassis.material_override = _body_mat
	_chassis.position.y = 0.08
	add_child(_chassis)

	var cabin_mesh := MeshInstance3D.new()
	_cabin_mesh = cabin_mesh
	var cab := BoxMesh.new()
	cab.size = cabin
	cabin_mesh.mesh = cab
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.06, 0.09, 0.12)
	glass.metallic = 0.4
	glass.roughness = 0.12
	cabin_mesh.material_override = glass
	cabin_mesh.position = Vector3(0, size.y * 0.5 + cabin.y * 0.3, -0.15)
	add_child(cabin_mesh)

	# Lights: emissive lenses, real spotlights only for the player's car.
	var head_mat := StandardMaterial3D.new()
	head_mat.albedo_color = Color(0.9, 0.92, 0.86)
	head_mat.emission_enabled = true
	head_mat.emission = Color(1, 0.96, 0.82)
	head_mat.emission_energy_multiplier = 2.4
	var tail_mat := StandardMaterial3D.new()
	tail_mat.albedo_color = Color(0.6, 0.05, 0.05)
	tail_mat.emission_enabled = true
	tail_mat.emission = Color(1, 0.1, 0.06)
	tail_mat.emission_energy_multiplier = 1.2

	for side in [-1, 1]:
		var lamp := MeshInstance3D.new()
		var lb := BoxMesh.new()
		lb.size = Vector3(0.28, 0.12, 0.06)
		lamp.mesh = lb
		lamp.material_override = head_mat
		lamp.position = Vector3(side * size.x * 0.32, 0.05, -size.z * 0.5 - 0.01)
		add_child(lamp)
		_light_meshes.append(lamp)

		var tail := MeshInstance3D.new()
		var tb := BoxMesh.new()
		tb.size = Vector3(0.26, 0.1, 0.05)
		tail.mesh = tb
		tail.material_override = tail_mat
		tail.position = Vector3(side * size.x * 0.32, 0.05, size.z * 0.5 + 0.01)
		add_child(tail)
		_light_meshes.append(tail)

		var spot := SpotLight3D.new()
		spot.position = Vector3(side * size.x * 0.3, 0.05, -size.z * 0.52)
		spot.rotation.x = -0.06
		spot.spot_range = 55.0
		spot.spot_angle = 32.0
		spot.light_energy = 0.0
		spot.shadow_enabled = false
		add_child(spot)
		_headlights.append(spot)

func _build_car_model() -> void:
	if spec == null:
		return
	var model_id := "sedan"
	match spec.klass:
		"sports", "muscle", "coupe":
			model_id = "sedan-sports"
		"super", "hyper":
			model_id = "race"
		"suv", "pickup", "offroad":
			model_id = "suv"
		"van":
			model_id = "van"
		_:
			model_id = "sedan"
	var path := "res://assets/vehicles/kenney/%s.glb" % model_id
	if not ResourceLoader.exists(path):
		return
	var scene: PackedScene = load(path)
	var model: Node3D = scene.instantiate()
	var bounds := _scene_bounds(model)
	model.name = "KenneyBody"
	model.rotation.y = PI
	model.position.y = -1.02
	model.scale = Vector3(
		spec.body_size.x / maxf(bounds.size.x, 0.1),
		1.0,
		spec.body_size.z / maxf(bounds.size.z, 0.1))
	for child in model.get_children():
		if child is MeshInstance3D and str(child.name).begins_with("wheel-"):
			(child as MeshInstance3D).visible = false
	var body_node := model.get_node_or_null("body") as MeshInstance3D
	if body_node:
		var src_mat := body_node.get_active_material(0)
		if src_mat is StandardMaterial3D:
			var tinted: StandardMaterial3D = (src_mat as StandardMaterial3D).duplicate()
			tinted.albedo_color = paint
			body_node.material_override = tinted
	add_child(model)
	_car_model = model
	# The textured model replaces the primitive body/cabin/lamp geometry.
	if _chassis:
		_chassis.visible = false
	if _cabin_mesh:
		_cabin_mesh.visible = false
	for lamp in _light_meshes:
		lamp.visible = false

func _scene_bounds(root: Node) -> AABB:
	var total := AABB()
	var first := true
	for m in _mesh_children(root):
		var a: AABB = m.get_aabb()
		a.position += m.position
		if first:
			total = a
			first = false
		else:
			total = total.merge(a)
	if first:
		return AABB(Vector3.ZERO, Vector3.ONE)
	return total

func _mesh_children(node: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if node is MeshInstance3D:
		out.append(node)
	for child in node.get_children():
		out.append_array(_mesh_children(child))
	return out

func _build_wheels() -> void:
	_wheel_root = Node3D.new()
	add_child(_wheel_root)
	var size: Vector3 = spec.body_size if spec else Vector3(1.9, 0.75, 4.4)
	var radius: float = spec.wheel_radius if spec else 0.34
	var half_w := size.x * 0.5 - 0.05
	var wheelbase := size.z * 0.62
	var mounts := [
		Vector3(-half_w, -0.08, -wheelbase * 0.5),
		Vector3(half_w, -0.08, -wheelbase * 0.5),
		Vector3(-half_w, -0.08, wheelbase * 0.5),
		Vector3(half_w, -0.08, wheelbase * 0.5),
	]
	for i in 4:
		var steer_node := Node3D.new()
		steer_node.position = mounts[i]
		_wheel_root.add_child(steer_node)
		var spin_node := Node3D.new()
		steer_node.add_child(spin_node)
		var mesh_inst := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = radius
		cyl.bottom_radius = radius
		cyl.height = 0.26
		mesh_inst.mesh = cyl
		mesh_inst.rotation.z = PI * 0.5
		var tyre := StandardMaterial3D.new()
		tyre.albedo_color = Color(0.035, 0.035, 0.04)
		tyre.roughness = 0.95
		mesh_inst.material_override = tyre
		spin_node.add_child(mesh_inst)
		_wheels.append({
			"mount": mounts[i], "radius": radius, "steer": i < 2, "drive": false,
			"steer_node": steer_node, "spin_node": spin_node, "grounded": false,
			"compression": 0.0, "distance": radius + 0.3,
		})
	var drive: String = spec.drivetrain if spec else "rwd"
	for i in 4:
		_wheels[i]["drive"] = (drive == "awd") or (drive == "fwd" and i < 2) or (drive == "rwd" and i >= 2)

func _build_audio() -> void:
	if not is_instance_valid(_engine_audio):
		_engine_audio = AudioStreamPlayer3D.new()
		_engine_audio.bus = "Vehicle"
		_engine_audio.max_distance = 70.0
		_engine_audio.unit_size = 6.0
		add_child(_engine_audio)
	var stream := AudioMgr.stream("engine_loop", true)
	if stream:
		_engine_audio.stream = stream
		_engine_audio.pitch_scale = 0.7
		_engine_audio.volume_db = -8.0
		_engine_audio.play()

func _physics_process(delta: float) -> void:
	_last_speed = linear_velocity.length()
	_read_input(delta)
	_update_suspension(delta)
	_apply_drive(delta)
	_apply_lateral_grip()
	_apply_drag()
	_update_gear_and_audio()
	_forward_speed = linear_velocity.dot(-global_transform.basis.z)

func _read_input(_delta: float) -> void:
	_throttle = 0.0
	_steer_input = 0.0
	_brake = 0.0
	_handbrake = false
	if ai_driven:
		_throttle = float(_ai_input.get("throttle", 0.0))
		_steer_input = float(_ai_input.get("steer", 0.0))
		_brake = float(_ai_input.get("brake", 0.0))
		_handbrake = false
	elif driver != null and driver is PlayerController:
		if Game.state != Game.State.PLAYING:
			return
		var fwd := Input.get_action_strength("move_forward")
		var back := Input.get_action_strength("move_back")
		if back > 0.05 and _forward_speed > 1.5:
			_brake = back
		else:
			_throttle = fwd - back
		_steer_input = Input.get_action_strength("move_right") - Input.get_action_strength("move_left")
		_handbrake = Input.is_action_pressed("handbrake")

func _update_suspension(delta: float) -> void:
	var space := get_world_3d().direct_space_state
	var up := global_transform.basis.y
	var down := -up
	var stiffness := mass * 32.0
	var damping := mass * 4.6
	for w in _wheels:
		var mount: Vector3 = w["mount"]
		var from := to_global(mount)
		var rest: float = float(w["radius"]) + (spec.ride_height if spec else 0.28)
		var ray_len := rest + SUSPENSION_TRAVEL
		var query := PhysicsRayQueryParameters3D.create(from, from + down * ray_len, WHEEL_MASK, [get_rid()])
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			w["grounded"] = false
			w["compression"] = 0.0
			var sn: Node3D = w["steer_node"]
			sn.position = mount
			continue
		var dist: float = from.distance_to(hit["position"])
		var compression := clampf(rest - dist, -0.1, SUSPENSION_TRAVEL)
		var contact: Vector3 = hit["position"]
		var point_vel := linear_velocity + angular_velocity.cross(contact - global_position)
		var rel := point_vel.dot(down)
		# F = k*x + c*compression_rate: the damper must push back while the
		# suspension is being compressed (rel > 0) and relax while it extends.
		var force := stiffness * compression + damping * rel
		force = clampf(force, 0.0, mass * 40.0)
		if force > 0.0:
			apply_force(up * force, contact - global_position)
		w["grounded"] = true
		w["compression"] = compression
		w["distance"] = dist
		var steer_node: Node3D = w["steer_node"]
		steer_node.position = mount
		var wheel_center := from + down * (dist - float(w["radius"]))
		var local := to_local(wheel_center)
		steer_node.position = local
		var spin_node: Node3D = w["spin_node"]
		spin_node.rotate_x((_forward_speed / maxf(0.1, float(w["radius"]))) * delta)
		if bool(w["steer"]):
			steer_node.rotation.y = -_steer_current

func _apply_drive(delta: float) -> void:
	# apply_force() does nothing on a sleeping body, so any driver input has to
	# wake the rigid body first or the car never moves from a standstill.
	if sleeping and (absf(_throttle) > 0.01 or _brake > 0.01 or _handbrake):
		sleeping = false
	var max_steer := deg_to_rad(spec.steering_degrees if spec else 32.0)
	var speed_ratio := clampf(absf(_forward_speed) / maxf(1.0, stats.get("top_speed", 200.0) / 3.6), 0.0, 1.0)
	var steer_target := _steer_input * max_steer * (1.0 - speed_ratio * 0.62)
	_steer_current = lerp(_steer_current, steer_target, clampf(delta * 9.0, 0.0, 1.0))

	var forward := -global_transform.basis.z
	var wheel_dir := forward.rotated(Vector3.UP, -_steer_current)
	var top_ms: float = float(stats.get("top_speed", 200.0)) / 3.6
	var power: float = float(stats.get("power", 120.0))
	var power_curve := clampf(1.0 - pow(clampf(maxf(_forward_speed, 0.0) / maxf(1.0, top_ms), 0.0, 1.0), 2.2), 0.0, 1.0)
	var engine_force := power * DRIVE_FORCE_PER_KW * _throttle * power_curve
	if _throttle < 0.0 and _forward_speed > 1.0:
		engine_force = 0.0
	var brake_force: float = float(stats.get("brake", 18.0)) * 900.0 * _brake
	var handbrake_force := mass * 14.0 if _handbrake else 0.0
	# engine_force is the total force at the contact patches, so it is split
	# across the driven wheels only (FWD and RWD used to get half the power).
	var drive_count := 0
	for w in _wheels:
		if bool(w["drive"]):
			drive_count += 1
	drive_count = maxi(1, drive_count)

	for w in _wheels:
		if not bool(w["grounded"]):
			continue
		var mount: Vector3 = w["mount"]
		var contact := to_global(mount)
		if bool(w["drive"]) and absf(engine_force) > 1.0:
			apply_force(wheel_dir * engine_force / float(drive_count), contact - global_position)
		var speed_sign := signf(_forward_speed)
		if absf(brake_force) > 0.0:
			apply_force(forward * -speed_sign * brake_force * 0.25, contact - global_position)
		if handbrake_force > 0.0:
			apply_force(forward * -speed_sign * handbrake_force * 0.25, contact - global_position)

	# Steering stabilisation: slight yaw assist so keyboard steering feels direct.
	if absf(_steer_current) > 0.01 and absf(_forward_speed) > 2.0:
		var assist := -_steer_current * _forward_speed * 180.0
		apply_torque(Vector3.UP * assist)

func _apply_lateral_grip() -> void:
	var up := Vector3.UP
	var forward := -global_transform.basis.z
	for w in _wheels:
		if not bool(w["grounded"]):
			continue
		var mount: Vector3 = w["mount"]
		var contact := to_global(mount)
		var wheel_dir := forward.rotated(up, -_steer_current) if bool(w["steer"]) else forward
		var wheel_right := wheel_dir.cross(up).normalized()
		var point_vel := linear_velocity + angular_velocity.cross(contact - global_position)
		var lat := point_vel.dot(wheel_right)
		var grip: float = float(stats.get("grip", 1.0))
		var grip_factor := 1.0
		if _handbrake and not bool(w["steer"]):
			grip_factor = 0.32
		var max_force := mass * 11.0 * grip
		var force := clampf(-lat * mass * 4.2 * grip * grip_factor, -max_force, max_force)
		apply_force(wheel_right * force, contact - global_position)

func _apply_drag() -> void:
	var speed := linear_velocity.length()
	if speed > 0.1:
		var drag := -linear_velocity.normalized() * speed * speed * 0.42
		apply_force(drag)
		apply_force(-global_transform.basis.y * speed * speed * 1.4)

func _update_gear_and_audio() -> void:
	var top_ms: float = float(stats.get("top_speed", 200.0)) / 3.6
	var gears: int = maxi(4, spec.gears if spec else 6)
	var ratio := clampf(absf(_forward_speed) / maxf(1.0, top_ms), 0.0, 1.0)
	_gear = clampi(int(ratio * gears) + (1 if _forward_speed >= 0 else -1), 1, gears)
	var gear_band := 1.0 / float(gears)
	var in_gear := fmod(ratio, gear_band) / gear_band
	_rpm = clampf(0.18 + in_gear * 0.82, 0.0, 1.0)
	if _engine_audio and _engine_audio.playing:
		_engine_audio.pitch_scale = lerp(_engine_audio.pitch_scale, 0.55 + _rpm * 1.5, 0.1)
		var target_db := -20.0 + _rpm * 9.0 + absf(_throttle) * 4.0
		_engine_audio.volume_db = lerp(_engine_audio.volume_db, target_db, 0.1)

func _on_body_entered(body: Node) -> void:
	var impact := _last_speed
	if impact < 5.0:
		return
	var damage := clampf((impact - 5.0) * 0.75, 0.0, 24.0)
	if vehicle_uid != "":
		Game.garage.add_damage(vehicle_uid, damage)
	Game.add_stat("crashes")
	if driver is PlayerController and driver.camera:
		driver.camera.add_shake(clampf(impact / 40.0, 0.1, 0.7))
	if body and body.is_in_group("pedestrian"):
		Game.wanted.report_crime(4)
	elif body and body.is_in_group("police"):
		Game.wanted.report_crime(1)
	if impact > 9.0:
		AudioMgr.play_3d("crash", global_position, -2.0, randf_range(0.85, 1.15))

func get_speed_kph() -> float:
	return absf(linear_velocity.length() * 3.6)

func get_gear() -> int:
	return _gear

func get_rpm() -> float:
	return _rpm

func interaction_text() -> String:
	if driver != null:
		return ""
	return "Press E to drive"

func interact(player: Node) -> void:
	request_enter(player)

func request_enter(player: Node) -> void:
	if driver != null:
		return
	if ai_driven:
		ai_driven = false
	driver = player
	if player is PlayerController:
		player.enter_vehicle(self)
		begin_driving()

func begin_driving() -> void:
	# Player camera is managed by the controller; AI vehicles keep their own.
	pass

func exit_vehicle() -> void:
	if driver == null:
		return
	var p := driver
	var side := global_transform.basis.x * 2.1
	var exit_pos := global_position + side + Vector3.UP * 0.1
	driver = null
	if p is PlayerController:
		p.exit_vehicle(self, exit_pos)
	_steer_current = 0.0
	_throttle = 0.0
	_brake = 0.0

func _unhandled_input(event: InputEvent) -> void:
	if driver is PlayerController and Game.state == Game.State.PLAYING:
		if event.is_action_pressed("interact"):
			exit_vehicle()
		elif event.is_action_pressed("horn"):
			AudioMgr.play_3d("horn", global_position, -4.0, 1.0)

func set_ai_input(throttle: float, steer: float, brake: float) -> void:
	_ai_input["throttle"] = clampf(throttle, -1.0, 1.0)
	_ai_input["steer"] = clampf(steer, -1.0, 1.0)
	_ai_input["brake"] = clampf(brake, 0.0, 1.0)

func set_ai_driven(on: bool) -> void:
	ai_driven = on
	if on:
		driver = null

func set_night(night: bool) -> void:
	_night = night
	for light in _headlights:
		light.light_energy = 2.2 if night else 0.0
	if _body_mat:
		_body_mat.metallic = 0.55 if not night else 0.7

func repair_visual() -> void:
	if _body_mat:
		_body_mat.albedo_color = paint

func stores_uid() -> String:
	return vehicle_uid
