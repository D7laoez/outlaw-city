extends Control
## Race board. Lists every event from Data.RACES with its real entry
## requirements. Starting a race is not wired to a race runner yet, so the
## control is disabled and says so instead of pretending to work.

signal closed

var _body: VBoxContainer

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
	var t := UIFactory.title("RACE BOARD", 28)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	head.add_child(UIFactory.chip("RACING ENGINE: MILESTONE 4", UIFactory.WARNING))
	root.add_child(head)
	root.add_child(UIFactory.label("Events, checkpoints and rewards are data-complete. The race runner and opponents land in milestone 4, so starts are disabled in this build.", 13, UIFactory.MUTED))
	root.add_child(UIFactory.hline())

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 400)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	_body = UIFactory.vbox(6)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_body)

	var close := UIFactory.button("CLOSE", true, 44)
	close.pressed.connect(func() -> void: closed.emit())
	root.add_child(close)
	_build()

func preselect(_race_id: String) -> void:
	pass

func _build() -> void:
	for r in Data.RACES:
		var panel := UIFactory.panel()
		var row := UIFactory.hbox(14)
		panel.add_child(row)
		var info := UIFactory.vbox(2)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_child(UIFactory.label(str(r["name"]), 17, UIFactory.TEXT, HORIZONTAL_ALIGNMENT_LEFT, true))
		info.add_child(UIFactory.label("%s  ·  %d lap%s  ·  %d checkpoints" % [
			str(r["district"]).to_upper(),
			int(r["laps"]),
			"" if int(r["laps"]) == 1 else "s",
			(r["checkpoints"] as Array).size(),
		], 12, UIFactory.MUTED))
		info.add_child(UIFactory.label("ENTRY %s  ·  REWARD %s  ·  %d REP  ·  LEVEL %d+" % [
			Game.format_money(int(r["entry_fee"])),
			Game.format_money(int(r["reward"])),
			int(r["rep"]),
			int(r["min_level"]),
		], 12, UIFactory.WARNING))
		row.add_child(info)
		var start := UIFactory.button("START", false, 40)
		start.disabled = true
		start.tooltip_text = "Race runner arrives in milestone 4."
		row.add_child(start)
		_body.add_child(panel)
