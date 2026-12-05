class_name SettingsPanel
extends Control
## Modal settings surface used by both the title screen and the pause menu.

signal closed

const RESOLUTIONS := [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440)]

func _ready() -> void:
	theme = UIFactory.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	UIFactory.dim_overlay(self)
	var p := UIFactory.modal(self, 660)
	var v := UIFactory.vbox(12)
	p.add_child(v)

	var head := UIFactory.hbox()
	var t := UIFactory.title("SETTINGS", 30)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	head.add_child(UIFactory.label("Saved to user://settings.cfg", 12, UIFactory.MUTED))
	v.add_child(head)
	v.add_child(UIFactory.hline())

	var cols := UIFactory.hbox(26)
	v.add_child(cols)
	var audio_col := UIFactory.vbox(6)
	audio_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(audio_col)
	audio_col.add_child(UIFactory.label("AUDIO", 12, UIFactory.ACCENT, HORIZONTAL_ALIGNMENT_LEFT, true))
	_slider(audio_col, "Master", "master_volume", 0.0, 1.0)
	_slider(audio_col, "Music", "music_volume", 0.0, 1.0)
	_slider(audio_col, "Effects", "sfx_volume", 0.0, 1.0)
	_slider(audio_col, "Ambience", "ambient_volume", 0.0, 1.0)
	_slider(audio_col, "Vehicle", "vehicle_volume", 0.0, 1.0)

	var game_col := UIFactory.vbox(6)
	game_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(game_col)
	game_col.add_child(UIFactory.label("INPUT & CAMERA", 12, UIFactory.ACCENT, HORIZONTAL_ALIGNMENT_LEFT, true))
	_slider(game_col, "Sensitivity", "mouse_sensitivity", 0.04, 0.8, 100.0)
	_slider(game_col, "Field of view", "fov", 55.0, 100.0)
	_check(game_col, "Invert camera Y", "invert_y")
	_check(game_col, "Camera shake", "camera_shake")
	_check(game_col, "Show FPS", "show_fps")
	_slider(game_col, "UI scale", "ui_scale", 0.8, 1.3, 100.0)

	v.add_child(UIFactory.hline())
	var gfx := UIFactory.vbox(6)
	v.add_child(gfx)
	gfx.add_child(UIFactory.label("GRAPHICS", 12, UIFactory.ACCENT, HORIZONTAL_ALIGNMENT_LEFT, true))
	var preset_row := UIFactory.hbox(10)
	preset_row.add_child(UIFactory.label("Quality preset", 15, UIFactory.TEXT))
	var preset_opt := OptionButton.new()
	for preset in Settings.PRESETS:
		preset_opt.add_item(preset)
	preset_opt.selected = Settings.graphics_preset
	preset_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preset_opt.item_selected.connect(func(i: int) -> void:
		Settings.graphics_preset = i
		Settings.shadow_distance = Settings.preset_shadow_distance()
		_apply_live()
	)
	preset_row.add_child(preset_opt)
	gfx.add_child(preset_row)

	var res_row := UIFactory.hbox(10)
	res_row.add_child(UIFactory.label("Resolution", 15, UIFactory.TEXT))
	var res_opt := OptionButton.new()
	for r in RESOLUTIONS:
		res_opt.add_item("%d x %d" % [r.x, r.y])
	res_opt.selected = clampi(Settings.resolution_index, 0, RESOLUTIONS.size() - 1)
	res_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	res_opt.item_selected.connect(func(i: int) -> void:
		Settings.resolution_index = i
		Settings.apply_display()
	)
	res_row.add_child(res_opt)
	gfx.add_child(res_row)

	var checks := UIFactory.hbox(24)
	_check(checks, "Fullscreen", "fullscreen")
	gfx.add_child(checks)

	v.add_child(UIFactory.hline())
	var controls := UIFactory.vbox(4)
	v.add_child(controls)
	controls.add_child(UIFactory.label("CONTROLS", 12, UIFactory.ACCENT, HORIZONTAL_ALIGNMENT_LEFT, true))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 4)
	controls.add_child(grid)
	for action in Settings.REMAP_ACTIONS:
		grid.add_child(UIFactory.label(str(Settings.ACTION_LABELS.get(action, action)), 13, UIFactory.MUTED))
		var key_btn := UIFactory.button(Settings.key_label(action), false, 32)
		key_btn.custom_minimum_size = Vector2(180, 32)
		key_btn.pressed.connect(func() -> void: _listen(action, key_btn))
		grid.add_child(key_btn)

	v.add_child(UIFactory.spacer(6))
	var actions := UIFactory.hbox(10)
	var back := UIFactory.button("BACK", true, 46)
	back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	back.pressed.connect(_close)
	actions.add_child(back)
	var defaults := UIFactory.button("RESET DEFAULTS", false, 46)
	defaults.pressed.connect(_reset_defaults)
	actions.add_child(defaults)
	v.add_child(actions)

