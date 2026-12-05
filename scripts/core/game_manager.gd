extends Node
## Central game state and the only sanctioned entry point for money changes.
## Owns the long-lived managers (garage, businesses, properties, missions,
## inventory, wanted) so they survive world scene reloads.

enum State { BOOT, MENU, PLAYING, PAUSED }

signal money_changed(value: int)
signal state_changed(state: int)

const GarageScript = preload("res://scripts/vehicles/garage_manager.gd")
const BusinessScript = preload("res://scripts/economy/business_manager.gd")
const PropertyScript = preload("res://scripts/properties/property_manager.gd")
const MissionScript = preload("res://scripts/missions/mission_manager.gd")
const InventoryScript = preload("res://scripts/inventory/inventory.gd")
const WantedScript = preload("res://scripts/police/wanted_system.gd")

const MAX_LEVEL := 50
const WORLD_SCENE := "res://scenes/world/world.tscn"
const MENU_SCENE := "res://scenes/menus/main_menu.tscn"

var state: State = State.BOOT
var player_name := "Rookie"
var money := 5000
var xp := 0
var level := 1
var reputation := {"street": 0, "racing": 0, "business": 0}
var day := 1
var playtime := 0.0
var stats := {}
var visited: Array[String] = []
var transactions: Array[Dictionary] = []
var current_slot := 1
var dedicated := false

var garage
var businesses
var properties
var missions
var inventory
var wanted

var _day_timer := 0.0
var _autosave_timer := 0.0
var _txn_ids: Dictionary = {}
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	_build_managers()
	_reset_state()
	state = State.MENU

func _build_managers() -> void:
	garage = GarageScript.new()
	garage.name = "Garage"
	add_child(garage)
	businesses = BusinessScript.new()
	businesses.name = "Businesses"
	add_child(businesses)
	properties = PropertyScript.new()
	properties.name = "Properties"
	add_child(properties)
	missions = MissionScript.new()
	missions.name = "Missions"
	add_child(missions)
	inventory = InventoryScript.new()
	inventory.name = "Inventory"
	add_child(inventory)
	wanted = WantedScript.new()
	wanted.name = "Wanted"
	add_child(wanted)

func _reset_state() -> void:
	money = Data.START_MONEY
	xp = 0
	level = 1
	reputation = {"street": 0, "racing": 0, "business": 0}
	day = 1
	playtime = 0.0
	visited.clear()
	transactions.clear()
	_txn_ids.clear()
	_day_timer = 0.0
	_autosave_timer = 0.0
	stats = {
		"races_won": 0, "races_run": 0, "race_wins": [], "missions_done": 0,
		"distance_driven": 0.0, "vehicles_bought": 0, "businesses_bought": 0,
		"properties_bought": 0, "police_escapes": 0, "total_earned": 0,
		"crashes": 0, "top_speed": 0.0,
	}
	garage.reset()
	garage.setup_starter()
	businesses.reset()
	properties.reset()
	missions.reset()
	inventory.reset()
	wanted.reset()
	missions.setup(Data.missions)

func new_game() -> void:
	_reset_state()
	current_slot = 1
	state = State.PLAYING
	_notify_hud("New empire started. You have $%s and a compact car." % _fmt(money), "info")

func continue_game() -> bool:
	var slot := SaveMgr.latest_slot()
	if not SaveMgr.load_game(slot):
		EventBus.notification.emit(SaveMgr.last_error, "error")
		return false
	state = State.PLAYING
	return true

func start_world() -> void:
	get_tree().paused = false
	state = State.PLAYING
	get_tree().change_scene_to_file(WORLD_SCENE)

func return_to_menu() -> void:
	get_tree().paused = false
	state = State.MENU
	wanted.set_level(0)
	get_tree().change_scene_to_file(MENU_SCENE)

func quit_game() -> void:
	get_tree().quit()

func set_paused(paused: bool) -> void:
	if state != State.PLAYING and state != State.PAUSED:
		return
	state = State.PAUSED if paused else State.PLAYING
	get_tree().paused = paused

# --- Economy ---------------------------------------------------------------

func can_afford(amount: int) -> bool:
	return amount >= 0 and money >= amount

