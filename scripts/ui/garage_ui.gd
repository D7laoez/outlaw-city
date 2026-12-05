extends Control
## Garage screen. Every control calls a real GarageManager or world method and
## then rebuilds itself from the resulting state, so the panel can never show
## something the simulation does not agree with.

signal closed

const PARTS := ["engine", "transmission", "brakes", "tires", "suspension", "exhaust", "body"]
const PART_LABEL := {
	"engine": "Engine", "transmission": "Transmission", "brakes": "Brakes",
	"tires": "Tires", "suspension": "Suspension", "exhaust": "Exhaust", "body": "Body Kit",
}

var world: Node
var selected_uid := ""
var _list: VBoxContainer
var _detail: VBoxContainer
var _balance: Label
var _status: Label

func _ready() -> void:
	theme = UIFactory.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	var parent := get_parent()
	if parent and "world" in parent:
		world = parent.world
	UIFactory.dim_overlay(self)
	var box := UIFactory.modal(self, 1040)
	var root := UIFactory.vbox(10)
	box.add_child(root)

	var head := UIFactory.hbox(14)
	var t := UIFactory.title("GARAGE", 30)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	_balance = UIFactory.label("", 16, UIFactory.ACCENT, HORIZONTAL_ALIGNMENT_RIGHT, true)
	head.add_child(_balance)
	root.add_child(head)
	root.add_child(UIFactory.hline())

	var cols := UIFactory.hbox(18)
	root.add_child(cols)
	var left := UIFactory.vbox(6)
	left.custom_minimum_size = Vector2(330, 420)
	cols.add_child(left)
	left.add_child(UIFactory.label("OWNED VEHICLES", 12, UIFactory.ACCENT, HORIZONTAL_ALIGNMENT_LEFT, true))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(330, 396)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)
	_list = UIFactory.vbox(5)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)

	var right := ScrollContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.custom_minimum_size = Vector2(600, 420)
	right.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cols.add_child(right)
	_detail = UIFactory.vbox(8)
	_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_child(_detail)

	_status = UIFactory.label("", 13, UIFactory.MUTED)
	root.add_child(_status)
	var actions := UIFactory.hbox(8)
	var dealer := UIFactory.button("DEALERSHIP & PROPERTY", false, 44)
	dealer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dealer.pressed.connect(func() -> void:
		var ui := get_parent()
		closed.emit()
		if ui and ui.has_method("open_dealership"):
			ui.call_deferred("open_dealership")
	)
	actions.add_child(dealer)
	var close := UIFactory.button("CLOSE", true, 44)
	close.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	close.pressed.connect(func() -> void: closed.emit())
	actions.add_child(close)
	root.add_child(actions)

	if not Game.garage.active_uid.is_empty():
		selected_uid = Game.garage.active_uid
	elif not Game.garage.vehicles.is_empty():
		selected_uid = str(Game.garage.vehicles[0]["uid"])
	_rebuild()

func _rebuild() -> void:
	_balance.text = "BALANCE %s" % Game.format_money(Game.money)
	UIFactory.clear(_list)
	UIFactory.clear(_detail)
	for v in Game.garage.vehicles:
		var uid := str(v["uid"])
		var spec: VehicleSpec = Data.vehicle_spec(str(v["spec_id"]))
		var label := spec.display_name if spec else str(v["spec_id"])
		var suffix := "  ·  ACTIVE" if uid == Game.garage.active_uid else ""
		var b := UIFactory.button("%s  ·  %s%s" % [label, str(v.get("plate", "")), suffix], uid == selected_uid, 40)
		b.pressed.connect(func() -> void:
			selected_uid = uid
			AudioMgr.play_ui("click")
			_rebuild()
		)
		_list.add_child(b)
	if Game.garage.vehicles.is_empty():
		_detail.add_child(UIFactory.label("Your garage is empty.", 16, UIFactory.MUTED))
		return
	var data: Dictionary = Game.garage.get_vehicle(selected_uid)
	if data.is_empty():
		selected_uid = str(Game.garage.vehicles[0]["uid"])
		data = Game.garage.get_vehicle(selected_uid)
	_diff(data)

