class_name PlayerController
extends CharacterBody3D
## Third-person character controller with a readable procedural animation
## state machine, vehicle entry/exit and raycast interaction.

const WALK_SPEED := 4.2
const RUN_SPEED := 6.4
const SPRINT_SPEED := 9.4
const ACCEL := 14.0
const AIR_ACCEL := 4.0
const JUMP_VELOCITY := 5.6
const GRAVITY := 22.0

var camera: ThirdPersonCamera
var current_vehicle: Node = null
var move_state := "IDLE"
var speed := 0.0

var _visual: Node3D
var _body_mesh: MeshInstance3D
var _head: MeshInstance3D
var _leg_l: MeshInstance3D
var _leg_r: MeshInstance3D
var _arm_l: MeshInstance3D
var _arm_r: MeshInstance3D
var _anim_phase := 0.0
var _interaction_target: Node = null
var _prompt_text := ""
var _capsule: CollisionShape3D
var _char_model: Node3D
var _char_ap: AnimationPlayer

func _ready() -> void:
	add_to_group("player")
	collision_layer = 2
	collision_mask = 1 | 4 | 8 | 16 | 32
	floor_max_angle = deg_to_rad(50)
	floor_snap_length = 0.35
	_build_body()
	_build_character_model()
	camera = ThirdPersonCamera.new()
	camera.name = "CameraRig"
	camera.setup(self)
	add_child(camera)
	EventBus.player_spawned.emit(self)

func _build_body() -> void:
	var shape := CapsuleShape3D.new()
	shape.radius = 0.34
	shape.height = 1.75
	_capsule = CollisionShape3D.new()
	_capsule.shape = shape
	_capsule.position.y = 0.9
	add_child(_capsule)

	_visual = Node3D.new()
	_visual.position.y = 0.0
	add_child(_visual)

	var jacket := StandardMaterial3D.new()
	jacket.albedo_color = Color(0.16, 0.18, 0.22)
	jacket.roughness = 0.75
	var denim := StandardMaterial3D.new()
	denim.albedo_color = Color(0.12, 0.14, 0.19)
	denim.roughness = 0.9
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.62, 0.46, 0.34)
	skin.roughness = 0.8

	_body_mesh = MeshInstance3D.new()
	var torso := CapsuleMesh.new()
	torso.radius = 0.32
	torso.height = 0.95
	_body_mesh.mesh = torso
	_body_mesh.material_override = jacket
	_body_mesh.position.y = 1.18
	_visual.add_child(_body_mesh)

	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.19
	head_mesh.height = 0.38
	_head = MeshInstance3D.new()
	_head.mesh = head_mesh
	_head.material_override = skin
	_head.position.y = 1.78
	_visual.add_child(_head)

	var cap := MeshInstance3D.new()
	var cap_mesh := CylinderMesh.new()
	cap_mesh.top_radius = 0.2
	cap_mesh.bottom_radius = 0.2
	cap_mesh.height = 0.08
	cap.mesh = cap_mesh
	var cap_mat := StandardMaterial3D.new()
	cap_mat.albedo_color = Color(0.55, 0.13, 0.1)
	cap.material_override = cap_mat
	cap.position.y = 1.9
	_visual.add_child(cap)

	var leg_geo := BoxMesh.new()
	leg_geo.size = Vector3(0.19, 0.78, 0.22)
	_leg_l = MeshInstance3D.new()
	_leg_l.mesh = leg_geo
	_leg_l.material_override = denim
	_leg_l.position = Vector3(-0.13, 0.48, 0)
	_visual.add_child(_leg_l)
	_leg_r = MeshInstance3D.new()
	_leg_r.mesh = leg_geo
	_leg_r.material_override = denim
	_leg_r.position = Vector3(0.13, 0.48, 0)
	_visual.add_child(_leg_r)

	var arm_geo := BoxMesh.new()
	arm_geo.size = Vector3(0.15, 0.62, 0.16)
	_arm_l = MeshInstance3D.new()
	_arm_l.mesh = arm_geo
	_arm_l.material_override = jacket
	_arm_l.position = Vector3(-0.42, 1.2, 0)
	_visual.add_child(_arm_l)
	_arm_r = MeshInstance3D.new()
	_arm_r.mesh = arm_geo
	_arm_r.material_override = jacket
	_arm_r.position = Vector3(0.42, 1.2, 0)
	_visual.add_child(_arm_r)

