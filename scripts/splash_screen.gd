extends Control

## Boot splash: PUY studio logo -> SURVIVAL WAR game logo -> home screen.
## Click / tap / any key skips ahead one stage.

const NEXT_SCENE := "res://scenes/home_screen.tscn"
const FONT := preload("res://assets/fonts/Square-Black.ttf")
const PUY_WORDMARK := preload("res://assets/branding/puy_wordmark.svg")
const PUY_EYES := preload("res://assets/branding/puy_eyes.svg")
const EMBLEM := preload("res://assets/branding/survival_war_emblem.svg")

# Brand palette
const INK := Color("#121016")
const CREAM := Color("#F4EDE1")
const CORAL := Color("#FF6B4A")
const MUTED := Color("#8D8797")
const WAR_BLACK := Color("#0B0C0B")
const BONE := Color("#EFE6D4")
const BLOOD := Color("#D9452B")
const BRONZE := Color("#C49A5A")

var _stage: int = 0 # 0 = studio, 1 = game logo, 2 = leaving
var _studio: Control
var _game: Control
var _black: ColorRect
var _timeline: Tween
var _shake_time: float = 0.0
var _hint: Label

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_studio = _build_studio()
	_game = _build_game()
	_game.visible = false
	# Black curtain on top for fades
	_black = ColorRect.new()
	_black.color = Color.BLACK
	_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_black)
	_play_studio()

func _process(delta: float) -> void:
	# Screen shake on the game logo slam
	if _shake_time > 0.0:
		_shake_time -= delta
		var mag: float = 14.0 * clampf(_shake_time / 0.35, 0.0, 1.0)
		_game.position = Vector2(randf_range(-mag, mag), randf_range(-mag, mag))
	elif _game and _game.position != Vector2.ZERO:
		_game.position = Vector2.ZERO

func _gui_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed):
		_skip()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		_skip()

func _skip() -> void:
	if _stage == 0:
		_play_game_logo()
	elif _stage == 1:
		_leave()

# ---------------------------------------------------------------- helpers

func _view() -> Vector2:
	return get_viewport_rect().size

func _spaced_font(spacing: int) -> FontVariation:
	var f := FontVariation.new()
	f.base_font = FONT
	f.spacing_glyph = spacing
	return f

func _label(text: String, size: int, color: Color, spacing: int = 0) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", _spaced_font(spacing))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _layer() -> Control:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	return c

func _center_rect(node: Control, size: Vector2, center: Vector2) -> void:
	node.size = size
	node.position = center - size * 0.5
	node.pivot_offset = size * 0.5

# ---------------------------------------------------------------- stage 1: PUY studio

var _wordmark: TextureRect
var _eyes: TextureRect
var _studio_tag: Label
var _studio_rule: ColorRect

func _build_studio() -> Control:
	var root := _layer()
	var v := _view()
	var bg := ColorRect.new()
	bg.color = INK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var mark_size := Vector2(520, 260)
	var mark_center := Vector2(v.x * 0.5, v.y * 0.46)
	_wordmark = TextureRect.new()
	_wordmark.texture = PUY_WORDMARK
	_wordmark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_center_rect(_wordmark, mark_size, mark_center)
	root.add_child(_wordmark)
	_eyes = TextureRect.new()
	_eyes.texture = PUY_EYES
	_eyes.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_center_rect(_eyes, mark_size, mark_center)
	# Pivot on the eyes themselves (SVG eye centre is at 295,122 on a 600x300 canvas) so they blink in place
	_eyes.pivot_offset = Vector2(295.0 / 600.0 * mark_size.x, 122.0 / 300.0 * mark_size.y)
	root.add_child(_eyes)
	_studio_rule = ColorRect.new()
	_studio_rule.color = CORAL
	_studio_rule.size = Vector2(56, 3)
	_studio_rule.position = Vector2(v.x * 0.5 - 28, mark_center.y + mark_size.y * 0.5 + 22)
	_studio_rule.pivot_offset = Vector2(28, 1.5)
	root.add_child(_studio_rule)
	_studio_tag = _label("GAME  STUDIO", 18, MUTED, 9)
	_studio_tag.size = Vector2(600, 30)
	_studio_tag.position = Vector2(v.x * 0.5 - 300, _studio_rule.position.y + 16)
	root.add_child(_studio_tag)
	return root

