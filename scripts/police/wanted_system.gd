extends Node
## Fictional law-enforcement heat. Escalates on witnessed crimes, cools down
## when the player breaks line of sight and distance.

var level := 0
var heat := 0.0
var seen := false
var _cool := 0.0
var _last_report := 0.0

const COOL_SECONDS := 14.0

func reset() -> void:
	level = 0
	heat = 0.0
	seen = false
	_cool = 0.0

func set_level(v: int) -> void:
	var nv := clampi(v, 0, 5)
	if nv == level:
		return
	level = nv
	heat = float(level) * 20.0
	EventBus.wanted_level_changed.emit(level)

func report_crime(severity := 1) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_report < 0.6:
		return
	_last_report = now
	heat = clampf(heat + float(severity) * 18.0, 0.0, 100.0)
	var new_level := 0
	if heat >= 85: new_level = 5
	elif heat >= 65: new_level = 4
	elif heat >= 45: new_level = 3
	elif heat >= 25: new_level = 2
	elif heat >= 8: new_level = 1
	if new_level > level:
		level = new_level
		EventBus.wanted_level_changed.emit(level)
		Game.notify("Wanted level %d. Lose the police." % level, "warning")
	seen = true
	_cool = 0.0

func set_seen(v: bool) -> void:
	seen = v
	if v:
		_cool = 0.0

func _process(delta: float) -> void:
	if level <= 0:
		return
	if Game.state != Game.State.PLAYING:
		return
	if seen:
		_cool = 0.0
		heat = minf(100.0, heat + delta * 0.8)
		return
	_cool += delta
	if _cool >= COOL_SECONDS:
		_cool = 0.0
		heat = maxf(0.0, heat - 30.0)
		if heat <= 0.0:
			level = 0
			EventBus.wanted_level_changed.emit(0)
			Game.add_stat("police_escapes")
			Game.notify("You lost the police.", "success")
		else:
			level = int(ceil(heat / 20.0))
			level = clampi(level, 0, 5)
			EventBus.wanted_level_changed.emit(level)

func clear() -> void:
	level = 0
	heat = 0.0
	EventBus.wanted_level_changed.emit(0)
