extends Control

## Base for the flat full-screen dialogs built in code (MISI, SHOP): dimmer, centred charcoal panel
## with corner brackets, a header (title, subtitle, BP balance, close) and a scrolling body.
## Subclasses fill `body` in _build_body() and call refresh() when data changes.

signal bp_changed
signal closed

const FlatSkin = preload("res://scripts/ui/flat_skin.gd")
const Profile = preload("res://scripts/profile.gd")

var panel: PanelContainer
var body: VBoxContainer
var bp_label: Label
var title_text: String = "TITLE"
var subtitle_text: String = ""
var panel_size: Vector2 = Vector2(980, 600)
var _anim: Tween

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = FlatSkin.DIMMER
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			close())
	add_child(dim)
	panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", FlatSkin.box(FlatSkin.CHARCOAL_SOLID, FlatSkin.RULE, 1, 3, Vector2(26, 20)))
	panel.custom_minimum_size = panel_size
	add_child(panel)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -panel_size.x * 0.5
	panel.offset_right = panel_size.x * 0.5
	panel.offset_top = -panel_size.y * 0.5
	panel.offset_bottom = panel_size.y * 0.5
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)
	FlatSkin.brackets(panel, Vector2(26, 20))
	# header
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	v.add_child(head)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 2)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(tv)
	tv.add_child(_label(title_text, 22, FlatSkin.CREAM))
	tv.add_child(_label(subtitle_text, 12, FlatSkin.MUTED))
	var chip := PanelContainer.new()
	chip.add_theme_stylebox_override("panel", FlatSkin.box(FlatSkin.CHARCOAL_HI, FlatSkin.BRONZE, 1, 3, Vector2(12, 6)))
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var ch := HBoxContainer.new()
	ch.add_theme_constant_override("separation", 8)
	chip.add_child(ch)
	ch.add_child(FlatSkin.icon("bp", 22, FlatSkin.BRONZE))
	bp_label = _label("0 BP", 18, FlatSkin.CREAM)
	ch.add_child(bp_label)
	head.add_child(chip)
	var x := Button.new()
	x.custom_minimum_size = Vector2(40, 40)
	x.focus_mode = Control.FOCUS_NONE
	x.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	FlatSkin.dark_button(x)
	var xi := FlatSkin.icon("close", 20, FlatSkin.CREAM)
	xi.position = Vector2(10, 10)
	x.add_child(xi)
	x.pressed.connect(close)
	head.add_child(x)
	var rule := ColorRect.new()
	rule.color = FlatSkin.RULE
	rule.custom_minimum_size = Vector2(0, 1)
	v.add_child(rule)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 8)
	scroll.add_child(body)

func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func open() -> void:
	Profile.init()
	refresh()
	visible = true
	panel.pivot_offset = panel.size * 0.5
	panel.scale = Vector2(0.92, 0.92)
	modulate.a = 0.0
	if _anim and _anim.is_valid():
		_anim.kill()
	_anim = create_tween().set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_anim.tween_property(self, "modulate:a", 1.0, 0.16)
	_anim.tween_property(panel, "scale", Vector2.ONE, 0.18)

func close() -> void:
	if not visible:
		return
	SoundManager.play_click(self)
	visible = false
	closed.emit()

func refresh() -> void:
	bp_label.text = "%d BP" % Profile.bp
	for c in body.get_children():
		body.remove_child(c)
		c.queue_free()
	_build_body()

func _build_body() -> void:
	pass

func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()
