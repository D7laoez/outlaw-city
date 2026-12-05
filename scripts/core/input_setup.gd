extends Node
## Registers the runtime Input Map once, before any gameplay node exists.

func _ready() -> void:
	setup()

func setup() -> void:
	_bind_keys("move_forward", [KEY_W, KEY_UP])
	_bind_keys("move_back", [KEY_S, KEY_DOWN])
	_bind_keys("move_left", [KEY_A, KEY_LEFT])
	_bind_keys("move_right", [KEY_D, KEY_RIGHT])
	_bind_keys("sprint", [KEY_SHIFT])
	_bind_keys("jump", [KEY_SPACE])
	_bind_keys("interact", [KEY_E, KEY_F])
	_bind_keys("handbrake", [KEY_SPACE])
	_bind_keys("camera_toggle", [KEY_C])
	_bind_keys("open_map", [KEY_M])
	_bind_keys("open_garage", [KEY_G])
	_bind_keys("open_journal", [KEY_J])
	_bind_keys("open_business", [KEY_B])
	_bind_keys("open_races", [KEY_R])
	_bind_keys("horn", [KEY_H])
	_bind_keys("pause", [KEY_ESCAPE])
	_bind_keys("toggle_help", [KEY_F1])

	_bind_axis("move_forward", JOY_AXIS_LEFT_Y, -1.0)
	_bind_axis("move_back", JOY_AXIS_LEFT_Y, 1.0)
	_bind_axis("move_left", JOY_AXIS_LEFT_X, -1.0)
	_bind_axis("move_right", JOY_AXIS_LEFT_X, 1.0)
	_bind_axis("look_left", JOY_AXIS_RIGHT_X, -1.0)
	_bind_axis("look_right", JOY_AXIS_RIGHT_X, 1.0)
	_bind_axis("look_up", JOY_AXIS_RIGHT_Y, -1.0)
	_bind_axis("look_down", JOY_AXIS_RIGHT_Y, 1.0)
	_bind_button("jump", JOY_BUTTON_A)
	_bind_button("interact", JOY_BUTTON_X)
	_bind_button("handbrake", JOY_BUTTON_B)
	_bind_button("pause", JOY_BUTTON_START)
	_bind_button("camera_toggle", JOY_BUTTON_Y)

func _bind_keys(action: String, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.2)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		if not _has_event(action, ev):
			InputMap.action_add_event(action, ev)

func _bind_button(action: String, button: int) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.2)
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	if not _has_event(action, ev):
		InputMap.action_add_event(action, ev)

func _bind_axis(action: String, axis: int, value: float) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.2)
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = value
	if not _has_event(action, ev):
		InputMap.action_add_event(action, ev)

func _has_event(action: String, ev: InputEvent) -> bool:
	for e in InputMap.action_get_events(action):
		if e.is_match(ev):
			return true
	return false
