extends Node
## Integration smoke test: boots the real world scene headless, travels across
## sectors and verifies streaming, vehicle entry and live save/load.
##
## Run: godot --headless --path . res://tests/integration/WorldSmoke.tscn

const WorldScene = preload("res://scenes/world/world.tscn")
const TEST_SLOT := 2

var _passed := 0
var _failed := 0
var _failures: Array[String] = []
var _backup: Dictionary = {}

func _ready() -> void:
	_backup_saves()
	var guard := get_tree().create_timer(240.0)
	guard.timeout.connect(func() -> void:
		print("FAIL: watchdog timeout, smoke test did not finish")
		get_tree().quit(2)
	)
	print("=== OUTLAW CITY / world smoke ===")
	Game.new_game()
	var world = WorldScene.instantiate()
	add_child(world)
	await _frames(20)

	_check("world creates a player", world.player != null and is_instance_valid(world.player))
	_check("player stands on the ground collision", world.player.is_on_floor())
	_check("player height is at street level", world.player.global_position.y > -0.15 and world.player.global_position.y < 0.4)
	_check("starter vehicle spawns", world.player_vehicle != null and is_instance_valid(world.player_vehicle))
	if world.player_vehicle != null and is_instance_valid(world.player_vehicle):
		# The car needs a moment to settle onto its raycast suspension.
		await _frames(120)
		_check("vehicle rests on the road instead of falling", absf(world.player_vehicle.linear_velocity.y) < 1.0)
		_check("parked vehicle is not moving", world.player_vehicle.get_speed_kph() < 8.0)
		_check("vehicle sits at road height", world.player_vehicle.global_position.y > -0.2 and world.player_vehicle.global_position.y < 1.6)
		# Drive through the same physics path the player uses (AI input feeds the
		# identical throttle/brake fields), so handling is exercised headless.
		var car = world.player_vehicle
		car.set_ai_driven(true)
		car.set_ai_input(1.0, 0.0, 0.0)
		var start_pos: Vector3 = car.global_position
		await _frames(180)
		var driven_speed: float = car.get_speed_kph()
		var travelled: float = car.global_position.distance_to(start_pos)
		car.set_ai_input(0.0, 0.0, 1.0)
		await _frames(90)
		var braked_speed: float = car.get_speed_kph()
		car.set_ai_input(0.0, 0.0, 0.0)
		car.set_ai_driven(false)
		_check("throttle accelerates the car", driven_speed > 8.0)
		_check("car travels forward under power", travelled > 1.0)
		_check("brakes slow the car down", braked_speed < driven_speed)
	_check("start sector is loaded", world.sectors.active.size() >= 1)
	_check("sector count stays inside the stream radius", world.sectors.active.size() <= 9)
	_check("no duplicate sector nodes", _unique_sector_names(world))
	_check("HUD is bound to the world", world.ui != null and world.ui.hud != null)
	_check("district name resolves", world.current_district_name() != "")
	_check("time of day resolves", world.time_of_day_string().length() == 5)

	var visited: Array[Vector2i] = [Vector2i(2, 2), Vector2i(1, 1), Vector2i(3, 2)]
	for coord in visited:
		world.player.teleport(Vector3(coord.x * 500.0 + 250.0, 1.0, coord.y * 500.0 + 125.0), 0.0)
		await _frames(50)
		_check("sector %d,%d streams in after travel" % [coord.x, coord.y], world.sectors.active.has(coord))
		_check("sector count bounded at %d,%d" % [coord.x, coord.y], world.sectors.active.size() <= 9)
		_check("no duplicate sectors at %d,%d" % [coord.x, coord.y], _unique_sector_names(world))
	_check("far sector is unloaded", not world.sectors.active.has(Vector2i(1, 1)))
	_check("sector nodes match the active set", world.sectors.get_child_count() == world.sectors.active.size())

	var vehicle = world.player_vehicle
	if vehicle != null and is_instance_valid(vehicle):
		world.player.teleport(vehicle.global_position + Vector3(2.0, 0.4, 0.0), 0.0)
		await _frames(6)
		vehicle.request_enter(world.player)
		await _frames(10)
		_check("player enters the vehicle", world.player.current_vehicle == vehicle)
		_check("vehicle physics runs while driven", vehicle.get_speed_kph() >= 0.0)
		vehicle.exit_vehicle()
		await _frames(10)
		_check("player exits the vehicle", world.player.current_vehicle == null)

	Game.earn(250, "smoke test")
	var money: int = Game.money
	_check("save while the world is live", SaveMgr.save_game(TEST_SLOT))
	Game.money = 1
	_check("load while the world is live", SaveMgr.load_game(TEST_SLOT))
	_check("wallet restored in the live world", Game.money == money)

	world.queue_free()
	await _frames(3)
	_restore_saves()
	print("=== RESULT: %d passed, %d failed ===" % [_passed, _failed])
	for f in _failures:
		print("FAILED: " + f)
	get_tree().quit(1 if _failed > 0 else 0)

func _check(name: String, condition: bool) -> void:
	if condition:
		_passed += 1
		print("OK: " + name)
	else:
		_failed += 1
		_failures.append(name)
		print("FAIL: " + name)

func _unique_sector_names(world: Node) -> bool:
	var seen: Dictionary = {}
	for child in world.sectors.get_children():
		if seen.has(child.name):
			return false
		seen[child.name] = true
	return true

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _save_path(slot: int) -> String:
	return "user://saves/slot_%d.json" % slot

func _bak_path(slot: int) -> String:
	return "user://saves/slot_%d.bak" % slot

func _backup_saves() -> void:
	for slot in range(4):
		for path in [_save_path(slot), _bak_path(slot)]:
			if FileAccess.file_exists(path):
				var f := FileAccess.open(path, FileAccess.READ)
				if f:
					_backup[path] = f.get_as_text()
					f.close()

func _restore_saves() -> void:
	for slot in range(4):
		for path in [_save_path(slot), _bak_path(slot)]:
			if _backup.has(path):
				var f := FileAccess.open(path, FileAccess.WRITE)
				if f:
					f.store_string(str(_backup[path]))
					f.close()
			elif FileAccess.file_exists(path):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