func spend(amount: int, reason: String, meta: Dictionary = {}, txn_id: String = "") -> bool:
	if amount <= 0:
		return false
	if txn_id != "":
		var now_ms := Time.get_ticks_msec()
		for key in _txn_ids.keys():
			if now_ms - int(_txn_ids[key]) > 4000:
				_txn_ids.erase(key)
		if _txn_ids.has(txn_id) and now_ms - int(_txn_ids[txn_id]) < 3000:
			EventBus.notification.emit("Transaction already processed.", "error")
			return false
	if money < amount:
		EventBus.notification.emit("Not enough money. Need $%s." % _fmt(amount - money), "error")
		return false
	money -= amount
	if txn_id != "":
		_txn_ids[txn_id] = Time.get_ticks_msec()
	_log_transaction(-amount, reason, meta)
	money_changed.emit(money)
	EventBus.money_changed.emit(money)
	return true

func earn(amount: int, reason: String, meta: Dictionary = {}) -> void:
	if amount <= 0:
		return
	money += amount
	stats["total_earned"] = int(stats.get("total_earned", 0)) + amount
	_log_transaction(amount, reason, meta)
	money_changed.emit(money)
	EventBus.money_changed.emit(money)

func _log_transaction(amount: int, reason: String, meta: Dictionary) -> void:
	var entry := {
		"amount": amount, "reason": reason, "balance": money,
		"day": day, "time": Time.get_unix_time_from_system(),
		"meta": meta.duplicate(true),
	}
	transactions.append(entry)
	if transactions.size() > 120:
		transactions.pop_front()

func add_reputation(track: String, amount: int) -> void:
	if not reputation.has(track):
		reputation[track] = 0
	reputation[track] = maxi(0, int(reputation[track]) + amount)
	EventBus.reputation_changed.emit(track, int(reputation[track]))

func add_xp(amount: int) -> void:
	xp += maxi(0, amount)
	var needed := xp_for_level(level)
	while xp >= needed and level < MAX_LEVEL:
		xp -= needed
		level += 1
		needed = xp_for_level(level)
		EventBus.notification.emit("Level %d reached." % level, "success")
	EventBus.level_changed.emit(level, xp, xp_for_level(level))

func xp_for_level(l: int) -> int:
	return 900 + (l - 1) * 650

func add_stat(key: String, amount: float = 1.0) -> void:
	stats[key] = stats.get(key, 0) + amount

func mark_visited(location_id: String) -> void:
	if not visited.has(location_id):
		visited.append(location_id)
		EventBus.location_entered.emit(location_id, location_id)
		missions.evaluate()

func notify(text: String, kind := "info") -> void:
	EventBus.notification.emit(text, kind)
	if kind == "error":
		push_warning(text)

func _notify_hud(text: String, kind: String) -> void:
	EventBus.notification.emit(text, kind)

# --- Purchases (routed through the server when online) ----------------------

func purchase_vehicle(spec_id: String) -> void:
	if NetMgr.is_online() and not NetMgr.is_server():
		NetMgr.request_purchase("vehicle", spec_id)
		return
	if garage.purchase(spec_id):
		EventBus.purchase_completed.emit("vehicle", spec_id, Data.vehicle_spec(spec_id).price)

func purchase_business(id: String) -> void:
	if NetMgr.is_online() and not NetMgr.is_server():
		NetMgr.request_purchase("business", id)
		return
	var before: int = Game.businesses.owned.size()
	if businesses.purchase(id) and businesses.owned.size() > before:
		EventBus.purchase_completed.emit("business", id, Data.business_spec(id).price)
		missions.evaluate()

func purchase_property(id: String) -> void:
	if NetMgr.is_online() and not NetMgr.is_server():
		NetMgr.request_purchase("property", id)
		return
	if properties.purchase(id):
		EventBus.purchase_completed.emit("property", id, int(Data.property_def(id).get("price", 0)))
		missions.evaluate()

# --- Time -------------------------------------------------------------------

