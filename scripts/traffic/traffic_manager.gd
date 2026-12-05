class_name TrafficManager
extends Node3D
## City traffic: a fixed pool of kinematic cars, spawn/despawn by distance,
## lane graph derived from the global road grid, and a simple light cycle.

const TrafficScript = preload("res://scripts/traffic/traffic_vehicle.gd")

var player: Node3D
var cars: Array[TrafficVehicle] = []
var _active: Array[TrafficVehicle] = []
var _spawn_timer := 0.0
var _clock := 0.0

func setup(target: Node3D) -> void:
	player = target
	var colors := [Color(0.55, 0.56, 0.58), Color(0.1, 0.1, 0.12), Color(0.42, 0.12, 0.1), Color(0.12, 0.2, 0.34), Color(0.62, 0.6, 0.52), Color(0.2, 0.34, 0.26)]
	for i in Data.TRAFFIC_BUDGET:
		var car: TrafficVehicle = TrafficScript.new()
		car.configure(colors[i % colors.size()], i % 6 == 0)
		add_child(car)
		car.deactivate()
		cars.append(car)

func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	_clock = fmod(_clock + delta, 24.0)
	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn_timer = 0.55
		_maintain()

func _maintain() -> void:
	var player_pos := player.global_position
	for car in _active.duplicate():
		if not is_instance_valid(car) or car.distance_to(player_pos) > 300.0:
			car.deactivate()
			_active.erase(car)
	if _active.size() >= Data.TRAFFIC_BUDGET:
		return
	var car := _free_car()
	if car == null:
		return
	var spawn := _spawn_spot()
	if spawn.is_empty():
		return
	car.activate(spawn["pos"], spawn["dir"], self)
	_active.append(car)

func _free_car() -> TrafficVehicle:
	for car in cars:
		if not car.active:
			return car
	return null

func _spawn_spot() -> Dictionary:
	var p := player.global_position
	for attempt in 10:
		var angle := randf() * TAU
		var dist := randf_range(80.0, 190.0)
		var x := clampf(p.x + cos(angle) * dist, 30.0, 2470.0)
		var z := clampf(p.z + sin(angle) * dist, 30.0, 2470.0)
		var road := Data.nearest_road_point(Vector3(x, 0, z))
		if road.x < 20.0 or road.z < 20.0 or road.x > 2480.0 or road.z > 2480.0:
			continue
		var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
		var dir: Vector2i = dirs[randi() % dirs.size()]
		var pos := lane_point(road, dir)
		var blocked := false
		for other in _active:
			if other.global_position.distance_to(pos) < 18.0:
				blocked = true
				break
		if blocked:
			continue
		return {"pos": pos + Vector3(0, 0.1, 0), "dir": dir}
	return {}

func lane_point(center: Vector3, dir: Vector2i) -> Vector3:
	var off := 3.4
	if dir.x > 0:
		return Vector3(center.x, 0.0, center.z + off)
	elif dir.x < 0:
		return Vector3(center.x, 0.0, center.z - off)
	elif dir.y < 0:
		return Vector3(center.x + off, 0.0, center.z)
	else:
		return Vector3(center.x - off, 0.0, center.z)

func next_intersection(from: Vector3, dir: Vector2i) -> Vector3:
	var sx := roundf(from.x / Data.ROAD_SPACING) * Data.ROAD_SPACING
	var sz := roundf(from.z / Data.ROAD_SPACING) * Data.ROAD_SPACING
	if dir.x != 0:
		sx += dir.x * Data.ROAD_SPACING * 1.0
	else:
		sz += dir.y * Data.ROAD_SPACING * 1.0
	return Vector3(clampf(sx, 0.0, 2500.0), 0.0, clampf(sz, 0.0, 2500.0))

func pick_direction(current: Vector2i, at: Vector3) -> Vector2i:
	var options: Array[Vector2i] = []
	if at.x > 20.0: options.append(Vector2i(-1, 0))
	if at.x < 2480.0: options.append(Vector2i(1, 0))
	if at.z > 20.0: options.append(Vector2i(0, -1))
	if at.z < 2480.0: options.append(Vector2i(0, 1))
	options.erase(-current)
	if options.is_empty():
		return -current
	# Prefer going straight.
	if options.has(current) and randf() < 0.55:
		return current
	return options[randi() % options.size()]

func is_red_for(dir: Vector2i) -> bool:
	var ns := dir.y != 0
	if ns:
		return _clock >= 11.5 and _clock < 23.0
	return _clock >= 0.0 and _clock < 10.5 or _clock >= 23.5

func active_count() -> int:
	var n := 0
	for c in _active:
		if is_instance_valid(c) and c.active:
			n += 1
	return n
