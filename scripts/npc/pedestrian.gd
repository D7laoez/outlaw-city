class_name Pedestrian
extends CharacterBody3D
## Sidewalk pedestrian on a block-perimeter route. Pooled, distance-gated and
## reactive to fast vehicles.

var manager: Node
var waypoints: Array[Vector3] = []
var index := 0
var active := false
var threat := Vector3.ZERO
var flee := 0.0
var speed := 1.35

var _legs: Array[MeshInstance3D] = []
var _phase := 0.0

func _ready() -> void:
	collision_layer = 8
	collision_mask = 1
	add_to_group("pedestrian")
	var shape := CapsuleShape3D.new()
	shape.radius = 0.3
	shape.height = 1.65
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position.y = 0.85
	add_child(cs)
	_build_visual()

func _build_visual() -> void:
	var jacket_colors := [Color(0.16, 0.18, 0.22), Color(0.32, 0.2, 0.16), Color(0.2, 0.26, 0.32), Color(0.4, 0.36, 0.28), Color(0.24, 0.2, 0.26)]
	var col: Color = jacket_colors[randi() % jacket_colors.size()]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.9
	var torso := MeshInstance3D.new()
	var tm := CapsuleMesh.new()
	tm.radius = 0.26
	tm.height = 0.86
	torso.mesh = tm
	torso.material_override = mat
	torso.position.y = 1.08
	add_child(torso)
	var head := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.16
	hm.height = 0.32
	head.mesh = hm
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.66, 0.5, 0.38)
	skin.roughness = 0.8
	head.material_override = skin
	head.position.y = 1.72
	add_child(head)
	var leg_mat := StandardMaterial3D.new()
	leg_mat.albedo_color = Color(0.1, 0.11, 0.14)
	for x in [-0.12, 0.12]:
		var leg := MeshInstance3D.new()
		var lm := BoxMesh.new()
		lm.size = Vector3(0.16, 0.72, 0.2)
		leg.mesh = lm
		leg.material_override = leg_mat
		leg.position = Vector3(x, 0.4, 0)
		add_child(leg)
		_legs.append(leg)

func activate(pos: Vector3, path: Array[Vector3], mgr: Node) -> void:
	manager = mgr
	global_position = pos
	waypoints = path.duplicate()
	index = 0
	active = true
	visible = true
	flee = 0.0
	speed = randf_range(1.1, 1.7)

func deactivate() -> void:
	active = false
	visible = false
	global_position = Vector3(0, -80, 0)

func _physics_process(delta: float) -> void:
	if not active or manager == null:
		return
	if global_position.distance_to(manager.player.global_position) > 160.0:
		return
	# Distance LOD: distant walkers update at 1/2 or 1/3 rate.
	var pdist := global_position.distance_to(manager.player.global_position)
	if pdist > 110.0 and Engine.get_physics_frames() % 3 != 0:
		return
	if pdist > 60.0 and Engine.get_physics_frames() % 2 != 0:
		return
	var target_speed := speed
	var target: Vector3
	if flee > 0.0:
		flee -= delta
		target = global_position + (global_position - threat).normalized() * 8.0
		target_speed = 4.2
	else:
		if waypoints.is_empty():
			return
		target = waypoints[index]
		if global_position.distance_to(target) < 1.8:
			index = (index + 1) % waypoints.size()
			target = waypoints[index]
	var dir := target - global_position
	dir.y = 0
	if dir.length() > 0.1:
		velocity = dir.normalized() * target_speed
		rotation.y = atan2(-velocity.x, -velocity.z)
	else:
		velocity = Vector3.ZERO
	move_and_slide()
	_phase += delta * target_speed * 5.0
	_legs[0].rotation.x = sin(_phase) * 0.6
	_legs[1].rotation.x = -sin(_phase) * 0.6

func scare(threat_pos: Vector3) -> void:
	threat = threat_pos
	flee = 2.2

func interaction_text() -> String:
	return "Press E to talk"

func interact(_player: Node) -> void:
	var lines := [
		"Nobody knows who runs the harbor. That's the point.",
		"Race nights bring money and trouble in equal measure.",
		"They say the Hills circuit pays enough to retire. Nobody has.",
		"Watch the traffic on the core loop. Lights don't stop for racers.",
		"My cousin works at Ironline. Ask for Mara.",
		"Buy low, sell high, never park in the industrial zone after dark.",
	]
	Game.notify(lines[randi() % lines.size()], "info")
