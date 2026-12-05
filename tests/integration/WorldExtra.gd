extends Node
## Integration test: world / player / camera / sector-streaming slice
## (master plan tasks #3 player controller + camera, #5 city foundation, #6 world streaming).
##
## Boots scenes/world/world.tscn headless and verifies:
##   a) all 25 sector coords map onto a district declared in Data.DISTRICTS (all 7 used)
##   b) the player carries a current Camera3D on a collision-enabled SpringArm3D
##   c) teleporting across three distant sectors keeps <= 9 sectors loaded and every
##      active coord inside the stream radius of the player's sector
##   d) the number of sector nodes matches the active dictionary after each transition
##   e) loading the same coord twice (world.sectors._refresh() twice) never duplicates nodes
##   f) cleanup frees every sector node and the world leaves nothing behind
##
## Run: godot --headless --path . res://tests/integration/WorldExtra.tscn

const WorldScene = preload("res://scenes/world/world.tscn")
const WATCHDOG_SECONDS := 90.0
const SETTLE_FRAME_BUDGET := 300

var _passed := 0
var _failed := 0
var _failures: Array[String] = []
var _finished := false

func _ready() -> void:
	print("=== OUTLAW CITY / world extra ===")
	var vinfo: Dictionary = Engine.get_version_info()
	print("engine: %s" % str(vinfo.get("string", "unknown")))
	var guard := get_tree().create_timer(WATCHDOG_SECONDS)
	guard.timeout.connect(_on_watchdog)

	_data_checks()

	Game.new_game()
	var world = WorldScene.instantiate()
	add_child(world)
	await _frames(20)

	_check("world exposes a player and a SectorManager", world.player != null and is_instance_valid(world.player) and world.sectors != null)
	if world.player == null or world.sectors == null:
		_finish()
		return

	_camera_checks(world)
	var start_coord: Vector2i = Data.sector_of(world.player.global_position)
	var start_ok: bool = await _settle(world.sectors, start_coord)
	_check("the player's spawn sector is streamed in", start_ok and world.sectors.active.has(start_coord))

	await _streaming_checks(world)
	await _refresh_idempotence_checks(world)
	await _cleanup_checks(world)
	_finish()

func _finish() -> void:
	_finished = true
	print("=== RESULT: %d passed, %d failed ===" % [_passed, _failed])
	for f in _failures:
		print("FAILED: " + f)
	get_tree().quit(1 if _failed > 0 else 0)

func _on_watchdog() -> void:
	if _finished:
		return
	_finished = true
	print("FAIL: watchdog fired after %.0fs, the test did not finish" % WATCHDOG_SECONDS)
	print("=== RESULT: %d passed, %d failed (aborted by watchdog) ===" % [_passed, _failed])
	for f in _failures:
		print("FAILED: " + f)
	get_tree().quit(1)

# --- (a) data grid -> district mapping -------------------------------------

func _data_checks() -> void:
	_check("sector grid is 5x5 of 500 m sectors", Data.GRID_SIZE == 5 and Data.SECTOR_SIZE == 500.0, "GRID_SIZE=%d SECTOR_SIZE=%.1f" % [Data.GRID_SIZE, Data.SECTOR_SIZE])
	var declared_keys: Array = Data.DISTRICTS.keys()
	declared_keys.sort()
	var used: Dictionary = {}
	var counts: Dictionary = {}
	var unresolved: Array[String] = []
	var roundtrip_bad: Array[String] = []
	var total := 0
	for x in range(Data.GRID_SIZE):
		for z in range(Data.GRID_SIZE):
			total += 1
			var coord := Vector2i(x, z)
			var key: String = Data.district_at(coord)
			used[key] = true
			counts[key] = int(counts.get(key, 0)) + 1
			if not Data.DISTRICTS.has(key):
				unresolved.append("%d,%d->%s" % [x, z, key])
			var centre: Vector3 = Data.sector_origin(coord) + Vector3(Data.SECTOR_SIZE * 0.5, 0.0, Data.SECTOR_SIZE * 0.5)
			if Data.sector_of(centre) != coord or not Data.in_bounds(coord):
				roundtrip_bad.append("%d,%d" % [x, z])
	var used_keys: Array = used.keys()
	used_keys.sort()
	_check("all 25 sector coords resolve to a district in Data.DISTRICTS (%d checked)" % total, total == 25 and unresolved.is_empty(), "unresolved=" + ",".join(unresolved))
	_check("every Data.DISTRICTS key is used by the sector grid (%d keys)" % declared_keys.size(), used_keys == declared_keys, "declared=%s used=%s" % [str(declared_keys), str(used_keys)])
	_check("sector_of round-trips the centre of all 25 sectors", roundtrip_bad.is_empty(), "bad=" + ",".join(roundtrip_bad))
	print("  district counts: %s" % str(counts))

# --- (b) player camera rig -------------------------------------------------

