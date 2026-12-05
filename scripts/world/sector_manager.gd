class_name SectorManager
extends Node3D
## 500m sector streaming around the player. Layouts are computed on worker
## threads; scene construction is meshed on the main thread. Sectors are never
## doubled up, and state is captured before unload.

const BuilderScript = preload("res://scripts/world/sector_builder.gd")

var player: Node3D
var active: Dictionary = {}
var pending: Dictionary = {}
var layouts: Dictionary = {}
var states: Dictionary = {}
var _center := Vector2i(-999, -999)
var _build_budget := 2
# Worker tasks do not hand their return value back through
# wait_for_task_completion() on this engine build, so finished layouts are
# parked here behind a mutex instead.
var _results: Dictionary = {}
var _results_mutex := Mutex.new()

func setup(target: Node3D) -> void:
	player = target
	var c := Data.sector_of(player.global_position)
	_center = c
	# Load the player's own sector immediately so there is ground under foot.
	_build_now(c)
	_refresh()

func _process(_delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	var c := Data.sector_of(player.global_position)
	if c != _center:
		_center = c
		EventBus.sector_changed.emit(c)
		_refresh()
	_pump()

func _refresh() -> void:
	var wanted: Dictionary = {}
	for dx in range(-Data.STREAM_RADIUS, Data.STREAM_RADIUS + 1):
		for dz in range(-Data.STREAM_RADIUS, Data.STREAM_RADIUS + 1):
			var coord := _center + Vector2i(dx, dz)
			if Data.in_bounds(coord):
				wanted[coord] = true
	for coord in active.keys():
		if not wanted.has(coord):
			_unload(coord)
	for coord in wanted.keys():
		if not active.has(coord) and not pending.has(coord):
			_request(coord)

func _request(coord: Vector2i) -> void:
	if pending.has(coord):
		return
	var id := WorkerThreadPool.add_task(_generate_layout.bind(coord), false, "city_sector")
	pending[coord] = id

func _generate_layout(coord: Vector2i) -> void:
	var layout := CityGenerator.compute_layout(coord)
	_results_mutex.lock()
	_results[coord] = layout
	_results_mutex.unlock()

func _pump() -> void:
	var built := 0
	for coord in pending.keys():
		var id: int = pending[coord]
		if not WorkerThreadPool.is_task_completed(id):
			continue
		WorkerThreadPool.wait_for_task_completion(id)
		_results_mutex.lock()
		var layout = _results.get(coord)
		_results.erase(coord)
		_results_mutex.unlock()
		pending.erase(coord)
		if typeof(layout) == TYPE_DICTIONARY and _within_window(coord):
			_build(layout)
			built += 1
		if built >= _build_budget:
			break

func _within_window(coord: Vector2i) -> bool:
	return absi(coord.x - _center.x) <= Data.STREAM_RADIUS and absi(coord.y - _center.y) <= Data.STREAM_RADIUS

func _build_now(coord: Vector2i) -> void:
	var layout := CityGenerator.compute_layout(coord)
	_build(layout)

func _build(layout: Dictionary) -> void:
	var coord: Vector2i = layout["coord"]
	if active.has(coord):
		return
	var sector = BuilderScript.new()
	sector.name = "Sector_%d_%d" % [coord.x, coord.y]
	sector.build(layout)
	add_child(sector)
	if states.has(coord):
		sector.set_state(states[coord])
	active[coord] = sector
	layouts[coord] = layout
	EventBus.sector_loaded.emit(coord)

func _unload(coord: Vector2i) -> void:
	if not active.has(coord):
		return
	var sector = active[coord]
	if is_instance_valid(sector):
		states[coord] = sector.get_state()
		sector.queue_free()
	active.erase(coord)
	if not _within_cache(coord):
		layouts.erase(coord)
	EventBus.sector_unloaded.emit(coord)
	_prune_cache()

func _within_cache(coord: Vector2i) -> bool:
	return absi(coord.x - _center.x) <= Data.CACHE_RADIUS and absi(coord.y - _center.y) <= Data.CACHE_RADIUS

func _prune_cache() -> void:
	for coord in layouts.keys():
		if not active.has(coord) and not _within_cache(coord):
			layouts.erase(coord)

func sector_count() -> int:
	return active.size()

func pending_count() -> int:
	return pending.size()

func district() -> String:
	return Data.district_at(_center)

func shutdown() -> void:
	for coord in pending.keys():
		var id: int = pending[coord]
		WorkerThreadPool.wait_for_task_completion(id)
	pending.clear()
	_results_mutex.lock()
	_results.clear()
	_results_mutex.unlock()
	for coord in active.keys():
		var sector = active[coord]
		if is_instance_valid(sector):
			states[coord] = sector.get_state()
			sector.queue_free()
	active.clear()
