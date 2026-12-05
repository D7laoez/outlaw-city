extends Control
## Title screen. Builds itself in code so there are no dead UI files, and every
## button is wired to a real action.

const SettingsPanelScript = preload("res://scripts/ui/settings_panel.gd")
const MultiplayerPanelScript = preload("res://scripts/ui/multiplayer_panel.gd")

var _modal: Control
var _continue_btn: Button

func _ready() -> void:
	theme = UIFactory.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()
	AudioMgr.play_music("music_menu")
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()

func _draw() -> void:
	var w := size.x
	var h := size.y
	draw_rect(Rect2(Vector2.ZERO, size), UIFactory.BG)
	# Vertical tonal bands.
	for i in 22:
		var t := float(i) / 22.0
		var alpha := 0.05 * (1.0 - t)
		draw_rect(Rect2(0, h * t, w, h / 22.0 + 1.0), Color(0.16, 0.20, 0.28, alpha))
	# Horizon glow.
	draw_circle(Vector2(w * 0.78, h * 0.62), minf(w, h) * 0.32, Color(1.0, 0.45, 0.08, 0.035))
	draw_line(Vector2(0, h * 0.72), Vector2(w, h * 0.72), Color(1.0, 0.48, 0.10, 0.16), 1.0)
	# Skyline silhouette, deterministic.
	var rng := RandomNumberGenerator.new()
	rng.seed = 1977
	var x := 0.0
	while x < w:
		var bw := rng.randf_range(38.0, 110.0)
		var bh := rng.randf_range(h * 0.08, h * 0.30)
		var base := h * 0.86
		draw_rect(Rect2(x, base - bh, bw, bh + h * 0.14), Color(0.045, 0.05, 0.065, 0.95))
		for wy in range(int(bh / 16.0)):
			for wx in range(int(bw / 16.0)):
				if rng.randf() < 0.16:
					var p := Vector2(x + 6 + wx * 16, base - bh + 8 + wy * 16)
					draw_rect(Rect2(p, Vector2(3, 3)), Color(1.0, 0.55, 0.2, rng.randf_range(0.15, 0.55)))
		x += bw + rng.randf_range(8.0, 22.0)
	# Corner accents.
	draw_line(Vector2(0, h - 1), Vector2(w * 0.32, h - 1), Color(1, 0.48, 0.1, 0.5), 2.0)
	draw_line(Vector2(w - 1, 0), Vector2(w - 1, h * 0.22), Color(1, 0.48, 0.1, 0.35), 2.0)

