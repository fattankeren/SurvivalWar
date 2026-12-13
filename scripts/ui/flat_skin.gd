extends RefCounted

## Shared flat look for every menu (home HUD, level select, character select, settings, toasts):
## the SURVIVAL WAR brand palette, square-ish flat panels with thin rules, flat buttons with a darker
## lip, line icons (scripts/ui/flat_icon.gd) and bronze corner brackets. No gloss, glow or jelly.
## Use via preload:  const FlatSkin = preload("res://scripts/ui/flat_skin.gd")

const FlatIcon = preload("res://scripts/ui/flat_icon.gd")

const CHARCOAL := Color(0.075, 0.082, 0.078, 0.9)
const CHARCOAL_SOLID := Color(0.07, 0.076, 0.073, 0.97)
const CHARCOAL_HI := Color(0.12, 0.13, 0.125, 0.95)
const CHARCOAL_LO := Color(0.05, 0.05, 0.05, 0.95)
const RULE := Color(0.937, 0.902, 0.831, 0.14)
const CREAM := Color("efe6d4")
const MUTED := Color("a39d90")
const BRONZE := Color("c39a5b")
const RED := Color("d2462a")
const RED_HI := Color("e0573a")
const RED_LO := Color("b23b22")
const RED_DARK := Color("8e2a17")
const INK := Color("1b1714")
const DIMMER := Color(0.02, 0.02, 0.02, 0.72)

static func box(bg: Color, border: Color = RULE, bw: int = 1, radius: int = 3, margin: Vector2 = Vector2(14, 10)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.content_margin_left = margin.x
	s.content_margin_right = margin.x
	s.content_margin_top = margin.y
	s.content_margin_bottom = margin.y
	s.shadow_size = 0
	return s

# Restyle a PanelContainer, keeping its existing content margins
static func panel(p: PanelContainer, bg: Color = CHARCOAL_SOLID, border: Color = RULE) -> void:
	if p == null:
		return
	var old: StyleBox = p.get_theme_stylebox("panel")
	var m := Vector2(14, 10)
	if old:
		m = Vector2(old.content_margin_left, old.content_margin_top)
	p.add_theme_stylebox_override("panel", box(bg, border, 1, 3, m))

# Flat button: plain slab, a slightly thicker bottom edge as the only "depth"
static func button(b: Button, normal: Color, hover: Color, pressed: Color, border: Color = RULE, bottom: int = 1, text_color: Color = CREAM) -> void:
	if b == null:
		return
	for pair in [["normal", normal], ["hover", hover], ["pressed", pressed], ["disabled", CHARCOAL_LO], ["hover_pressed", pressed]]:
		var s := box(pair[1], border, 1, 3, Vector2(0, 0))
		s.border_width_bottom = bottom if pair[0] != "pressed" else 1
		b.add_theme_stylebox_override(pair[0], s)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, text_color)
	b.add_theme_color_override("font_disabled_color", MUTED)

static func red_button(b: Button) -> void:
	button(b, RED, RED_HI, RED_LO, RED_DARK, 5)

static func dark_button(b: Button, active: bool = false) -> void:
	button(b, CHARCOAL, CHARCOAL_HI, CHARCOAL_LO, BRONZE if active else RULE, 3 if active else 1)

static func icon(name: String, px: float, color: Color = CREAM) -> Control:
	var i: Control = FlatIcon.new()
	i.icon = name
	i.color = color
	i.custom_minimum_size = Vector2(px, px)
	i.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return i

static func label(l: Label, color: Color, size: int = -1) -> void:
	if l == null:
		return
	l.add_theme_color_override("font_color", color)
	l.remove_theme_color_override("font_outline_color")
	l.add_theme_constant_override("outline_size", 0)
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 0)
	if size > 0:
		l.add_theme_font_size_override("font_size", size)

# A glossy TextureButton becomes a flat square with a line icon (same node, same signals)
static func flat_texture_button(tb: TextureButton, icon_name: String, px: float = 40.0, red: bool = false, caption: String = "") -> void:
	if tb == null:
		return
	for t in ["texture_normal", "texture_pressed", "texture_hover", "texture_disabled", "texture_focused"]:
		tb.set(t, null)
	tb.ignore_texture_size = true
	var w := px if caption == "" else maxf(px * 3.2, 140.0)
	tb.custom_minimum_size = Vector2(w, px)
	tb.size = tb.custom_minimum_size
	for c in tb.get_children():
		if c.name == "FlatFace":
			c.queue_free()
	var face := PanelContainer.new()
	face.name = "FlatFace"
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := box(RED if red else CHARCOAL_HI, RED_DARK if red else RULE, 1, 3, Vector2(0, 0))
	if red:
		st.border_width_bottom = 4
	face.add_theme_stylebox_override("panel", st)
	face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.add_child(h)
	if icon_name != "":
		h.add_child(icon(icon_name, px * 0.5, CREAM))
	if caption != "":
		var l := Label.new()
		l.text = caption
		l.add_theme_font_size_override("font_size", int(px * 0.42))
		l.add_theme_color_override("font_color", CREAM)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(l)
	tb.add_child(face)
	tb.mouse_entered.connect(func(): face.modulate = Color(1.15, 1.15, 1.15))
	tb.mouse_exited.connect(func(): face.modulate = Color.WHITE)

# Slider: thin rule track, bronze fill, small square grabber
static func slider(s: HSlider) -> void:
	if s == null:
		return
	var track := StyleBoxFlat.new()
	track.bg_color = Color(1, 1, 1, 0.12)
	track.content_margin_top = 3
	track.content_margin_bottom = 3
	var fill := StyleBoxFlat.new()
	fill.bg_color = BRONZE
	fill.content_margin_top = 3
	fill.content_margin_bottom = 3
	s.add_theme_stylebox_override("slider", track)
	s.add_theme_stylebox_override("grabber_area", fill)
	s.add_theme_stylebox_override("grabber_area_highlight", fill)
	var img := Image.create(14, 18, false, Image.FORMAT_RGBA8)
	img.fill(CREAM)
	for y in 18:
		for x in [0, 13]:
			img.set_pixel(x, y, INK)
	var tex := ImageTexture.create_from_image(img)
	s.add_theme_icon_override("grabber", tex)
	s.add_theme_icon_override("grabber_highlight", tex)

static func brackets(parent: Control, pad: Vector2 = Vector2.ZERO) -> Control:
	var b := Brackets.new()
	b.pad = pad
	parent.add_child(b)
	return b

# Thin bronze corner ticks, like the frame of a field map
class Brackets extends Control:
	var col: Color = Color("c39a5b")
	var pad: Vector2 = Vector2.ZERO # the panel content margin: brackets sit out on the panel corners
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
	func _draw() -> void:
		var L := 14.0
		var w := 2.0
		var r := Rect2(-pad + Vector2(4, 4), size + pad * 2.0 - Vector2(8, 8))
		for c in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
			var sx := 1.0 if c.x <= r.position.x + 0.1 else -1.0
			var sy := 1.0 if c.y <= r.position.y + 0.1 else -1.0
			draw_line(c, c + Vector2(L * sx, 0), col, w)
			draw_line(c, c + Vector2(0, L * sy), col, w)
