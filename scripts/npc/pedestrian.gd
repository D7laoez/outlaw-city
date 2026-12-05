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
var _prim: Array[MeshInstance3D] = []
var _char_model: Node3D
var _anim: AnimationPlayer
static var _char_lib: AnimationLibrary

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
	_prim.append(torso)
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
	_prim.append(head)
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
		_prim.append(leg)
	_build_character_model()

func _build_character_model() -> void:
	var names := ["character-medium", "character-feminine", "character-large", "character-small"]
	var model_name: String = names[randi() % names.size()]
	var path := "res://assets/characters/kenney/%s.glb" % model_name
	if not ResourceLoader.exists(path):
		return
	var model: Node3D = (load(path) as PackedScene).instantiate()
	var height := _tree_height(model)
	model.scale = Vector3.ONE * (1.72 / maxf(height, 0.1))
	model.rotation.y = PI
	add_child(model)
	for p in _prim:
		p.visible = false
	_char_model = model
	_anim = AnimationPlayer.new()
	model.add_child(_anim)
	_anim.add_animation_library("", _character_library().duplicate(true))
	if _anim.has_animation("Walk"):
		_anim.play("Walk")
		_anim.speed_scale = randf_range(0.9, 1.15)

static func _character_library() -> AnimationLibrary:
	if _char_lib != null:
		return _char_lib
	_char_lib = AnimationLibrary.new()
	for anim_name in ["idle", "walk", "run"]:
		var path := "res://assets/characters/kenney/%s.glb" % anim_name
		if not ResourceLoader.exists(path):
			continue
		var src: Node = (load(path) as PackedScene).instantiate()
		var ap := _find_ap(src)
		if ap:
			for clip in ap.get_animation_list():
				if str(clip).begins_with("0"):
					continue
				_char_lib.add_animation(clip, ap.get_animation(clip).duplicate(true))
		src.free()
	return _char_lib

static func _find_ap(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for child in node.get_children():
		var found := _find_ap(child)
		if found:
			return found
	return null

static func _tree_height(root: Node) -> float:
	var total := AABB()
	var first := true
	for m in _tree_meshes(root):
		var a: AABB = m.get_aabb()
		a.position += m.position
		if first:
			total = a
			first = false
		else:
			total = total.merge(a)
	return total.size.y if not first else 3.7

static func _tree_meshes(node: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if node is MeshInstance3D:
		out.append(node)
	for child in node.get_children():
		out.append_array(_tree_meshes(child))
	return out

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
	if _anim:
		var want := "Run" if flee > 0.0 else "Walk"
		if not _anim.has_animation(want):
			want = "Walk"
		if _anim.current_animation != want:
			_anim.play(want, 0.2)
		_anim.speed_scale = clampf(target_speed / (4.2 if flee > 0.0 else 1.35), 0.75, 1.5)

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
