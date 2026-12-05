extends Node3D
## World root. Builds the environment, spawns the player and their vehicle,
## starts streaming and optional simulation systems, and hosts the UI layer.

const PlayerScene = preload("res://scenes/player/player.tscn")
const VehicleScene = preload("res://scenes/vehicles/vehicle.tscn")
const SectorManagerScript = preload("res://scripts/world/sector_manager.gd")
const DayNightScript = preload("res://scripts/world/day_night.gd")
const WeatherScript = preload("res://scripts/world/weather_system.gd")
const MarkerScript = preload("res://scripts/world/location_marker.gd")
const GameUIScript = preload("res://scripts/ui/game_ui.gd")

# Spawns sit on the asphalt of the road at x = 1250 so no building can overlap them.
const SPAWN := Vector3(1250.0, 0.45, 1332.0)
const CAR_SPAWN := Vector3(1250.0, 0.65, 1318.0)

var player: Node3D
var player_vehicle: Node
var sectors: SectorManager
var daynight: DayNight
var weather: WeatherSystem
var traffic: Node
var npcs: Node
var race: Node
var police: Node
var ui: CanvasLayer
var environment: Environment
var sun: DirectionalLight3D
var sky_material: ProceduralSkyMaterial

var _loc_timer := 0.0
var _spawned_vehicle_uid := ""
var _remotes: Dictionary = {}

func _ready() -> void:
	EventBus.remote_state.connect(_on_remote_state)
	EventBus.remote_player_despawned.connect(_on_remote_despawned)
	if Game.state != Game.State.PLAYING:
		Game.new_game()
	_setup_environment()
	_build_boundaries()
	player = PlayerScene.instantiate()
	player.position = SPAWN
	add_child(player)
	if weather:
		weather.player = player
	sectors = SectorManagerScript.new()
	sectors.name = "Sectors"
	add_child(sectors)
	sectors.setup(player)
	_spawn_player_vehicle()
	_spawn_markers()
	_build_systems()
	ui = GameUIScript.new()
	add_child(ui)
	ui.bind(self)
	Settings.settings_changed.connect(apply_graphics_settings)
	apply_graphics_settings()
	AudioMgr.play_ambient("city_ambient")
	AudioMgr.play_music("music_world")
	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	Game.notify("Welcome to Novara City. Your car is parked nearby.", "info")
	EventBus.sector_changed.emit(Data.sector_of(player.global_position))
	if "--capture" in OS.get_cmdline_user_args():
		_capture_run()

func _setup_environment() -> void:
	sky_material = ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.32, 0.52, 0.78)
	sky_material.sky_horizon_color = Color(0.74, 0.69, 0.58)
	sky_material.ground_bottom_color = Color(0.22, 0.22, 0.20)
	sky_material.ground_horizon_color = Color(0.55, 0.52, 0.46)
	sky_material.sun_angle_max = 12.0
	var sky := Sky.new()
	sky.sky_material = sky_material

	environment = Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = 0.55
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_exposure = 1.0
	environment.glow_enabled = Settings.graphics_preset >= 1
	environment.glow_intensity = 0.35
	environment.glow_bloom = 0.05
	environment.ssao_enabled = Settings.graphics_preset >= 3
	environment.ssil_enabled = false
	environment.volumetric_fog_enabled = false
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.55, 0.58, 0.62)
	environment.fog_density = 0.0016
	environment.fog_sky_affect = 0.35
	environment.fog_aerial_perspective = 0.2
	environment.adjustment_enabled = true
	environment.adjustment_contrast = 1.06
	environment.adjustment_saturation = 1.06

	var we := WorldEnvironment.new()
	we.environment = environment
	add_child(we)

	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = Settings.preset_shadow_distance()
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.2
	sun.light_energy = 1.2
	sun.light_color = Color(1.0, 0.96, 0.9)
	add_child(sun)

	daynight = DayNightScript.new()
	daynight.name = "DayNight"
	add_child(daynight)
	daynight.setup(sun, environment, sky_material)

	weather = WeatherScript.new()
	weather.name = "Weather"
	add_child(weather)
	weather.setup(player if player else null, environment)

