class_name WeatherSystem
extends Node3D
## Clear / overcast / rain cycle with GPU rain particles, wet roads and ambience.

enum Kind { CLEAR, OVERCAST, RAIN }

var kind: Kind = Kind.CLEAR
var player: Node3D
var environment: Environment
var _rain: GPUParticles3D
var _timer := 0.0
var _next := 95.0

func setup(target: Node3D, env: Environment) -> void:
	player = target
	environment = env
	_build_rain()

func _build_rain() -> void:
	_rain = GPUParticles3D.new()
	_rain.amount = 900
	_rain.lifetime = 0.9
	_rain.preprocess = 0.4
	_rain.emitting = false
	_rain.visibility_aabb = AABB(Vector3(-30, -12, -30), Vector3(60, 30, 60))
	var mat := ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat.emission_box_extents = Vector3(26, 1, 26)
	mat.direction = Vector3(0, -1, 0)
	mat.spread = 4.0
	mat.initial_velocity_min = 22.0
	mat.initial_velocity_max = 30.0
	mat.gravity = Vector3(0, -18, 0)
	mat.scale_min = 0.5
	mat.scale_max = 1.2
	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.025, 0.65)
	var rain_mat := StandardMaterial3D.new()
	rain_mat.albedo_color = Color(0.7, 0.78, 0.9, 0.42)
	rain_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rain_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rain_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	rain_mat.vertex_color_use_as_albedo = false
	mesh.material = rain_mat
	_rain.process_material = mat
	_rain.draw_pass_1 = mesh
	add_child(_rain)

func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	_rain.global_position = player.global_position + Vector3.UP * 16.0
	_timer += delta
	if _timer >= _next:
		_timer = 0.0
		_next = randf_range(100.0, 180.0)
		_pick_weather()

func _pick_weather() -> void:
	var roll := randf()
	var new_kind := Kind.CLEAR
	if roll < 0.45:
		new_kind = Kind.CLEAR
	elif roll < 0.75:
		new_kind = Kind.OVERCAST
	else:
		new_kind = Kind.RAIN
	set_weather(new_kind)

func set_weather(k: Kind) -> void:
	kind = k
	_rain.emitting = k == Kind.RAIN
	var road := CityGenerator.road_material()
	if k == Kind.RAIN:
		road.roughness = 0.28
		road.metallic = 0.45
	else:
		road.roughness = 0.86
		road.metallic = 0.05
	if environment:
		environment.fog_density = 0.0032 if k == Kind.RAIN else (0.0025 if k == Kind.OVERCAST else 0.0016)
		environment.ambient_light_energy = 0.28 if k == Kind.RAIN else 0.55
	if k == Kind.RAIN:
		AudioMgr.play_ambient("rain_loop")
	else:
		AudioMgr.play_ambient("city_ambient")
	var names := {Kind.CLEAR: "Clear skies", Kind.OVERCAST: "Overcast", Kind.RAIN: "Rain moving in"}
	Game.notify(str(names.get(k, "Weather")), "info")

func rain_intensity() -> float:
	return 1.0 if kind == Kind.RAIN else 0.0
