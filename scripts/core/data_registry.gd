extends Node
## Static game data: world layout, district profiles, vehicle/business/property
## catalogs, race events, mission definitions. Everything gameplay-tunable lives
## here or in resources/*.tres so systems stay data-driven.

const SECTOR_SIZE := 500.0
const GRID_SIZE := 5
const ROAD_SPACING := 125.0
const ROAD_WIDTH := 14.0
const SIDEWALK_WIDTH := 4.0
const STREAM_RADIUS := 1
const CACHE_RADIUS := 2
const TRAFFIC_BUDGET := 18
const NPC_BUDGET := 30
const DAY_SECONDS := 420.0
const START_MONEY := 5000

const DISTRICTS := {
	"downtown": {
		"name": "Downtown", "tag": "The Glass Core",
		"palette": [Color(0.16, 0.18, 0.23), Color(0.22, 0.24, 0.30), Color(0.30, 0.26, 0.22), Color(0.12, 0.14, 0.18)],
		"floors": [8, 26], "density": 0.95, "police": 1.3,
		"blurb": "Skyscrapers, money and traffic. Every deal starts here.",
	},
	"industrial": {
		"name": "Industrial Zone", "tag": "Steel and Smoke",
		"palette": [Color(0.27, 0.26, 0.24), Color(0.34, 0.31, 0.26), Color(0.20, 0.22, 0.21), Color(0.38, 0.30, 0.22)],
		"floors": [2, 5], "density": 0.8, "police": 0.5,
		"blurb": "Warehouses, workshops and freight. Cheap ground, loud nights.",
	},
	"residential": {
		"name": "Residential Zone", "tag": "Home Streets",
		"palette": [Color(0.40, 0.32, 0.26), Color(0.35, 0.36, 0.32), Color(0.46, 0.38, 0.30), Color(0.28, 0.30, 0.28)],
		"floors": [1, 6], "density": 0.75, "police": 1.0,
		"blurb": "Quiet blocks and neighborhood shops. Good place to disappear.",
	},
	"luxury": {
		"name": "Luxury Hills", "tag": "High Ground",
		"palette": [Color(0.52, 0.48, 0.42), Color(0.42, 0.40, 0.38), Color(0.60, 0.55, 0.46), Color(0.32, 0.34, 0.38)],
		"floors": [4, 12], "density": 0.55, "police": 1.6,
		"blurb": "Villas, showrooms and private roads. Money is the entry ticket.",
	},
	"harbor": {
		"name": "Harbor", "tag": "Salt and Containers",
		"palette": [Color(0.20, 0.28, 0.32), Color(0.26, 0.34, 0.36), Color(0.42, 0.24, 0.18), Color(0.18, 0.22, 0.26)],
		"floors": [1, 4], "density": 0.6, "police": 0.8,
		"blurb": "Terminals, containers and waterfront roads. Freight pays well.",
	},
	"suburbs": {
		"name": "Outskirts", "tag": "Open Asphalt",
		"palette": [Color(0.34, 0.36, 0.30), Color(0.40, 0.37, 0.31), Color(0.30, 0.32, 0.28), Color(0.44, 0.42, 0.36)],
		"floors": [1, 4], "density": 0.5, "police": 0.7,
		"blurb": "Highways, fuel stops and long empty roads.",
	},
	"underground": {
		"name": "Underground", "tag": "Off the Grid",
		"palette": [Color(0.14, 0.14, 0.16), Color(0.20, 0.18, 0.18), Color(0.26, 0.20, 0.16), Color(0.10, 0.11, 0.13)],
		"floors": [2, 7], "density": 0.7, "police": 0.2,
		"blurb": "Hidden garages and unsanctioned races. No cameras down here.",
	},
}

const SECTOR_MAP := {
	"0,0": "suburbs", "1,0": "suburbs", "2,0": "suburbs", "3,0": "luxury", "4,0": "luxury",
	"0,1": "industrial", "1,1": "underground", "2,1": "downtown", "3,1": "luxury", "4,1": "luxury",
	"0,2": "industrial", "1,2": "industrial", "2,2": "downtown", "3,2": "downtown", "4,2": "harbor",
	"0,3": "industrial", "1,3": "residential", "2,3": "residential", "3,3": "underground", "4,3": "harbor",
	"0,4": "suburbs", "1,4": "residential", "2,4": "suburbs", "3,4": "harbor", "4,4": "harbor",
}

