class_name SectorBuilder
extends Node3D
## Turns a generated layout into renderable MultiMeshes and collision. Runs on
## the main thread; layout computation happens on a worker.

var coord: Vector2i
var district := ""
var _state: Dictionary = {}

static var _box: BoxMesh
static var _cyl: CylinderMesh
static var _sphere: SphereMesh

func build(layout: Dictionary) -> void:
	coord = layout["coord"]
	district = layout["district"]
	# Buildings, slabs, markings and lamps are laid out in world coordinates,
	# so the per-sector ground must be offset to the same world position.
	var origin: Vector3 = layout.get("origin", Vector3(coord.x * Data.SECTOR_SIZE, 0.0, coord.y * Data.SECTOR_SIZE))
	_ensure_shared_meshes()

	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(Data.SECTOR_SIZE, Data.SECTOR_SIZE)
	ground.mesh = plane
	ground.material_override = CityGenerator.road_material()
	ground.position = origin + Vector3(Data.SECTOR_SIZE * 0.5, 0.0, Data.SECTOR_SIZE * 0.5)
	add_child(ground)

	var ground_body := StaticBody3D.new()
	ground_body.collision_layer = 1
	var gs := CollisionShape3D.new()
	var gshape := BoxShape3D.new()
	gshape.size = Vector3(Data.SECTOR_SIZE, 0.4, Data.SECTOR_SIZE)
	gs.shape = gshape
	gs.position = origin + Vector3(Data.SECTOR_SIZE * 0.5, -0.2, Data.SECTOR_SIZE * 0.5)
	ground_body.add_child(gs)
	add_child(ground_body)

	var collision := StaticBody3D.new()
	collision.collision_layer = 1
	add_child(collision)

	# Sidewalk slabs.
	var slab_xforms: Array[Transform3D] = []
	for s in layout["slabs"]:
		slab_xforms.append(Transform3D(Basis().scaled(s["size"]), s["pos"]))
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = s["size"]
		cs.shape = shape
		cs.position = s["pos"]
		collision.add_child(cs)
	_multimesh(self, _box, CityGenerator.walk_material(), slab_xforms, false)

	# Buildings + their collision boxes.
	var b_xforms: Array[Transform3D] = []
	var b_colors: Array[Color] = []
	var mesh := _box
	for b in layout["buildings"]:
		var size: Vector3 = b["size"]
		b_xforms.append(Transform3D(Basis().scaled(size), b["pos"]))
		b_colors.append(b["color"])
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		cs.shape = shape
		cs.position = b["pos"]
		collision.add_child(cs)
	_multimesh(self, mesh, CityGenerator.building_material(), b_xforms, true, b_colors)

	# Lane markings.
	var m_xforms: Array[Transform3D] = []
	for m in layout["markings"]:
		m_xforms.append(Transform3D(Basis().scaled(m["size"]), m["pos"]))
	var mark_mat := StandardMaterial3D.new()
	mark_mat.albedo_color = Color(0.72, 0.71, 0.66)
	mark_mat.roughness = 0.9
	mark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_multimesh(self, _box, mark_mat, m_xforms, false)

	# Lamps: pole + emissive head, no real light per lamp (pooled in world).
	var lamp_xforms: Array[Transform3D] = []
	var head_xforms: Array[Transform3D] = []
	for l in layout["lamps"]:
		var base: Vector3 = l["pos"]
		lamp_xforms.append(Transform3D(Basis().scaled(Vector3(0.16, 6.0, 0.16)), base))
		head_xforms.append(Transform3D(Basis().scaled(Vector3(0.55, 0.16, 0.26)), base + Vector3(0, 3.0, 0)))
	var pole_mat := StandardMaterial3D.new()
	pole_mat.albedo_color = Color(0.16, 0.16, 0.18)
	pole_mat.roughness = 0.6
	pole_mat.metallic = 0.5
	_multimesh(self, _box, pole_mat, lamp_xforms, false)
	_multimesh(self, _box, CityGenerator.lamp_material(), head_xforms, false)

	_build_street_details(layout)

	# Parks with trees.
	var trunk_x: Array[Transform3D] = []
	var leaf_x: Array[Transform3D] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("trees_%d_%d" % [coord.x, coord.y])
	for p in layout["parks"]:
		var patch := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = p["size"]
		patch.mesh = pm
		patch.material_override = CityGenerator.grass_material()
		patch.position = p["pos"]
		add_child(patch)
		var center: Vector3 = p["pos"]
		for t in int(p["trees"]):
			var tp := center + Vector3(rng.randf_range(-18, 18), 0, rng.randf_range(-18, 18))
			trunk_x.append(Transform3D(Basis().scaled(Vector3(0.25, 2.8, 0.25)), tp + Vector3(0, 1.4, 0)))
			var leaf_scale := rng.randf_range(1.6, 2.6)
			leaf_x.append(Transform3D(Basis().scaled(Vector3(leaf_scale, leaf_scale * 0.85, leaf_scale)), tp + Vector3(0, 3.4, 0)))
	var trunk_mat := StandardMaterial3D.new()
	trunk_mat.albedo_color = Color(0.19, 0.14, 0.10)
	trunk_mat.roughness = 1.0
	_multimesh(self, _cyl, trunk_mat, trunk_x, false)
	var leaf_mat := StandardMaterial3D.new()
	leaf_mat.albedo_color = Color(0.14, 0.24, 0.12)
	leaf_mat.roughness = 1.0
	_multimesh(self, _sphere, leaf_mat, leaf_x, false)

	# Harbor water.
	if layout["water"]:
		var water := MeshInstance3D.new()
		var wp := PlaneMesh.new()
		wp.size = Vector2(375.0, Data.SECTOR_SIZE)
		water.mesh = wp
		water.material_override = CityGenerator.water_material()
		water.position = Vector3(2312.5, 0.03, origin.z + 250.0)
		add_child(water)