func _build_boundaries() -> void:
	var bodies := [
		[Vector3(-4, 4, 1250), Vector3(4, 8, 2520)],
		[Vector3(2504, 4, 1250), Vector3(4, 8, 2520)],
		[Vector3(1250, 4, -4), Vector3(2520, 8, 4)],
		[Vector3(1250, 4, 2504), Vector3(2520, 8, 4)],
	]
	for b in bodies:
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.position = b[0]
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = b[1]
		cs.shape = shape
		body.add_child(cs)
		add_child(body)

func _spawn_player_vehicle() -> void:
	var data: Dictionary = Game.garage.active_vehicle()
	if data.is_empty():
		return
	var uid := str(data["uid"])
	_spawned_vehicle_uid = uid
	player_vehicle = _create_vehicle(uid, CAR_SPAWN, 0.0)

func _create_vehicle(uid: String, pos: Vector3, rot_y: float) -> Node:
	var data: Dictionary = Game.garage.get_vehicle(uid)
	if data.is_empty():
		return null
	var spec: VehicleSpec = Data.vehicle_spec(str(data["spec_id"]))
	if spec == null:
		return null
	var v = VehicleScene.instantiate()
	v.configure(spec, Game.garage.effective_stats(uid), Color(str(data["paint"])), uid)
	add_child(v)
	v.global_position = pos
	v.rotation.y = rot_y
	if daynight and daynight.night:
		v.set_night(true)
	return v

func _spawn_markers() -> void:
	for loc in Data.LOCATIONS:
		var marker = MarkerScript.new()
		marker.setup(self, str(loc["id"]), str(loc["label"]), "garage" if str(loc["id"]).contains("garage") else "location")
		marker.position = loc["pos"] + Vector3.UP * 0.15
		marker.radius = 3.2
		add_child(marker)
	for r in Data.RACES:
		var marker = MarkerScript.new()
		marker.setup(self, str(r["id"]), str(r["name"]).to_upper(), "race")
		var start: Vector3 = r["start"]
		marker.position = start + Vector3(8, 0.15, 8)
		marker.radius = 2.6
		add_child(marker)

func _build_systems() -> void:
	traffic = _add_system("res://scripts/traffic/traffic_manager.gd", "Traffic", [player])
	npcs = _add_system("res://scripts/npc/npc_manager.gd", "NPCs", [player])
	race = _add_system("res://scripts/racing/race_manager.gd", "RaceManager", [player, self])
	police = _add_system("res://scripts/police/police_manager.gd", "Police", [player, self])
	if race:
		race.vehicle_provider = Callable(self, "get_player_vehicle")

func _add_system(path: String, sys_name: String, args: Array) -> Node:
	if not ResourceLoader.exists(path):
		return null
	var script = load(path)
	var node = script.new()
	node.name = sys_name
	add_child(node)
	if node.has_method("setup"):
		node.callv("setup", args)
	return node

func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	_loc_timer += delta
	if _loc_timer >= 0.5:
		_loc_timer = 0.0
		_check_locations()
		if ui and ui.has_method("update_hud"):
			ui.update_hud()
	if NetMgr.is_online() and not Game.dedicated:
		var actor = player.current_vehicle if player.current_vehicle != null else player
		if actor and is_instance_valid(actor):
			NetMgr.broadcast_transform(actor.global_position, actor.rotation.y, "")

func _on_remote_state(peer_id: int, data: Dictionary) -> void:
	var node: Node3D = _remotes.get(peer_id)
	if node == null or not is_instance_valid(node):
		node = Node3D.new()
		node.name = "Remote_%d" % peer_id
		var body := MeshInstance3D.new()
		var capsule := CapsuleMesh.new()
		capsule.radius = 0.32
		capsule.height = 1.7
		body.mesh = capsule
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.2, 0.55, 0.9)
		mat.emission_enabled = true
		mat.emission = Color(0.05, 0.25, 0.5)
		mat.emission_energy_multiplier = 0.6
		body.material_override = mat
		body.position.y = 0.9
		node.add_child(body)
		var tag := Label3D.new()
		tag.text = "P%d" % peer_id
		tag.font_size = 40
		tag.pixel_size = 0.006
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.position.y = 2.1
		node.add_child(tag)
		add_child(node)
		_remotes[peer_id] = node
	node.global_position = data.get("pos", node.global_position)
	node.rotation.y = float(data.get("rot", 0.0))

