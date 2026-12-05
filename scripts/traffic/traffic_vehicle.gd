class_name TrafficVehicle
extends CharacterBody3D
## Lightweight kinematic city car: lane following, traffic lights, hard braking
## for obstacles. Nearby traffic only; pooled by TrafficManager.

var manager: Node
var dir := Vector2i(1, 0)
var speed := 9.0
var target_center := Vector3.ZERO
var active := false
var _wheels: Array[MeshInstance3D] = []
var _speed_now := 0.0
var _body_mat: StandardMaterial3D

func configure(color: Color, big := false) -> void:
	_body_mat = StandardMaterial3D.new()
	_body_mat.albedo_color = color
	_body_mat.metallic = 0.3
	_body_mat.roughness = 0.45
	var scale := 1.0 if not big else 1.2
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.8, 0.65, 4.2) * scale
	body.mesh = bm
	body.material_override = _body_mat
	body.position.y = 0.65
	add_child(body)
	var cabin := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(1.55, 0.5, 2.0) * scale
	cabin.mesh = cm
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.05, 0.08, 0.11)
	glass.roughness = 0.15
	glass.metallic = 0.5
	cabin.material_override = glass
	cabin.position = Vector3(0, 1.15, 0.1)
	add_child(cabin)
	var wheel_geo := CylinderMesh.new()
	wheel_geo.top_radius = 0.32
	wheel_geo.bottom_radius = 0.32
	wheel_geo.height = 0.22
	var tyre := StandardMaterial3D.new()
	tyre.albedo_color = Color(0.04, 0.04, 0.05)
	for w in [[-0.8, -1.35], [0.8, -1.35], [-0.8, 1.35], [0.8, 1.35]]:
		var wheel := MeshInstance3D.new()
		wheel.mesh = wheel_geo
		wheel.material_override = tyre
		wheel.rotation.z = PI * 0.5
		wheel.position = Vector3(w[0] * scale, 0.34, w[1] * scale)
		add_child(wheel)
		_wheels.append(wheel)

func _ready() -> void:
	collision_layer = 16
	collision_mask = 1 | 2 | 4
	add_to_group("traffic")
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.8, 1.3, 4.2)
	cs.shape = shape
	cs.position.y = 0.7
	add_child(cs)

func activate(start: Vector3, direction: Vector2i, mgr: Node) -> void:
	manager = mgr
	dir = direction
	global_position = start
	active = true
	visible = true
	_speed_now = 0.0
	target_center = manager.next_intersection(start, direction)

func deactivate() -> void:
	active = false
	visible = false
	global_position = Vector3(0, -50, 0)

func _physics_process(delta: float) -> void:
	if not active or manager == null:
		return
	# Simulation levels: full detail near the player, throttled farther out.
	var pdist := global_position.distance_to(manager.player.global_position)
	if pdist > 120.0 and Engine.get_physics_frames() % 3 != 0:
		return
	if pdist > 70.0 and Engine.get_physics_frames() % 2 != 0:
		return
	var center := target_center
	var target: Vector3 = manager.lane_point(center, dir)
	var to_target := target - global_position
	to_target.y = 0.0
	if to_target.length() < 2.5:
		dir = manager.pick_direction(dir, center)
		target_center = center + Vector3(dir.x, 0, dir.y) * Data.ROAD_SPACING
		target = manager.lane_point(target_center, dir)
		to_target = target - global_position
		to_target.y = 0.0

	var dist_center := Vector2(global_position.x - center.x, global_position.z - center.z).length()
	var target_speed := 11.5
	if dist_center < 20.0:
		target_speed = 6.0
	if dist_center < 14.0 and manager.is_red_for(dir):
		target_speed = 0.0
	var ahead := global_position - global_transform.basis.z * 9.0
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.8, ahead + Vector3.UP * 0.8, 1 | 2 | 4 | 16)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		target_speed = 0.0
	_speed_now = move_toward(_speed_now, target_speed, 11.0 * delta)
	var desired := to_target.normalized() if to_target.length() > 0.1 else Vector3(dir.x, 0, dir.y)
	velocity = desired * _speed_now
	move_and_slide()
	if velocity.length() > 0.2:
		rotation.y = atan2(-velocity.x, -velocity.z)
	for w in _wheels:
		w.rotate_x(_speed_now / 0.32 * delta)

func distance_to(pos: Vector3) -> float:
	return global_position.distance_to(pos)
