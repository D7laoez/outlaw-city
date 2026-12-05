class_name RaceResultsPanel
extends Control
## Post-race results: position, time, prize and a real replay button.

signal closed
signal replay_requested(race_id: String)

var race_id := ""
var finish_position := 0
var total_time := 0.0
var prize := 0

func setup(id: String, pos: int, time: float) -> void:
	race_id = id
	finish_position = pos
	total_time = time
	var def = Data.race_def(id)
	if def != null:
		prize = int(def["reward"]) if pos == 1 else int(int(def["reward"]) * 0.25)

func _ready() -> void:
	theme = UIFactory.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	UIFactory.dim_overlay(self)
	var box := UIFactory.modal(self, 560)
	var v := UIFactory.vbox(10)
	box.add_child(v)
	var def = Data.race_def(race_id)
	var title := str(def["name"]) if def != null else "Race"
	v.add_child(UIFactory.label("RACE COMPLETE", 11, UIFactory.ACCENT, HORIZONTAL_ALIGNMENT_LEFT, true))
	v.add_child(UIFactory.title(title, 34))
	var pos_col := UIFactory.ACCENT if finish_position == 1 else UIFactory.TEXT
	v.add_child(UIFactory.label("P%d" % finish_position, 64, pos_col, HORIZONTAL_ALIGNMENT_LEFT, true))
	v.add_child(UIFactory.label("TIME  %s" % _format_time(total_time), 18, UIFactory.TEXT))
	v.add_child(UIFactory.label("PRIZE  %s" % Game.format_money(prize), 16, UIFactory.SUCCESS))
	v.add_child(UIFactory.hline())
	v.add_child(UIFactory.label("Your prize has already been paid into your balance. Reputation and mission progress were updated.", 12, UIFactory.MUTED))
	v.add_child(UIFactory.spacer(6))

	var buttons := UIFactory.hbox(10)
	var replay := UIFactory.button("REPLAY", false, 46)
	replay.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	replay.pressed.connect(func() -> void:
		replay_requested.emit(race_id)
		closed.emit()
	)
	buttons.add_child(replay)
	var cont := UIFactory.button("CONTINUE", true, 46)
	cont.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cont.pressed.connect(func() -> void: closed.emit())
	buttons.add_child(cont)
	v.add_child(buttons)

func _format_time(t: float) -> String:
	return "%02d:%05.2f" % [int(t / 60.0), fmod(t, 60.0)]