func _on_remote_despawned(peer_id: int) -> void:
	if _remotes.has(peer_id):
		var node: Node = _remotes[peer_id]
		if is_instance_valid(node):
			node.queue_free()
		_remotes.erase(peer_id)

func _check_locations() -> void:
	for loc in Data.LOCATIONS:
		var pos: Vector3 = loc["pos"]
		if player.global_position.distance_to(pos) < float(loc.get("radius", 14.0)):
			Game.mark_visited(str(loc["id"]))

func _exit_tree() -> void:
	if sectors and is_instance_valid(sectors):
		sectors.shutdown()

func get_player() -> Node3D:
	return player

func get_player_vehicle() -> Node:
	return player_vehicle

func current_district_name() -> String:
	if player == null:
		return Data.district_name("downtown")
	return Data.district_name(Data.district_at(Data.sector_of(player.global_position)))

func time_of_day_string() -> String:
	if daynight:
		return daynight.time_string()
	return "09:00"

func on_marker_interact(marker: LocationMarker, _player: Node) -> void:
	Game.mark_visited(marker.id)
	if marker.kind == "garage":
		if ui:
			ui.open_garage()
	elif marker.kind == "race":
		if ui:
			ui.open_races(marker.id)
	else:
		Game.notify("%s noted. The city is opening up." % marker.label_text, "info")

func store_vehicle(uid: String) -> void:
	if player_vehicle and player_vehicle.vehicle_uid == uid:
		if player.current_vehicle == player_vehicle:
			player_vehicle.exit_vehicle()
		player_vehicle.queue_free()
		player_vehicle = null
	_spawned_vehicle_uid = ""
	Game.notify("Vehicle stored.", "success")

func retrieve_vehicle(uid: String) -> bool:
	if player_vehicle and is_instance_valid(player_vehicle):
		Game.notify("Move your current car away first (store it).", "error")
		return false
	player_vehicle = _create_vehicle(uid, CAR_SPAWN, 0.0)
	if player_vehicle == null:
		return false
	_spawned_vehicle_uid = uid
	Game.garage.activate(uid)
	Game.notify("Vehicle delivered to the home garage.", "success")
	return true

func respawn_player_at_home() -> void:
	if player:
		player.teleport(SPAWN, 0.0)
	if race and race.is_racing():
		race.abort("Player recalled home.")

func _capture_run() -> void:
	var dir := "res://captures"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	if DisplayServer.get_name() == "headless":
		print("[CAPTURE] headless run: no framebuffer to capture")
		return
	DisplayServer.window_set_size(Vector2i(1280, 720))
	await _wait_frames(90)
	await _save_frame(dir + "/01_street.png")
	if player and player_vehicle and is_instance_valid(player_vehicle):
		player_vehicle.request_enter(player)
		await _wait_frames(30)
		await _save_frame(dir + "/02_driving.png")
		if player and player.current_vehicle == player_vehicle:
			player_vehicle.exit_vehicle()
	if daynight:
		daynight.set_time(0.88)
	await _wait_frames(45)
	await _save_frame(dir + "/03_night.png")
	print("[CAPTURE] wrote 3 frames to %s" % dir)
	get_tree().quit()

func _wait_frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _save_frame(path: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var err := img.save_png(path)
	print("[CAPTURE] %s -> %s" % [path, "ok" if err == OK else error_string(err)])

func apply_graphics_settings() -> void:
	if sun:
		sun.directional_shadow_max_distance = Settings.preset_shadow_distance()
	if environment:
		environment.ssao_enabled = Settings.graphics_preset >= 3
		environment.glow_enabled = Settings.graphics_preset >= 1
	if DisplayServer.get_name() != "headless":
		var vp := get_viewport()
		vp.msaa_3d = Settings.preset_msaa()
