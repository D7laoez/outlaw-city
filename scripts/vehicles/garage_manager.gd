extends Node
## Owned vehicles, upgrades, damage, paint and storage. Every upgrade has a
## mechanical effect on the driving model.

const MAX_UPGRADE := 5
const PART_BASE := {
	"engine": 2600, "transmission": 1900, "brakes": 1200, "tires": 950,
	"suspension": 1500, "exhaust": 700, "body": 2400,
}
const PART_LABEL := {
	"engine": "Engine", "transmission": "Transmission", "brakes": "Brakes", "tires": "Tires",
	"suspension": "Suspension", "exhaust": "Exhaust", "body": "Body Kit",
}

var vehicles: Array[Dictionary] = []
var active_uid := ""
var max_owned := 16

func reset() -> void:
	vehicles.clear()
	active_uid = ""

func setup_starter() -> void:
	if not vehicles.is_empty():
		return
	var v := _make("compact", Color(0.55, 0.58, 0.6))
	vehicles.append(v)
	active_uid = v["uid"]

func _make(spec_id: String, paint: Color) -> Dictionary:
	return {
		"uid": "v_%d_%d" % [Time.get_ticks_usec(), randi() % 9999],
		"spec_id": spec_id,
		"paint": paint.to_html(false),
		"upgrades": {"engine": 0, "transmission": 0, "brakes": 0, "tires": 0, "suspension": 0, "exhaust": 0, "body": 0},
		"damage": 0.0,
		"stored": false,
		"plate": _plate(),
	}

func _plate() -> String:
	var letters := "ABCDEFGHJKLMNPRSTUVWXYZ"
	var s := ""
	for i in 3:
		s += letters[randi() % letters.length()]
	s += "-"
	for i in 3:
		s += str(randi() % 10)
	return s

func capacity() -> int:
	return 4 + Game.properties.total_slots()

func purchase(spec_id: String) -> bool:
	var spec: VehicleSpec = Data.vehicle_spec(spec_id)
	if spec == null:
		Game.notify("Unknown vehicle.", "error")
		return false
	if vehicles.size() >= capacity():
		Game.notify("Garage is full. Buy more storage.", "error")
		return false
	if not Game.spend(spec.price, "Bought %s" % spec.display_name, {"spec": spec_id}, "buy_vehicle_%s" % spec_id):
		return false
	var color: Color = spec.colors[randi() % spec.colors.size()] if not spec.colors.is_empty() else Color.WHITE
	var v := _make(spec_id, color)
	vehicles.append(v)
	Game.add_stat("vehicles_bought")
	Game.missions.evaluate()
	Game.notify("%s delivered to your garage." % spec.display_name, "success")
	return true

func sell(uid: String) -> bool:
	var v := get_vehicle(uid)
	if v.is_empty():
		return false
	if vehicles.size() <= 1:
		Game.notify("You cannot sell your only vehicle.", "error")
		return false
	var value := int(vehicle_value(uid) * 0.65)
	vehicles.erase(v)
	if active_uid == uid:
		active_uid = vehicles[0]["uid"]
	Game.earn(value, "Sold %s" % Data.vehicle_spec(v["spec_id"]).display_name)
	Game.notify("Vehicle sold for %s." % Game.format_money(value), "success")
	return true

func vehicle_value(uid: String) -> int:
	var v := get_vehicle(uid)
	if v.is_empty():
		return 0
	var spec: VehicleSpec = Data.vehicle_spec(v["spec_id"])
	if spec == null:
		return 0
	var value := spec.price
	for part in v["upgrades"]:
		value += upgrade_cost_at(int(v["upgrades"][part]), part)
	return maxi(1000, value - int(v["damage"]) * spec.price / 200)

func get_vehicle(uid: String) -> Dictionary:
	for v in vehicles:
		if v["uid"] == uid:
			return v
	return {}

func active_vehicle() -> Dictionary:
	return get_vehicle(active_uid)

func get_spec(uid: String) -> VehicleSpec:
	var v := get_vehicle(uid)
	if v.is_empty():
		return null
	return Data.vehicle_spec(v["spec_id"])

func activate(uid: String) -> void:
	if get_vehicle(uid).is_empty():
		return
	active_uid = uid
	for v in vehicles:
		v["stored"] = v["uid"] != uid

func upgrade_cost(uid: String, part: String) -> int:
	var v := get_vehicle(uid)
	if v.is_empty() or not PART_BASE.has(part):
		return 0
	var lvl := int(v["upgrades"].get(part, 0))
	return upgrade_cost_at(lvl, part)