func _diff(data: Dictionary) -> void:
	var uid := str(data["uid"])
	var spec: VehicleSpec = Data.vehicle_spec(str(data["spec_id"]))
	if spec == null:
		return
	var stats: Dictionary = Game.garage.effective_stats(uid)

	_detail.add_child(UIFactory.title(spec.display_name, 26))
	_detail.add_child(UIFactory.label("%s  ·  PLATE %s  ·  RESALE %s" % [spec.klass.to_upper(), str(data.get("plate", "")), Game.format_money(Game.garage.vehicle_value(uid))], 13, UIFactory.MUTED))
	_detail.add_child(UIFactory.hline())

	var stat_row := UIFactory.hbox(18)
	_stat(stat_row, "POWER", "%d kW" % int(stats.get("power", 0.0)))
	_stat(stat_row, "TOP SPEED", "%d km/h" % int(stats.get("top_speed", 0.0)))
	_stat(stat_row, "MASS", "%d kg" % int(stats.get("mass", 0.0)))
	_stat(stat_row, "GRIP", "%.2f" % float(stats.get("grip", 0.0)))
	_detail.add_child(stat_row)

	var damage := float(data.get("damage", 0.0))
	var repair_cost := maxi(80, int(damage / 100.0 * spec.price * 0.25))
	_detail.add_child(UIFactory.label("CONDITION  %d%% damage  ·  repair %s" % [int(damage), Game.format_money(repair_cost)], 14, UIFactory.TEXT))
	_detail.add_child(UIFactory.hline())

	_detail.add_child(UIFactory.label("UPGRADES", 12, UIFactory.ACCENT, HORIZONTAL_ALIGNMENT_LEFT, true))
	for part in PARTS:
		var row := UIFactory.hbox(10)
		var lvl := int(data["upgrades"].get(part, 0))
		var name_lbl := UIFactory.label(PART_LABEL[part], 14, UIFactory.TEXT)
		name_lbl.custom_minimum_size = Vector2(150, 0)
		row.add_child(name_lbl)
		var level_lbl := UIFactory.label("%d / %d" % [lvl, Game.garage.MAX_UPGRADE], 13, UIFactory.MUTED)
		level_lbl.custom_minimum_size = Vector2(60, 0)
		row.add_child(level_lbl)
		var cost: int = Game.garage.upgrade_cost(uid, part)
		var b := UIFactory.button("MAX" if lvl >= Game.garage.MAX_UPGRADE else "UPGRADE  %s" % Game.format_money(cost), false, 34)
		b.disabled = lvl >= Game.garage.MAX_UPGRADE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void:
			if Game.garage.upgrade(uid, part):
				_set_status("%s upgraded." % PART_LABEL[part], UIFactory.SUCCESS)
			_rebuild()
		)
		row.add_child(b)
		_detail.add_child(row)

	_detail.add_child(UIFactory.hline())
	var actions := UIFactory.hbox(8)
	actions.add_child(_action("REPAIR", func() -> void:
		if Game.garage.repair(uid):
			_set_status("Repairs complete.", UIFactory.SUCCESS)
		_rebuild()
	))
	actions.add_child(_action("REPAINT  $350", func() -> void:
		var palette: Array = spec.colors
		var next: Color = palette[randi() % palette.size()] if not palette.is_empty() else Color(0.6, 0.62, 0.66)
		if Game.garage.paint(uid, next):
			_set_status("Paint applied.", UIFactory.SUCCESS)
		_rebuild()
	))
	var spawned: Node = world.player_vehicle if world and is_instance_valid(world.player_vehicle) else null
	if spawned != null and str(spawned.vehicle_uid) == uid:
		actions.add_child(_action("STORE", func() -> void:
			world.store_vehicle(uid)
			_set_status("Vehicle stored.", UIFactory.SUCCESS)
			_rebuild()
		))
	else:
		var take := _action("TAKE OUT", func() -> void:
			if world == null:
				_set_status("No world loaded.", UIFactory.WARNING)
			elif world.retrieve_vehicle(uid):
				_set_status("Delivered to the home garage.", UIFactory.SUCCESS)
			_rebuild()
		)
		take.disabled = spawned != null
		actions.add_child(take)
	var sell_btn := _action("SELL", func() -> void:
		if Game.garage.sell(uid):
			selected_uid = Game.garage.active_uid
			_set_status("Vehicle sold.", UIFactory.SUCCESS)
		_rebuild()
	)
	if spawned != null and str(spawned.vehicle_uid) == uid:
		sell_btn.disabled = true
		sell_btn.tooltip_text = "Store the car before selling it."
	actions.add_child(sell_btn)
	_detail.add_child(actions)

func _stat(parent: Control, label_text: String, value: String) -> void:
	var v := UIFactory.vbox(0)
	v.add_child(UIFactory.label(label_text, 11, UIFactory.MUTED, HORIZONTAL_ALIGNMENT_LEFT, true))
	v.add_child(UIFactory.label(value, 17, UIFactory.TEXT, HORIZONTAL_ALIGNMENT_LEFT, true))
	parent.add_child(v)

func _action(text: String, cb: Callable) -> Button:
	var b := UIFactory.button(text, false, 40)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(func() -> void:
		AudioMgr.play_ui("click")
		cb.call()
	)
	return b

func _set_status(text: String, color: Color) -> void:
	_status.text = text
	_status.add_theme_color_override("font_color", color)
