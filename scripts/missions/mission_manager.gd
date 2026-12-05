extends Node
## Data-driven mission engine. Objectives are evaluated against real game state
## (never scripted flags), so any route that satisfies them counts.

var definitions: Array = []
var active: Dictionary = {}
var completed: Array[String] = []

func reset() -> void:
	active.clear()
	completed.clear()

func setup(defs: Array) -> void:
	definitions = defs.duplicate(true)
	active.clear()
	completed.clear()
	evaluate()

func def(id: String):
	for m in definitions:
		if str(m.get("id", "")) == id:
			return m
	return null

func is_completed(id: String) -> bool:
	return completed.has(id)

func is_active(id: String) -> bool:
	return active.has(id)

func prereqs_met(def: Dictionary) -> bool:
	for p in def.get("prereq", []):
		if not completed.has(str(p)):
			return false
	return true

func available_ids() -> Array[String]:
	var out: Array[String] = []
	for m in definitions:
		var id := str(m.get("id", ""))
		if id == "" or completed.has(id) or active.has(id):
			continue
		if prereqs_met(m):
			out.append(id)
	return out

func start(id: String) -> bool:
	var d = def(id)
	if d == null or active.has(id) or completed.has(id):
		return false
	if not prereqs_met(d):
		Game.notify("Mission locked: finish earlier jobs first.", "error")
		return false
	active[id] = {"started_day": Game.day}
	Game.notify("Mission started: %s" % d.get("title", id), "info")
	return true

func evaluate() -> void:
	_auto_start()
	var finished: Array[String] = []
	for id in active.keys():
		var d = def(id)
		if d != null and _all_done(d):
			finished.append(id)
	for id in finished:
		_complete(id)
	_auto_start()

func _auto_start() -> void:
	for m in definitions:
		var id := str(m.get("id", ""))
		if id == "" or active.has(id) or completed.has(id):
			continue
		if bool(m.get("auto", false)) and prereqs_met(m):
			active[id] = {"started_day": Game.day}

func _all_done(d: Dictionary) -> bool:
	var objs = d.get("objectives", [])
	if typeof(objs) != TYPE_ARRAY or objs.is_empty():
		return false
	for o in objs:
		if typeof(o) != TYPE_DICTIONARY:
			return false
		if not _objective_done(o):
			return false
	return true

func _objective_done(o: Dictionary) -> bool:
	var type := str(o.get("type", ""))
	var target := str(o.get("target", ""))
	var count := maxi(1, int(o.get("count", 1)))
	match type:
		"visit":
			return Game.visited.has(target)
		"own_vehicle":
			if target == "" or target == "any":
				return Game.garage.vehicles.size() >= count
			var n := 0
			for v in Game.garage.vehicles:
				if v["spec_id"] == target:
					n += 1
			return n >= count
		"business":
			if target == "" or target == "any":
				return Game.businesses.owned.size() >= count
			return Game.businesses.is_owned(target)
		"business_count":
			return Game.businesses.owned.size() >= count
		"property":
			if target == "":
				return Game.properties.owned.size() >= count
			return Game.properties.is_owned(target)
		"race_won":
			var wins = Game.stats.get("race_wins", [])
			return wins is Array and wins.has(target)
		"races_won":
			return int(Game.stats.get("races_won", 0)) >= count
		"earn_money":
			return int(Game.stats.get("total_earned", 0)) >= count
		"missions_done":
			return completed.size() >= count
		"wanted_escape":
			return int(Game.stats.get("police_escapes", 0)) >= count
	return false

func _complete(id: String) -> void:
	var d = def(id)
	if d == null:
		active.erase(id)
		return
	active.erase(id)
	if not completed.has(id):
		completed.append(id)
	var rewards: Dictionary = d.get("rewards", {})
	var cash := int(rewards.get("money", 0))
	if cash > 0:
		Game.earn(cash, "Mission: %s" % d.get("title", id))
	Game.add_xp(int(rewards.get("xp", 0)))
	var rep: Dictionary = rewards.get("rep", {})
	for k in rep.keys():
		Game.add_reputation(str(k), int(rep[k]))
	Game.add_stat("missions_done")
	Game.notify("MISSION COMPLETE: %s" % d.get("title", id), "success")
	EventBus.mission_completed.emit(id)

func objective_text(id: String) -> String:
	var d = def(id)
	if d == null:
		return ""
	var objs = d.get("objectives", [])
	if typeof(objs) != TYPE_ARRAY or objs.is_empty():
		return ""
	var o: Dictionary = objs[0]
	var target := str(o.get("target", ""))
	match str(o.get("type", "")):
		"visit":
			for loc in Data.LOCATIONS:
				if loc["id"] == target:
					return "Go to %s" % loc["label"]
			return "Visit %s" % target
		"own_vehicle":
			return "Own a vehicle"
		"business":
			var spec = Data.business_spec(target)
			return "Own %s" % (spec.display_name if spec else target)
		"business_count":
			return "Own %d businesses" % int(o.get("count", 1))
		"property":
			return "Own %s" % Data.property_def(target).get("name", target)
		"race_won":
			var race = Data.race_def(target)
			return "Win %s" % (race["name"] if race else target)
		"races_won":
			return "Win %d races" % int(o.get("count", 1))
		"earn_money":
			return "Earn %s" % Game.format_money(int(o.get("count", 1)))
		"missions_done":
			return "Complete %d missions" % int(o.get("count", 1))
		"wanted_escape":
			return "Escape the police"
	return "Objective"

func current_objective() -> String:
	var ids := active.keys()
	if ids.is_empty():
		return ""
	return objective_text(ids[0])

func to_dict() -> Dictionary:
	return {"active": active.duplicate(true), "completed": completed.duplicate()}

func from_dict(data: Dictionary) -> void:
	active.clear()
	completed.clear()
	var comp = data.get("completed", [])
	if typeof(comp) == TYPE_ARRAY:
		for id in comp:
			var s := str(id)
			if def(s) != null and not completed.has(s):
				completed.append(s)
	var act = data.get("active", {})
	if typeof(act) == TYPE_DICTIONARY:
		for id in act.keys():
			if def(str(id)) != null and not completed.has(str(id)):
				active[str(id)] = {"started_day": int(act[id].get("started_day", 1)) if typeof(act[id]) == TYPE_DICTIONARY else 1}