func _play_studio() -> void:
	_stage = 0
	_studio.visible = true
	_wordmark.modulate.a = 0.0
	_wordmark.position.y += 18
	_eyes.scale = Vector2.ZERO
	_studio_tag.modulate.a = 0.0
	_studio_rule.scale = Vector2(0, 1)
	_timeline = create_tween()
	_timeline.tween_property(_black, "color:a", 0.0, 0.35)
	_timeline.parallel().tween_property(_wordmark, "modulate:a", 1.0, 0.6).set_delay(0.15)
	_timeline.parallel().tween_property(_wordmark, "position:y", _wordmark.position.y - 18, 0.7).set_delay(0.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_timeline.tween_callback(func(): SoundManager.play_studio_chime(self))
	_timeline.tween_property(_eyes, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_timeline.parallel().tween_property(_studio_rule, "scale:x", 1.0, 0.45).set_delay(0.1).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_timeline.parallel().tween_property(_studio_tag, "modulate:a", 1.0, 0.5).set_delay(0.2)
	# A friendly blink
	_timeline.tween_interval(0.55)
	_timeline.tween_callback(func(): SoundManager.play_studio_blink(self))
	_timeline.tween_property(_eyes, "scale:y", 0.08, 0.07)
	_timeline.tween_property(_eyes, "scale:y", 1.0, 0.09)
	_timeline.tween_interval(0.9)
	_timeline.tween_property(_black, "color:a", 1.0, 0.45)
	_timeline.tween_callback(_play_game_logo)

# ---------------------------------------------------------------- stage 2: SURVIVAL WAR

var _glow: TextureRect
var _emblem: TextureRect
var _flash: ColorRect
var _dust: CPUParticles2D
var _title_clip: Control
var _title: Label
var _war_row: Control
var _war_lines: Array[ColorRect] = []
var _subtitle: Label

func _build_game() -> Control:
	var root := _layer()
	var v := _view()
	var bg := ColorRect.new()
	bg.color = WAR_BLACK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	# Red ember glow behind the emblem
	var grad := Gradient.new()
	grad.set_color(0, Color(0.42, 0.09, 0.06, 0.85))
	grad.set_color(1, Color(0.42, 0.09, 0.06, 0.0))
	var gtex := GradientTexture2D.new()
	gtex.gradient = grad
	gtex.fill = GradientTexture2D.FILL_RADIAL
	gtex.fill_from = Vector2(0.5, 0.5)
	gtex.fill_to = Vector2(1.0, 0.5)
	gtex.width = 512
	gtex.height = 512
	_glow = TextureRect.new()
	_glow.texture = gtex
	_glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_center_rect(_glow, Vector2(900, 900), Vector2(v.x * 0.5, v.y * 0.36))
	root.add_child(_glow)
	# Drifting embers
	var embers := CPUParticles2D.new()
	embers.position = Vector2(v.x * 0.5, v.y + 20)
	embers.amount = 40
	embers.lifetime = 6.0
	embers.preprocess = 6.0
	embers.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	embers.emission_rect_extents = Vector2(v.x * 0.55, 10)
	embers.direction = Vector2(0, -1)
	embers.spread = 18.0
	embers.gravity = Vector2(0, 0)
	embers.initial_velocity_min = 25.0
	embers.initial_velocity_max = 70.0
	embers.scale_amount_min = 3.0
	embers.scale_amount_max = 6.0
	var ember_ramp := Gradient.new()
	ember_ramp.set_color(0, Color(1.0, 0.55, 0.25, 0.0))
	ember_ramp.add_point(0.2, Color(1.0, 0.5, 0.2, 0.8))
	ember_ramp.set_color(1, Color(0.8, 0.2, 0.1, 0.0))
	embers.color_ramp = ember_ramp
	root.add_child(embers)
	# Emblem
	_emblem = TextureRect.new()
	_emblem.texture = EMBLEM
	_emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_center_rect(_emblem, Vector2(330, 330), Vector2(v.x * 0.5, v.y * 0.33))
	root.add_child(_emblem)
	# Dust burst when the emblem lands
	_dust = CPUParticles2D.new()
	_dust.position = Vector2(v.x * 0.5, v.y * 0.33 + 140)
	_dust.emitting = false
	_dust.one_shot = true
	_dust.amount = 46
	_dust.lifetime = 1.1
	_dust.explosiveness = 0.95
	_dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_dust.emission_rect_extents = Vector2(120, 8)
	_dust.direction = Vector2(0, -1)
	_dust.spread = 80.0
	_dust.gravity = Vector2(0, 260)
	_dust.initial_velocity_min = 120.0
	_dust.initial_velocity_max = 300.0
	_dust.scale_amount_min = 2.0
	_dust.scale_amount_max = 6.0
	var dust_ramp := Gradient.new()
	dust_ramp.set_color(0, Color(0.85, 0.8, 0.7, 0.9))
	dust_ramp.set_color(1, Color(0.5, 0.45, 0.4, 0.0))
	_dust.color_ramp = dust_ramp
	root.add_child(_dust)
	# Title: "SURVIVAL" wiped in from the left inside a clipping box
	var title_y: float = v.y * 0.33 + 210
	_title_clip = Control.new()
	_title_clip.clip_contents = true
	_title_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_clip.size = Vector2(760, 110)
	_title_clip.position = Vector2(v.x * 0.5 - 380, title_y - 55)
	root.add_child(_title_clip)
	_title = _label("SURVIVAL", 92, BONE, 6)
	_title.add_theme_color_override("font_outline_color", WAR_BLACK)
	_title.add_theme_constant_override("outline_size", 12)
	_title.add_theme_color_override("font_shadow_color", Color(0.45, 0.08, 0.05, 0.9))
	_title.add_theme_constant_override("shadow_offset_x", 0)
	_title.add_theme_constant_override("shadow_offset_y", 6)
	_title.size = Vector2(760, 110)
	_title_clip.add_child(_title)
	# "— WAR —" stamp row
	_war_row = Control.new()
	_war_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_center_rect(_war_row, Vector2(420, 70), Vector2(v.x * 0.5, title_y + 78))
	root.add_child(_war_row)
	var war := _label("WAR", 60, BLOOD, 14)
	war.add_theme_color_override("font_outline_color", WAR_BLACK)
	war.add_theme_constant_override("outline_size", 10)
	war.size = Vector2(420, 70)
	_war_row.add_child(war)
	for side in [-1.0, 1.0]:
		var line := ColorRect.new()
		line.color = BRONZE
		line.size = Vector2(92, 5)
		line.position = Vector2(210 + side * 168 - 46, 33)
		line.pivot_offset = Vector2(46 if side < 0 else 46, 2.5)
		_war_row.add_child(line)
		_war_lines.append(line)
	_subtitle = _label("ZOMBIE  SURVIVAL  ARENA", 15, Color("#8A8F88"), 7)
	_subtitle.size = Vector2(700, 24)
	_subtitle.position = Vector2(v.x * 0.5 - 350, title_y + 128)
	root.add_child(_subtitle)
	# Hint + flash
	_hint = _label("KLIK UNTUK LANJUT", 13, Color(0.75, 0.72, 0.66), 4)
	_hint.size = Vector2(300, 20)
	_hint.position = Vector2(v.x - 330, v.y - 44)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(_hint)
	_flash = ColorRect.new()
	_flash.color = Color(1.0, 0.92, 0.82, 0.0)
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_flash)
	return root

func _play_game_logo() -> void:
	if _stage >= 1:
		return
	_stage = 1
	if _timeline and _timeline.is_valid():
		_timeline.kill()
	_studio.visible = false
	_game.visible = true
	_black.color.a = 1.0
	_emblem.modulate.a = 0.0
	_emblem.scale = Vector2(2.4, 2.4)
	_glow.modulate.a = 0.0
	_title.position.x = -760.0
	_war_row.scale = Vector2(1.7, 1.7)
	_war_row.modulate.a = 0.0
	for line in _war_lines:
		line.scale = Vector2(0, 1)
	_subtitle.modulate.a = 0.0
	_hint.modulate.a = 0.0

	_timeline = create_tween()
	_timeline.tween_property(_black, "color:a", 0.0, 0.3)
	# Emblem drops in and slams
	_timeline.tween_property(_emblem, "modulate:a", 1.0, 0.12)
	_timeline.parallel().tween_property(_emblem, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_timeline.tween_callback(_on_emblem_slam)
	_timeline.tween_property(_flash, "color:a", 0.0, 0.25)
	_timeline.parallel().tween_property(_glow, "modulate:a", 1.0, 0.8)
	# Title wipes in, then WAR stamps down
	_timeline.parallel().tween_property(_title, "position:x", 0.0, 0.42).set_delay(0.15).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_timeline.tween_property(_war_row, "modulate:a", 1.0, 0.08)
	_timeline.parallel().tween_property(_war_row, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_timeline.tween_callback(func():
		SoundManager.play_logo_stamp(self)
		_shake_time = 0.14
	)
	for line in _war_lines:
		_timeline.parallel().tween_property(line, "scale:x", 1.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_timeline.tween_property(_subtitle, "modulate:a", 1.0, 0.5)
	_timeline.tween_property(_hint, "modulate:a", 0.8, 0.4)
	_timeline.tween_interval(2.2)
	_timeline.tween_callback(_leave)

func _on_emblem_slam() -> void:
	SoundManager.play_logo_slam(self)
	_flash.color.a = 0.32
	_shake_time = 0.35
	_dust.restart()
	_dust.emitting = true

func _leave() -> void:
	if _stage >= 2:
		return
	_stage = 2
	if _timeline and _timeline.is_valid():
		_timeline.kill()
	var out := create_tween()
	out.tween_property(_black, "color:a", 1.0, 0.45)
	out.tween_callback(func(): get_tree().change_scene_to_file(NEXT_SCENE))
