class_name CityGenerator
extends RefCounted

# Layout generation runs on worker threads, so it must never touch the Data
# autoload node. The script class below exposes the same tables statically.
const DataScript = preload("res://scripts/core/data_registry.gd")
## Deterministic, thread-safe sector layout generation. Pure data only: no
## scene-tree work happens off the main thread.

static var _building_mat: StandardMaterial3D
static var _road_mat: StandardMaterial3D
static var _walk_mat: StandardMaterial3D
static var _lamp_mat: StandardMaterial3D
static var _water_mat: StandardMaterial3D
static var _grass_mat: StandardMaterial3D

static func compute_layout(coord: Vector2i) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("novara_%d_%d" % [coord.x, coord.y])
	var district := DataScript.district_at(coord)
	var info: Dictionary = DataScript.district(district)
	var origin := Vector3(coord.x * DataScript.SECTOR_SIZE, 0, coord.y * DataScript.SECTOR_SIZE)
	var layout := {
		"coord": coord, "district": district, "origin": origin,
		"buildings": [], "slabs": [], "parks": [], "lamps": [], "markings": [],
		"water": false,
	}
	if district == "harbor" and coord.x * 500 >= 2000:
		layout["water"] = true

	var block_start := coord.x * 4
	var block_start_z := coord.y * 4
	for bx in range(block_start, block_start + 4):
		for bz in range(block_start_z, block_start_z + 4):
			var center := Vector3(bx * DataScript.ROAD_SPACING + DataScript.ROAD_SPACING * 0.5, 0, bz * DataScript.ROAD_SPACING + DataScript.ROAD_SPACING * 0.5)
			if layout["water"] and center.x > 2125.0:
				continue
			var block_size := DataScript.ROAD_SPACING - DataScript.ROAD_WIDTH - DataScript.SIDEWALK_WIDTH * 2.0
			layout["slabs"].append({"pos": Vector3(center.x, 0.075, center.z), "size": Vector3(block_size, 0.15, block_size)})

			var park_chance := 0.06
			match district:
				"residential": park_chance = 0.18
				"suburbs": park_chance = 0.22
				"luxury": park_chance = 0.12
				"harbor": park_chance = 0.04
				"industrial": park_chance = 0.08
			if rng.randf() < park_chance:
				layout["parks"].append({"pos": Vector3(center.x, 0.16, center.z), "size": Vector3(block_size - 6, 0.02, block_size - 6), "trees": rng.randi_range(3, 7)})
				continue

			var cell := block_size * 0.5
			var placed := 0
			var max_place := 3 if district == "downtown" else 2
			for cx in 2:
				for cz in 2:
					if placed >= max_place:
						continue
					if rng.randf() > float(info["density"]):
						continue
					var px := center.x - cell * 0.5 + cx * cell
					var pz := center.z - cell * 0.5 + cz * cell
					var w := cell - rng.randf_range(6.0, 11.0)
					var d := cell - rng.randf_range(6.0, 11.0)
					var floors := rng.randi_range(int(info["floors"][0]), int(info["floors"][1]))
					var extra := 0.0
					if district == "luxury" and rng.randf() < 0.2:
						extra = rng.randf_range(20.0, 40.0)
					var h := floors * 3.25 + extra
					var palette: Array = info["palette"]
					var base: Color = palette[rng.randi() % palette.size()]
					var shade := rng.randf_range(-0.05, 0.05)
					var col := Color(clampf(base.r + shade, 0.0, 1.0), clampf(base.g + shade, 0.0, 1.0), clampf(base.b + shade, 0.0, 1.0))
					layout["buildings"].append({
						"pos": Vector3(px, h * 0.5 + 0.15, pz),
						"size": Vector3(w, h, d), "color": col,
					})
					placed += 1
			if placed == 0 and not layout["water"]:
				var px := center.x
				var pz := center.z
				var h2 := rng.randi_range(3, 8) * 3.25
				var palette2: Array = info["palette"]
				layout["buildings"].append({
					"pos": Vector3(px, h2 * 0.5 + 0.15, pz),
					"size": Vector3(block_size * 0.55, h2, block_size * 0.55),
					"color": palette2[rng.randi() % palette2.size()],
				})

	# Lane markings, snapped to the global road grid.
	for j in range(coord.y * 4, coord.y * 4 + 5):
		var z := j * DataScript.ROAD_SPACING
		var x0 := coord.x * DataScript.SECTOR_SIZE
		for k in range(13):
			var x := x0 + 6.0 + k * 38.0
			layout["markings"].append({"pos": Vector3(x, 0.012, z), "size": Vector3(9.0, 0.01, 0.16)})
	for i in range(coord.x * 4, coord.x * 4 + 5):
		var x := i * DataScript.ROAD_SPACING
		var z0 := coord.y * DataScript.SECTOR_SIZE
		for k in range(13):
			var z := z0 + 6.0 + k * 38.0
			layout["markings"].append({"pos": Vector3(x, 0.012, z), "size": Vector3(0.16, 0.01, 9.0)})

	# Street lamps on intersection corners.
	for i in range(coord.x * 4, coord.x * 4 + 4):
		for j in range(coord.y * 4, coord.y * 4 + 4):
			var ix := i * DataScript.ROAD_SPACING + DataScript.ROAD_SPACING
			var iz := j * DataScript.ROAD_SPACING + DataScript.ROAD_SPACING
			if layout["water"] and ix > 2125.0:
				continue
			var off := 9.5
			layout["lamps"].append({"pos": Vector3(ix - off, 3.0, iz - off)})
	return layout

