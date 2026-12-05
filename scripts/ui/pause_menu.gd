class_name PauseMenu
extends Control
## Escape menu. Every control is wired; the world keeps its state while paused.

var ui: Node
var _summary: Label
var _balance: Label

func setup(ui_ref: Node) -> void:
	ui = ui_ref

func _ready() -> void:
	theme = UIFactory.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	UIFactory.dim_overlay(self)

	var p := UIFactory.modal(self, 560)
	var v := UIFactory.vbox(8)
	p.add_child(v)
	v.add_child(UIFactory.label("PAUSED", 11, UIFactory.ACCENT, HORIZONTAL_ALIGNMENT_LEFT, true))
	v.add_child(UIFactory.title("OUTLAW CITY", 34))
	_summary = UIFactory.label("", 13, UIFactory.MUTED)
	v.add_child(_summary)
	_balance = UIFactory.label("", 18, UIFactory.TEXT, HORIZONTAL_ALIGNMENT_LEFT, true)
	v.add_child(_balance)
	v.add_child(UIFactory.hline())
	v.add_child(UIFactory.spacer(4))

	_btn(v, "RESUME", func() -> void: ui.close_pause(), true)
	_btn(v, "GARAGE", func() -> void: ui.open_garage())
	_btn(v, "DEALERSHIP & PROPERTY", func() -> void: ui.open_dealership())
	_btn(v, "BUSINESS & FINANCE", func() -> void: ui.open_business())
	_btn(v, "CITY MAP", func() -> void: ui.open_map())
	_btn(v, "MISSION JOURNAL", func() -> void: ui.open_journal())
	_btn(v, "RACE BOARD", func() -> void: ui.open_races(""))
	_btn(v, "SETTINGS", func() -> void: _open_settings())
	_btn(v, "SAVE GAME (SLOT 1)", func() -> void: ui.save_game())
	_btn(v, "QUIT TO MAIN MENU", func() -> void:
		SaveMgr.autosave()
		Game.return_to_menu()
	)
	v.add_child(UIFactory.spacer(6))
	var hint := UIFactory.label("WASD move · E interact · C camera · Esc pause", 11, Color("5f6673"))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(hint)

func _btn(parent: Control, text: String, cb: Callable, primary := false) -> void:
	var b := UIFactory.button(text, primary, 42)
	b.pressed.connect(func() -> void:
		AudioMgr.play_ui("click")
		cb.call()
	)
	parent.add_child(b)

func refresh() -> void:
	_summary.text = "%s  ·  Day %d  ·  Level %d" % [Game.player_name, Game.day, Game.level]
	_balance.text = "%s available" % Game.format_money(Game.money)

func _open_settings() -> void:
	if not ResourceLoader.exists("res://scripts/ui/settings_panel.gd"):
		return
	var script = load("res://scripts/ui/settings_panel.gd")
	var s = script.new()
	s.closed.connect(s.queue_free)
	add_child(s)
