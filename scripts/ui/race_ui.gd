extends Control
## Race board. START is wired to the real RaceManager: registration, fees,
## countdown, checkpoints, AI opponents and rewards all come from live state.

signal closed

var world: Node
var _body: VBoxContainer
var _status: Label
var _preselect := ""

func _ready() -> void:
	theme = UIFactory.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	var parent := get_parent()
	if parent and "world" in parent:
		world = parent.world
	UIFactory.dim_overlay(self)
	var box := UIFactory.modal(self, 880)
	var root := UIFactory.vbox(10)
	box.add_child(root)

	var head := UIFactory.hbox(14)
	var t := UIFactory.title("RACE BOARD", 28)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var driving := world != null and world.player != null and world.player.current_vehicle != null
	head.add_child(UIFactory.chip("IN CAR" if driving else "ON FOOT", UIFactory.SUCCESS if driving else UIFactory.WARNING))
	root.add_child(head)
	root.add_child(UIFactory.label("Register from inside your vehicle. Entry fees are charged immediately; prize money is paid on the result.", 13, UIFactory.MUTED))
	root.add_child(UIFactory.hline())

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 430)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	_body = UIFactory.vbox(6)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_body)

	_status = UIFactory.label("", 13, UIFactory.MUTED)
	root.add_child(_status)
	var close := UIFactory.button("CLOSE", true, 44)
	close.pressed.connect(func() -> void: closed.emit())
	root.add_child(close)
	_build()

func preselect(race_id: String) -> void:
	if race_id != "":
		_preselect = race_id
		if _body:
			_build()

func _build() -> void:
	UIFactory.clear(_body)
	for r in Data.RACES:
		var id := str(r["id"])
		var panel := UIFactory.panel()
		if id == _preselect:
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(0.10, 0.11, 0.14)
			sb.border_color = UIFactory.ACCENT
			sb.set_border_width_all(1)
			sb.set_corner_radius_all(3)
			sb.content_margin_left = 18
			sb.content_margin_right = 18
			sb.content_margin_top = 16
			sb.content_margin_bottom = 16
			panel.add_theme_stylebox_override("panel", sb)
		var row := UIFactory.hbox(14)
		panel.add_child(row)
		var info := UIFactory.vbox(2)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_child(UIFactory.label(str(r["name"]), 17, UIFactory.TEXT, HORIZONTAL_ALIGNMENT_LEFT, true))
		info.add_child(UIFactory.label("%s  ·  %d lap%s  ·  %d checkpoints" % [
			str(r["district"]).to_upper(), int(r["laps"]),
			"" if int(r["laps"]) == 1 else "s", (r["checkpoints"] as Array).size(),
		], 12, UIFactory.MUTED))
		info.add_child(UIFactory.label("ENTRY %s  ·  PRIZE %s  ·  %d REP  ·  LEVEL %d+" % [
			Game.format_money(int(r["entry_fee"])), Game.format_money(int(r["reward"])),
			int(r["rep"]), int(r["min_level"]),
		], 12, UIFactory.WARNING))
		row.add_child(info)

		var eligible := _eligible(r)
		var start := UIFactory.button("START", true, 40)
		start.disabled = not eligible["ok"]
		start.tooltip_text = eligible["reason"]
		start.pressed.connect(func() -> void: _start_race(id))
		row.add_child(start)
		var why := UIFactory.label(str(eligible["reason"]), 11, UIFactory.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
		why.custom_minimum_size = Vector2(150, 0)
		row.add_child(why)
		_body.add_child(panel)

func _eligible(r: Dictionary) -> Dictionary:
	if world == null or world.player == null:
		return {"ok": false, "reason": "no world"}
	if world.player.current_vehicle == null:
		return {"ok": false, "reason": "get in a car"}
	if world.race == null:
		return {"ok": false, "reason": "race system offline"}
	if world.race.is_racing():
		return {"ok": false, "reason": "race already running"}
	if Game.level < int(r["min_level"]):
		return {"ok": false, "reason": "level %d required" % int(r["min_level"])}
	if not Game.can_afford(int(r["entry_fee"])):
		return {"ok": false, "reason": "entry fee"}
	return {"ok": true, "reason": "ready"}

func _start_race(id: String) -> void:
	if world == null or world.race == null:
		_set_status("Race system unavailable.", UIFactory.DANGER)
		return
	var ok: bool = world.race.start_race(id)
	if ok:
		_set_status("Registered. Closing the board.", UIFactory.SUCCESS)
		closed.emit()
	else:
		_set_status("Registration rejected. Check the requirements.", UIFactory.WARNING)
		_build()

func _set_status(text: String, color: Color) -> void:
	_status.text = text
	_status.add_theme_color_override("font_color", color)
