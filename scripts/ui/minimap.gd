class_name Minimap
extends Control
## North-up minimap drawn with primitives: roads, districts, markers, player.

var player: Node3D
var race: Node
var businesses: Node
var _t := 0.0

func _ready() -> void:
	custom_minimum_size = Vector2(226, 226)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(delta: float) -> void:
	_t += delta
	if _t > 0.1:
		_t = 0.0
		queue_redraw()

func _draw() -> void:
	var s := minf(size.x, size.y)
	var center := Vector2(s * 0.5, s * 0.5)
	var range_m := 620.0
	var scale := s / range_m
	draw_rect(Rect2(Vector2.ZERO, Vector2(s, s)), Color(0.045, 0.052, 0.066, 0.92))
	if player == null or not is_instance_valid(player):
		return
	var ppos := player.global_position
	# Blocks tinted by district.
	for dx in range(-2, 3):
		for dz in range(-2, 3):
			var sx := int(floor(ppos.x / 500.0)) + dx
			var sz := int(floor(ppos.z / 500.0)) + dz
			if sx < 0 or sx >= Data.GRID_SIZE or sz < 0 or sz >= Data.GRID_SIZE:
				continue
			var d := Data.district_at(Vector2i(sx, sz))
			var c: Color = Data.district(d)["palette"][0]
			var base := Vector2((sx * 500.0 - ppos.x) * scale + center.x, (sz * 500.0 - ppos.z) * scale + center.y)
			draw_rect(Rect2(base, Vector2(500.0 * scale, 500.0 * scale)), Color(c.r, c.g, c.b, 0.18))
	# Roads.
	var step := 125.0
	var first_x := floorf((ppos.x - range_m * 0.5) / step) * step
	var x := first_x
	while x < ppos.x + range_m * 0.5:
		var sx := (x - ppos.x) * scale + center.x
		draw_line(Vector2(sx, 0), Vector2(sx, s), Color(0.20, 0.22, 0.27, 0.8), 1.0)
		x += step
	var first_z := floorf((ppos.z - range_m * 0.5) / step) * step
	var z := first_z
	while z < ppos.z + range_m * 0.5:
		var sy := (z - ppos.z) * scale + center.y
		draw_line(Vector2(0, sy), Vector2(s, sy), Color(0.20, 0.22, 0.27, 0.8), 1.0)
		z += step
	# Water strip.
	if ppos.x > 1500:
		var wx := (2125.0 - ppos.x) * scale + center.x
		draw_rect(Rect2(wx, 0, s - wx, s), Color(0.06, 0.14, 0.18, 0.7))
	# Locations.
	for loc in Data.LOCATIONS:
		var lp: Vector3 = loc["pos"]
		var d2 := Vector2(lp.x - ppos.x, lp.z - ppos.z) * scale
		if d2.length() < s * 0.48:
			draw_circle(center + d2, 2.4, Color(0.85, 0.86, 0.9, 0.8))
	# Race checkpoints.
	if race and is_instance_valid(race) and race.is_racing():
		var cps: Array = race.current_checkpoints()
		for i in cps.size():
			var cp: Vector3 = cps[i]
			var d3 := Vector2(cp.x - ppos.x, cp.z - ppos.z) * scale
			if d3.length() < s * 0.48:
				var col := Color(0.3, 0.9, 1.0) if i == race.current_index() else Color(0.3, 0.9, 1.0, 0.35)
				draw_circle(center + d3, 3.2 if i == race.current_index() else 2.0, col)
	# Businesses owned.
	if businesses:
		for id in businesses.owned.keys():
			var spec = Data.business_spec(id)
			if spec == null:
				continue
			var bp: Vector3 = spec.position
			var d4 := Vector2(bp.x - ppos.x, bp.z - ppos.z) * scale
			if d4.length() < s * 0.48:
				draw_rect(Rect2(center + d4 - Vector2(2.5, 2.5), Vector2(5, 5)), Color(0.3, 0.9, 0.5))
	# Player arrow.
	var yaw := player.rotation.y
	if player is PlayerController and player.current_vehicle:
		yaw = player.current_vehicle.rotation.y
	var fwd := Vector2(sin(yaw), cos(yaw)) * 7.0
	var side := Vector2(fwd.y, -fwd.x) * 0.45
	var pts := PackedVector2Array([center + fwd, center - fwd * 0.6 + side, center - fwd * 0.6 - side])
	draw_colored_polygon(pts, Color(1.0, 0.55, 0.15))
	draw_arc(center, 6.5, 0, TAU, 24, Color(1.0, 0.55, 0.15, 0.35), 1.0)
	# Border.
	draw_rect(Rect2(Vector2.ZERO, Vector2(s, s)), Color(0.22, 0.26, 0.33), false, 2.0)
	# North marker.
	draw_string(UIFactory.font(true), Vector2(s - 18, 16), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.75, 0.78, 0.85))