static func building_material() -> StandardMaterial3D:
	if _building_mat:
		return _building_mat
	_building_mat = StandardMaterial3D.new()
	_building_mat.albedo_texture = _window_texture()
	_building_mat.vertex_color_use_as_albedo = true
	_building_mat.uv1_triplanar = true
	_building_mat.uv1_scale = Vector3(0.12, 0.08, 0.12)
	_building_mat.roughness = 1.0
	_building_mat.metallic = 0.12
	var n := _tex("res://assets/textures/polyhaven/rectangular_facade_tiles_nor_gl_2k.jpg")
	if n:
		_building_mat.normal_texture = n
		_building_mat.normal_enabled = true
		_building_mat.normal_scale = 0.55
	var r := _tex("res://assets/textures/polyhaven/rectangular_facade_tiles_rough_2k.jpg")
	if r:
		_building_mat.roughness_texture = r
	_building_mat.emission_enabled = true
	_building_mat.emission = Color(0.55, 0.42, 0.25)
	_building_mat.emission_energy_multiplier = 0.12
	return _building_mat

static func _tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null

static func _window_texture() -> ImageTexture:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.62, 0.62, 0.62))
	for row in 4:
		for col in 4:
			var x := 4 + col * 15
			var y := 4 + row * 15
			var lit := (row + col) % 7 == 0
			var c := Color(0.88, 0.7, 0.42) if lit else Color(0.12, 0.14, 0.18)
			for yy in 8:
				for xx in 9:
					img.set_pixel(x + xx, y + yy, c)
	return ImageTexture.create_from_image(img)

static func road_material() -> StandardMaterial3D:
	if _road_mat:
		return _road_mat
	_road_mat = StandardMaterial3D.new()
	_road_mat.albedo_color = Color(0.10, 0.105, 0.12)
	_road_mat.roughness = 0.86
	_road_mat.metallic = 0.05
	var diff := _tex("res://assets/textures/polyhaven/asphalt_01_diff_2k.jpg")
	if diff:
		_road_mat.albedo_texture = diff
		_road_mat.albedo_color = Color.WHITE
		_road_mat.uv1_triplanar = true
		_road_mat.uv1_scale = Vector3(0.16, 0.16, 0.16)
		_road_mat.roughness = 1.0
		var n := _tex("res://assets/textures/polyhaven/asphalt_01_nor_gl_2k.jpg")
		if n:
			_road_mat.normal_texture = n
			_road_mat.normal_enabled = true
			_road_mat.normal_scale = 0.7
		var r := _tex("res://assets/textures/polyhaven/asphalt_01_rough_2k.jpg")
		if r:
			_road_mat.roughness_texture = r
	return _road_mat

static func walk_material() -> StandardMaterial3D:
	if _walk_mat:
		return _walk_mat
	_walk_mat = StandardMaterial3D.new()
	_walk_mat.albedo_color = Color(0.34, 0.34, 0.35)
	_walk_mat.roughness = 0.95
	var diff := _tex("res://assets/textures/polyhaven/concrete_pavement_02_diff_2k.jpg")
	if diff:
		_walk_mat.albedo_texture = diff
		_walk_mat.albedo_color = Color.WHITE
		_walk_mat.uv1_triplanar = true
		_walk_mat.uv1_scale = Vector3(0.25, 0.25, 0.25)
		_walk_mat.roughness = 1.0
		var n := _tex("res://assets/textures/polyhaven/concrete_pavement_02_nor_gl_2k.jpg")
		if n:
			_walk_mat.normal_texture = n
			_walk_mat.normal_enabled = true
			_walk_mat.normal_scale = 0.8
		var r := _tex("res://assets/textures/polyhaven/concrete_pavement_02_rough_2k.jpg")
		if r:
			_walk_mat.roughness_texture = r
	return _walk_mat

static func lamp_material() -> StandardMaterial3D:
	if _lamp_mat:
		return _lamp_mat
	_lamp_mat = StandardMaterial3D.new()
	_lamp_mat.albedo_color = Color(1.0, 0.83, 0.56)
	_lamp_mat.emission_enabled = true
	_lamp_mat.emission = Color(1.0, 0.74, 0.38)
	_lamp_mat.emission_energy_multiplier = 3.0
	return _lamp_mat

static func water_material() -> StandardMaterial3D:
	if _water_mat:
		return _water_mat
	_water_mat = StandardMaterial3D.new()
	_water_mat.albedo_color = Color(0.05, 0.11, 0.14)
	_water_mat.metallic = 0.45
	_water_mat.roughness = 0.08
	return _water_mat

static func grass_material() -> StandardMaterial3D:
	if _grass_mat:
		return _grass_mat
	_grass_mat = StandardMaterial3D.new()
	_grass_mat.albedo_color = Color(0.16, 0.24, 0.14)
	_grass_mat.roughness = 1.0
	return _grass_mat
