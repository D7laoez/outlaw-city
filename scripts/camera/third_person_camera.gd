class_name ThirdPersonCamera
extends Node3D
## Free-look third-person camera with spring-arm collision, vehicle mode,
## FOV speed response, shake and gamepad support.

enum Mode { ON_FOOT, VEHICLE }

var target: Node3D
var mode: Mode = Mode.ON_FOOT
var yaw := 0.0
var pitch := -0.12
var sensitivity := 0.22
var shake := 0.0
var distance := 3.6

var _yaw_node: Node3D
var _pitch_node: Node3D
var _arm: SpringArm3D
var _camera: Camera3D
var _height := 1.55
var _target_distance := 3.6
var _target_fov := 72.0
var _base_fov := 72.0

func setup(owner_player: Node3D) -> void:
	target = owner_player
	top_level = true
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	_yaw_node = Node3D.new()
	add_child(_yaw_node)
	_pitch_node = Node3D.new()
	_yaw_node.add_child(_pitch_node)
	_arm = SpringArm3D.new()
	_arm.spring_length = 3.6
	_arm.margin = 0.12
	_arm.collision_mask = 1 | 32
	_arm.shape = SphereShape3D.new()
	(_arm.shape as SphereShape3D).radius = 0.28
	_pitch_node.add_child(_arm)
	_camera = Camera3D.new()
	_camera.fov = 72.0
	_camera.near = 0.08
	_camera.far = Settings.view_distance
	_arm.add_child(_camera)
	_camera.current = true
	_base_fov = Settings.fov
	_target_fov = Settings.fov
	_apply_transform()

func _process(delta: float) -> void:
	if target == null or not is_instance_valid(target):
		return
	_update_look(delta)
	var desired_height := 1.55
	var desired_dist := 3.6
	if mode == Mode.VEHICLE:
		desired_height = 1.25
		desired_dist = 5.2
	_height = lerp(_height, desired_height, delta * 6.0)
	_target_distance = lerp(_target_distance, desired_dist, delta * 5.0)
	_arm.spring_length = _target_distance
	global_position = target.global_position + Vector3.UP * _height
	_apply_transform()

	var speed_factor := 0.0
	if mode == Mode.VEHICLE and target.has_method("get_speed_kph"):
		speed_factor = clampf(target.get_speed_kph() / 220.0, 0.0, 1.0)
	_target_fov = Settings.fov + speed_factor * 12.0
	_camera.fov = lerp(_camera.fov, _target_fov, delta * 3.0)
	if shake > 0.01:
		shake = maxf(0.0, shake - delta * 1.6)
		var s := shake * 0.12
		_camera.h_offset = randf_range(-s, s)
		_camera.v_offset = randf_range(-s, s)
	else:
		_camera.h_offset = 0.0
		_camera.v_offset = 0.0

func _update_look(delta: float) -> void:
	var auto_align := false
	if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		if mode == Mode.ON_FOOT:
			auto_align = true
	var stick := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if stick.length() > 0.05:
		yaw -= stick.x * delta * 2.6
		pitch -= stick.y * delta * (2.0 if not Settings.invert_y else -2.0)
		auto_align = false
	pitch = clampf(pitch, -1.15, 0.55)
	if auto_align and mode == Mode.ON_FOOT:
		var moving := Input.get_vector("move_left", "move_right", "move_forward", "move_back").length() > 0.1
		if moving:
			var desired := target.rotation.y
			yaw = lerp_angle(yaw, desired, delta * 1.6)

func _apply_transform() -> void:
	_yaw_node.rotation.y = yaw
	_pitch_node.rotation.x = pitch

func _input(event: InputEvent) -> void:
	if Game.state != Game.State.PLAYING:
		return
	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		var rel: Vector2 = event.relative
		yaw -= rel.x * Settings.mouse_sensitivity * 0.06
		var dy := rel.y * Settings.mouse_sensitivity * 0.06
		pitch += dy if Settings.invert_y else -dy
		pitch = clampf(pitch, -1.15, 0.55)

func set_target(node: Node3D) -> void:
	target = node

func set_mode(m: Mode) -> void:
	mode = m
	if m == Mode.VEHICLE:
		_target_distance = 5.2
	else:
		_target_distance = 3.6

func get_camera() -> Camera3D:
	return _camera

func get_look_basis() -> Basis:
	return Basis(Vector3.UP, yaw)

func add_shake(amount: float) -> void:
	if Settings.camera_shake:
		shake = clampf(shake + amount, 0.0, 1.0)

func snap_to_target() -> void:
	if target:
		global_position = target.global_position + Vector3.UP * _height
