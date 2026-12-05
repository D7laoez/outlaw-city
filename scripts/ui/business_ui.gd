extends Control
## Business and finance dashboard. Owned businesses, upgrades, the purchase
## catalog and the live transaction ledger from GameManager.

signal closed

var world: Node
var _owned: VBoxContainer
var _catalog: VBoxContainer
var _ledger: VBoxContainer
var _summary: Label
var _status: Label

func _ready() -> void:
	theme = UIFactory.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	UIFactory.dim_overlay(self)
	var box := UIFactory.modal(self, 1060)
	var root := UIFactory.vbox(10)
	box.add_child(root)

	var head := UIFactory.hbox(14)
	var t := UIFactory.title("BUSINESS & FINANCE", 28)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	head.add_child(UIFactory.label("BALANCE %s" % Game.format_money(Game.money), 16, UIFactory.ACCENT, HORIZONTAL_ALIGNMENT_RIGHT, true))
	root.add_child(head)
	_summary = UIFactory.label("", 14, UIFactory.TEXT)
	root.add_child(_summary)
	root.add_child(UIFactory.hline())

	var cols := UIFactory.hbox(20)
	root.add_child(cols)

	var left := UIFactory.vbox(6)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(left)
	left.add_child(UIFactory.label("YOUR BUSINESSES", 12, UIFactory.ACCENT, HORIZONTAL_ALIGNMENT_LEFT, true))
	_owned = UIFactory.vbox(6)
	left.add_child(_owned)
	left.add_child(UIFactory.hline())
	left.add_child(UIFactory.label("BUY A BUSINESS", 12, UIFactory.ACCENT, HORIZONTAL_ALIGNMENT_LEFT, true))
	var cat_scroll := ScrollContainer.new()
	cat_scroll.custom_minimum_size = Vector2(0, 250)
	cat_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cat_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(cat_scroll)
	_catalog = UIFactory.vbox(5)
	_catalog.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cat_scroll.add_child(_catalog)

	var right := UIFactory.vbox(6)
	right.custom_minimum_size = Vector2(320, 0)
	cols.add_child(right)
	right.add_child(UIFactory.label("RECENT TRANSACTIONS", 12, UIFactory.ACCENT, HORIZONTAL_ALIGNMENT_LEFT, true))
	var ledger_scroll := ScrollContainer.new()
	ledger_scroll.custom_minimum_size = Vector2(320, 320)
	ledger_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(ledger_scroll)
	_ledger = UIFactory.vbox(4)
	_ledger.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ledger_scroll.add_child(_ledger)

	_status = UIFactory.label("", 13, UIFactory.MUTED)
	root.add_child(_status)
	var close := UIFactory.button("CLOSE", true, 44)
	close.pressed.connect(func() -> void: closed.emit())
	root.add_child(close)
	_rebuild()

func _rebuild() -> void:
	var inc: int = Game.businesses.total_income()
	var exp: int = Game.businesses.total_expenses()
	var net: int = Game.businesses.net_daily()
	_summary.text = "Assets %s  ·  Daily income %s  ·  Daily costs %s  ·  Net %s per day" % [
		Game.format_money(Game.money),
		Game.format_money(inc),
		Game.format_money(exp),
		Game.format_money(net),
	]
	UIFactory.clear(_owned)
	UIFactory.clear(_catalog)
	UIFactory.clear(_ledger)

	if Game.businesses.owned.is_empty():
		_owned.add_child(UIFactory.label("No businesses yet. Start with a repair bay.", 14, UIFactory.MUTED))
	for id in Game.businesses.owned.keys():
		var spec: BusinessSpec = Data.business_spec(str(id))
		if spec == null:
			continue
		var row := UIFactory.hbox(12)
		var info := UIFactory.vbox(1)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_child(UIFactory.label("%s  ·  level %d" % [spec.display_name, Game.businesses.get_level(str(id))], 15, UIFactory.TEXT, HORIZONTAL_ALIGNMENT_LEFT, true))
		info.add_child(UIFactory.label("+%s in  ·  -%s out  ·  %d staff" % [
			Game.format_money(Game.businesses.daily_income(str(id))),
			Game.format_money(Game.businesses.daily_expense(str(id))),
			int(Game.businesses.owned[id].get("employees", 0)),
		], 12, UIFactory.MUTED))
		row.add_child(info)
		var lvl: int = Game.businesses.get_level(str(id))
		var upgrade := UIFactory.button("MAX" if lvl >= spec.max_level else "UPGRADE  %s" % Game.format_money(spec.upgrade_price(lvl)), false, 36)
		upgrade.disabled = lvl >= spec.max_level
		upgrade.pressed.connect(func() -> void:
			if Game.businesses.upgrade(str(id)):
				_set_status("%s upgraded." % spec.display_name, UIFactory.SUCCESS)
			_rebuild()
		)
		row.add_child(upgrade)
		_owned.add_child(row)

	for id in Data.BUSINESS_IDS:
		var spec: BusinessSpec = Data.business_spec(str(id))
		if spec == null or Game.businesses.is_owned(str(id)):
			continue
		var row := UIFactory.hbox(10)
		var info := UIFactory.vbox(1)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_child(UIFactory.label("%s  ·  %s" % [spec.display_name, spec.district.to_upper()], 14, UIFactory.TEXT))
		info.add_child(UIFactory.label("%s/day gross  ·  %d staff" % [Game.format_money(spec.base_income), spec.employees], 12, UIFactory.MUTED))
		row.add_child(info)
		var buy := UIFactory.button(Game.format_money(spec.price), false, 36)
		buy.disabled = not Game.can_afford(spec.price)
		var bid := str(id)
		buy.pressed.connect(func() -> void:
			if Game.businesses.purchase(bid):
				_set_status("%s acquired." % bid, UIFactory.SUCCESS)
			_rebuild()
		)
		row.add_child(buy)
		_catalog.add_child(row)

	var txns: Array = Game.transactions
	var shown := 0
	for i in range(txns.size() - 1, -1, -1):
		if shown >= 12:
			break
		var t: Dictionary = txns[i]
		var amount := int(t.get("amount", 0))
		var color := UIFactory.SUCCESS if amount >= 0 else UIFactory.DANGER
		var line := UIFactory.hbox(8)
		var reason := UIFactory.label(str(t.get("reason", "")), 12, UIFactory.MUTED)
		reason.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(reason)
		line.add_child(UIFactory.label("%s%s" % ["+" if amount > 0 else "", Game.format_money(amount)], 12, color, HORIZONTAL_ALIGNMENT_RIGHT, true))
		_ledger.add_child(line)
		shown += 1
	if shown == 0:
		_ledger.add_child(UIFactory.label("No transactions yet.", 12, UIFactory.MUTED))

func _set_status(text: String, color: Color) -> void:
	_status.text = text
	_status.add_theme_color_override("font_color", color)
