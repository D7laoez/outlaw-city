extends Node
## Temporary diagnostic: prints sector stream state after each teleport.

const WorldScene = preload("res://scenes/world/world.tscn")

func _ready() -> void:
	Game.new_game()
	var w = WorldScene.instantiate()
	add_child(w)
	await _frames(30)
	print("[PROBE] start center=", w.sectors._center, " active=", w.sectors.active.keys(), " pending=", w.sectors.pending.size())
	for c in [Vector2i(2, 2), Vector2i(1, 1), Vector2i(3, 2)]:
		w.player.teleport(Vector3(c.x * 500.0 + 250.0, 1.0, c.y * 500.0 + 125.0), 0.0)
		await _frames(50)
		print("[PROBE] after ", c, " sector_of=", Data.sector_of(w.player.global_position), " center=", w.sectors._center, " active=", w.sectors.active.keys(), " pending=", w.sectors.pending.size(), " nodes=", w.sectors.get_child_count())
	get_tree().quit()

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
