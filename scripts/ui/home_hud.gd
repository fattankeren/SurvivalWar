extends Control

## Home screen HUD, built in code with flat panels and the line-icon set (scripts/ui/flat_icon.gd).
## Look: the SURVIVAL WAR brand palette (charcoal, bronze, blood red, cream) - square-ish corners,
## thin rules and corner brackets like a field dossier, no gloss, no glow, no jelly.
## Emits the same actions the old texture buttons did; home_screen.gd wires them up.

signal play_pressed
signal settings_pressed
signal tab_pressed(tab_name: String)

const Levels = preload("res://scripts/level_manager.gd")
const FlatIcon = preload("res://scripts/ui/flat_icon.gd")
const EMBLEM := "res://assets/branding/survival_war_emblem.svg"

const CHARCOAL := Color(0.075, 0.082, 0.078, 0.9)
const CHARCOAL_HI := Color(0.12, 0.13, 0.125, 0.95)
const RULE := Color(0.937, 0.902, 0.831, 0.14)
const CREAM := Color("efe6d4")
const MUTED := Color("a39d90")
const BRONZE := Color("c39a5b")
const RED := Color("d2462a")
const RED_DARK := Color("8e2a17")
const INK := Color("1b1714")

var play_button: Button
var _tabs: Dictionary = {}
var _bp_value: Label = null
var _mission_badge: Label = null

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Levels.init()
	_build_profile()
	_build_title()
	_build_resources()
	_build_mission_card()
	_build_bottom_nav()

# ---------------------------------------------------------------- small builders

func _box(bg: Color, border: Color = RULE, bw: int = 1, radius: int = 3) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	return s

func _label(text: String, size: int, color: Color, spacing: int = 0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if spacing != 0:
		var f := FontVariation.new()
		f.base_font = get_theme_default_font()
		f.spacing_glyph = spacing
		l.add_theme_font_override("font", f)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _icon(name: String, px: float, color: Color) -> Control:
	var i: Control = FlatIcon.new()
	i.icon = name
	i.color = color
	i.custom_minimum_size = Vector2(px, px)
	return i

# Add a block at its natural (minimum) size, pinned to a screen edge / corner with a margin.
# Anchors keep it there at any resolution (the game runs fullscreen, stretch = expand).
func _place(c: Control, preset: int, margin: Vector2) -> void:
	add_child(c)
	var sz := c.get_combined_minimum_size()
	c.set_anchors_preset(preset)
	var l := 0.0
	var t := 0.0
	match preset:
		Control.PRESET_TOP_LEFT:
			l = margin.x
			t = margin.y
		Control.PRESET_TOP_RIGHT:
			l = -margin.x - sz.x
			t = margin.y
		Control.PRESET_CENTER_TOP:
			l = -sz.x * 0.5
			t = margin.y
		Control.PRESET_CENTER_RIGHT:
			l = -margin.x - sz.x
			t = -sz.y * 0.5 + margin.y
		Control.PRESET_CENTER_BOTTOM:
			l = -sz.x * 0.5
			t = -margin.y - sz.y
	c.offset_left = l
	c.offset_top = t
	c.offset_right = l + sz.x
	c.offset_bottom = t + sz.y

# Thin bronze corner ticks, like the frame of a field map
class Brackets extends Control:
	var col: Color = Color("c39a5b")
	var pad: Vector2 = Vector2.ZERO # the panel content margin: brackets sit out on the panel corners
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)
		resized.connect(queue_redraw)
	func _draw() -> void:
		var L := 14.0
		var w := 2.0
		var r := Rect2(-pad + Vector2(4, 4), size + pad * 2.0 - Vector2(8, 8))
		for c in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
			var sx := 1.0 if c.x <= 0.0 else -1.0
			var sy := 1.0 if c.y <= 0.0 else -1.0
			draw_line(c, c + Vector2(L * sx, 0), col, w)
			draw_line(c, c + Vector2(0, L * sy), col, w)

# ---------------------------------------------------------------- top left: profile tag

