extends Node
## Property ownership: safehouses and vehicle storage. Properties persist and
## extend garage capacity conceptually (slots reported to UI).

var owned: Array[String] = []

func reset() -> void:
	owned.clear()

func is_owned(id: String) -> bool:
	return owned.has(id)

func purchase(id: String) -> bool:
	var def := Data.property_def(id)
	if def.is_empty():
		Game.notify("Unknown property.", "error")
		return false
	if owned.has(id):
		Game.notify("You already own this property.", "error")
		return false
	var price := int(def.get("price", 0))
	if not Game.spend(price, "Bought %s" % def.get("name", id), {"property": id}, "buy_property_" + id):
		return false
	owned.append(id)
	Game.add_stat("properties_bought")
	Game.add_reputation("business", 3)
	Game.notify("%s is now yours." % def.get("name", id), "success")
	return true

func sell(id: String) -> bool:
	if not owned.has(id):
		return false
	var def := Data.property_def(id)
	var value := int(int(def.get("price", 0)) * 0.7)
	owned.erase(id)
	Game.earn(value, "Sold %s" % def.get("name", id))
	return true

func daily_income() -> int:
	var total := 0
	for id in owned:
		total += int(Data.property_def(id).get("income", 0))
	return total

func daily_rent() -> int:
	return daily_income()

func advance_day() -> void:
	var inc := daily_income()
	if inc > 0:
		Game.earn(inc, "Property income")

func total_slots() -> int:
	var total := 4
	for id in owned:
		total += int(Data.property_def(id).get("slots", 0))
	return total

func to_dict() -> Dictionary:
	return {"owned": owned.duplicate()}

func from_dict(data: Dictionary) -> void:
	owned.clear()
	var arr = data.get("owned", [])
	if typeof(arr) == TYPE_ARRAY:
		for id in arr:
			var sid := str(id)
			if not Data.property_def(sid).is_empty() and not owned.has(sid):
				owned.append(sid)
