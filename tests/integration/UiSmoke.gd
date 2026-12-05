extends Node
## Integration smoke test: boots the real world scene headless, opens every
## gameplay UI screen, verifies each one builds real controls and tears down
## cleanly, and constructs the settings panel directly.
##
## Run: godot --headless --path . res://tests/integration/UiSmoke.tscn

const WorldScene = preload("res://scenes/world/world.tscn")
const SettingsPanelScript = preload("res://scripts/ui/settings_panel.gd")

var _passed := 0
var _failed := 0
var _failures: Array[String] = []

func _ready() -> void:
	var guard := get_tree().create_timer(80.0)
	guard.timeout.connect(func() -> void:
		print("FAIL: watchdog timeout, UI smoke test did not finish")
		get_tree().quit(2)
	)
	print("=== OUTLAW CITY / UI smoke ===")
	Game.new_game()
	var world = WorldScene.instantiate()
	add_child(world)
	await get_tree().create_timer(1.2).timeout

	_check("world boots with a UI layer", world.ui != null and is_instance_valid(world.ui))
	if world.ui == null or not is_instance_valid(world.ui):
		print("FAIL: UI layer missing, aborting UI checks")
		get_tree().quit(1)
		return
	_check("HUD exists on the UI layer", world.ui.hud != null and is_instance_valid(world.ui.hud))

	await _panel_cycle(world, "garage", "open_garage")
	await _panel_cycle(world, "dealership", "open_dealership")
	await _panel_cycle(world, "business", "open_business")
	await _panel_cycle(world, "map", "open_map")
	await _panel_cycle(world, "journal", "open_journal")
	await _panel_cycle(world, "races (downtown_loop)", "open_races", ["downtown_loop"])

	_check("results panel wiring exists", "results" in world.ui and world.ui.has_method("close_results"))

	var settings = SettingsPanelScript.new()
	add_child(settings)
	await get_tree().create_timer(0.1).timeout
	var settings_inputs := _count_buttons_and_sliders(settings)
	_check("settings panel builds %d buttons/sliders" % settings_inputs, settings_inputs > 5)
	settings.queue_free()
	await get_tree().create_timer(0.1).timeout
	_check("settings panel frees", not is_instance_valid(settings))

	world.queue_free()
	await get_tree().create_timer(0.1).timeout
	print("=== RESULT: %d passed, %d failed ===" % [_passed, _failed])
	for f in _failures:
		print("FAILED: " + f)
	get_tree().quit(1 if _failed > 0 else 0)

func _panel_cycle(world, label: String, method: String, args: Array = []) -> void:
	world.ui.callv(method, args)
	await get_tree().create_timer(0.05).timeout
	var panel = world.ui.panel
	var opened: bool = panel != null and is_instance_valid(panel) and panel is Control
	_check("%s panel opens" % label, opened)
	if not opened:
		print("  %s panel failed to open (see engine errors above)" % label)
		return
	var count := _count_descendant_controls(panel)
	_check("%s panel builds %d descendant Controls" % [label, count], count > 3)
	if count == 0:
		print("  %s panel built zero Controls; expected construction in scripts/ui/%s.gd" % [label, method])
	var panel_ref = panel
	panel.closed.emit()
	await get_tree().create_timer(0.15).timeout
	_check("%s panel closes and frees" % label, world.ui.panel == null and not is_instance_valid(panel_ref))
	_check("%s panel leaves the tree unpaused" % label, not get_tree().paused)

func _count_descendant_controls(node: Node) -> int:
	var count := 0
	for child in node.get_children():
		if child is Control:
			count += 1
		count += _count_descendant_controls(child)
	return count

func _count_buttons_and_sliders(node: Node) -> int:
	var count := 0
	for child in node.get_children():
		if child is Button or child is HSlider:
			count += 1
		count += _count_buttons_and_sliders(child)
	return count

func _check(name: String, condition: bool) -> void:
	if condition:
		_passed += 1
		print("OK: " + name)
	else:
		_failed += 1
		_failures.append(name)
		print("FAIL: " + name)