func _build_character_model() -> void:
	var model_path := "res://assets/characters/kenney/character-medium.glb"
	if not ResourceLoader.exists(model_path):
		return
	var scene: PackedScene = load(model_path)
	var model: Node3D = scene.instantiate()
	model.name = "CharacterMedium"
	model.scale = Vector3.ONE * 0.46
	model.rotation.y = PI
	_visual.add_child(model)
	# Hide the primitive stand-in geometry; keep it as a fallback if the model
	# ever fails to import.
	for child in _visual.get_children():
		if child != model and child is MeshInstance3D:
			(child as MeshInstance3D).visible = false
	_char_model = model
	_char_ap = AnimationPlayer.new()
	_char_ap.name = "CharacterAnimations"
	model.add_child(_char_ap)
	var lib := AnimationLibrary.new()
	for anim_name in ["idle", "walk", "run", "jump"]:
		var path := "res://assets/characters/kenney/%s.glb" % anim_name
		if not ResourceLoader.exists(path):
			continue
		var src_scene: PackedScene = load(path)
		var src: Node = src_scene.instantiate()
		var src_ap := _find_animation_player(src)
		if src_ap:
			for clip in src_ap.get_animation_list():
				if str(clip).begins_with("0"):
					continue
				var anim: Animation = src_ap.get_animation(clip).duplicate(true)
				if str(clip) == "Jump":
					anim.loop_mode = Animation.LOOP_NONE
				lib.add_animation(clip, anim)
		src.free()
	_char_ap.add_animation_library("", lib)
	if _char_ap.has_animation("Idle"):
		_char_ap.play("Idle")

func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for child in node.get_children():
		var found := _find_animation_player(child)
		if found:
			return found
	return null

func _physics_process(delta: float) -> void:
	if current_vehicle != null:
		return
	var input_vec := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var cam_basis := camera.get_look_basis()
	var direction := (cam_basis.x * input_vec.x + (-cam_basis.z) * (-input_vec.y))
	if direction.length() > 1.0:
		direction = direction.normalized()
	var sprinting := Input.is_action_pressed("sprint") and input_vec.y < -0.1
	var target_speed := WALK_SPEED
	if direction.length() < 0.05:
		target_speed = 0.0
	elif sprinting:
		target_speed = SPRINT_SPEED
	else:
		target_speed = RUN_SPEED

	var accel := ACCEL if is_on_floor() else AIR_ACCEL
	var target := direction * target_speed
	velocity.x = move_toward(velocity.x, target.x, accel * delta)
	velocity.z = move_toward(velocity.z, target.z, accel * delta)

	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif Input.is_action_just_pressed("jump"):
		velocity.y = JUMP_VELOCITY
		move_state = "JUMP"

	move_and_slide()
	speed = Vector2(velocity.x, velocity.z).length()

	if direction.length() > 0.1:
		var target_yaw := atan2(-direction.x, -direction.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, clampf(delta * 10.0, 0.0, 1.0))

	_update_animation(delta, direction.length() > 0.05, sprinting)
	_update_interaction()

func _update_animation(delta: float, moving: bool, sprinting: bool) -> void:
	var new_state := "IDLE"
	if not is_on_floor():
		new_state = "JUMP"
	elif moving:
		if sprinting and speed > RUN_SPEED + 0.4:
			new_state = "SPRINT"
		elif speed > WALK_SPEED + 0.5:
			new_state = "RUN"
		else:
			new_state = "WALK"
	if new_state != move_state:
		move_state = new_state
	if _char_ap and _char_ap.has_animation("Idle"):
		_update_model_animation(sprinting)
		return
	var stride := 0.0
	match move_state:
		"WALK": stride = 5.0
		"RUN": stride = 8.5
		"SPRINT": stride = 11.0
	if stride > 0.0:
		_anim_phase += delta * stride
	var swing := sin(_anim_phase) * clampf(speed / SPRINT_SPEED, 0.0, 1.0)
	_leg_l.rotation.x = swing * 0.8
	_leg_r.rotation.x = -swing * 0.8
	_arm_l.rotation.x = -swing * 0.6
	_arm_r.rotation.x = swing * 0.6
	var bob := absf(sin(_anim_phase * 2.0)) * 0.035 * clampf(speed / RUN_SPEED, 0.0, 1.0)
	_visual.position.y = bob
	if move_state == "JUMP":
		_leg_l.rotation.x = 0.35
		_leg_r.rotation.x = -0.25
		_arm_l.rotation.x = -0.6
		_arm_r.rotation.x = -0.6
	_body_mesh.rotation.x = lerp(_body_mesh.rotation.x, 0.06 if move_state == "SPRINT" else 0.0, delta * 6.0)

