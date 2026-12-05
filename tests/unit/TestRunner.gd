extends Node
## Headless unit tests for the economy, progression, saves, garage, businesses
## and the mission engine.
##
## Run: godot --headless --path . res://tests/unit/TestRunner.tscn
## Prints one OK:/FAIL: line per assertion and exits non-zero if anything fails.

const TEST_SLOT := 3

var _passed := 0
var _failed := 0
var _failures: Array[String] = []
var _backup: Dictionary = {}

func _ready() -> void:
	_backup_saves()
	var guard := get_tree().create_timer(180.0)
	guard.timeout.connect(func() -> void:
		print("FAIL: watchdog timeout, tests did not finish")
		get_tree().quit(2)
	)
	print("=== OUTLAW CITY / unit tests ===")
	_test_economy()
	_test_progression()
	_test_save_roundtrip()
	_test_save_recovery()
	_test_save_migration()
	_test_garage()
	_test_businesses()
	_test_missions()
	_restore_saves()
	print("=== RESULT: %d passed, %d failed ===" % [_passed, _failed])
	for f in _failures:
		print("FAILED: " + f)
	get_tree().quit(1 if _failed > 0 else 0)

# --- assertions -------------------------------------------------------------

func _ok(condition: bool, name: String) -> void:
	if condition:
		_passed += 1
		print("OK: " + name)
	else:
		_failed += 1
		_failures.append(name)
		print("FAIL: " + name)

func _eq(actual: Variant, expected: Variant, name: String) -> void:
	_ok(actual == expected, "%s [expected %s, got %s]" % [name, str(expected), str(actual)])

# --- economy ----------------------------------------------------------------

func _test_economy() -> void:
	Game.new_game()
	var start: int = Game.money
	_ok(not Game.spend(0, "zero amount"), "spend rejects zero")
	_ok(not Game.spend(-250, "negative amount"), "spend rejects negative")
	_ok(not Game.spend(start + 1, "overdraw"), "spend rejects overdraw")
	_eq(Game.money, start, "rejected spends leave balance untouched")

	_ok(Game.spend(1200, "unit test purchase", {}, "txn-unit-1"), "spend accepts an affordable purchase")
	_eq(Game.money, start - 1200, "balance drops by the spent amount")
	_ok(not Game.spend(1200, "unit test purchase", {}, "txn-unit-1"), "duplicate transaction id rejected")
	_eq(Game.money, start - 1200, "duplicate transaction leaves balance untouched")

	Game.earn(500, "unit test income")
	_eq(Game.money, start - 700, "earn adds to the balance")
	Game.earn(-100, "negative income")
	_eq(Game.money, start - 700, "negative earn is ignored")
	_ok(Game.transactions.size() >= 2, "transactions are logged")
	_ok(Game.transactions[Game.transactions.size() - 1]["amount"] == 500, "latest transaction records the amount")

# --- progression ------------------------------------------------------------

func _test_progression() -> void:
	Game.new_game()
	var threshold: int = Game.xp_for_level(1)
	Game.add_xp(threshold)
	_eq(Game.level, 2, "xp threshold levels the player up")
	_ok(Game.xp < Game.xp_for_level(Game.level), "leftover xp stays below the next threshold")
	var rep_before: int = Game.reputation["racing"]
	Game.add_reputation("racing", 9)
	_eq(int(Game.reputation["racing"]), rep_before + 9, "reputation increases")
	Game.add_reputation("racing", -100)
	_eq(int(Game.reputation["racing"]), 0, "reputation never goes negative")

# --- saves ------------------------------------------------------------------

func _test_save_roundtrip() -> void:
	Game.new_game()
	Game.earn(4242, "save seed")
	var uid: String = Game.garage.active_uid
	Game.garage.add_damage(uid, 12.0)
	Game.add_reputation("street", 7)
	var money: int = Game.money
	_ok(SaveMgr.save_game(TEST_SLOT), "save_game writes a slot")
	Game.new_game()
	_ok(Game.money != money, "new_game resets the wallet")
	_ok(SaveMgr.load_game(TEST_SLOT), "load_game reads the slot")
	_eq(Game.money, money, "wallet survives save/load")
	_eq(int(Game.reputation["street"]), 7, "reputation survives save/load")
	var restored: Dictionary = Game.garage.get_vehicle(uid)
	_ok(not restored.is_empty(), "owned vehicle survives save/load")
	_eq(float(restored.get("damage", 0.0)), 12.0, "vehicle damage survives save/load")

func _test_save_recovery() -> void:
	Game.new_game()
	Game.earn(777, "recovery seed")
	SaveMgr.save_game(TEST_SLOT)
	SaveMgr.save_game(TEST_SLOT)
	_write_raw(_save_path(TEST_SLOT), "{ this is not valid json")
	_ok(SaveMgr.load_game(TEST_SLOT), "corrupt primary file falls back to the .bak copy")
	_write_raw(_bak_path(TEST_SLOT), "{ also corrupt")
	_ok(not SaveMgr.load_game(TEST_SLOT), "corrupt primary and backup are both rejected")

	_write_raw(_save_path(TEST_SLOT), JSON.stringify({
		"version": 2,
		"meta": {"version": 2, "timestamp": 1.0, "checksum": "deadbeef"},
		"data": {"money": 999999},
	}))
	_delete_if_exists(_bak_path(TEST_SLOT))
	_ok(not SaveMgr.load_game(TEST_SLOT), "checksum mismatch is rejected")

