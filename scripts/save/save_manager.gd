extends Node
## Versioned, checksummed, atomic local saves with backup recovery.
## Slots: 0 = autosave, 1..3 = manual. Data is plain JSON: never deserialize
## arbitrary objects from disk.

const SAVE_VERSION := 2
const DIR := "user://saves"
const SLOTS := [0, 1, 2, 3]
const AUTOSAVE_SLOT := 0

var last_slot := 1
var last_saved_at := 0.0
var last_error := ""

func _ready() -> void:
	_ensure_dir()

func _ensure_dir() -> void:
	var d := DirAccess.open("user://")
	if d and not d.dir_exists("saves"):
		d.make_dir("saves")

func _path(slot: int) -> String:
	return "%s/slot_%d.json" % [DIR, slot]

func _bak_path(slot: int) -> String:
	return "%s/slot_%d.bak" % [DIR, slot]

func has_any_save() -> bool:
	for s in SLOTS:
		if FileAccess.file_exists(_path(s)) or FileAccess.file_exists(_bak_path(s)):
			return true
	return false

func latest_slot() -> int:
	var best := 1
	var best_time := -1.0
	for s in list_slots():
		if s.get("valid", false) and float(s.get("timestamp", 0)) > best_time:
			best_time = float(s.get("timestamp", 0))
			best = int(s.get("slot", 1))
	return best

func save_game(slot: int) -> bool:
	last_error = ""
	if not SLOTS.has(slot):
		last_error = "invalid slot"
		return false
	_ensure_dir()
	var payload := {
		"version": SAVE_VERSION,
		"meta": {
			"version": SAVE_VERSION,
			"timestamp": Time.get_unix_time_from_system(),
			"date": Time.get_datetime_string_from_system(false, true),
			"player_name": Game.player_name,
			"level": Game.level,
			"money": Game.money,
			"day": Game.day,
			"slot": slot,
		},
		"data": Game.to_dict(),
	}
	var digest := _checksum(payload["data"])
	payload["meta"]["checksum"] = digest
	var text := JSON.stringify(payload, "\t")
	var tmp := _path(slot) + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		last_error = "cannot open temp file (%s)" % error_string(FileAccess.get_open_error())
		return false
	f.store_string(text)
	f.flush()
	f.close()

	var final_path := _path(slot)
	var bak := _bak_path(slot)
	if FileAccess.file_exists(final_path):
		DirAccess.copy_absolute(ProjectSettings.globalize_path(final_path), ProjectSettings.globalize_path(bak))
		DirAccess.remove_absolute(ProjectSettings.globalize_path(final_path))
	var err := DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(final_path))
	if err != OK:
		last_error = "rename failed (%s)" % error_string(err)
		return false
	last_slot = slot
	last_saved_at = Time.get_unix_time_from_system()
	return true

func autosave() -> bool:
	if Game.state != Game.State.PLAYING and Game.state != Game.State.PAUSED:
		return false
	return save_game(AUTOSAVE_SLOT)

func load_game(slot: int) -> bool:
	last_error = ""
	for candidate in [_path(slot), _bak_path(slot)]:
		var result = _load_file(candidate)
		if result != null:
			Game.from_dict(result)
			last_slot = slot
			return true
	last_error = "no valid save in slot %d" % slot
	return false

func _load_file(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var text := f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		last_error = "malformed save"
		return null
	var payload: Dictionary = parsed
	if not payload.has("data") or not payload.has("meta"):
		last_error = "missing save sections"
		return null
	if typeof(payload["meta"]) != TYPE_DICTIONARY or typeof(payload["data"]) != TYPE_DICTIONARY:
		last_error = "malformed save sections"
		return null
	var meta: Dictionary = payload["meta"]
	var data: Dictionary = payload["data"]
	var expected := str(meta.get("checksum", ""))
	if expected != "" and _checksum(data) != expected:
		last_error = "checksum mismatch in %s" % path
		return null
	return _migrate(data, int(meta.get("version", 1)))

func _migrate(data: Dictionary, version: int) -> Dictionary:
	var v := version
	if v < 1:
		data["reputation"] = data.get("reputation", {"street": 0, "racing": 0, "business": 0})
		data["day"] = data.get("day", 1)
		v = 1
	if v < 2:
		data["inventory"] = data.get("inventory", {})
		data["wanted_level"] = data.get("wanted_level", 0)
		data["stats"] = data.get("stats", {})
		v = 2
	data["_migrated_from"] = version
	return data

func _checksum(data: Dictionary) -> String:
	# The digest must be computed on a form that survives a JSON round-trip:
	# JSON.parse_string turns every number into a float, so integral floats are
	# folded back to ints and keys are sorted before hashing.
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(JSON.stringify(_canonical(data), "", true).to_utf8_buffer())
	return ctx.finish().hex_encode()

func _canonical(value: Variant) -> Variant:
	match typeof(value):
		TYPE_FLOAT:
			var f := float(value)
			if absf(f) < 9.0e15 and is_equal_approx(f, roundf(f)):
				return int(roundf(f))
			return f
		TYPE_DICTIONARY:
			var out := {}
			for k in value.keys():
				out[str(k)] = _canonical(value[k])
			return out
		TYPE_ARRAY:
			var arr := []
			for e in value:
				arr.append(_canonical(e))
			return arr
	return value

func list_slots() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for slot in SLOTS:
		var entry := {
			"slot": slot,
			"exists": false,
			"valid": false,
			"date": "",
			"player_name": "",
			"level": 1,
			"money": 0,
			"timestamp": 0.0,
		}
		var path := _path(slot)
		if not FileAccess.file_exists(path):
			path = _bak_path(slot)
		if FileAccess.file_exists(path):
			entry["exists"] = true
			var f := FileAccess.open(path, FileAccess.READ)
			if f:
				var parsed = JSON.parse_string(f.get_as_text())
				f.close()
				if typeof(parsed) == TYPE_DICTIONARY and parsed.has("meta"):
					var m: Dictionary = parsed["meta"]
					entry["valid"] = true
					entry["date"] = str(m.get("date", ""))
					entry["player_name"] = str(m.get("player_name", ""))
					entry["level"] = int(m.get("level", 1))
					entry["money"] = int(m.get("money", 0))
					entry["timestamp"] = float(m.get("timestamp", 0))
		out.append(entry)
	return out

func delete_slot(slot: int) -> void:
	for p in [_path(slot), _bak_path(slot), _path(slot) + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))

func save_exists(slot: int) -> bool:
	return FileAccess.file_exists(_path(slot)) or FileAccess.file_exists(_bak_path(slot))
