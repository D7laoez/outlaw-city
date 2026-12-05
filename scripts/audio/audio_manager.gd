extends Node
## Runtime audio service: bus layout, stream cache, UI/music/ambience playback,
## and positional one-shots. All streams are original procedural assets shipped
## in assets/audio.

const AUDIO_DIR := "res://assets/audio/"
const BUSES := ["Music", "SFX", "Ambient", "Vehicle"]

var _cache: Dictionary = {}
var _music: AudioStreamPlayer
var _ambient: AudioStreamPlayer
var _ui: AudioStreamPlayer
var _music_tween: Tween

func _ready() -> void:
	_create_buses()
	_create_players()
	apply_settings()

func _create_buses() -> void:
	for bus_name in BUSES:
		if AudioServer.get_bus_index(bus_name) == -1:
			var idx := AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")

func _create_players() -> void:
	_music = AudioStreamPlayer.new()
	_music.bus = "Music"
	_music.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_music)
	_ambient = AudioStreamPlayer.new()
	_ambient.bus = "Ambient"
	add_child(_ambient)
	_ui = AudioStreamPlayer.new()
	_ui.bus = "SFX"
	_ui.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_ui)

func apply_settings() -> void:
	Settings.apply_audio()

func stream(name: String, looped := false) -> AudioStream:
	var key := name + ("_loop" if looped else "")
	if _cache.has(key):
		return _cache[key]
	var path := AUDIO_DIR + name + ".wav"
	if not ResourceLoader.exists(path):
		return null
	var s := load(path) as AudioStream
	if s is AudioStreamWAV and looped:
		var w := s as AudioStreamWAV
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = int(w.get_length() * w.mix_rate)
	_cache[key] = s
	return s

func play_ui(kind := "click") -> void:
	var s := stream("ui_" + kind)
	if s == null:
		return
	_ui.stream = s
	_ui.pitch_scale = randf_range(0.96, 1.04)
	_ui.play()

func play_music(track: String, fade := 1.0) -> void:
	var s := stream(track, true)
	if s == null:
		return
	if _music.playing and _music.stream == s:
		return
	if _music_tween and _music_tween.is_valid():
		_music_tween.kill()
	_music.stream = s
	_music.volume_db = -24.0
	_music.play()
	_music_tween = create_tween()
	_music_tween.tween_property(_music, "volume_db", -6.0, maxf(0.05, fade))

func stop_music(fade := 0.6) -> void:
	if not _music.playing:
		return
	var t := create_tween()
	t.tween_property(_music, "volume_db", -40.0, fade)
	t.tween_callback(_music.stop)

func play_ambient(name: String) -> void:
	var s := stream(name, true)
	if s == null:
		return
	_ambient.stream = s
	_ambient.volume_db = -10.0
	_ambient.play()

func play_3d(name: String, pos: Vector3, volume_db := 0.0, pitch := 1.0, looped := false) -> AudioStreamPlayer3D:
	var s := stream(name, looped)
	if s == null:
		return null
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.max_distance = 90.0
	p.unit_size = 8.0
	p.bus = "SFX"
	var host := get_tree().current_scene
	if host == null:
		return null
	host.add_child(p)
	p.global_position = pos
	p.play()
	if not looped:
		p.finished.connect(p.queue_free)
	return p