func _build_profile() -> void:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _box(CHARCOAL))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	card.add_child(h)
	var em := TextureRect.new()
	em.texture = load(EMBLEM)
	em.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	em.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	em.custom_minimum_size = Vector2(46, 46)
	h.add_child(em)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	h.add_child(v)
	v.add_child(_label("COMMANDER", 17, CREAM, 1))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	row.add_child(_label("LV 15", 12, BRONZE, 1))
	var xp := ProgressBar.new()
	xp.custom_minimum_size = Vector2(110, 6)
	xp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	xp.show_percentage = false
	xp.value = 62
	xp.add_theme_stylebox_override("background", _bar(Color(1, 1, 1, 0.1)))
	xp.add_theme_stylebox_override("fill", _bar(BRONZE))
	row.add_child(xp)
	row.add_child(_label("VIP 3", 12, MUTED, 1))
	var br := Brackets.new()
	br.pad = Vector2(card.get_theme_stylebox("panel").content_margin_left, card.get_theme_stylebox("panel").content_margin_top)
	card.add_child(br)
	_place(card, Control.PRESET_TOP_LEFT, Vector2(20, 18))

func _bar(c: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	return s

# ---------------------------------------------------------------- top centre: wordmark

func _build_title() -> void:
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 2)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 10)
	v.add_child(h)
	h.add_child(_label("SURVIVAL", 30, CREAM, 2))
	h.add_child(_label("WAR", 30, RED, 2))
	var sub := _label("ABANDONED CITY SURVIVAL", 11, MUTED, 3)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	_place(v, Control.PRESET_CENTER_TOP, Vector2(0, 18))

# ---------------------------------------------------------------- top right: resources + settings

func _build_resources() -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	for r in [["bp", "0 BP", BRONZE], ["gem", "1,250", Color("7fb3c8")], ["bolt", "120", Color("e2c35a")]]:
		var chip := PanelContainer.new()
		var st := _box(CHARCOAL)
		st.content_margin_left = 10
		st.content_margin_right = 14
		st.content_margin_top = 8
		st.content_margin_bottom = 8
		chip.add_theme_stylebox_override("panel", st)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		chip.add_child(row)
		row.add_child(_icon(r[0], 20, r[2]))
		var l := _label(r[1], 16, CREAM, 1)
		if r[0] == "bp":
			_bp_value = l
		l.custom_minimum_size.x = 52
		row.add_child(l)
		h.add_child(chip)
	var gear := Button.new()
	gear.custom_minimum_size = Vector2(42, 42)
	gear.focus_mode = Control.FOCUS_NONE
	_style_button(gear, CHARCOAL, CHARCOAL_HI, Color(0.05, 0.05, 0.05, 0.95))
	var gi := _icon("gear", 24, CREAM)
	gi.set_anchors_preset(Control.PRESET_CENTER)
	gi.position -= Vector2(12, 12)
	gear.add_child(gi)
	gear.pressed.connect(func(): settings_pressed.emit())
	gear.mouse_entered.connect(func(): SoundManager.play_tab(self))
	h.add_child(gear)
	_place(h, Control.PRESET_TOP_RIGHT, Vector2(20, 18))

func _style_button(b: Button, normal: Color, hover: Color, pressed: Color, border: Color = RULE, bottom: int = 1) -> void:
	for pair in [["normal", normal], ["hover", hover], ["pressed", pressed], ["disabled", normal]]:
		var s := _box(pair[1], border)
		s.border_width_bottom = bottom if pair[0] != "pressed" else 1
		s.content_margin_left = 0
		s.content_margin_right = 0
		s.content_margin_top = 0
		s.content_margin_bottom = 0
		b.add_theme_stylebox_override(pair[0], s)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

# ---------------------------------------------------------------- right: next mission card

