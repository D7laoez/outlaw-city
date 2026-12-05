extends Node
## Business ownership, upgrades and daily cash flow.

var owned: Dictionary = {}

func reset() -> void:
	owned.clear()

func is_owned(id: String) -> bool:
	return owned.has(id)

func get_level(id: String) -> int:
	if not owned.has(id):
		return 0
	return int(owned[id].get("level", 1))

func purchase(id: String) -> bool:
	var spec: BusinessSpec = Data.business_spec(id)
	if spec == null:
		Game.notify("Unknown business.", "error")
		return false
	if owned.has(id):
		Game.notify("You already own this business.", "error")
		return false
	if not Game.spend(spec.price, "Bought %s" % spec.display_name, {"business": id}, "buy_business_" + id):
		return false
	owned[id] = {"level": 1, "employees": spec.employees}
	Game.add_stat("businesses_bought")
	Game.add_reputation("business", 4)
	Game.notify("%s acquired. Daily income %s." % [spec.display_name, Game.format_money(spec.income_at(1))], "success")
	return true

func upgrade(id: String) -> bool:
	var spec: BusinessSpec = Data.business_spec(id)
	if spec == null or not owned.has(id):
		return false
	var lvl := get_level(id)
	if lvl >= spec.max_level:
		Game.notify("Business already fully upgraded.", "error")
		return false
	var cost := spec.upgrade_price(lvl)
	if not Game.spend(cost, "Upgraded %s" % spec.display_name, {"business": id, "level": lvl + 1}):
		return false
	owned[id]["level"] = lvl + 1
	owned[id]["employees"] = int(owned[id].get("employees", spec.employees)) + 1
	Game.notify("%s upgraded to level %d." % [spec.display_name, lvl + 1], "success")
	return true

func daily_income(id: String) -> int:
	var spec: BusinessSpec = Data.business_spec(id)
	if spec == null or not owned.has(id):
		return 0
	return spec.income_at(get_level(id))

func daily_expense(id: String) -> int:
	var spec: BusinessSpec = Data.business_spec(id)
	if spec == null or not owned.has(id):
		return 0
	return spec.expense_at(get_level(id))

func total_income() -> int:
	var total := 0
	for id in owned.keys():
		total += daily_income(id)
	return total

func total_expenses() -> int:
	var total := 0
	for id in owned.keys():
		total += daily_expense(id)
	return total

func net_daily() -> int:
	return total_income() - total_expenses()

func advance_day() -> void:
	if owned.is_empty():
		return
	var net := net_daily()
	var total_in := total_income()
	var total_out := total_expenses()
	if net >= 0:
		Game.earn(net, "Business profit (day %d)" % Game.day)
		EventBus.business_income.emit(net, "Businesses")
	else:
		var loss := mini(-net, Game.money)
		Game.spend(loss, "Business operating loss (day %d)" % Game.day)
		EventBus.business_income.emit(-loss, "Businesses")
	Game.notify("Business day: +%s income, -%s costs." % [Game.format_money(total_in), Game.format_money(total_out)], "info")

func to_dict() -> Dictionary:
	return owned.duplicate(true)

func from_dict(data: Dictionary) -> void:
	owned.clear()
	for id in data.keys():
		if Data.business_spec(id) == null:
			continue
		var e = data[id]
		if typeof(e) != TYPE_DICTIONARY:
			continue
		var spec: BusinessSpec = Data.business_spec(id)
		owned[id] = {
			"level": clampi(int(e.get("level", 1)), 1, spec.max_level),
			"employees": clampi(int(e.get("employees", spec.employees)), 0, 50),
		}
