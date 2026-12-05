extends Node
## Static parse gate: every GDScript in the project must load and be
## instantiable. Catches broken UI files that normal tests never open.
##
## Run: godot --headless --path . res://tests/unit/ParseCheck.tscn

func _ready() -> void:
	var files: Array[String] = []
	_scan("res://scripts", files)
	_scan("res://tests", files)
	var ok := 0
	var bad: Array[String] = []
	for path in files:
		if path.ends_with(".uid"):
			continue
		var res = load(path)
		if res == null:
			bad.append(path)
			continue
		if res is GDScript and not (res as GDScript).can_instantiate():
			bad.append(path)
			continue
		ok += 1
	print("=== OUTLAW CITY / parse gate ===")
	print("PARSE_OK: ", ok)
	print("PARSE_FAIL: ", bad.size())
	for b in bad:
		print("PARSE_FAIL_FILE: ", b)
	get_tree().quit(1 if bad.size() > 0 else 0)

func _scan(dir_path: String, out: Array[String]) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		if name.begins_with("."):
			name = dir.get_next()
			continue
		var full := dir_path.path_join(name)
		if dir.current_is_dir():
			_scan(full, out)
		elif name.ends_with(".gd"):
			out.append(full)
		name = dir.get_next()
	dir.list_dir_end()