func _build_mission_card() -> void:
	var lvl: int = clampi(Levels.highest_unlocked, 1, Levels.MAX_LEVEL)
	var cfg: Dictionary = Levels.config(lvl)
	var card := PanelContainer.new()
	var st := _box(CHARCOAL)
	st.content_margin_left = 22
	st.content_margin_right = 22
	st.content_margin_top = 18
	st.content_margin_bottom = 18
	card.add_theme_stylebox_override("panel", st)
	card.custom_minimum_size = Vector2(360, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	card.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	head.add_child(_label("MISI BERIKUTNYA", 12, BRONZE, 2))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	head.add_child(_label("LEVEL %02d" % lvl, 12, MUTED, 2))
	var rule := ColorRect.new()
	rule.color = RULE
	rule.custom_minimum_size = Vector2(0, 1)
	v.add_child(rule)
	var title := _label(String(cfg.get("name", "RUINED METROPOLIS")), 24, CREAM, 1)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.custom_minimum_size.x = 316
	v.add_child(title)
	var tag := _label(String(cfg.get("tagline", "")), 13, MUTED)
	tag.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tag.custom_minimum_size.x = 316
	v.add_child(tag)
	# threat level: one red pip per level number, plus a skull
	var threat := HBoxContainer.new()
	threat.add_theme_constant_override("separation", 6)
	v.add_child(threat)
	threat.add_child(_icon("skull", 18, RED))
	threat.add_child(_label("ANCAMAN", 12, MUTED, 2))
	for k in Levels.MAX_LEVEL:
		var pip := ColorRect.new()
		pip.custom_minimum_size = Vector2(22, 7)
		pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pip.color = RED if k < lvl else Color(1, 1, 1, 0.12)
		threat.add_child(pip)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 6)
	v.add_child(gap)
	# PLAY: a flat red slab with a darker lip, no gloss
	play_button = Button.new()
	play_button.custom_minimum_size = Vector2(0, 74)
	play_button.focus_mode = Control.FOCUS_NONE
	_style_button(play_button, RED, Color("e0573a"), Color("b23b22"), RED_DARK, 5)
	var ph := HBoxContainer.new()
	ph.alignment = BoxContainer.ALIGNMENT_CENTER
	ph.add_theme_constant_override("separation", 14)
	ph.set_anchors_preset(Control.PRESET_FULL_RECT)
	ph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	play_button.add_child(ph)
	ph.add_child(_icon("play", 28, CREAM))
	ph.add_child(_label("PLAY", 34, CREAM, 3))
	play_button.pressed.connect(func(): play_pressed.emit())
	play_button.mouse_entered.connect(func(): SoundManager.play_tab(self))
	v.add_child(play_button)
	var info := _label("STAMINA 5   /   HADIAH 500 CR + EXP", 11, MUTED, 1)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(info)
	var br := Brackets.new()
	br.pad = Vector2(card.get_theme_stylebox("panel").content_margin_left, card.get_theme_stylebox("panel").content_margin_top)
	card.add_child(br)
	_place(card, Control.PRESET_CENTER_RIGHT, Vector2(36, 0))

# ---------------------------------------------------------------- bottom: navigation

func _build_bottom_nav() -> void:
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 6)
	for t in [["Base", "HOME", "home"], ["Heroes", "HERO", "hero"], ["Missions", "MISSION", "flag"], ["Shop", "SHOP", "cart"]]:
		var active: bool = t[0] == "Base"
		var b := Button.new()
		b.custom_minimum_size = Vector2(124, 74)
		b.focus_mode = Control.FOCUS_NONE
		_style_button(b, CHARCOAL, CHARCOAL_HI, Color(0.05, 0.05, 0.05, 0.95), BRONZE if active else RULE, 3 if active else 1)
		var v := VBoxContainer.new()
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_theme_constant_override("separation", 6)
		v.set_anchors_preset(Control.PRESET_FULL_RECT)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(v)
		var ic := _icon(t[2], 28, BRONZE if active else CREAM)
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(ic)
		var l := _label(t[1], 12, CREAM if active else MUTED, 2)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
		var tab_name: String = t[0]
		b.pressed.connect(func(): tab_pressed.emit(tab_name))
		b.mouse_entered.connect(func(): SoundManager.play_tab(self))
		bar.add_child(b)
		_tabs[tab_name] = b
	_place(bar, Control.PRESET_CENTER_BOTTOM, Vector2(0, 18))

# ---------------------------------------------------------------- live data from scripts/profile.gd
func set_bp(n: int) -> void:
	if _bp_value:
		_bp_value.text = "%d BP" % n

# Red count on the MISSION tab while rewards wait to be claimed
func set_mission_badge(n: int) -> void:
	var tab: Button = _tabs.get("Missions")
	if tab == null:
		return
	if _mission_badge == null:
		_mission_badge = Label.new()
		_mission_badge.add_theme_font_size_override("font_size", 12)
		_mission_badge.add_theme_color_override("font_color", CREAM)
		_mission_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_mission_badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var st := StyleBoxFlat.new()
		st.bg_color = RED
		st.set_corner_radius_all(10)
		_mission_badge.add_theme_stylebox_override("normal", st)
		_mission_badge.custom_minimum_size = Vector2(22, 20)
		_mission_badge.position = Vector2(94, 6)
		_mission_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tab.add_child(_mission_badge)
	_mission_badge.text = str(n)
	_mission_badge.visible = n > 0