func _build() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 78)
	margin.add_theme_constant_override("margin_right", 78)
	margin.add_theme_constant_override("margin_top", 56)
	margin.add_theme_constant_override("margin_bottom", 44)
	add_child(margin)

	var root := HBoxContainer.new()
	root.add_theme_constant_override("separation", 60)
	margin.add_child(root)

	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 6)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_child(left)

	var brand := UIFactory.hbox(10)
	brand.add_child(UIFactory.label("NOVARA CITY", 13, UIFactory.ACCENT, HORIZONTAL_ALIGNMENT_LEFT, true))
	brand.add_child(UIFactory.label("EST. 2026", 13, UIFactory.MUTED))
	left.add_child(brand)

	var title := UIFactory.title("OUTLAW", 92, UIFactory.TEXT)
	title.add_theme_font_size_override("font_size", 96)
	left.add_child(title)
	var title2 := UIFactory.title("CITY", 92, UIFactory.ACCENT)
	title2.add_theme_font_size_override("font_size", 96)
	title2.add_theme_constant_override("line_spacing", -18)
	left.add_child(title2)

	var sub := UIFactory.label("BUILD YOUR EMPIRE. OWN THE STREETS.", 16, UIFactory.MUTED, HORIZONTAL_ALIGNMENT_LEFT, true)
	left.add_child(sub)

	var line := ColorRect.new()
	line.color = UIFactory.ACCENT
	line.custom_minimum_size = Vector2(120, 3)
	left.add_child(line)
	left.add_child(UIFactory.spacer(22))

	var buttons := VBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	buttons.custom_minimum_size = Vector2(360, 0)
	buttons.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	left.add_child(buttons)

	_continue_btn = UIFactory.button("CONTINUE", true, 54)
	_continue_btn.disabled = not SaveMgr.has_any_save()
	_continue_btn.pressed.connect(_on_continue)
	buttons.add_child(_continue_btn)

	var new_btn := UIFactory.button("NEW GAME", false, 50)
	new_btn.pressed.connect(_on_new_game)
	buttons.add_child(new_btn)

	var load_btn := UIFactory.button("LOAD GAME", false, 50)
	load_btn.pressed.connect(_show_slots)
	buttons.add_child(load_btn)

	var mp_btn := UIFactory.button("MULTIPLAYER", false, 50)
	mp_btn.pressed.connect(_show_multiplayer)
	buttons.add_child(mp_btn)

	var settings_btn := UIFactory.button("SETTINGS", false, 50)
	settings_btn.pressed.connect(_show_settings)
	buttons.add_child(settings_btn)

	var quit_btn := UIFactory.button("EXIT TO DESKTOP", false, 50)
	quit_btn.pressed.connect(_on_quit)
	buttons.add_child(quit_btn)

	left.add_child(UIFactory.spacer(20))
	var chips := UIFactory.hbox(8)
	chips.add_child(UIFactory.chip("7 DISTRICTS", UIFactory.MUTED))
	chips.add_child(UIFactory.chip("12 VEHICLES", UIFactory.MUTED))
	chips.add_child(UIFactory.chip("4 RACE EVENTS", UIFactory.MUTED))
	left.add_child(chips)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(spacer)

	var footer := UIFactory.hbox(18)
	footer.add_child(UIFactory.label("v0.1.0  ·  Godot 4.7.2", 12, Color("4e5563")))
	footer.add_child(UIFactory.label("OFFLINE FIRST", 12, Color("4e5563")))
	footer.add_child(UIFactory.label("ENET MULTIPLAYER", 12, Color("4e5563")))
	left.add_child(footer)

	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(380, 0)
	right.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	root.add_child(right)
	_build_save_card(right)

func _build_save_card(parent: VBoxContainer) -> void:
	var card := UIFactory.panel()
	parent.add_child(card)
	var v := UIFactory.vbox(10)
	card.add_child(v)

	v.add_child(UIFactory.label("CAREER", 12, UIFactory.ACCENT, HORIZONTAL_ALIGNMENT_LEFT, true))
	var slots := SaveMgr.list_slots()
	var best: Dictionary = {}
	for s in slots:
		if s.get("valid", false):
			if best.is_empty() or float(s["timestamp"]) > float(best["timestamp"]):
				best = s
	if best.is_empty():
		v.add_child(UIFactory.label("No career yet", 26, UIFactory.TEXT, HORIZONTAL_ALIGNMENT_LEFT, true))
		v.add_child(UIFactory.label("Start a new game to create your first save.", 14, UIFactory.MUTED))
		v.add_child(UIFactory.spacer(6))
		v.add_child(UIFactory.label("Every business, car and property is stored in a versioned local save.", 13, Color("626a79")))
	else:
		var name_lbl := UIFactory.label(str(best.get("player_name", "Rookie")), 26, UIFactory.TEXT, HORIZONTAL_ALIGNMENT_LEFT, true)
		v.add_child(name_lbl)
		v.add_child(UIFactory.label("Level %d  ·  %s" % [int(best.get("level", 1)), Game.format_money(int(best.get("money", 0)))], 15, UIFactory.MUTED))
		v.add_child(UIFactory.hline())
		var row := UIFactory.hbox()
		row.add_child(UIFactory.label("SAVE SLOT", 12, Color("5b6270")))
		var sp := Control.new()
		sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(sp)
		row.add_child(UIFactory.label("0%d" % int(best.get("slot", 1)), 12, UIFactory.TEXT))
		v.add_child(row)
		v.add_child(UIFactory.label(str(best.get("date", "")), 12, Color("5b6270")))

	var tips := UIFactory.panel()
	parent.add_child(tips)
	var tv := UIFactory.vbox(6)
	tips.add_child(tv)
	tv.add_child(UIFactory.label("HOW TO EAT", 12, UIFactory.ACCENT, HORIZONTAL_ALIGNMENT_LEFT, true))
	tv.add_child(UIFactory.label("WASD move  ·  Shift sprint  ·  E interact", 13, UIFactory.MUTED))
	tv.add_child(UIFactory.label("In a car: W/S throttle, A/D steer, Space handbrake", 13, UIFactory.MUTED))
	tv.add_child(UIFactory.label("M map  ·  G garage  ·  J journal  ·  Esc pause", 13, UIFactory.MUTED))

