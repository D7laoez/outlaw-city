class_name DealershipUI
extends Control
## Vehicle dealership and property broker. Purchases go through GameManager's
## validated transaction path (and through the server when online).

signal closed

var tab := 0
var _body: VBoxContainer
var _money: Label

func _ready() -> void:
	theme = UIFactory.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	UIFactory.dim_overlay(self)
	var box := UIFactory.modal(self, 980)
	var root := UIFactory.vbox(10)
	box.add_child(root)

	var head := UIFactory.hbox(14)
	var t := UIFactory.title("DEALERSHIP", 28)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	_money = UIFactory.label(Game.format_money(Game.money), 20, UIFactory.ACCENT, HORIZONTAL_ALIGNMENT_RIGHT, true)
	head.add_child(_money)
	root.add_child(head)
	root.add_child(UIFactory.label("Vehicles are delivered to your garage. Properties are permanent and add storage.", 12, UIFactory.MUTED))
	root.add_child(UIFactory.hline())

	var tabs := UIFactory.hbox(6)
	_tab(tabs, "VEHICLES", 0)
	_tab(tabs, "PROPERTIES", 1)
	root.add_child(tabs)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 430)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	_body = UIFactory.vbox(6)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_body)

	var close := UIFactory.button("BACK", true, 44)
	close.pressed.connect(func() -> void: closed.emit())
	root.add_child(close)
	_refresh()

func _tab(parent: Control, text: String, idx: int) -> void:
	var b := UIFactory.button(text, tab == idx, 40)
	b.pressed.connect(func() -> void:
		tab = idx
		_refresh()
	)
	parent.add_child(b)

func _refresh() -> void:
	UIFactory.clear(_body)
	if _money:
		_money.text = Game.format_money(Game.money)
	if tab == 0:
		_build_vehicles()
	else:
		_build_properties()

func _build_vehicles() -> void:
	_body.add_child(UIFactory.label("OWNED: %d / %d" % [Game.garage.vehicles.size(), Game.garage.capacity()], 11, UIFactory.MUTED))
	for id in Data.VEHICLE_IDS:
		var spec: VehicleSpec = Data.vehicle_spec(id)
		if spec == null:
			continue
		var row := UIFactory.panel()
		var h := UIFactory.hbox(12)
		row.add_child(h)
		var info := UIFactory.vbox(2)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_child(UIFactory.label(spec.display_name, 17, UIFactory.TEXT, HORIZONTAL_ALIGNMENT_LEFT, true))
		info.add_child(UIFactory.label("%s  ·  %d kW  ·  %d km/h  ·  %d kg  ·  %s" % [
			spec.klass.to_upper(), int(spec.engine_power), int(spec.top_speed_kmh), int(spec.mass), spec.drivetrain.to_upper(),
		], 12, UIFactory.MUTED))
		h.add_child(info)
		h.add_child(UIFactory.label(Game.format_money(spec.price), 16, UIFactory.ACCENT, HORIZONTAL_ALIGNMENT_RIGHT, true))
		var buy := UIFactory.button("BUY", true, 38)
		buy.disabled = not Game.can_afford(spec.price) or Game.garage.vehicles.size() >= Game.garage.capacity()
		buy.pressed.connect(func() -> void:
			Game.purchase_vehicle(id)
			_refresh()
		)
		h.add_child(buy)
		_body.add_child(row)

func _build_properties() -> void:
	for id in Data.PROPERTIES.keys():
		var def: Dictionary = Data.PROPERTIES[id]
		var row := UIFactory.panel()
		var h := UIFactory.hbox(12)
		row.add_child(h)
		var info := UIFactory.vbox(2)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_child(UIFactory.label(str(def["name"]), 17, UIFactory.TEXT, HORIZONTAL_ALIGNMENT_LEFT, true))
		info.add_child(UIFactory.label("%s  ·  %s  ·  %d vehicle slots" % [
			str(def["district"]).to_upper(), str(def["type"]).to_upper(), int(def.get("slots", 0)),
		], 11, UIFactory.MUTED))
		info.add_child(UIFactory.label(str(def.get("desc", "")), 12, Color("7c8494")))
		h.add_child(info)
		if Game.properties.is_owned(id):
			h.add_child(UIFactory.chip("OWNED", UIFactory.SUCCESS))
		else:
			h.add_child(UIFactory.label(Game.format_money(int(def["price"])), 16, UIFactory.ACCENT, HORIZONTAL_ALIGNMENT_RIGHT, true))
			var buy := UIFactory.button("BUY", false, 38)
			buy.disabled = not Game.can_afford(int(def["price"]))
			buy.pressed.connect(func() -> void:
				Game.purchase_property(id)
				_refresh()
			)
			h.add_child(buy)
		_body.add_child(row)