func _process(delta: float) -> void:
	if state != State.PLAYING:
		return
	playtime += delta
	_day_timer += delta
	if _day_timer >= Data.DAY_SECONDS:
		_day_timer = 0.0
		_advance_day()
	_autosave_timer += delta
	if _autosave_timer >= 180.0:
		_autosave_timer = 0.0
		if not NetMgr.is_online():
			SaveMgr.autosave()

func _advance_day() -> void:
	day += 1
	businesses.advance_day()
	properties.advance_day()
	EventBus.day_changed.emit(day)
	missions.evaluate()
	notify("Day %d begins." % day, "info")

# --- Dedicated server -------------------------------------------------------

func start_dedicated_server(port: int) -> void:
	dedicated = true
	state = State.PLAYING
	new_game()
	NetMgr.host(port, 8, true)
	print("[OUTLAW CITY] Dedicated server listening on port %d" % port)
	# A dedicated server must actually simulate a world for clients to join.
	get_tree().change_scene_to_file.call_deferred(WORLD_SCENE)

# --- Serialization ----------------------------------------------------------

func to_dict() -> Dictionary:
	return {
		"player_name": player_name,
		"money": money,
		"xp": xp,
		"level": level,
		"reputation": reputation.duplicate(true),
		"day": day,
		"playtime": playtime,
		"stats": stats.duplicate(true),
		"visited": visited.duplicate(),
		"transactions": _trim_transactions(),
		"garage": garage.to_dict(),
		"businesses": businesses.to_dict(),
		"properties": properties.to_dict(),
		"missions": missions.to_dict(),
		"inventory": inventory.to_dict(),
		"wanted_level": wanted.level,
	}

func _trim_transactions() -> Array:
	var start := maxi(0, transactions.size() - 60)
	return transactions.slice(start).duplicate(true)

func from_dict(data: Dictionary) -> void:
	_reset_state()
	player_name = str(data.get("player_name", "Rookie")).substr(0, 24)
	money = maxi(0, int(data.get("money", Data.START_MONEY)))
	xp = maxi(0, int(data.get("xp", 0)))
	level = clampi(int(data.get("level", 1)), 1, MAX_LEVEL)
	var rep = data.get("reputation", {})
	if typeof(rep) == TYPE_DICTIONARY:
		for k in ["street", "racing", "business"]:
			reputation[k] = maxi(0, int(rep.get(k, 0)))
	day = maxi(1, int(data.get("day", 1)))
	playtime = maxf(0.0, float(data.get("playtime", 0.0)))
	var st = data.get("stats", {})
	if typeof(st) == TYPE_DICTIONARY:
		for k in stats.keys():
			if st.has(k):
				stats[k] = st[k]
	var vis = data.get("visited", [])
	if typeof(vis) == TYPE_ARRAY:
		for v in vis:
			visited.append(str(v))
	var tx = data.get("transactions", [])
	if typeof(tx) == TYPE_ARRAY:
		for t in tx:
			if typeof(t) == TYPE_DICTIONARY:
				transactions.append(t)
	if data.has("garage") and typeof(data["garage"]) == TYPE_DICTIONARY:
		garage.from_dict(data["garage"])
	else:
		garage.setup_starter()
	if data.has("businesses") and typeof(data["businesses"]) == TYPE_DICTIONARY:
		businesses.from_dict(data["businesses"])
	if data.has("properties") and typeof(data["properties"]) == TYPE_DICTIONARY:
		properties.from_dict(data["properties"])
	if data.has("missions") and typeof(data["missions"]) == TYPE_DICTIONARY:
		missions.from_dict(data["missions"])
	if data.has("inventory") and typeof(data["inventory"]) == TYPE_DICTIONARY:
		inventory.from_dict(data["inventory"])
	wanted.set_level(clampi(int(data.get("wanted_level", 0)), 0, 5))
	money_changed.emit(money)
	EventBus.money_changed.emit(money)

func _fmt(v: int) -> String:
	var s := str(absi(v))
	var out := ""
	var count := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = "," + out
	return ("-" if v < 0 else "") + out

func format_money(v: int) -> String:
	return "$" + _fmt(v)

func game_summary() -> String:
	return "Level %d  ·  $%s  ·  Day %d" % [level, _fmt(money), day]
