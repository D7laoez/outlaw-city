class_name HUD
extends Control
## In-world HUD: money, district, day clock, wanted, minimap, speedometer,
## mission objective, interactions, race state and notifications.

var world: Node
var player: Node
var _district_lbl: Label
var _money_lbl: Label
var _clock_lbl: Label
var _rep_lbl: Label
var _stars_lbl: Label
var _objective_lbl: Label
var _prompt_panel: PanelContainer
var _prompt_lbl: Label
var _vehicle_panel: PanelContainer
var _speed_lbl: Label
var _gear_lbl: Label
var _race_panel: PanelContainer
var _race_lbl: Label
var _toasts: VBoxContainer
var _minimap: Minimap
var _fps_lbl: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UIFactory.theme()
	_build()
	EventBus.money_changed.connect(func(v: int) -> void: _money_lbl.text = Game.format_money(v))
	EventBus.wanted_level_changed.connect(_on_wanted)
	EventBus.notification.connect(_on_notification)
	EventBus.interaction_available.connect(_on_interaction)
	EventBus.interaction_cleared.connect(func() -> void: _prompt_panel.visible = false)
	EventBus.level_changed.connect(func(_l: int, _x: int, _xm: int) -> void: _update_rep())
	EventBus.reputation_changed.connect(func(_t: String, _v: int) -> void: _update_rep())
	EventBus.day_changed.connect(func(_d: int) -> void: _update_clock())

func bind(w: Node) -> void:
	world = w
	if w.has_method("get_player"):
		player = w.get_player()
	_minimap.player = player
	_minimap.race = w.get("race")
	_minimap.businesses = Game.businesses
	_money_lbl.text = Game.format_money(Game.money)
	_update_rep()
	_on_wanted(Game.wanted.level)
	_update_clock()

func _build() -> void:
	# Top bar.
	var top := MarginContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 34
	top.offset_right = -34
	top.offset_top = 22
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top)
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 22)
	top.add_child(top_row)

	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 0)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(left)
	_district_lbl = UIFactory.label("DOWNTOWN", 20, UIFactory.TEXT, HORIZONTAL_ALIGNMENT_LEFT, true)
	left.add_child(_district_lbl)
	_clock_lbl = UIFactory.label("DAY 1 · 09:00", 12, UIFactory.MUTED)
	left.add_child(_clock_lbl)

	var mid := VBoxContainer.new()
	mid.add_theme_constant_override("separation", 0)
	mid.custom_minimum_size = Vector2(300, 0)
	top_row.add_child(mid)
	_money_lbl = UIFactory.label("$5,000", 22, UIFactory.ACCENT, HORIZONTAL_ALIGNMENT_RIGHT, true)
	_money_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	mid.add_child(_money_lbl)
	_rep_lbl = UIFactory.label("STREET 0  ·  RACING 0  ·  BUSINESS 0", 11, UIFactory.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	_rep_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	mid.add_child(_rep_lbl)

	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 0)
	right.custom_minimum_size = Vector2(120, 0)
	top_row.add_child(right)
	_stars_lbl = UIFactory.label("", 20, UIFactory.DANGER, HORIZONTAL_ALIGNMENT_RIGHT, true)
	right.add_child(_stars_lbl)
	_fps_lbl = UIFactory.label("", 11, UIFactory.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	right.add_child(_fps_lbl)

	# Minimap bottom-left.
	var map_wrap := MarginContainer.new()
	map_wrap.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	map_wrap.offset_left = 30
	map_wrap.offset_top = -286
	map_wrap.offset_bottom = -30
	map_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(map_wrap)
	var mv := VBoxContainer.new()
	mv.add_theme_constant_override("separation", 4)
	map_wrap.add_child(mv)
	_minimap = Minimap.new()
	mv.add_child(_minimap)
	var hint := UIFactory.label("M  MAP     G  GARAGE     J  JOURNAL", 10, Color("6b7280"))
	mv.add_child(hint)

	# Speedometer bottom-right.
	_vehicle_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.045, 0.052, 0.065, 0.85)
	sb.border_color = Color(0.9, 0.45, 0.12, 0.35)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	sb.content_margin_top = 10
	sb.content_margin_bottom = 12
	_vehicle_panel.add_theme_stylebox_override("panel", sb)
	_vehicle_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_vehicle_panel.offset_left = -230
	_vehicle_panel.offset_top = -150
	_vehicle_panel.offset_right = -30
	_vehicle_panel.offset_bottom = -30
	_vehicle_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_vehicle_panel)
	var vv := VBoxContainer.new()
	vv.add_theme_constant_override("separation", 0)
	_vehicle_panel.add_child(vv)
	var kmh := UIFactory.hbox(6)
	_speed_lbl = UIFactory.label("0", 46, UIFactory.TEXT, HORIZONTAL_ALIGNMENT_RIGHT, true)
	_speed_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kmh.add_child(_speed_lbl)
	var unit := UIFactory.label("KM/H", 11, UIFactory.MUTED, HORIZONTAL_ALIGNMENT_LEFT, true)
	unit.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	kmh.add_child(unit)
	vv.add_child(kmh)
	_gear_lbl = UIFactory.label("GEAR 1   ·   READY", 11, UIFactory.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	vv.add_child(_gear_lbl)
	_vehicle_panel.visible = false

	# Objective, bottom-center.
	_objective_lbl = UIFactory.label("", 14, Color("d9dce4"))
	_objective_lbl.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_objective_lbl.offset_left = -260
	_objective_lbl.offset_right = 260
	_objective_lbl.offset_top = -74
	_objective_lbl.offset_bottom = -50
	_objective_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_objective_lbl)

	# Interaction prompt.
	_prompt_panel = PanelContainer.new()
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.055, 0.06, 0.075, 0.92)
	psb.border_color = Color(0.95, 0.48, 0.1, 0.6)
	psb.set_border_width_all(1)
	psb.set_corner_radius_all(3)
	psb.content_margin_left = 16
	psb.content_margin_right = 16
	psb.content_margin_top = 8
	psb.content_margin_bottom = 8
	_prompt_panel.add_theme_stylebox_override("panel", psb)
	_prompt_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt_panel.offset_left = -180
	_prompt_panel.offset_right = 180
	_prompt_panel.offset_top = -128
	_prompt_panel.offset_bottom = -90
	_prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_prompt_panel)
	_prompt_lbl = UIFactory.label("", 14, UIFactory.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_prompt_panel.add_child(_prompt_lbl)
	_prompt_panel.visible = false

	# Race state, top-center.
	_race_panel = PanelContainer.new()
	_race_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_race_panel.offset_left = -220
	_race_panel.offset_right = 220
	_race_panel.offset_top = 96
	_race_panel.offset_bottom = 140
	_race_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_race_panel)
	_race_lbl = UIFactory.label("", 16, UIFactory.TEXT, HORIZONTAL_ALIGNMENT_CENTER, true)
	_race_panel.add_child(_race_lbl)
	_race_panel.visible = false

	# Notifications.
	_toasts = VBoxContainer.new()
	_toasts.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toasts.offset_left = -260
	_toasts.offset_right = 260
	_toasts.offset_top = 150
	_toasts.add_theme_constant_override("separation", 6)
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_toasts)

