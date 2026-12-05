extends Node
## Persistent user settings (user://settings.cfg). Applies audio, display and
## graphics preferences. Graphics presets are consumed by the world renderer.

signal settings_changed

const PATH := "user://settings.cfg"

var master_volume := 0.8
var music_volume := 0.55
var sfx_volume := 0.85
var ambient_volume := 0.6
var vehicle_volume := 0.8
var mouse_sensitivity := 0.22
var invert_y := false
var fov := 72.0
var camera_shake := true
var fullscreen := false
var graphics_preset := 1  # 0 low, 1 medium, 2 high, 3 very high
var shadow_distance := 140.0
var view_distance := 900.0
var show_fps := false
var ui_scale := 1.0
var resolution_index := 1
var keybinds: Dictionary = {}

const RESOLUTIONS := [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440)]
const PRESETS := ["Low", "Medium", "High", "Very High"]
const REMAP_ACTIONS := ["move_forward", "move_back", "move_left", "move_right", "sprint", "jump", "interact", "handbrake", "open_map", "pause"]

const ACTION_LABELS := {
	"move_forward": "Forward", "move_back": "Back", "move_left": "Left", "move_right": "Right",
	"sprint": "Sprint", "jump": "Jump", "interact": "Interact", "handbrake": "Handbrake",
	"open_map": "City map", "pause": "Pause",
}

func _ready() -> void:
	load_settings()

func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		master_volume = clampf(float(cfg.get_value("audio", "master", master_volume)), 0.0, 1.0)
		music_volume = clampf(float(cfg.get_value("audio", "music", music_volume)), 0.0, 1.0)
		sfx_volume = clampf(float(cfg.get_value("audio", "sfx", sfx_volume)), 0.0, 1.0)
		ambient_volume = clampf(float(cfg.get_value("audio", "ambient", ambient_volume)), 0.0, 1.0)
		vehicle_volume = clampf(float(cfg.get_value("audio", "vehicle", vehicle_volume)), 0.0, 1.0)
		mouse_sensitivity = clampf(float(cfg.get_value("input", "sensitivity", mouse_sensitivity)), 0.02, 1.5)
		invert_y = bool(cfg.get_value("input", "invert_y", invert_y))
		camera_shake = bool(cfg.get_value("gameplay", "camera_shake", camera_shake))
		fov = clampf(float(cfg.get_value("camera", "fov", fov)), 55.0, 100.0)
		fullscreen = bool(cfg.get_value("display", "fullscreen", fullscreen))
		graphics_preset = clampi(int(cfg.get_value("graphics", "preset", graphics_preset)), 0, 3)
		shadow_distance = float(cfg.get_value("graphics", "shadow_distance", shadow_distance))
		view_distance = float(cfg.get_value("graphics", "view_distance", view_distance))
		show_fps = bool(cfg.get_value("graphics", "show_fps", show_fps))
		ui_scale = clampf(float(cfg.get_value("display", "ui_scale", ui_scale)), 0.75, 1.35)
		resolution_index = clampi(int(cfg.get_value("display", "resolution", resolution_index)), 0, RESOLUTIONS.size() - 1)
		_load_bindings(cfg)
	apply_display()

func _load_bindings(cfg: ConfigFile) -> void:
	for action in REMAP_ACTIONS:
		if cfg.has_section_key("keys", action):
			keybinds[action] = int(cfg.get_value("keys", action, 0))
	apply_bindings()

func apply_bindings() -> void:
	for action in keybinds.keys():
		if not InputMap.has_action(str(action)):
			continue
		var keycode := int(keybinds[action])
		if keycode <= 0:
			continue
		var keep: Array[InputEvent] = []
		for ev in InputMap.action_get_events(str(action)):
			if not (ev is InputEventKey):
				keep.append(ev)
		InputMap.action_erase_events(str(action))
		for ev in keep:
			InputMap.action_add_event(str(action), ev)
		var key := InputEventKey.new()
		key.physical_keycode = keycode
		InputMap.action_add_event(str(action), key)

func set_binding(action: String, keycode: int) -> void:
	if not REMAP_ACTIONS.has(action) or keycode <= 0:
		return
	keybinds[action] = keycode
	apply_bindings()
	save_settings()

func key_label(action: String) -> String:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey:
			return OS.get_keycode_string(ev.physical_keycode)
		if ev is InputEventJoypadButton:
			return "PAD"
	return "—"

func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "master", master_volume)
	cfg.set_value("audio", "music", music_volume)
	cfg.set_value("audio", "sfx", sfx_volume)
	cfg.set_value("audio", "ambient", ambient_volume)
	cfg.set_value("audio", "vehicle", vehicle_volume)
	cfg.set_value("input", "sensitivity", mouse_sensitivity)
	cfg.set_value("input", "invert_y", invert_y)
	cfg.set_value("gameplay", "camera_shake", camera_shake)
	cfg.set_value("camera", "fov", fov)
	cfg.set_value("display", "fullscreen", fullscreen)
	cfg.set_value("graphics", "preset", graphics_preset)
	cfg.set_value("graphics", "shadow_distance", shadow_distance)
	cfg.set_value("graphics", "view_distance", view_distance)
	cfg.set_value("graphics", "show_fps", show_fps)
	cfg.set_value("display", "ui_scale", ui_scale)
	cfg.set_value("display", "resolution", resolution_index)
	for action in keybinds.keys():
		cfg.set_value("keys", str(action), int(keybinds[action]))
	cfg.save(PATH)
	settings_changed.emit()

func apply_all() -> void:
	apply_display()
	apply_bindings()
	if has_node("/root/AudioMgr"):
		AudioMgr.apply_settings()

func apply_display() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	DisplayServer.window_set_mode(mode)
	if not fullscreen:
		var res: Vector2i = RESOLUTIONS[clampi(resolution_index, 0, RESOLUTIONS.size() - 1)]
		DisplayServer.window_set_size(res)
	var root := get_tree().root if is_inside_tree() else null
	if root:
		root.content_scale_factor = ui_scale

func apply_audio() -> void:
	var buses := {
		"Master": master_volume,
		"Music": music_volume,
		"SFX": sfx_volume,
		"Ambient": ambient_volume,
		"Vehicle": vehicle_volume,
	}
	for bus_name in buses:
		var idx := AudioServer.get_bus_index(bus_name)
		if idx >= 0:
			var v: float = buses[bus_name]
			AudioServer.set_bus_mute(idx, v <= 0.001)
			AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(v, 0.001)))

func preset_shadow_distance() -> float:
	match graphics_preset:
		0: return 60.0
		1: return 120.0
		2: return 180.0
		_: return 260.0

func preset_msaa() -> int:
	match graphics_preset:
		0: return Viewport.MSAA_DISABLED
		1: return Viewport.MSAA_2X
		2: return Viewport.MSAA_4X
		_: return Viewport.MSAA_4X