func _camera_checks(world) -> void:
	var player = world.player
	var rig: Node = player.get_node_or_null("CameraRig")
	_check("camera rig is a child of the player named CameraRig", rig != null)
	var cam: Camera3D = null
	if rig != null and rig.has_method("get_camera"):
		cam = rig.get_camera()
	_check("camera rig exposes a Camera3D", cam != null and is_instance_valid(cam))
	_check("player controller holds a reference to the camera rig", rig != null and player.get("camera") == rig)
	_check("player camera is flagged current", cam != null and cam.current)
	_check("player camera is the viewport's active 3D camera", cam != null and get_viewport().get_camera_3d() == cam)
	var arm: SpringArm3D = _find_spring_arm(rig)
	_check("camera rig carries a SpringArm3D", arm != null)
	var mask := -1
	if arm != null:
		mask = arm.collision_mask
	_check("spring arm collision mask includes the world layer (mask=%d)" % mask, arm != null and mask != 0 and (mask & 1) != 0)
	_check("spring arm has a collision shape", arm != null and arm.shape != null)
	_check("camera rig owns exactly one Camera3D", _count_cameras(rig) == 1, "count=%d" % _count_cameras(rig))

# --- (c) + (d) streaming across distant sectors ----------------------------

func _streaming_checks(world) -> void:
	print("--- streaming ---")
	_check("stream radius is 1 sector", Data.STREAM_RADIUS == 1, "STREAM_RADIUS=%d" % Data.STREAM_RADIUS)
	# Corners (4-sector windows) at both extremes, then an interior sector (full
	# 9-sector window) so the maximum load is exercised in the same sequence.
	var targets: Array[Vector2i] = [Vector2i(0, 0), Vector2i(4, 4), Vector2i(2, 2)]
	for coord in targets:
		var centre: Vector3 = Data.sector_origin(coord) + Vector3(Data.SECTOR_SIZE * 0.5, 1.0, Data.SECTOR_SIZE * 0.5)
		world.player.teleport(centre, 0.0)
		var settled: bool = await _settle(world.sectors, coord)
		var player_coord: Vector2i = Data.sector_of(world.player.global_position)
		_check("teleport lands the player in sector %d,%d" % [coord.x, coord.y], player_coord == coord, "actual=%d,%d" % [player_coord.x, player_coord.y])
		_check("sector %d,%d streams in after teleport" % [coord.x, coord.y], settled and world.sectors.active.has(coord), "settled=%s active=%s" % [str(settled), str(_active_keys(world.sectors))])
		var count: int = world.sectors.active.size()
		_check("sector count stays <= 9 at %d,%d (got %d)" % [coord.x, coord.y, count], count <= 9)
		_check("sector count is non-zero at %d,%d" % [coord.x, coord.y], count > 0)
		var outside: Array[String] = []
		for c in world.sectors.active.keys():
			if maxi(absi(c.x - player_coord.x), absi(c.y - player_coord.y)) > Data.STREAM_RADIUS:
				outside.append("%d,%d" % [c.x, c.y])
		_check("every active sector is within radius %d of sector %d,%d" % [Data.STREAM_RADIUS, coord.x, coord.y], outside.is_empty(), "outside=" + ",".join(outside))
		var expected: Array[Vector2i] = _expected_window(player_coord)
		var active_keys: Array[String] = _active_keys(world.sectors)
		_check("active set equals the radius window at %d,%d (%d sectors)" % [coord.x, coord.y, expected.size()], active_keys == _window_keys(expected), "active=%s expected=%s" % [str(active_keys), str(_window_keys(expected))])
		var names: Array[String] = _sector_names(world.sectors)
		_check("sector node count equals active size at %d,%d (nodes=%d active=%d)" % [coord.x, coord.y, names.size(), count], names.size() == count)
		_check("no duplicate sector node names at %d,%d" % [coord.x, coord.y], _no_duplicate_names(names), "names=%s" % str(names))

# --- (e) repeated refresh of the same coords -------------------------------

func _refresh_idempotence_checks(world) -> void:
	print("--- repeated refresh ---")
	var coord := Vector2i(3, 3)
	var centre: Vector3 = Data.sector_origin(coord) + Vector3(Data.SECTOR_SIZE * 0.5, 1.0, Data.SECTOR_SIZE * 0.5)
	world.player.teleport(centre, 0.0)
	# Let SectorManager._process() adopt the new centre, then ask twice in a row
	# while the loads are still queued.
	await _frames(3)
	world.sectors._refresh()
	world.sectors._refresh()
	await _frames(1)
	var overlap: Array[String] = []
	for c in world.sectors.pending.keys():
		if world.sectors.active.has(c):
			overlap.append("%d,%d" % [c.x, c.y])
	_check("double _refresh never queues a coord that is already active", overlap.is_empty(), "overlap=" + ",".join(overlap))
	var in_flight: int = world.sectors.active.size() + world.sectors.pending_count()
	_check("double _refresh keeps in-flight work inside the 9-sector window", in_flight <= 9, "active=%d pending=%d" % [world.sectors.active.size(), world.sectors.pending_count()])

	var settled: bool = await _settle(world.sectors, coord)
	_check("sector %d,%d loads after the repeated refresh" % [coord.x, coord.y], settled and world.sectors.active.has(coord))
	var keys_before: Array[String] = _active_keys(world.sectors)
	var nodes_before: Array[String] = _sector_names(world.sectors)
	_check("one node per active coord after the first load", _one_node_per_coord(world.sectors), "active=%s nodes=%s" % [str(keys_before), str(nodes_before)])

	# Second load of the exact same coords.
	world.sectors._refresh()
	await _frames(2)
	world.sectors._refresh()
	await _frames(10)
	var keys_after: Array[String] = _active_keys(world.sectors)
	var nodes_after: Array[String] = _sector_names(world.sectors)
	_check("a second load of the same coords leaves the active set unchanged", keys_after == keys_before, "%s -> %s" % [str(keys_before), str(keys_after)])
	_check("a second load of the same coords leaves the sector node list unchanged", nodes_after == nodes_before, "%s -> %s" % [str(nodes_before), str(nodes_after)])
	_check("a second load of the same coords keeps one node per coord", _one_node_per_coord(world.sectors), "active=%s nodes=%s" % [str(keys_after), str(nodes_after)])
	_check("active sector count is still <= 9 after both loads (%d)" % keys_after.size(), keys_after.size() <= 9)

