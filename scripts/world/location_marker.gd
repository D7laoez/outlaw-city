class_name LocationMarker
extends StaticBody3D
## World marker pad with a floating label. Garage pads open the garage UI; race
## pads open the race board; everything else is a discoverable location.
## The root is a StaticBody3D on layer 7 so the player's interaction ray hits it.

var id := ""
var label_text := ""
var kind := "location"
var world: Node
var radius := 3.0

func setup(w: Node, marker_id: String, text: String, marker_kind := "location") -> void:
	world = w
	id = marker_id
	label_text = text
	kind = marker_kind

func _ready() -> void:
	collision_layer = 64
	collision_mask = 0
	var trigger := CollisionShape3D.new()
	var trigger_shape := CylinderShape3D.new()
	trigger_shape.radius = radius
	trigger_shape.height = 2.4
	trigger.shape = trigger_shape
	trigger.position.y = 1.2
	add_child(trigger)

	var pad := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = 0.06
	pad.mesh = cyl
	var mat := StandardMaterial3D.new()
	var col := Color(0.15, 0.32, 0.42) if kind == "location" else Color(0.5, 0.24, 0.06)
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col.lightened(0.3)
	mat.emission_energy_multiplier = 1.4
	pad.material_override = mat
	pad.position.y = 0.2
	add_child(pad)

	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = radius - 0.15
	torus.outer_radius = radius
	torus.rings = 24
	ring.mesh = torus
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(1.0, 0.55, 0.2)
	rmat.emission_enabled = true
	rmat.emission = Color(1.0, 0.45, 0.12)
	rmat.emission_energy_multiplier = 2.0
	ring.material_override = rmat
	ring.position.y = 0.24
	add_child(ring)

	var label := Label3D.new()
	label.text = label_text
	label.font_size = 42
	label.pixel_size = 0.006
	label.outline_size = 8
	label.modulate = Color(1.0, 0.9, 0.75)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.position.y = 2.6
	add_child(label)

func interaction_text() -> String:
	match kind:
		"garage": return "Press E to open your garage"
		"race": return "Press E to view race events"
		_: return "Press E to inspect %s" % label_text

func interact(player: Node) -> void:
	if world and world.has_method("on_marker_interact"):
		world.on_marker_interact(self, player)