func _test_save_migration() -> void:
	_delete_if_exists(_bak_path(TEST_SLOT))
	_write_raw(_save_path(TEST_SLOT), JSON.stringify({
		"version": 1,
		"meta": {"version": 1, "timestamp": 1.0, "player_name": "Legacy", "level": 2, "money": 1234, "day": 3, "slot": TEST_SLOT},
		"data": {"money": 1234, "level": 2, "day": 3, "xp": 10, "garage": {}},
	}))
	_ok(SaveMgr.load_game(TEST_SLOT), "version 1 save loads through migration")
	_eq(Game.money, 1234, "migration keeps the wallet")
	_eq(Game.day, 3, "migration keeps the day counter")
	_eq(Game.level, 2, "migration keeps the level")
	_ok(Game.inventory.items is Dictionary, "migration fills the v2 inventory field")
	_eq(Game.wanted.level, 0, "migration fills the v2 wanted field")

# --- garage -----------------------------------------------------------------

func _test_garage() -> void:
	Game.new_game()
	var only_uid: String = Game.garage.active_uid
	_ok(not Game.garage.sell(only_uid), "cannot sell the only vehicle")

	Game.money = 100
	_ok(not Game.garage.purchase("sports"), "purchase blocked when funds are short")
	Game.money = 5000000
	_ok(Game.garage.purchase("sports"), "purchase succeeds with funds")
	_eq(Game.garage.vehicles.size(), 2, "garage now holds two vehicles")

	var uid := str(Game.garage.vehicles[1]["uid"])
	var power_before := float(Game.garage.effective_stats(uid)["power"])
	_ok(Game.garage.upgrade(uid, "engine"), "engine upgrade purchased")
	var power_after := float(Game.garage.effective_stats(uid)["power"])
	_ok(power_after > power_before, "engine upgrade raises effective power")

	for i in 10:
		Game.garage.upgrade(uid, "engine")
	_eq(int(Game.garage.get_vehicle(uid)["upgrades"]["engine"]), Game.garage.MAX_UPGRADE, "upgrade level is capped")

	var power_fully_upgraded := float(Game.garage.effective_stats(uid)["power"])
	Game.garage.add_damage(uid, 40.0)
	_ok(float(Game.garage.effective_stats(uid)["power"]) < power_fully_upgraded, "damage reduces effective power")
	_ok(Game.garage.repair(uid), "repair restores the vehicle")
	_eq(float(Game.garage.get_vehicle(uid)["damage"]), 0.0, "damage cleared after repair")

# --- businesses -------------------------------------------------------------

func _test_businesses() -> void:
	Game.new_game()
	Game.money = 1000000
	_ok(Game.businesses.purchase("repair_shop"), "repair shop purchased")
	var income: int = Game.businesses.total_income()
	var expenses: int = Game.businesses.total_expenses()
	_ok(income > 0, "business produces daily income")
	_ok(expenses > 0, "business carries daily expenses")
	var before: int = Game.money
	Game.businesses.advance_day()
	_eq(Game.money, before + income - expenses, "a day applies net business result")

	var level_before: int = Game.businesses.get_level("repair_shop")
	_ok(Game.businesses.upgrade("repair_shop"), "business upgrade purchased")
	_eq(Game.businesses.get_level("repair_shop"), level_before + 1, "business level increases")
	_ok(Game.businesses.daily_income("repair_shop") > income, "upgraded business earns more")

	Game.money = 0
	_ok(not Game.businesses.purchase("restaurant"), "business purchase blocked without funds")

# --- missions ---------------------------------------------------------------

func _test_missions() -> void:
	Game.new_game()
	_ok(Game.missions.is_active("m01_first_shift"), "opening mission auto-starts")
	_ok(not Game.missions.is_active("m02_core_loop"), "second mission is gated by its prerequisite")
	_ok(not Game.missions.start("m02_core_loop"), "locked mission cannot be started directly")
	var money_before: int = Game.money
	Game.mark_visited("starter_garage")
	_ok(Game.missions.is_completed("m01_first_shift"), "visiting the garage completes the opening mission")
	_ok(Game.money > money_before, "mission reward is paid")
	_ok(Game.missions.is_active("m02_core_loop"), "next mission unlocks after the prerequisite completes")

# --- helpers ----------------------------------------------------------------

func _save_path(slot: int) -> String:
	return "user://saves/slot_%d.json" % slot

func _bak_path(slot: int) -> String:
	return "user://saves/slot_%d.bak" % slot

func _write_raw(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(text)
		f.close()

func _delete_if_exists(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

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
				_delete_if_exists(path)