# --- (f) cleanup -----------------------------------------------------------

func _cleanup_checks(world) -> void:
	print("--- cleanup ---")
	var before: int = world.sectors.active.size()
	var nodes_before: int = world.sectors.get_child_count()
	world.sectors.shutdown()
	_check("sector shutdown clears the active set (had %d sectors)" % before, before > 0 and world.sectors.active.is_empty(), "active=%d" % world.sectors.active.size())
	await _frames(4)
	_check("sector shutdown frees every sector node (had %d)" % nodes_before, world.sectors.get_child_count() == 0, "children=%d" % world.sectors.get_child_count())
	var strays: Array[Node] = get_tree().get_root().find_children("Sector_*", "Node3D", true, false)
	_check("no Sector_* node survives shutdown", strays.is_empty(), "left=%d" % strays.size())
	world.queue_free()
	await _frames(4)
	var strays_after: Array[Node] = get_tree().get_root().find_children("Sector_*", "Node3D", true, false)
	_check("the world frees and leaves no sector nodes behind", not is_instance_valid(world) and strays_after.is_empty(), "valid=%s left=%d" % [str(is_instance_valid(world)), strays_after.size()])

# --- helpers ---------------------------------------------------------------

func _check(name: String, condition: bool, detail := "") -> void:
	if condition:
		_passed += 1
		print("OK: " + name)
	else:
		_failed += 1
		_failures.append(name)
		print("FAIL: " + name)
		if detail != "":
			print("  detail: " + detail)

func _settle(sectors, coord: Vector2i) -> bool:
	for i in range(SETTLE_FRAME_BUDGET):
		if sectors._center == coord and sectors.pending_count() == 0 and sectors.active.has(coord):
			await _frames(3)
			return true
		await get_tree().process_frame
	print("  settle stall: want=%d,%d centre=%s pending=%d active=%s" % [coord.x, coord.y, str(sectors._center), sectors.pending_count(), str(_active_keys(sectors))])
	return false

func _frames(n: int) -> void:
	for i in range(n):
		await get_tree().process_frame

func _expected_window(coord: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for dx in range(-Data.STREAM_RADIUS, Data.STREAM_RADIUS + 1):
		for dz in range(-Data.STREAM_RADIUS, Data.STREAM_RADIUS + 1):
			var c := coord + Vector2i(dx, dz)
			if Data.in_bounds(c):
				out.append(c)
	return out

func _window_keys(window: Array[Vector2i]) -> Array[String]:
	var out: Array[String] = []
	for c in window:
		out.append("%d,%d" % [c.x, c.y])
	out.sort()
	return out

func _active_keys(sectors) -> Array[String]:
	var out: Array[String] = []
	for c in sectors.active.keys():
		out.append("%d,%d" % [c.x, c.y])
	out.sort()
	return out

func _sector_names(sectors) -> Array[String]:
	var out: Array[String] = []
	for child in sectors.get_children():
		out.append(str(child.name))
	out.sort()
	return out

func _no_duplicate_names(names: Array[String]) -> bool:
	var seen: Dictionary = {}
	for n in names:
		if seen.has(n):
			return false
		seen[n] = true
	return true

func _one_node_per_coord(sectors) -> bool:
	if sectors.get_child_count() != sectors.active.size():
		return false
	var counts: Dictionary = {}
	for child in sectors.get_children():
		var key := str(child.name)
		counts[key] = int(counts.get(key, 0)) + 1
	for coord in sectors.active.keys():
		if int(counts.get("Sector_%d_%d" % [coord.x, coord.y], 0)) != 1:
			return false
	return true

func _find_spring_arm(node: Node) -> SpringArm3D:
	if node == null:
		return null
	for child in node.get_children():
		if child is SpringArm3D:
			return child
		var found: SpringArm3D = _find_spring_arm(child)
		if found != null:
			return found
	return null

func _count_cameras(node: Node) -> int:
	if node == null:
		return 0
	var count := 0
	for child in node.get_children():
		if child is Camera3D:
			count += 1
		count += _count_cameras(child)
	return count
