extends CanvasLayer
## In-world UI host: HUD, pause screen, panic keys and modal panels. Panels are
## loaded on demand so a missing screen can never break the game loop.

const PauseScript = preload("res://scripts/ui/pause_menu.gd")

var world: Node
var hud: HUD
var pause: Control
var panel: Control = null
var results: Control = null
var _loading: Control
var _pending_replay := ""

func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	hud = HUD.new()
	add_child(hud)
	pause = PauseScript.new()
	pause.visible = false
	add_child(pause)
	pause.setup(self)
	EventBus.race_finished.connect(_on_race_finished)

func bind(w: Node) -> void:
	world = w
	hud.bind(w)
	_show_loading()

func _show_loading() -> void:
	_loading = Control.new()
	_loading.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_loading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_loading)
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.025, 0.035)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_loading.add_child(bg)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	v.add_theme_constant_override("separation", 6)
	_loading.add_child(v)
	var t := UIFactory.title("NOVARA CITY", 42, UIFactory.TEXT)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var s := UIFactory.label("STREAMING DOWNTOWN SECTOR", 12, UIFactory.ACCENT, HORIZONTAL_ALIGNMENT_CENTER, true)
	v.add_child(s)
	var tw := create_tween()
	tw.tween_interval(0.7)
	tw.tween_property(_loading, "modulate", Color(1, 1, 1, 0), 0.6)
	tw.tween_callback(_loading.queue_free)

func _unhandled_input(event: InputEvent) -> void:
	if panel != null:
		return
	if event.is_action_pressed("pause"):
		_toggle_pause()
		get_viewport().set_input_as_handled()
		return
	if pause.visible:
		return
	if event.is_action_pressed("open_map"):
		open_map()
	elif event.is_action_pressed("open_garage"):
		open_garage()
	elif event.is_action_pressed("open_journal"):
		open_journal()
	elif event.is_action_pressed("open_business"):
		open_business()
	elif event.is_action_pressed("open_races"):
		open_races("")

func _toggle_pause() -> void:
	if pause.visible:
		pause.visible = false
		Game.set_paused(false)
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	else:
		pause.refresh()
		pause.visible = true
		Game.set_paused(true)
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		AudioMgr.play_ui("click")

func close_pause() -> void:
	if pause.visible:
		pause.visible = false
		Game.set_paused(false)
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

func open_garage() -> void:
	_open_panel("garage_ui")

func open_business() -> void:
	_open_panel("business_ui")

func open_map() -> void:
	_open_panel("map_ui")

func open_journal() -> void:
	_open_panel("journal_ui")

func open_dealership() -> void:
	_open_panel("dealership_ui")

func open_races(preselect: String) -> void:
	var p := _open_panel("race_ui")
	if p and preselect != "":
		p.call("preselect", preselect)

func open_settings() -> void:
	var p := _open_panel("settings_panel")
	if p == null:
		# SettingsPanel has no closed signal contract differences; wrap it.
		return

func _open_panel(script_name: String) -> Control:
	if panel != null:
		return null
	var path := "res://scripts/ui/%s.gd" % script_name
	if not ResourceLoader.exists(path):
		Game.notify("Screen unavailable: %s" % script_name, "error")
		return null
	if pause.visible:
		pause.visible = false
	var script = load(path)
	var p = script.new()
	p.closed.connect(_on_panel_closed)
	add_child(p)
	panel = p
	Game.set_paused(true)
	hud.visible = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	AudioMgr.play_ui("click")
	return p

func _on_panel_closed() -> void:
	if panel:
		panel.queue_free()
		panel = null
	Game.set_paused(false)
	hud.visible = true
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

func save_game() -> void:
	if SaveMgr.save_game(1):
		Game.notify("Game saved to slot 1.", "success")
	else:
		Game.notify("Save failed: %s" % SaveMgr.last_error, "error")

func update_hud() -> void:
	pass

# --- Race results -----------------------------------------------------------

func _on_race_finished(race_id: String, position: int, total_time: float) -> void:
	if results != null or panel != null:
		return
	if not ResourceLoader.exists("res://scripts/ui/race_results.gd"):
		return
	var script = load("res://scripts/ui/race_results.gd")
	var r = script.new()
	r.setup(race_id, position, total_time)
	r.closed.connect(_on_results_closed)
	r.replay_requested.connect(func(id: String) -> void: _pending_replay = id)
	add_child(r)
	results = r
	Game.set_paused(true)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

func _on_results_closed() -> void:
	if results:
		results.queue_free()
		results = null
	Game.set_paused(false)
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	if _pending_replay != "":
		var id := _pending_replay
		_pending_replay = ""
		if world and world.race:
			world.race.call_deferred("start_race", id)

func close_results() -> void:
	if results:
		_on_results_closed()