func upgrade_cost_at(level: int, part: String) -> int:
	var base := int(PART_BASE.get(part, 1000))
	return int(round(base * pow(1.55, level)))

func upgrade(uid: String, part: String) -> bool:
	var v := get_vehicle(uid)
	if v.is_empty() or not PART_BASE.has(part):
		return false
	var lvl := int(v["upgrades"].get(part, 0))
	if lvl >= MAX_UPGRADE:
		Game.notify("Already at maximum level.", "error")
		return false
	var cost := upgrade_cost(uid, part)
	if not Game.spend(cost, "Upgrade %s" % PART_LABEL[part], {"uid": uid, "part": part}):
		return false
	v["upgrades"][part] = lvl + 1
	Game.notify("%s upgraded to level %d." % [PART_LABEL[part], lvl + 1], "success")
	return true

func repair(uid: String) -> bool:
	var v := get_vehicle(uid)
	if v.is_empty():
		return false
	var dmg := float(v["damage"])
	if dmg < 0.5:
		Game.notify("No repairs needed.", "info")
		return false
	var spec: VehicleSpec = Data.vehicle_spec(v["spec_id"])
	var cost := maxi(80, int(dmg / 100.0 * spec.price * 0.25))
	if not Game.spend(cost, "Repairs", {"uid": uid}):
		return false
	v["damage"] = 0.0
	Game.notify("Repairs complete.", "success")
	return true

func paint(uid: String, color: Color) -> bool:
	var v := get_vehicle(uid)
	if v.is_empty():
		return false
	if not Game.spend(350, "Paint job", {"uid": uid}):
		return false
	v["paint"] = color.to_html(false)
	Game.notify("New paint applied.", "success")
	return true

func add_damage(uid: String, amount: float) -> void:
	var v := get_vehicle(uid)
	if v.is_empty():
		return
	v["damage"] = clampf(float(v["damage"]) + amount, 0.0, 100.0)

func effective_stats(uid: String) -> Dictionary:
	var v := get_vehicle(uid)
	if v.is_empty():
		return {}
	var spec: VehicleSpec = Data.vehicle_spec(v["spec_id"])
	var u: Dictionary = v["upgrades"]
	var damage_penalty := 1.0 - clampf(float(v["damage"]) / 160.0, 0.0, 0.35)
	var power := spec.engine_power * (1.0 + 0.10 * int(u["engine"]) + 0.02 * int(u["exhaust"])) * damage_penalty
	var top := spec.top_speed_kmh * (1.0 + 0.05 * int(u["engine"]))
	var grip := spec.grip * (1.0 + 0.055 * int(u["tires"]))
	var brake := spec.brake_force * (1.0 + 0.18 * int(u["brakes"]))
	var mass := spec.mass * (1.0 - 0.018 * int(u["body"]))
	var steer := spec.steering_degrees * (1.0 + 0.03 * int(u["suspension"]))
	var shift := 1.0 + 0.06 * int(u["transmission"])
	return {
		"power": power, "top_speed": top, "grip": grip, "brake": brake,
		"mass": mass, "steering": steer, "shift_time": shift,
		"damage": float(v["damage"]), "paint": str(v["paint"]),
	}

func to_dict() -> Dictionary:
	return {"active": active_uid, "vehicles": vehicles.duplicate(true)}

func from_dict(data: Dictionary) -> void:
	vehicles.clear()
	var arr = data.get("vehicles", [])
	if typeof(arr) == TYPE_ARRAY:
		for e in arr:
			if typeof(e) != TYPE_DICTIONARY:
				continue
			var spec_id := str(e.get("spec_id", ""))
			if Data.vehicle_spec(spec_id) == null:
				continue
			var upg: Dictionary = e.get("upgrades", {})
			var v := {
				"uid": str(e.get("uid", "v_%d" % randi())),
				"spec_id": spec_id,
				"paint": str(e.get("paint", "888888")),
				"upgrades": {},
				"damage": clampf(float(e.get("damage", 0.0)), 0.0, 100.0),
				"stored": bool(e.get("stored", false)),
				"plate": str(e.get("plate", _plate())),
			}
			for part in PART_BASE:
				v["upgrades"][part] = clampi(int(upg.get(part, 0)), 0, MAX_UPGRADE)
			vehicles.append(v)
	if vehicles.is_empty():
		setup_starter()
	active_uid = str(data.get("active", ""))
	if get_vehicle(active_uid).is_empty():
		active_uid = vehicles[0]["uid"]