const VEHICLE_IDS := ["compact", "sedan", "muscle", "sports", "super", "suv", "pickup", "offroad", "van", "coupe", "wagon", "hyper"]
const BUSINESS_IDS := ["repair_shop", "tuning_garage", "dealership", "fuel_station", "restaurant", "convenience", "storage", "rental", "transport"]

const PROPERTIES := {
	"garage_unit": {"name": "Eastside Garage Unit", "district": "residential", "price": 30000, "type": "garage", "income": 0, "slots": 2,
		"pos": Vector3(800, 0, 1750), "desc": "A two-bay lockup. Stores two vehicles."},
	"studio_apartment": {"name": "Core Studio", "district": "downtown", "price": 45000, "type": "safehouse", "income": 0, "slots": 1,
		"pos": Vector3(1180, 0, 1180), "desc": "Small downtown apartment with a private spot."},
	"residential_house": {"name": "Maple Row House", "district": "residential", "price": 65000, "type": "safehouse", "income": 0, "slots": 2,
		"pos": Vector3(950, 0, 1800), "desc": "Quiet house, decent driveway."},
	"warehouse": {"name": "Ironline Warehouse", "district": "industrial", "price": 80000, "type": "storage", "income": 0, "slots": 6,
		"pos": Vector3(420, 0, 1100), "desc": "Dry, lockable storage for six vehicles."},
	"harbor_depot": {"name": "Dock 9 Depot", "district": "harbor", "price": 95000, "type": "storage", "income": 0, "slots": 4,
		"pos": Vector3(2140, 0, 1640), "desc": "Waterfront depot with crane access."},
	"penthouse": {"name": "Vanta Penthouse", "district": "luxury", "price": 120000, "type": "safehouse", "income": 0, "slots": 4,
		"pos": Vector3(2140, 0, 760), "desc": "Top-floor apartment over the luxury strip."},
}

const LOCATIONS := [
	{"id": "starter_garage", "label": "Home Garage", "pos": Vector3(1261, 0, 1360), "radius": 10.0, "district": "downtown"},
	{"id": "harbor_terminal", "label": "Harbor Terminal", "pos": Vector3(2110, 0, 2110), "radius": 20.0, "district": "harbor"},
	{"id": "downtown_office", "label": "Novara Commerce", "pos": Vector3(1120, 0, 1135), "radius": 16.0, "district": "downtown"},
	{"id": "underground_garage", "label": "Backlot Garage", "pos": Vector3(742, 0, 760), "radius": 16.0, "district": "underground"},
	{"id": "luxury_showroom", "label": "Hills Showroom", "pos": Vector3(1990, 0, 632), "radius": 16.0, "district": "luxury"},
	{"id": "suburb_fuels", "label": "Outskirts Fuel", "pos": Vector3(632, 0, 240), "radius": 16.0, "district": "suburbs"},
]

const RACES := [
	{
		"id": "downtown_loop", "name": "Core Loop", "district": "downtown", "laps": 2,
		"checkpoints": [Vector3(1000, 0, 1000), Vector3(1500, 0, 1000), Vector3(1500, 0, 1500), Vector3(1000, 0, 1500)],
		"start": Vector3(1250, 0, 1620), "start_dir": Vector3(0, 0, -1),
		"entry_fee": 0, "reward": 2500, "rep": 8, "min_level": 1, "premium": false,
	},
	{
		"id": "harbor_sprint", "name": "Dock Sprint", "district": "harbor", "laps": 1,
		"checkpoints": [Vector3(1750, 0, 1250), Vector3(2000, 0, 1250), Vector3(2250, 0, 1500), Vector3(2250, 0, 2000), Vector3(2000, 0, 2250), Vector3(1500, 0, 2250)],
		"start": Vector3(1620, 0, 1250), "start_dir": Vector3(1, 0, 0),
		"entry_fee": 200, "reward": 4000, "rep": 12, "min_level": 2, "premium": false,
	},
	{
		"id": "highway_run", "name": "North Run", "district": "suburbs", "laps": 1,
		"checkpoints": [Vector3(375, 0, 1000), Vector3(375, 0, 500), Vector3(625, 0, 250), Vector3(1125, 0, 250), Vector3(1125, 0, 500)],
		"start": Vector3(375, 0, 1375), "start_dir": Vector3(0, 0, -1),
		"entry_fee": 300, "reward": 6000, "rep": 15, "min_level": 3, "premium": false,
	},
	{
		"id": "luxury_circuit", "name": "Hills Circuit", "district": "luxury", "laps": 3,
		"checkpoints": [Vector3(1750, 0, 750), Vector3(2250, 0, 750), Vector3(2250, 0, 1250), Vector3(1750, 0, 1250)],
		"start": Vector3(1750, 0, 1500), "start_dir": Vector3(0, 0, -1),
		"entry_fee": 500, "reward": 9000, "rep": 22, "min_level": 5, "premium": true,
	},
]

