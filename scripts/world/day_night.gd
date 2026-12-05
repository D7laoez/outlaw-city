class_name DayNight
extends Node3D
## Sky, sun and ambient cycle. 10 minute full day. Also drives the street-light
## pool and headlight state.

signal phase_changed(night: bool)

const CYCLE_SECONDS := 600.0
const START_TIME := 0.375  # 09:00

var sun: DirectionalLight3D
var environment: Environment
var sky_material: ProceduralSkyMaterial
var time := START_TIME
var night := false
var _pool: Array[OmniLight3D] = []
var _pool_timer := 0.0

func setup(light: DirectionalLight3D, env: Environment, sky_mat: ProceduralSkyMaterial) -> void:
	sun = light
	environment = env
	sky_material = sky_mat
	_build_pool()
	_update(0.0)

func _build_pool() -> void:
	for i in 6:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.72, 0.42)
		l.omni_range = 20.0
		l.light_energy = 0.0
		l.shadow_enabled = false
		l.position = Vector3(0, 5, 0)
		add_child(l)
		_pool.append(l)

func _process(delta: float) -> void:
	time = fmod(time + delta / CYCLE_SECONDS, 1.0)
	_update(delta)

func _update(delta: float) -> void:
	var solar := sin((time - 0.25) * TAU)
	var elev := solar * 68.0
	if sun:
		sun.rotation_degrees = Vector3(-clampf(90.0 - elev, 8.0, 168.0), 90.0 + time * 360.0, 0.0)
		var daylight := clampf(solar * 2.2, 0.0, 1.0)
		sun.light_energy = 0.15 + daylight * 1.25
		var warm := clampf(1.0 - daylight * 2.0, 0.0, 1.0)
		sun.light_color = Color(1.0, 0.72 - warm * 0.18, 0.55 - warm * 0.25).lerp(Color(1.0, 0.97, 0.92), daylight)
	var is_night := solar < -0.02
	if is_night != night and sun != null:
		night = is_night
		phase_changed.emit(night)
		for v in get_tree().get_nodes_in_group("vehicles"):
			if v.has_method("set_night"):
				v.set_night(night)
		_apply_night(night)
	if sky_material:
		var day_col := Color(0.32, 0.52, 0.78)
		var night_col := Color(0.012, 0.016, 0.03)
		var t := clampf((solar + 0.15) * 2.5, 0.0, 1.0)
		sky_material.sky_top_color = night_col.lerp(day_col, t)
		sky_material.sky_horizon_color = Color(0.06, 0.07, 0.1).lerp(Color(0.74, 0.69, 0.58), t)
		sky_material.ground_bottom_color = Color(0.02, 0.024, 0.03).lerp(Color(0.26, 0.26, 0.24), t)
	if environment:
		environment.ambient_light_energy = 0.12 + clampf(solar, 0.0, 1.0) * 0.55
		if is_night:
			environment.fog_light_color = Color(0.03, 0.035, 0.05)
		else:
			environment.fog_light_color = Color(0.55, 0.58, 0.62)
	_pool_timer -= delta
	if _pool_timer <= 0.0:
		_pool_timer = 0.5
		_update_pool()

func _update_pool() -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return
	var pos: Vector3 = player.global_position
	for i in _pool.size():
		var angle := TAU * float(i) / float(_pool.size())
		var light := _pool[i]
		light.global_position = pos + Vector3(cos(angle) * 22.0, 6.0, sin(angle) * 22.0)
		light.light_energy = 0.75 if night else 0.0
		light.visible = night

func _apply_night(is_night: bool) -> void:
	for v in get_tree().get_nodes_in_group("vehicles"):
		if v.has_method("set_night"):
			v.set_night(is_night)

func is_night() -> bool:
	return night

func time_string() -> String:
	var hours := int(time * 24.0)
	var minutes := int(fmod(time * 24.0 * 60.0, 60.0))
	return "%02d:%02d" % [hours, minutes]

func set_time(t: float) -> void:
	time = clampf(t, 0.0, 1.0)
	_update(0.0)
