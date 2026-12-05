extends Node
## End-to-end system test: traffic, pedestrians, police response and a full race
## (countdown, checkpoints, laps, finish, rewards) in the real world scene.
##
## Run: godot --headless --path . res://tests/integration/SystemsTest.tscn

const WorldScene = preload("res://scenes/world/world.tscn")

var _passed := 0
var _failed := 0
var _failures: Array[String] = []

func _ready() -> void:
	print("=== OUTLAW CITY / systems test ===")
	Game.new_game()
	var world = WorldScene.instantiate()
	add_child(world)
	await get_tree().create_timer(1.2).timeout

	_check("traffic system exists", world.traffic != null)
	_check("npc system exists", world.npcs != null)
	_check("race system exists", world.race != null)
	_check("police system exists", world.police != null)
	await get_tree().create_timer(2.5).timeout
	_check("traffic cars are active", world.traffic.active_count() > 0)
	_check("pedestrians are active", world.npcs.active_count() > 0)

	# Enter the player car.
	var vehicle = world.player_vehicle
	world.player.teleport(vehicle.global_position + Vector3(2, 0.3, 0), 0.0)
	await get_tree().create_timer(0.2).timeout
	vehicle.request_enter(world.player)
	await get_tree().create_timer(0.2).timeout
	_check("player is driving", world.player.current_vehicle == vehicle)

	# Race.
	var money_before: int = Game.money
	var started: bool = world.race.start_race("downtown_loop")
	_check("race registers", started)
	_check("race enters countdown", world.race.state == world.race.State.COUNTDOWN)
	_check("checkpoints built", world.race.current_checkpoints().size() == 4)
	await get_tree().create_timer(4.0).timeout
	_check("countdown ends and race runs", world.race.state == world.race.State.RACING)

	# Teleport through two laps of four checkpoints (physically legal positions).
	var laps: int = world.race.race_laps
	for lap in laps:
		for i in world.race.current_checkpoints().size():
			var cp: Vector3 = world.race.current_checkpoints()[i]
			vehicle.global_position = cp + Vector3(0, 0.8, 0)
			vehicle.linear_velocity = Vector3.ZERO
			await get_tree().create_timer(0.12).timeout
	await get_tree().create_timer(0.6).timeout
	# The results modal pauses the tree; close it so the rest of the checks run.
	if world.ui and world.ui.results:
		world.ui.close_results()
		await get_tree().create_timer(0.2).timeout
	_check("race finishes after the final lap", world.race.state == world.race.State.FINISHED)
	_check("final position is valid", world.race.final_position >= 1 and world.race.final_position <= 4)
	_check("race pays a reward", Game.money > money_before)
	_check("race counted once", int(Game.stats.get("races_run", 0)) == 1)
	_check("player car is not left frozen", vehicle.freeze == false)

	# Police response.
	Game.wanted.report_crime(5)
	_check("crime raises wanted level", Game.wanted.level >= 3)
	await get_tree().create_timer(5.5).timeout
	_check("police units spawn", world.police.unit_count() > 0)
	Game.wanted.clear()
	await get_tree().create_timer(2.5).timeout
	_check("police units despawn after clearing", world.police.unit_count() == 0)

	world.queue_free()
	await get_tree().create_timer(0.2).timeout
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