func _on_continue() -> void:
	if Game.continue_game():
		Game.start_world()
	else:
		Game.notify(SaveMgr.last_error, "error")

func _on_new_game() -> void:
	if SaveMgr.has_any_save():
		var dlg := ConfirmationDialog.new()
		dlg.title = "New career"
		dlg.dialog_text = "Starting a new career will overwrite autosave slot 0. Manual slots 1-3 stay untouched.\n\nContinue?"
		dlg.ok_button_text = "Start"
		dlg.cancel_button_text = "Cancel"
		dlg.confirmed.connect(_start_new)
		add_child(dlg)
		dlg.popup_centered()
	else:
		_start_new()

func _start_new() -> void:
	Game.new_game()
	Game.start_world()

func _on_quit() -> void:
	get_tree().quit()

func _show_slots() -> void:
	_close_modal()
	_modal = Control.new()
	_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_modal)
	UIFactory.dim_overlay(_modal)
	var p := UIFactory.modal(_modal, 620)
	var v := UIFactory.vbox(10)
	p.add_child(v)
	v.add_child(UIFactory.title("SAVE SLOTS", 30))
	v.add_child(UIFactory.label("Autosave is slot 0 and updates every three minutes.", 13, UIFactory.MUTED))
	v.add_child(UIFactory.hline())
	var slots := SaveMgr.list_slots()
	slots.sort_custom(func(a, b): return a["slot"] < b["slot"])
	for s in slots:
		var row := UIFactory.hbox(12)
		var info := UIFactory.vbox(2)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_child(UIFactory.label("SLOT 0%d" % int(s["slot"]), 15, UIFactory.ACCENT, HORIZONTAL_ALIGNMENT_LEFT, true))
		if s.get("valid", false):
			info.add_child(UIFactory.label("%s  ·  Level %d  ·  %s" % [s.get("player_name", ""), int(s.get("level", 1)), Game.format_money(int(s.get("money", 0)))], 14))
			info.add_child(UIFactory.label(str(s.get("date", "")), 12, UIFactory.MUTED))
		else:
			info.add_child(UIFactory.label("Empty", 14, UIFactory.MUTED))
		row.add_child(info)
		var load_btn := UIFactory.button("LOAD", false, 40)
		load_btn.disabled = not s.get("valid", false)
		var slot: int = int(s["slot"])
		load_btn.pressed.connect(func(): _load_slot(slot))
		row.add_child(load_btn)
		v.add_child(row)
		v.add_child(UIFactory.hline(Color("1c212b")))
	var close := UIFactory.button("BACK", false, 44)
	close.pressed.connect(_close_modal)
	v.add_child(close)

func _load_slot(slot: int) -> void:
	if SaveMgr.load_game(slot):
		_close_modal()
		Game.start_world()
	else:
		Game.notify(SaveMgr.last_error, "error")

func _show_settings() -> void:
	_close_modal()
	var panel = SettingsPanelScript.new()
	panel.closed.connect(panel.queue_free)
	add_child(panel)
	_modal = panel

func _show_multiplayer() -> void:
	_close_modal()
	var panel = MultiplayerPanelScript.new()
	panel.closed.connect(panel.queue_free)
	add_child(panel)
	_modal = panel

func _close_modal() -> void:
	if is_instance_valid(_modal):
		_modal.queue_free()
	_modal = null
