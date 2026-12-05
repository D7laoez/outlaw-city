extends Node
## One-off asset probe: prints imported Kenney scene structure, animation tracks
## and bounding boxes so integration code can use real values.

func _ready() -> void:
	var model = load("res://assets/characters/kenney/character-medium.glb").instantiate()
	add_child(model)
	await get_tree().process_frame
	print("=== CHARACTER TREE ===")
	_dump(model, 0)
	print("=== CHARACTER AABB ===")
	_print_aabb(model)
	var walk = load("res://assets/characters/kenney/walk.glb").instantiate()
	add_child(walk)
	await get_tree().process_frame
	var ap := _find_ap(walk)
	if ap:
		print("WALK_ANIMS: ", ap.get_animation_list())
		for a in ap.get_animation_list():
			var anim := ap.get_animation(a)
			print("ANIM ", a, " len=", anim.length, " tracks=", anim.get_track_count())
			for i in mini(5, anim.get_track_count()):
				print("  track ", anim.track_get_path(i))
	else:
		print("NO ANIMATION PLAYER IN WALK")
	var car = load("res://assets/vehicles/kenney/sedan.glb").instantiate()
	add_child(car)
	await get_tree().process_frame
	print("=== CAR TREE ===")
	_dump(car, 0)
	print("=== CAR AABB ===")
	_print_aabb(car)
	get_tree().quit(0)

func _dump(n: Node, depth: int) -> void:
	var extra := ""
	if n is MeshInstance3D:
		var aabb: AABB = (n as MeshInstance3D).get_aabb()
		extra = " aabb=%s" % str(aabb.size)
	print(" ".repeat(depth), n.name, " <", n.get_class(), ">", extra)
	for c in n.get_children():
		_dump(c, depth + 1)

func _print_aabb(root: Node) -> void:
	var total := AABB()
	var first := true
	for m in _all_meshes(root):
		var a: AABB = m.get_aabb()
		a.position += m.global_position
		if first:
			total = a
			first = false
		else:
			total = total.merge(a)
	print("AABB_POS: ", total.position, " AABB_SIZE: ", total.size)

func _all_meshes(n: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		out.append_array(_all_meshes(c))
	return out

func _find_ap(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n
	for c in n.get_children():
		var found := _find_ap(c)
		if found:
			return found
	return null