func _slider(parent: Control, label_text: String, prop: String, minv: float, maxv: float, scale := 1.0) -> void:
	var row := UIFactory.hbox(10)
	var l := UIFactory.label(label_text, 14, UIFactory.MUTED)
	l.custom_minimum_size = Vector2(120, 0)
	row.add_child(l)
	var s := HSlider.new()
	s.min_value = minv
	s.max_value = maxv
	s.step = (maxv - minv) / 100.0
	s.value = float(Settings.get(prop))
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.custom_minimum_size = Vector2(0, 26)
	var value_lbl := UIFactory.label("", 12, UIFactory.TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
	value_lbl.custom_minimum_size = Vector2(46, 0)
	value_lbl.text = _fmt_value(prop, s.value, scale)
	s.value_changed.connect(func(v: float) -> void:
		Settings.set(prop, v)
		value_lbl.text = _fmt_value(prop, v, scale)
		_apply_live()
	)
	row.add_child(s)
	row.add_child(value_lbl)
	parent.add_child(row)

func _fmt_value(prop: String, v: float, scale: float) -> String:
	if prop == "fov":
		return "%d°" % int(v)
	if prop.ends_with("volume") or prop == "ui_scale":
		return "%d%%" % int(v * 100.0)
	return "%.2f" % v

func _check(parent: Control, label_text: String, prop: String) -> void:
	var c := CheckBox.new()
	c.text = label_text
	c.button_pressed = bool(Settings.get(prop))
	c.add_theme_font_size_override("font_size", 14)
	c.toggled.connect(func(on: bool) -> void:
		Settings.set(prop, on)
		_apply_live()
	)
	parent.add_child(c)

func _apply_live() -> void:
	Settings.apply_audio()
	Settings.apply_display()
	if is_inside_tree() and get_tree().current_scene and get_tree().current_scene.has_method("apply_graphics_settings"):
		get_tree().current_scene.apply_graphics_settings()

func _reset_defaults() -> void:
	Settings.master_volume = 0.8
	Settings.music_volume = 0.55
	Settings.sfx_volume = 0.85
	Settings.ambient_volume = 0.6
	Settings.vehicle_volume = 0.8
	Settings.mouse_sensitivity = 0.22
	Settings.invert_y = false
	Settings.fov = 72.0
	Settings.camera_shake = true
	Settings.graphics_preset = 1
	Settings.shadow_distance = 120.0
	Settings.fullscreen = false
	Settings.ui_scale = 1.0
	Settings.resolution_index = 1
	Settings.view_distance = 900.0
	Settings.show_fps = false
	Settings.keybinds.clear()
	Settings.apply_bindings()
	Settings.apply_audio()
	Settings.apply_display()
	_close()

func _close() -> void:
	Settings.save_settings()
	Settings.apply_all()
	closed.emit()

var _listen_action := ""
var _listen_btn: Button = null

func _listen(action: String, btn: Button) -> void:
	_listen_action = action
	_listen_btn = btn
	btn.text = "PRESS A KEY…"

func _input(event: InputEvent) -> void:
	if _listen_action == "":
		return
	if event is InputEventKey and event.pressed and not event.echo:
		Settings.set_binding(_listen_action, int((event as InputEventKey).physical_keycode))
		if _listen_btn:
			_listen_btn.text = Settings.key_label(_listen_action)
		_listen_action = ""
		_listen_btn = null
		get_viewport().set_input_as_handled()
