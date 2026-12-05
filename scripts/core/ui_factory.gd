class_name UIFactory
extends RefCounted
## Shared dark-industrial UI kit. One theme, consistent spacing, no external
## fonts or textures.

const BG := Color("0a0c10")
const PANEL := Color("11141b")
const PANEL_LIGHT := Color("171b24")
const ACCENT := Color("ff7a1a")
const ACCENT_DIM := Color("b8560f")
const TEXT := Color("e8eaf0")
const MUTED := Color("8b93a3")
const DANGER := Color("e5484d")
const SUCCESS := Color("46c06a")
const WARNING := Color("e3b341")
const BORDER := Color("262c38")

static var _theme: Theme
static var _font_regular: SystemFont
static var _font_bold: SystemFont

static func font(bold := false) -> Font:
	if bold:
		if _font_bold == null:
			_font_bold = SystemFont.new()
			_font_bold.font_names = PackedStringArray(["Bahnschrift", "Segoe UI Semibold", "Arial"])
			_font_bold.font_weight = 700
		return _font_bold
	if _font_regular == null:
		_font_regular = SystemFont.new()
		_font_regular.font_names = PackedStringArray(["Bahnschrift", "Segoe UI", "Arial"])
		_font_regular.font_weight = 400
	return _font_regular

static func theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	t.default_font = font(false)
	t.default_font_size = 17
	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.35))
	t.set_constant("shadow_offset_x", "Label", 1)
	t.set_constant("shadow_offset_y", "Label", 1)
	t.set_constant("line_spacing", "Label", 4)

	var panel := StyleBoxFlat.new()
	panel.bg_color = PANEL
	panel.border_color = BORDER
	panel.set_border_width_all(1)
	panel.set_corner_radius_all(4)
	panel.content_margin_left = 18
	panel.content_margin_right = 18
	panel.content_margin_top = 16
	panel.content_margin_bottom = 16
	t.set_stylebox("panel", "PanelContainer", panel)
	t.set_stylebox("panel", "Panel", panel)

	var normal := _btn_style(PANEL_LIGHT, BORDER)
	var hover := _btn_style(Color("1f2530"), ACCENT_DIM)
	var pressed := _btn_style(ACCENT, ACCENT)
	var disabled := _btn_style(Color("14171e"), Color("20242c"))
	var focus := StyleBoxFlat.new()
	focus.bg_color = Color(0, 0, 0, 0)
	focus.border_color = ACCENT
	focus.set_border_width_all(1)
	focus.set_corner_radius_all(4)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		pass
	t.set_stylebox("normal", "Button", normal)
	t.set_stylebox("hover", "Button", hover)
	t.set_stylebox("pressed", "Button", pressed)
	t.set_stylebox("disabled", "Button", disabled)
	t.set_stylebox("focus", "Button", focus)
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", Color("120b06"))
	t.set_color("font_disabled_color", "Button", Color("5a6170"))
	t.set_font("font", "Button", font(false))
	t.set_font_size("font_size", "Button", 17)
	t.set_constant("outline_size", "Button", 0)

	var accent := _btn_style(ACCENT, ACCENT)
	var accent_hover := _btn_style(Color("ff8f3f"), Color("ffb072"))
	t.set_type_variation("AccentButton", "Button")
	t.set_stylebox("normal", "AccentButton", accent)
	t.set_stylebox("hover", "AccentButton", accent_hover)
	t.set_stylebox("pressed", "AccentButton", _btn_style(ACCENT_DIM, ACCENT_DIM))
	t.set_stylebox("focus", "AccentButton", focus)
	t.set_color("font_color", "AccentButton", Color("140c05"))
	t.set_color("font_hover_color", "AccentButton", Color("0b0703"))
	t.set_color("font_pressed_color", "AccentButton", Color("0b0703"))
	t.set_font("font", "AccentButton", font(true))

	var input := StyleBoxFlat.new()
	input.bg_color = Color("0c0f15")
	input.border_color = BORDER
	input.set_border_width_all(1)
	input.set_corner_radius_all(3)
	input.content_margin_left = 10
	input.content_margin_right = 10
	input.content_margin_top = 8
	input.content_margin_bottom = 8
	t.set_stylebox("normal", "LineEdit", input)
	t.set_stylebox("focus", "LineEdit", _focus_style())
	t.set_color("font_color", "LineEdit", TEXT)
	t.set_color("font_placeholder_color", "LineEdit", Color("5b6270"))
	t.set_stylebox("normal", "TextEdit", input)

	t.set_stylebox("scroll", "VScrollBar", StyleBoxEmpty.new())

	# Slider
	var slider_bg := StyleBoxFlat.new()
	slider_bg.bg_color = Color("20242c")
	slider_bg.set_corner_radius_all(2)
	slider_bg.content_margin_top = 3
	slider_bg.content_margin_bottom = 3
	var slider_fill := StyleBoxFlat.new()
	slider_fill.bg_color = ACCENT
	slider_fill.set_corner_radius_all(2)
	t.set_stylebox("slider", "HSlider", slider_bg)
	t.set_stylebox("grabber_area", "HSlider", slider_fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", slider_fill)
	t.set_icon("grabber", "HSlider", _grabber_icon())
	t.set_icon("grabber_highlight", "HSlider", _grabber_icon())

	var check := StyleBoxFlat.new()
	check.bg_color = Color("0c0f15")
	check.border_color = BORDER
	check.set_border_width_all(1)
	check.set_corner_radius_all(2)
	t.set_stylebox("normal", "CheckBox", check)
	t.set_color("font_color", "CheckBox", TEXT)
	t.set_font("font", "CheckBox", font(false))

	t.set_color("font_color", "RichTextLabel", TEXT)
	t.set_font("normal_font", "RichTextLabel", font(false))
	t.set_font_size("normal_font_size", "RichTextLabel", 15)
	t.set_stylebox("normal", "RichTextLabel", StyleBoxEmpty.new())

	var popup := StyleBoxFlat.new()
	popup.bg_color = Color("151922")
	popup.border_color = BORDER
	popup.set_border_width_all(1)
	popup.set_corner_radius_all(4)
	popup.content_margin_left = 8
	popup.content_margin_right = 8
	popup.content_margin_top = 8
	popup.content_margin_bottom = 8
	t.set_stylebox("panel", "PopupMenu", popup)
	t.set_stylebox("panel", "PopupPanel", popup)
	t.set_stylebox("panel", "AcceptDialog", popup)
	t.set_stylebox("panel", "ConfirmationDialog", popup)
	t.set_color("font_color", "PopupMenu", TEXT)

	_theme = t
	return t

static func _btn_style(bg: Color, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(3)
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	return s

static func _focus_style() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color("0c0f15")
	s.border_color = ACCENT
	s.set_border_width_all(1)
	s.set_corner_radius_all(3)
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s

static func _grabber_icon() -> ImageTexture:
	var img := Image.create(14, 14, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in 14:
		for x in 14:
			var dx := x - 6.5
			var dy := y - 6.5
			if dx * dx + dy * dy <= 30.0:
				img.set_pixel(x, y, TEXT)
	return ImageTexture.create_from_image(img)

static func label(text: String, size := 17, color := TEXT, align := HORIZONTAL_ALIGNMENT_LEFT, bold := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align
	if bold:
		l.add_theme_font_override("font", font(true))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

static func title(text: String, size := 44, color := TEXT) -> Label:
	var l := label(text, size, color, HORIZONTAL_ALIGNMENT_LEFT, true)
	l.add_theme_constant_override("outline_size", 0)
	return l

static func button(text: String, primary := false, min_height := 50) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, min_height)
	b.focus_mode = Control.FOCUS_ALL
	if primary:
		b.theme_type_variation = "AccentButton"
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return b

static func icon_button(text: String, w := 44) -> Button:
	var b := button(text, false, 44)
	b.custom_minimum_size = Vector2(w, 44)
	return b

static func panel(margins := 18) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", theme().get_stylebox("panel", "PanelContainer"))
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 0)
	p.add_child(m)
	return p

static func vbox(sep := 10) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v

static func hbox(sep := 10) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h

static func spacer(h := 12) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c

static func hline(color := BORDER) -> ColorRect:
	var c := ColorRect.new()
	c.color = color
	c.custom_minimum_size = Vector2(0, 1)
	return c

static func chip(text: String, color := ACCENT) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(color.r, color.g, color.b, 0.1)
	sb.border_color = Color(color.r, color.g, color.b, 0.45)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(2)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	p.add_theme_stylebox_override("panel", sb)
	p.add_child(label(text, 13, color, HORIZONTAL_ALIGNMENT_CENTER, true))
	return p

static func dim_overlay(parent: Control) -> ColorRect:
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.025, 0.035, 0.78)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(dim)
	return dim

static func modal(parent: Control, width := 520) -> PanelContainer:
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(center)
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("11141b")
	sb.border_color = ACCENT_DIM
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(5)
	sb.content_margin_left = 24
	sb.content_margin_right = 24
	sb.content_margin_top = 22
	sb.content_margin_bottom = 22
	sb.shadow_color = Color(0, 0, 0, 0.55)
	sb.shadow_size = 24
	p.add_theme_stylebox_override("panel", sb)
	p.custom_minimum_size = Vector2(width, 0)
	center.add_child(p)
	return p

static func money(v: int) -> String:
	return Game.format_money(v)

static func clear(node: Node) -> void:
	for c in node.get_children():
		c.queue_free()
		node.remove_child(c)