func _build_street_details(layout: Dictionary) -> void:
	# Rooftop AC units, water tanks and antennas plus sidewalk furniture. All
	# batched into a handful of MultiMeshes so the detail is nearly free.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("details_%d_%d" % [coord.x, coord.y])
	var ac_x: Array[Transform3D] = []
	var tank_x: Array[Transform3D] = []
	var mast_x: Array[Transform3D] = []
	for b in layout["buildings"]:
		var pos: Vector3 = b["pos"]
		var size: Vector3 = b["size"]
		var roof := pos.y + size.y * 0.5
		var slots := clampi(int(size.x * size.z / 260.0), 1, 3)
		for k in slots:
			var ox := rng.randf_range(-size.x * 0.28, size.x * 0.28)
			var oz := rng.randf_range(-size.z * 0.28, size.z * 0.28)
			var ac_size := Vector3(rng.randf_range(1.6, 2.6), rng.randf_range(0.55, 0.95), rng.randf_range(1.0, 1.8))
			ac_x.append(Transform3D(Basis().scaled(ac_size), Vector3(pos.x + ox, roof + ac_size.y * 0.5 + 0.05, pos.z + oz)))
		if size.y > 18.0 and rng.randf() < 0.7:
			var tank_p := Vector3(pos.x + rng.randf_range(-size.x * 0.25, size.x * 0.25), roof + 1.3, pos.z + rng.randf_range(-size.z * 0.25, size.z * 0.25))
			tank_x.append(Transform3D(Basis().scaled(Vector3(1.8, 2.2, 1.8)), tank_p))
		if size.y > 30.0:
			var mast_p := Vector3(pos.x, roof + 2.4, pos.z)
			mast_x.append(Transform3D(Basis().scaled(Vector3(0.12, 4.8, 0.12)), mast_p))
	# Benches, planters and bins along the sidewalk edges.
	var bench_x: Array[Transform3D] = []
	var planter_x: Array[Transform3D] = []
	var bin_x: Array[Transform3D] = []
	for s in layout["slabs"]:
		var sp: Vector3 = s["pos"]
		var ss: Vector3 = s["size"]
		var top := sp.y + ss.y * 0.5
		for side in [-1, 1]:
			var bx: float = sp.x + side * ss.x * 0.36
			for k in 2:
				var bz := sp.z + (float(k) - 0.5) * ss.z * 0.45
				bench_x.append(Transform3D(Basis().scaled(Vector3(0.62, 0.42, 1.85)), Vector3(bx, top + 0.21, bz)))
			var px: float = sp.x + side * ss.x * 0.3
			var pz := sp.z + rng.randf_range(-ss.z * 0.3, ss.z * 0.3)
			planter_x.append(Transform3D(Basis().scaled(Vector3(0.95, 0.7, 0.95)), Vector3(px, top + 0.35, pz)))
			bin_x.append(Transform3D(Basis().scaled(Vector3(0.55, 0.95, 0.55)), Vector3(sp.x + side * ss.x * 0.4, top + 0.47, sp.z + rng.randf_range(-ss.z * 0.35, ss.z * 0.35))))
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.32, 0.34, 0.36)
	metal.roughness = 0.55
	metal.metallic = 0.55
	var tank_mat := StandardMaterial3D.new()
	tank_mat.albedo_color = Color(0.38, 0.30, 0.22)
	tank_mat.roughness = 0.9
	var bench_mat := StandardMaterial3D.new()
	bench_mat.albedo_color = Color(0.30, 0.21, 0.14)
	bench_mat.roughness = 0.85
	var planter_mat := StandardMaterial3D.new()
	planter_mat.albedo_color = Color(0.22, 0.30, 0.20)
	planter_mat.roughness = 0.95
	_multimesh(self, _box, metal, ac_x, false)
	_multimesh(self, _cyl, tank_mat, tank_x, false)
	_multimesh(self, _cyl, metal, mast_x, false)
	_multimesh(self, _box, bench_mat, bench_x, false)
	_multimesh(self, _cyl, planter_mat, planter_x, false)
	_multimesh(self, _cyl, metal, bin_x, false)

func _multimesh(parent: Node3D, mesh: Mesh, material: Material, xforms: Array[Transform3D], use_colors := false, colors: Array[Color] = []) -> void:
	if xforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.use_colors = use_colors
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		if use_colors and i < colors.size():
			mm.set_instance_color(i, colors[i])
	var inst := MultiMeshInstance3D.new()
	inst.multimesh = mm
	inst.material_override = material
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if material == CityGenerator.building_material() else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(inst)

func _ensure_shared_meshes() -> void:
	if _box == null:
		_box = BoxMesh.new()
		_box.size = Vector3(1, 1, 1)
	if _cyl == null:
		_cyl = CylinderMesh.new()
		_cyl.top_radius = 0.5
		_cyl.bottom_radius = 0.5
		_cyl.height = 1.0
	if _sphere == null:
		_sphere = SphereMesh.new()
		_sphere.radius = 0.5
		_sphere.height = 1.0

func get_state() -> Dictionary:
	return {"coord": [coord.x, coord.y], "district": district, "state": _state.duplicate(true)}

func set_state(data: Dictionary) -> void:
	_state = data.get("state", {}).duplicate(true)
