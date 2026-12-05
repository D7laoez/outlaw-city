extends Node
## Headless unit tests for the property/economy layer: catalog, purchases,
## rejections and save/load persistence of owned properties.
##
## Run: godot --headless --path . res://tests/unit/PropertyTest.tscn
## Prints one OK:/FAIL: line per assertion and exits non-zero if anything fails.

const TEST_SLOT := 3
const TEST_PROPERTY := "garage_unit"

var _passed := 0
var _failed := 0
var _failures: Array[String] = []
var _backup: Dictionary = {}

func _ready() -> void:
	_backup_saves()
	var guard := get_tree().create_timer(80.0)
	guard.timeout.connect(func() -> void:
		print("FAIL: watchdog timeout, property tests did not finish")
		get_tree().quit(2)
	)
	print("=== OUTLAW CITY / property tests ===")
	_test_catalog()
	_test_purchase()
	_test_save_roundtrip()
	_restore_saves()
	print("=== RESULT: %d passed, %d failed ===" % [_passed, _failed])
	for f in _failures:
		print("FAILED: " + f)
	get_tree().quit(1 if _failed > 0 else 0)

func _test_catalog() -> void:
	Game.new_game()
	_eq(Data.PROPERTIES.size(), 6, "property catalog holds six definitions")
	var valid := true
	for id in Data.PROPERTIES:
		var def := Data.property_def(str(id))
		if def.is_empty() or int(def.get("price", 0)) <= 0 or int(def.get("slots", 0)) <= 0:
			valid = false
			print("  bad property definition: " + str(id))
	_eq(valid, true, "every property has a positive price and slot count")

func _test_purchase() -> void:
	Game.new_game()
	var def: Dictionary = Data.property_def(TEST_PROPERTY)
	_check(not def.is_empty(), "%s definition resolves" % TEST_PROPERTY)
	if def.is_empty():
		return
	var price := int(def.get("price", 0))
	var slots := int(def.get("slots", 0))
	if not Game.can_afford(price):
		Game.earn(price + 1000, "property test funding")
	var money_before: int = Game.money
	var slots_before: int = Game.properties.total_slots()

	Game.purchase_property(TEST_PROPERTY)
	_check(Game.properties.is_owned(TEST_PROPERTY), "purchase of %s succeeds" % TEST_PROPERTY)
	_eq(Game.money, money_before - price, "purchase spends exactly the property price")
	_check(Game.properties.owned.has(TEST_PROPERTY), "owned list contains %s" % TEST_PROPERTY)
	_eq(Game.properties.total_slots(), slots_before + slots, "purchase increases total slots")

	var money_after: int = Game.money
	Game.purchase_property(TEST_PROPERTY)
	_check(Game.money == money_after and Game.properties.owned.size() == 1, "buying the same property twice is rejected")

	var money_before_bad: int = Game.money
	Game.purchase_property("not_a_real_property")
	_check(Game.money == money_before_bad and not Game.properties.is_owned("not_a_real_property"), "buying an unknown property is rejected")

func _test_save_roundtrip() -> void:
	_check(Game.properties.is_owned(TEST_PROPERTY), "property is owned before the save round-trip")
	var slots_owned: int = Game.properties.total_slots()
	var money_saved: int = Game.money
	_check(SaveMgr.save_game(TEST_SLOT), "save to slot %d" % TEST_SLOT)
	Game.properties.owned.clear()
	Game.money = 1
	_check(Game.properties.owned.is_empty(), "owned list mutated after saving")
	_check(SaveMgr.load_game(TEST_SLOT), "reload slot %d" % TEST_SLOT)
	_check(Game.properties.is_owned(TEST_PROPERTY), "property ownership restored from the save")
	_eq(Game.properties.total_slots(), slots_owned, "restored ownership restores total slots")
	_eq(Game.money, money_saved, "restored save restores the wallet")

# --- helpers ----------------------------------------------------------------

func _eq(actual: Variant, expected: Variant, name: String) -> void:
	_check(actual == expected, "%s [expected %s, got %s]" % [name, str(expected), str(actual)])

func _check(condition: bool, name: String) -> void:
	if condition:
		_passed += 1
		print("OK: " + name)
	else:
		_failed += 1
		_failures.append(name)
		print("FAIL: " + name)

func _save_path(slot: int) -> String:
	return "user://saves/slot_%d.json" % slot

func _bak_path(slot: int) -> String:
	return "user://saves/slot_%d.bak" % slot

func _write_raw(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(text)
		f.close()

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
				_write_raw(path, str(_backup[path]))
			elif FileAccess.file_exists(path):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
