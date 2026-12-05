extends Control
## City map. Draws the 5x5 district grid from Data, marks every known location
## and the player's current sector. Read-only: it never moves the player.

signal closed

var world: Node
var _legend: VBoxContainer
var _player_label: Label

func _ready() -> void:
	theme = UIFactory.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	var parent := get_parent()
	if parent and "world" in parent:
		world = parent.world
	UIFactory.dim_overlay(self)
	var box := UIFactory.modal(self, 1040)
	var root := UIFactory.vbox(10)
	box.add_child(root)

	var head := UIFactory.hbox(14)
	var t := UIFactory.title("NOVARA CITY", 28)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	_player_label = UIFactory.label("", 14, UIFactory.ACCENT, HORIZONTAL_ALIGNMENT_RIGHT, true)
	head.add_child(_player_label)
	root.add_child(head)
	root.add_child(UIFactory.hline())

	var cols := UIFactory.hbox(20)
	root.add_child(cols)
	cols.add_child(_build_grid())
	_legend = UIFactory.vbox(5)
	_legend.custom_minimum_size = Vector2(330, 0)
	cols.add_child(_legend)
	_build_legend()

	var close := UIFactory.button("CLOSE", true, 44)
	close.pressed.connect(func() -> void: closed.emit())
	root.add_child(close)

func _build_grid() -> Control:
	var g := GridContainer.new()
	g.columns = Data.GRID_SIZE
	g.add_theme_constant_override("h_separation", 4)
	g.add_theme_constant_override("v_separation", 4)
	var player_sector := Vector2i(-1, -1)
	if world and is_instance_valid(world.player):
		player_sector = Data.sector_of(world.player.global_position)
	for z in Data.GRID_SIZE:
		for x in Data.GRID_SIZE:
			var coord := Vector2i(x, z)
			var d := Data.district_at(coord)
			var info: Dictionary = Data.district(d)
			var cell := PanelContainer.new()
			cell.custom_minimum_size = Vector2(132, 108)
			var sb := StyleBoxFlat.new()
			var palette: Array = info["palette"]
			var base: Color = palette[0] if not palette.is_empty() else Color(0.2, 0.2, 0.2)
			sb.bg_color = Color(base.r, base.g, base.b, 0.85)
			sb.border_color = UIFactory.ACCENT if coord == player_sector else UIFactory.BORDER
			sb.set_border_width_all(2 if coord == player_sector else 1)
			sb.set_corner_radius_all(3)
			sb.content_margin_left = 8
			sb.content_margin_right = 8
			sb.content_margin_top = 6
			sb.content_margin_bottom = 6
			cell.add_theme_stylebox_override("panel", sb)
			var v := UIFactory.vbox(2)
			cell.add_child(v)
			v.add_child(UIFactory.label(str(info["name"]).to_upper(), 12, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_LEFT, true))
			v.add_child(UIFactory.label("%d, %d" % [x, z], 10, Color(1, 1, 1, 0.55)))
			var here := UIFactory.label("YOU ARE HERE" if coord == player_sector else "", 10, UIFactory.ACCENT, HORIZONTAL_ALIGNMENT_LEFT, true)
			v.add_child(here)
			g.add_child(cell)
	return g

func _build_legend() -> void:
	_legend.add_child(UIFactory.label("LOCATIONS", 12, UIFactory.ACCENT, HORIZONTAL_ALIGNMENT_LEFT, true))
	var player_pos := Vector3.ZERO
	var have_player := false
	if world and is_instance_valid(world.player):
		player_pos = world.player.global_position
		have_player = true
		_player_label.text = "DISTRICT %s" % world.current_district_name().to_upper()
	for loc in Data.LOCATIONS:
		var pos: Vector3 = loc["pos"]
		var dist := int(pos.distance_to(player_pos)) if have_player else 0
		var owned: bool = Game.properties.is_owned(str(loc["id"]))
		var line := UIFactory.hbox(6)
		var name_lbl := UIFactory.label(str(loc["label"]), 13, UIFactory.TEXT)
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(name_lbl)
		line.add_child(UIFactory.label("%d m" % dist, 12, UIFactory.MUTED, HORIZONTAL_ALIGNMENT_RIGHT))
		if owned:
			line.add_child(UIFactory.chip("OWNED", UIFactory.SUCCESS))
		_legend.add_child(line)
	_legend.add_child(UIFactory.hline())
	_legend.add_child(UIFactory.label("PROPERTIES", 12, UIFactory.ACCENT, HORIZONTAL_ALIGNMENT_LEFT, true))
	if Game.properties.owned.is_empty():
		_legend.add_child(UIFactory.label("No properties owned.", 13, UIFactory.MUTED))
	for id in Game.properties.owned:
		var def := Data.property_def(str(id))
		_legend.add_child(UIFactory.label("•  %s" % str(def.get("name", id)), 13, UIFactory.TEXT))
	_legend.add_child(UIFactory.hline())
	_legend.add_child(UIFactory.label("RACE BOARD", 12, UIFactory.ACCENT, HORIZONTAL_ALIGNMENT_LEFT, true))
	for r in Data.RACES:
		_legend.add_child(UIFactory.label("•  %s  ·  %s" % [str(r["name"]), str(r["district"]).to_upper()], 12, UIFactory.MUTED))