var vehicles: Dictionary = {}
var businesses: Dictionary = {}
var missions: Array = []

func _ready() -> void:
	_load_vehicles()
	_load_businesses()
	_load_missions()

func _load_vehicles() -> void:
	for id in VEHICLE_IDS:
		var path := "res://resources/vehicles/%s.tres" % id
		if ResourceLoader.exists(path):
			var spec = load(path)
			if spec:
				vehicles[spec.id] = spec
	if vehicles.is_empty():
		vehicles["compact"] = _fallback_vehicle("compact", "Vesper Hatch", 8000, 1150, 90, 180)

func _fallback_vehicle(id: String, label: String, price: int, mass: float, power: float, top: float) -> VehicleSpec:
	var s := VehicleSpec.new()
	s.id = id
	s.display_name = label
	s.price = price
	s.mass = mass
	s.engine_power = power
	s.top_speed_kmh = top
	return s

func _load_businesses() -> void:
	for id in BUSINESS_IDS:
		var path := "res://resources/businesses/%s.tres" % id
		if ResourceLoader.exists(path):
			var spec = load(path)
			if spec:
				businesses[spec.id] = spec

func _load_missions() -> void:
	var path := "res://resources/missions/missions.json"
	if not FileAccess.file_exists(path):
		return
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) == TYPE_ARRAY:
		missions = parsed

static func sector_of(pos: Vector3) -> Vector2i:
	return Vector2i(clampi(int(floor(pos.x / SECTOR_SIZE)), 0, GRID_SIZE - 1), clampi(int(floor(pos.z / SECTOR_SIZE)), 0, GRID_SIZE - 1))

static func sector_origin(coord: Vector2i) -> Vector3:
	return Vector3(coord.x * SECTOR_SIZE, 0.0, coord.y * SECTOR_SIZE)

static func in_bounds(coord: Vector2i) -> bool:
	return coord.x >= 0 and coord.x < GRID_SIZE and coord.y >= 0 and coord.y < GRID_SIZE

static func district_at(coord: Vector2i) -> String:
	return SECTOR_MAP.get("%d,%d" % [coord.x, coord.y], "suburbs")

static func district(id: String) -> Dictionary:
	return DISTRICTS.get(id, DISTRICTS["suburbs"])

static func district_name(id: String) -> String:
	return district(id)["name"]

func vehicle_spec(id: String) -> VehicleSpec:
	return vehicles.get(id)

func business_spec(id: String):
	return businesses.get(id)

func property_def(id: String) -> Dictionary:
	return PROPERTIES.get(id, {})

func race_def(id: String):
	for r in RACES:
		if r["id"] == id:
			return r
	return null

func mission_def(id: String):
	for m in missions:
		if m.get("id", "") == id:
			return m
	return null

static func nearest_road_point(pos: Vector3) -> Vector3:
	var x := roundf(pos.x / ROAD_SPACING) * ROAD_SPACING
	var z := roundf(pos.z / ROAD_SPACING) * ROAD_SPACING
	if absf(pos.x - x) < absf(pos.z - z):
		z = pos.z
	else:
		x = pos.x
	return Vector3(x, 0.0, z)
