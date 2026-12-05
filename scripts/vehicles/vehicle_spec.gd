class_name VehicleSpec
extends Resource
## Data-driven vehicle definition. All handling numbers are SI-ish:
## mass in kg, power in kW, speed in km/h, brake in kN.

@export var id := "compact"
@export var display_name := "Vesper Hatch"
@export var klass := "compact"
@export var price := 8000
@export var mass := 1150.0
@export var engine_power := 90.0
@export var top_speed_kmh := 180.0
@export var gears := 5
@export var grip := 1.0
@export var steering_degrees := 34.0
@export var brake_force := 18.0
@export var drivetrain := "fwd"
@export var body_size := Vector3(1.85, 0.75, 4.2)
@export var cabin_size := Vector3(1.6, 0.55, 1.9)
@export var wheel_radius := 0.34
@export var ride_height := 0.28
@export var colors: Array[Color] = [Color(0.7, 0.7, 0.72), Color(0.08, 0.08, 0.1), Color(0.6, 0.12, 0.1), Color(0.15, 0.3, 0.55)]
@export var description := "A reliable compact hatchback."

func top_speed_ms() -> float:
	return top_speed_kmh / 3.6

func power_to_weight() -> float:
	return engine_power / maxf(1.0, mass / 1000.0)
