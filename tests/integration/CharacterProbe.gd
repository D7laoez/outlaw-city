extends Node
## Verifies the imported Kenney character model is driven by the copied
## AnimationLibrary: prints clip list and a bone pose before/after Run.

func _ready() -> void:
	var scene: PackedScene = load("res://scenes/player/player.tscn")
	var player = scene.instantiate()
	add_child(player)
	await get_tree().process_frame
	await get_tree().process_frame
	var model = player.get("_char_model")
	var ap = player.get("_char_ap")
	print("CHAR_MODEL_LOADED: ", model != null)
	if ap == null:
		print("CHAR_FAIL: no AnimationPlayer")
		get_tree().quit(1)
		return
	print("CHAR_ANIMS: ", ap.get_animation_list())
	print("CHAR_CURRENT: ", ap.current_animation, " PLAYING: ", ap.is_playing())
	var skel := _find_skeleton(model)
	if skel == null:
		print("CHAR_FAIL: no Skeleton3D")
		get_tree().quit(1)
		return
	var before: Transform3D = skel.get_bone_global_pose(1)
	player.set_physics_process(false)
	player.set("move_state", "RUN")
	player.call("_update_model_animation", false)
	await get_tree().create_timer(0.45).timeout
	var after: Transform3D = skel.get_bone_global_pose(1)
	print("CHAR_RUN_CURRENT: ", ap.current_animation, " PLAYING: ", ap.is_playing())
	print("CHAR_BONE_MOVED: ", not before.origin.is_equal_approx(after.origin), " delta=", (after.origin - before.origin).length())
	print("CHAR_RESULT: ", "PASS" if not before.origin.is_equal_approx(after.origin) else "FAIL")
	get_tree().quit(0)

func _find_skeleton(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n
	for c in n.get_children():
		var s := _find_skeleton(c)
		if s:
			return s
	return null