func _update_model_animation(sprinting: bool) -> void:
	_visual.position.y = 0.0
	var want := "Idle"
	match move_state:
		"WALK": want = "Walk"
		"RUN", "SPRINT": want = "Run"
		"JUMP": want = "Jump"
	if not _char_ap.has_animation(want):
		want = "Idle"
	if _char_ap.current_animation != want:
		_char_ap.play(want, 0.18)
	if want == "Walk":
		_char_ap.speed_scale = clampf(speed / 4.2, 0.7, 1.35)
	elif want == "Run":
		_char_ap.speed_scale = clampf(speed / (9.4 if sprinting else 6.4), 0.8, 1.4)
	else:
		_char_ap.speed_scale = 1.0

func _update_interaction() -> void:
	var target: Node = null
	var text := ""
	var space := get_world_3d().direct_space_state
	var cam := camera.get_camera()
	var from := cam.global_position
	var to := from - cam.global_transform.basis.z * 5.0
	var query := PhysicsRayQueryParameters3D.create(from, to, 1 | 4 | 8 | 32 | 64, [get_rid()])
	var hit := space.intersect_ray(query)
	if hit:
		var collider = hit.get("collider")
		if collider and collider.has_method("interaction_text"):
			target = collider
			text = collider.interaction_text()
	if target == null:
		var nearest := _nearest_vehicle()
		if nearest:
			target = nearest
			text = "Press E to drive"
	if target != _interaction_target:
		_interaction_target = target
		_prompt_text = text
		if target:
			EventBus.interaction_available.emit(text, target)
		else:
			EventBus.interaction_cleared.emit()

func _nearest_vehicle() -> Node:
	var best: Node = null
	var best_d := 3.2
	for v in get_tree().get_nodes_in_group("vehicles"):
		if v == current_vehicle or not is_instance_valid(v):
			continue
		if v.get("driver") != null:
			continue
		var d := global_position.distance_to(v.global_position)
		if d < best_d:
			best = v
			best_d = d
	return best

func _unhandled_input(event: InputEvent) -> void:
	if current_vehicle != null or Game.state != Game.State.PLAYING:
		return
	if event.is_action_pressed("interact"):
		if _interaction_target and is_instance_valid(_interaction_target) and _interaction_target.has_method("interact"):
			_interaction_target.interact(self)

func enter_vehicle(vehicle: Node) -> void:
	current_vehicle = vehicle
	_visual.visible = false
	_capsule.disabled = true
	collision_layer = 0
	collision_mask = 0
	camera.set_target(vehicle)
	camera.set_mode(ThirdPersonCamera.Mode.VEHICLE)
	EventBus.player_entered_vehicle.emit(vehicle)
	EventBus.interaction_cleared.emit()
	_interaction_target = null

func exit_vehicle(vehicle: Node, exit_position: Vector3) -> void:
	global_position = exit_position + Vector3.UP * 0.2
	velocity = Vector3.ZERO
	current_vehicle = null
	_visual.visible = true
	_capsule.disabled = false
	collision_layer = 2
	collision_mask = 1 | 4 | 8 | 16 | 32
	camera.set_target(self)
	camera.set_mode(ThirdPersonCamera.Mode.ON_FOOT)
	EventBus.player_exited_vehicle.emit(vehicle)

func teleport(pos: Vector3, yaw := 0.0) -> void:
	global_position = pos
	rotation.y = yaw
	velocity = Vector3.ZERO
	if camera:
		camera.global_position = pos + Vector3.UP * 1.55

func is_driving() -> bool:
	return current_vehicle != null

func prompt() -> String:
	return _prompt_text