func _process(delta: float) -> void:
	if world == null or not is_instance_valid(world):
		return
	if player == null:
		player = world.get_player() if world.has_method("get_player") else null
	if _district_lbl and world.has_method("current_district_name"):
		_district_lbl.text = world.current_district_name().to_upper()
	_update_clock()
	_update_vehicle()
	_update_objective()
	if Settings.show_fps:
		_fps_lbl.text = "%d FPS" % int(Engine.get_frames_per_second())
	else:
		_fps_lbl.text = ""

func _update_clock() -> void:
	if _clock_lbl == null:
		return
	var tod := ""
	if world and world.has_method("time_of_day_string"):
		tod = world.time_of_day_string()
	else:
		tod = "09:00"
	_clock_lbl.text = "DAY %d  ·  %s" % [Game.day, tod]

func _update_vehicle() -> void:
	var driving := player is PlayerController and player.current_vehicle != null
	_vehicle_panel.visible = driving
	if not driving:
		return
	var v = player.current_vehicle
	_speed_lbl.text = "%d" % int(v.get_speed_kph())
	var dmg := 0.0
	if v.vehicle_uid != "":
		var data: Dictionary = Game.garage.get_vehicle(v.vehicle_uid)
		dmg = float(data.get("damage", 0.0))
	_gear_lbl.text = "GEAR %d   ·   %s" % [v.get_gear(), ("DAMAGE %d%%" % int(dmg)) if dmg > 1.0 else "CLEAN"]

func _update_objective() -> void:
	var obj: String = Game.missions.current_objective()
	if obj == "":
		_objective_lbl.text = ""
	else:
		_objective_lbl.text = "OBJECTIVE   " + obj.to_upper()

func _update_rep() -> void:
	if _rep_lbl:
		_rep_lbl.text = "STREET %d  ·  RACING %d  ·  BUSINESS %d" % [Game.reputation["street"], Game.reputation["racing"], Game.reputation["business"]]

func _on_wanted(level: int) -> void:
	if _stars_lbl == null:
		return
	_stars_lbl.text = ""
	for i in level:
		_stars_lbl.text += "★"

func _on_interaction(text: String, _target: Node) -> void:
	_prompt_lbl.text = text
	_prompt_panel.visible = true

func _on_notification(text: String, kind: String) -> void:
	var color := UIFactory.TEXT
	match kind:
		"success": color = UIFactory.SUCCESS
		"error": color = UIFactory.DANGER
		"warning": color = UIFactory.WARNING
		"info": color = UIFactory.TEXT
	var holder := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.055, 0.07, 0.94)
	sb.border_color = Color(color.r, color.g, color.b, 0.45)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(3)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 7
	sb.content_margin_bottom = 7
	holder.add_theme_stylebox_override("panel", sb)
	var l := UIFactory.label(text, 13, color, HORIZONTAL_ALIGNMENT_CENTER)
	holder.add_child(l)
	holder.modulate = Color(1, 1, 1, 0)
	_toasts.add_child(holder)
	var tw := create_tween()
	tw.tween_property(holder, "modulate", Color.WHITE, 0.18)
	tw.tween_interval(3.4)
	tw.tween_property(holder, "modulate", Color(1, 1, 1, 0), 0.4)
	tw.tween_callback(holder.queue_free)
	while _toasts.get_child_count() > 5:
		var stale := _toasts.get_child(0)
		_toasts.remove_child(stale)
		stale.queue_free()

func set_race_text(text: String, visible_state: bool) -> void:
	if _race_panel:
		_race_panel.visible = visible_state
		_race_lbl.text = text
