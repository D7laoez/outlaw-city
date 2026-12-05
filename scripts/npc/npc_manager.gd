class_name NPCManager
extends Node3D
## Pedestrian pool. Spawns on sidewalk rings around nearby blocks, keeps a
## distance budget, and feeds vehicle threats to nearby walkers.

const PedScript = preload("res://scripts/npc/pedestrian.gd")

var player: Node3D
var peds: Array[Pedestrian] = []
var _active: Array[Pedestrian] = []
var _timer := 0.0
var _threat_timer := 0.0

func setup(target: Node3D) -> void:
	player = target
	for i in Data.NPC_BUDGET:
		var ped: Pedestrian = PedScript.new()
		add_child(ped)
		ped.deactivate()
		peds.append(ped)

func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	_timer -= delta
	if _timer <= 0.0:
		_timer = 0.6
		_maintain()
	_threat_timer -= delta
	if _threat_timer <= 0.0:
		_threat_timer = 0.35
		_check_threats()

func _maintain() -> void:
	var ref := player.global_position
	for p in _active.duplicate():
		if not is_instance_valid(p) or p.global_position.distance_to(ref) > 230.0:
			p.deactivate()
			_active.erase(p)
	if _active.size() >= Data.NPC_BUDGET:
		return
	var free := _free_ped()
	if free == null:
		return
	var spawn := _spawn_path()
	if spawn.is_empty():
		return
	free.activate(spawn["pos"], spawn["path"], self)
	_active.append(free)

func _free_ped() -> Pedestrian:
	for p in peds:
		if not p.active:
			return p
	return null

func _spawn_path() -> Dictionary:
	var p := player.global_position
	for attempt in 8:
		var ang := randf() * TAU
		var dist := randf_range(45.0, 150.0)
		var bx := int(floor((p.x + cos(ang) * dist) / Data.ROAD_SPACING))
		var bz := int(floor((p.z + sin(ang) * dist) / Data.ROAD_SPACING))
		var center := Vector3(bx * Data.ROAD_SPACING + Data.ROAD_SPACING * 0.5, 0.16, bz * Data.ROAD_SPACING + Data.ROAD_SPACING * 0.5)
		if center.x < 30 or center.z < 30 or center.x > 2470 or center.z > 2470:
			continue
		var half := (Data.ROAD_SPACING - Data.ROAD_WIDTH - Data.SIDEWALK_WIDTH * 2.0) * 0.5 - 2.0
		var path: Array[Vector3] = [
			center + Vector3(-half, 0, -half),
			center + Vector3(half, 0, -half),
			center + Vector3(half, 0, half),
			center + Vector3(-half, 0, half),
		]
		var edge := randi() % 4
		var t := randf()
		var a: Vector3 = path[edge]
		var b: Vector3 = path[(edge + 1) % 4]
		return {"pos": a.lerp(b, t), "path": path}
	return {}

func _check_threats() -> void:
	if not is_instance_valid(player):
		return
	var vehicle = player.get("current_vehicle")
	if vehicle == null:
		return
	if vehicle.get_speed_kph() < 22.0:
		return
	var vpos: Vector3 = vehicle.global_position
	for p in _active:
		if is_instance_valid(p) and p.global_position.distance_to(vpos) < 11.0:
			p.scare(vpos)

func active_count() -> int:
	var n := 0
	for p in _active:
		if is_instance_valid(p) and p.active:
			n += 1
	return n
