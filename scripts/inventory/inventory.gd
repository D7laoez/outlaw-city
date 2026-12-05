extends Node
## Simple stacked inventory used by missions and businesses (parts, cargo,
## consumables). Data-only, validated on load.

var items: Dictionary = {}
var capacity := 40

func reset() -> void:
	items.clear()

func add_item(id: String, qty := 1) -> bool:
	if id == "" or qty <= 0:
		return false
	if total_count() + qty > capacity:
		Game.notify("Inventory full.", "error")
		return false
	items[id] = int(items.get(id, 0)) + qty
	return true

func remove_item(id: String, qty := 1) -> bool:
	if not items.has(id):
		return false
	var have := int(items[id])
	if have < qty:
		return false
	if have == qty:
		items.erase(id)
	else:
		items[id] = have - qty
	return true

func has_item(id: String, qty := 1) -> bool:
	return int(items.get(id, 0)) >= qty

func count(id: String) -> int:
	return int(items.get(id, 0))

func total_count() -> int:
	var n := 0
	for k in items:
		n += int(items[k])
	return n

func to_dict() -> Dictionary:
	return {"items": items.duplicate(true), "capacity": capacity}

func from_dict(data: Dictionary) -> void:
	items.clear()
	var raw = data.get("items", {})
	if typeof(raw) == TYPE_DICTIONARY:
		for k in raw.keys():
			var q := int(raw[k])
			if q > 0:
				items[str(k)] = q
	capacity = clampi(int(data.get("capacity", 40)), 1, 200)
