extends Control
## Mission journal. Objectives are read from the live mission engine, so the
## text always matches what the simulation is actually evaluating.

signal closed

var _body: VBoxContainer
var _status: Label

func _ready() -> void:
	theme = UIFactory.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	UIFactory.dim_overlay(self)
	var box := UIFactory.modal(self, 820)
	var root := UIFactory.vbox(10)
	box.add_child(root)

	var head := UIFactory.hbox(14)
	var t := UIFactory.title("MISSION JOURNAL", 28)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	head.add_child(UIFactory.label("%d done" % Game.missions.completed.size(), 15, UIFactory.ACCENT, HORIZONTAL_ALIGNMENT_RIGHT, true))
	root.add_child(head)
	root.add_child(UIFactory.hline())

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 460)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	_body = UIFactory.vbox(8)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_body)

	_status = UIFactory.label("", 13, UIFactory.MUTED)
	root.add_child(_status)
	var close := UIFactory.button("CLOSE", true, 44)
	close.pressed.connect(func() -> void: closed.emit())
	root.add_child(close)
	_rebuild()

func _rebuild() -> void:
	UIFactory.clear(_body)

	_body.add_child(UIFactory.label("ACTIVE", 12, UIFactory.ACCENT, HORIZONTAL_ALIGNMENT_LEFT, true))
	if Game.missions.active.is_empty():
		_body.add_child(UIFactory.label("Nothing active. Check the available list below.", 13, UIFactory.MUTED))
	for id in Game.missions.active.keys():
		var d = Game.missions.def(str(id))
		if d == null:
			continue
		_body.add_child(_card(str(id), d, false))

	_body.add_child(UIFactory.hline())
	_body.add_child(UIFactory.label("AVAILABLE", 12, UIFactory.ACCENT, HORIZONTAL_ALIGNMENT_LEFT, true))
	var available: Array = Game.missions.available_ids()
	if available.is_empty():
		_body.add_child(UIFactory.label("No jobs on the board right now.", 13, UIFactory.MUTED))
	for id in available:
		var d = Game.missions.def(id)
		if d == null:
			continue
		_body.add_child(_card(id, d, true))

	if not Game.missions.completed.is_empty():
		_body.add_child(UIFactory.hline())
		_body.add_child(UIFactory.label("COMPLETED", 12, UIFactory.ACCENT, HORIZONTAL_ALIGNMENT_LEFT, true))
		for id in Game.missions.completed:
			var d = Game.missions.def(str(id))
			var title := str(d.get("title", id)) if d != null else str(id)
			_body.add_child(UIFactory.label("✓  %s" % title, 13, UIFactory.SUCCESS))

func _card(id: String, d: Dictionary, offer_start: bool) -> Control:
	var panel := UIFactory.panel()
	var row := UIFactory.hbox(12)
	panel.add_child(row)
	var info := UIFactory.vbox(2)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(UIFactory.label(str(d.get("title", id)), 17, UIFactory.TEXT, HORIZONTAL_ALIGNMENT_LEFT, true))
	info.add_child(UIFactory.label("%s  ·  %s" % [str(d.get("giver", "")), str(d.get("district", "")).to_upper()], 11, UIFactory.MUTED))
	info.add_child(UIFactory.label(str(d.get("summary", "")), 13, UIFactory.MUTED))
	var dialogue := str(d.get("dialogue", ""))
	if dialogue != "":
		info.add_child(UIFactory.label("“%s”" % dialogue, 12, Color("8f97a8")))
	if Game.missions.is_active(id):
		info.add_child(UIFactory.label("OBJECTIVE  %s" % Game.missions.objective_text(id), 13, UIFactory.TEXT))
	var rewards: Dictionary = d.get("rewards", {})
	info.add_child(UIFactory.label("REWARD  %s  ·  %d XP" % [Game.format_money(int(rewards.get("money", 0))), int(rewards.get("xp", 0))], 12, UIFactory.WARNING))
	row.add_child(info)
	if offer_start:
		var start := UIFactory.button("START", true, 40)
		start.pressed.connect(func() -> void:
			if Game.missions.start(id):
				_set_status("Mission started: %s" % str(d.get("title", id)), UIFactory.SUCCESS)
			else:
				_set_status("Cannot start that mission yet.", UIFactory.WARNING)
			_rebuild()
		)
		row.add_child(start)
	return panel

func _set_status(text: String, color: Color) -> void:
	_status.text = text
	_status.add_theme_color_override("font_color", color)
