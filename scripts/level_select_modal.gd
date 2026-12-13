extends Control

signal level_selected(level_id: int)
signal closed()

const Levels = preload("res://scripts/level_manager.gd")
const FlatSkin = preload("res://scripts/ui/flat_skin.gd")

@onready var dimmer: ColorRect = $Dimmer
@onready var panel: PanelContainer = $Panel
@onready var close_btn: TextureButton = $Panel/Margin/VBox/Header/CloseBtn
@onready var cards_container: HBoxContainer = $Panel/Margin/VBox/CardsHBox
@onready var level1_btn: Button = $Panel/Margin/VBox/CardsHBox/CardLevel1/Margin/VBox/Level1Btn
@onready var level2_btn: Button = $Panel/Margin/VBox/CardsHBox/CardLevel2/Margin/VBox/Level2Btn
@onready var level3_btn: Button = $Panel/Margin/VBox/CardsHBox/CardLevel3/Margin/VBox/Level3Btn
@onready var level4_btn: Button = $Panel/Margin/VBox/CardsHBox/CardLevel4/Margin/VBox/Level4Btn
@onready var card1: PanelContainer = $Panel/Margin/VBox/CardsHBox/CardLevel1
@onready var card2: PanelContainer = $Panel/Margin/VBox/CardsHBox/CardLevel2
@onready var card3: PanelContainer = $Panel/Margin/VBox/CardsHBox/CardLevel3
@onready var card4: PanelContainer = $Panel/Margin/VBox/CardsHBox/CardLevel4

var _is_animating: bool = false

func _ready() -> void:
	visible = false
	modulate.a = 0.0
	
	if close_btn:
		close_btn.pressed.connect(close)
		
	if dimmer:
		dimmer.gui_input.connect(_on_dimmer_gui_input)
		
	# Connect card buttons
	if level1_btn:
		level1_btn.pressed.connect(func(): _on_level_card_pressed(1))
	# Level 2 opens once Level 1 has been won (progress saved by level_manager.gd)
	var level2_open: bool = Levels.is_unlocked(2)
	if Levels.is_unlocked(3):
		_unlock_card3()
	if Levels.is_unlocked(4):
		_unlock_card4()
	if level2_open:
		_unlock_card2()
	if level2_btn:
		level2_btn.pressed.connect(func():
			if Levels.is_unlocked(2):
				_on_level_card_pressed(2)
			else:
				_on_locked_card_pressed(2, card2)
		)
	if level3_btn:
		level3_btn.pressed.connect(func():
			if Levels.is_unlocked(3):
				_on_level_card_pressed(3)
			else:
				_on_locked_card_pressed(3, card3)
		)
	if level4_btn:
		level4_btn.pressed.connect(func():
			if Levels.is_unlocked(4):
				_on_level_card_pressed(4)
			else:
				_on_locked_card_pressed(4, card4)
		)
		
	# Connect full cards clicking
	if card1:
		card1.gui_input.connect(func(ev): _on_card_gui_input(ev, 1, card1))
	if card2:
		card2.gui_input.connect(func(ev):
			if Levels.is_unlocked(2):
				_on_card_gui_input(ev, 2, card2)
			else:
				_on_locked_card_gui_input(ev, 2, card2)
		)
	if card3:
		card3.gui_input.connect(func(ev):
			if Levels.is_unlocked(3):
				_on_card_gui_input(ev, 3, card3)
			else:
				_on_locked_card_gui_input(ev, 3, card3)
		)
	if card4:
		card4.gui_input.connect(func(ev):
			if Levels.is_unlocked(4):
				_on_card_gui_input(ev, 4, card4)
			else:
				_on_locked_card_gui_input(ev, 4, card4)
		)
		
	# Hover animation for Level 1 card
	if card1:
		card1.mouse_entered.connect(_on_card1_mouse_entered)
		card1.mouse_exited.connect(_on_card1_mouse_exited)
	_apply_flat_skin()

func open() -> void:
	if _is_animating:
		return
	_is_animating = true
	visible = true
	modulate.a = 0.0
	
	if panel:
		panel.scale = Vector2(0.85, 0.85)
		panel.pivot_offset = panel.size * 0.5
		
	var tw = create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "modulate:a", 1.0, 0.22)
	if panel:
		tw.tween_property(panel, "scale", Vector2(1.0, 1.0), 0.26)
	await tw.finished
	_is_animating = false

func close() -> void:
	if _is_animating:
		return
	_is_animating = true
	SoundManager.play_click(self)
	
	var tw = create_tween().set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(self, "modulate:a", 0.0, 0.18)
	if panel:
		tw.tween_property(panel, "scale", Vector2(0.88, 0.88), 0.18)
	await tw.finished
	visible = false
	_is_animating = false
	closed.emit()

func _on_dimmer_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		close()

func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		close()

func _on_level_card_pressed(level_id: int) -> void:
	if _is_animating:
		return
	if Levels.is_unlocked(level_id):
		SoundManager.play_play_press(self)
		var btn: Button = [level1_btn, level2_btn, level3_btn, level4_btn][clampi(level_id - 1, 0, 3)]
		if btn:
			btn.pivot_offset = btn.size * 0.5
			var tw = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(btn, "scale", Vector2(0.92, 0.92), 0.08)
			tw.tween_property(btn, "scale", Vector2(1.05, 1.05), 0.12)
			await tw.finished
		level_selected.emit(level_id)

func _on_locked_card_pressed(level_id: int, card_node: Control) -> void:
	SoundManager.play_pop(self)
	_shake_card(card_node)
	
	var req_level = level_id - 1
	var msg = "AKSES DITOLAK: Selesaikan Level %d terlebih dahulu untuk membuka Level %d." % [req_level, level_id]
	_show_home_toast(msg)

func _on_card_gui_input(event: InputEvent, level_id: int, _card_node: Control) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_on_level_card_pressed(level_id)

func _on_locked_card_gui_input(event: InputEvent, level_id: int, card_node: Control) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_on_locked_card_pressed(level_id, card_node)

func _shake_card(card_node: Control) -> void:
	if not card_node:
		return
	card_node.pivot_offset = card_node.size * 0.5
	var tw = create_tween().set_trans(Tween.TRANS_SINE)
	tw.tween_property(card_node, "rotation", deg_to_rad(-3.5), 0.04)
	tw.tween_property(card_node, "rotation", deg_to_rad(3.5), 0.05)
	tw.tween_property(card_node, "rotation", deg_to_rad(-2.0), 0.04)
	tw.tween_property(card_node, "rotation", deg_to_rad(2.0), 0.04)
	tw.tween_property(card_node, "rotation", 0.0, 0.04)

func _on_card1_mouse_entered() -> void:
	if card1:
		card1.pivot_offset = card1.size * 0.5
		var tw = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(card1, "scale", Vector2(1.025, 1.025), 0.14)
		SoundManager.play_tab(self)

func _on_card1_mouse_exited() -> void:
	if card1:
		var tw = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(card1, "scale", Vector2(1.0, 1.0), 0.14)

func _show_home_toast(msg: String) -> void:
	var n: Node = self
	while n:
		if n.has_method("show_toast"):
			n.show_toast(msg)
			return
		n = n.get_parent()
	if get_tree().current_scene and get_tree().current_scene.has_method("show_toast"):
		get_tree().current_scene.show_toast(msg)

# Restyles the Level 2 card from "locked" to "deployable", borrowing Level 1's look
# with an orange construction accent.
func _unlock_card2() -> void:
	_unlock_card(card2, level2_btn, {
		"BadgeRow/BadgePanel/BadgeMargin/BadgeLabel": ["DEPLOYABLE", Color(0.9, 0.96, 1.0)],
		"BadgeRow/DiffLabel": ["CLASS: ASSAULT", Color(1.0, 0.62, 0.25)],
		"Title": ["LEVEL 02", Color(1.0, 0.78, 0.45)],
		"Subtitle": ["PROYEK KONSTRUKSI", Color(0.95, 0.88, 0.78)],
		"InfoBox/Obj": ["OBJECTIVE: SKOR 4500 // AWAS MATERIAL JATUH", Color(1.0, 0.62, 0.25)],
		"InfoBox/Cost": ["COST: 8 STAMINA   |   REWARD: 1,000 CR", Color(0.75, 0.8, 0.88)],
	}, Color(1.0, 0.8, 0.55, 0.9))

# Level 3: forest -> swamp -> river, three bosses
func _unlock_card3() -> void:
	_unlock_card(card3, level3_btn, {
		"BadgeRow/BadgePanel/BadgeMargin/BadgeLabel": ["DEPLOYABLE", Color(0.9, 0.96, 1.0)],
		"BadgeRow/DiffLabel": ["CLASS: SPEC OPS", Color(0.6, 0.9, 0.45)],
		"Title": ["LEVEL 03", Color(0.75, 0.95, 0.55)],
		"Subtitle": ["THE CURSED WILDERNESS", Color(0.88, 0.95, 0.82)],
		"InfoBox/Obj": ["3 FASE: HUTAN // RAWA // SUNGAI - 3 BOSS", Color(0.6, 0.9, 0.45)],
		"InfoBox/Cost": ["COST: 10 STAMINA   |   REWARD: 2,000 CR", Color(0.75, 0.8, 0.88)],
	}, Color(0.7, 1.0, 0.55, 0.9))

# Restyles a locked card as "deployable", borrowing Level 1's look with the given texts/accent
func _unlock_card(card: PanelContainer, btn: Button, texts: Dictionary, stars_tint: Color) -> void:
	if not card or not card1:
		return
	card.add_theme_stylebox_override("panel", card1.get_theme_stylebox("panel"))
	var base := "Margin/VBox/"
	var badge_panel: PanelContainer = card.get_node_or_null(base + "BadgeRow/BadgePanel")
	var badge_src: PanelContainer = card1.get_node_or_null(base + "BadgeRow/BadgePanel")
	if badge_panel and badge_src:
		badge_panel.add_theme_stylebox_override("panel", badge_src.get_theme_stylebox("panel"))
	for path in texts:
		var lbl: Label = card.get_node_or_null(base + path)
		if lbl:
			lbl.text = texts[path][0]
			lbl.add_theme_color_override("font_color", texts[path][1])
	var stars: CanvasItem = card.get_node_or_null(base + "GraphicCenter/Stars")
	if stars:
		stars.modulate = stars_tint
	if btn and level1_btn:
		for state in ["normal", "hover", "pressed"]:
			btn.add_theme_stylebox_override(state, level1_btn.get_theme_stylebox(state))
		btn.text = "DEPLOY // START"
		btn.add_theme_color_override("font_color", Color(1.0, 0.95, 0.85))
		btn.add_theme_font_size_override("font_size", 14)

# Level 4: carnival entrance -> funhouse -> grand carnival, robots and three carnival bosses
func _unlock_card4() -> void:
	_unlock_card(card4, level4_btn, {
		"BadgeRow/BadgePanel/BadgeMargin/BadgeLabel": ["DEPLOYABLE", Color(0.9, 0.96, 1.0)],
		"BadgeRow/DiffLabel": ["CLASS: CHAOS", Color(1.0, 0.45, 0.8)],
		"Title": ["LEVEL 04", Color(1.0, 0.82, 0.3)],
		"Subtitle": ["CARNIVAL OF CHAOS", Color(1.0, 0.9, 0.8)],
		"InfoBox/Obj": ["3 FASE: BADUT // FUNHOUSE // GRAND - 3 BOSS", Color(1.0, 0.45, 0.8)],
		"InfoBox/Cost": ["COST: 12 STAMINA   |   REWARD: 3,000 CR", Color(0.75, 0.8, 0.88)],
	}, Color(1.0, 0.75, 0.35, 0.9))

# ---------------------------------------------------------------- flat look (scripts/ui/flat_skin.gd)
# Same visual language as the home HUD: charcoal dossier cards, a line icon for each level's theme
# instead of the jelly blobs, flat red DEPLOY buttons, locked levels shown dimmed with a padlock.
const LEVEL_ICONS := ["city", "crane", "tree", "wheel"]

func _apply_flat_skin() -> void:
	if dimmer:
		dimmer.color = FlatSkin.DIMMER
	FlatSkin.panel(panel, FlatSkin.CHARCOAL_SOLID)
	if panel:
		FlatSkin.brackets(panel, Vector2(panel.get_theme_stylebox("panel").content_margin_left, panel.get_theme_stylebox("panel").content_margin_top))
	var base := "Margin/VBox/"
	FlatSkin.label(panel.get_node_or_null(base + "Header/TitleVBox/Title"), FlatSkin.CREAM)
	FlatSkin.label(panel.get_node_or_null(base + "Header/TitleVBox/Subtitle"), FlatSkin.MUTED)
	FlatSkin.label(panel.get_node_or_null(base + "Footer/Hint"), FlatSkin.MUTED)
	var div: HSeparator = panel.get_node_or_null(base + "Divider")
	if div:
		var line := StyleBoxLine.new()
		line.color = FlatSkin.RULE
		line.thickness = 1
		div.add_theme_stylebox_override("separator", line)
	FlatSkin.flat_texture_button(close_btn, "close", 38)
	var cards := [card1, card2, card3, card4]
	var btns := [level1_btn, level2_btn, level3_btn, level4_btn]
	for i in cards.size():
		_skin_card(cards[i], btns[i], i + 1)

func _skin_card(card: PanelContainer, btn: Button, level_id: int) -> void:
	if card == null:
		return
	var open: bool = Levels.is_unlocked(level_id)
	FlatSkin.panel(card, FlatSkin.CHARCOAL_HI if open else FlatSkin.CHARCOAL_LO, FlatSkin.RULE)
	var v := "Margin/VBox/"
	var badge_panel: PanelContainer = card.get_node_or_null(v + "BadgeRow/BadgePanel")
	if badge_panel:
		badge_panel.add_theme_stylebox_override("panel", FlatSkin.box(Color(0, 0, 0, 0), FlatSkin.BRONZE if open else FlatSkin.RULE, 1, 2, Vector2(6, 2)))
	var badge: Label = card.get_node_or_null(v + "BadgeRow/BadgePanel/BadgeMargin/BadgeLabel")
	if badge:
		badge.text = "SIAP" if open else "TERKUNCI"
		FlatSkin.label(badge, FlatSkin.BRONZE if open else FlatSkin.MUTED)
	FlatSkin.label(card.get_node_or_null(v + "BadgeRow/DiffLabel"), FlatSkin.MUTED)
	FlatSkin.label(card.get_node_or_null(v + "Title"), FlatSkin.CREAM if open else FlatSkin.MUTED)
	FlatSkin.label(card.get_node_or_null(v + "Subtitle"), FlatSkin.BRONZE if open else FlatSkin.MUTED)
	FlatSkin.label(card.get_node_or_null(v + "InfoBox/Obj"), FlatSkin.CREAM if open else FlatSkin.MUTED)
	FlatSkin.label(card.get_node_or_null(v + "InfoBox/Cost"), FlatSkin.MUTED)
	if not open:
		var subtitle: Label = card.get_node_or_null(v + "Subtitle")
		if subtitle:
			subtitle.text = String(Levels.config(level_id).get("name", subtitle.text))
	# theme icon replaces the jelly star blob
	var gc: Control = card.get_node_or_null(v + "GraphicCenter")
	if gc:
		var stars: CanvasItem = gc.get_node_or_null("Stars")
		if stars:
			stars.visible = false
		var holder := VBoxContainer.new()
		holder.alignment = BoxContainer.ALIGNMENT_CENTER
		holder.add_theme_constant_override("separation", 6)
		holder.add_child(FlatSkin.icon(LEVEL_ICONS[clampi(level_id - 1, 0, 3)], 72, FlatSkin.CREAM if open else Color(FlatSkin.MUTED, 0.45)))
		if not open:
			var lk := FlatSkin.icon("lock", 22, FlatSkin.MUTED)
			lk.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			holder.add_child(lk)
		gc.add_child(holder)
	# flat deploy button (keeps its press handler)
	if btn:
		if open:
			FlatSkin.red_button(btn)
		else:
			FlatSkin.button(btn, FlatSkin.CHARCOAL_LO, FlatSkin.CHARCOAL, FlatSkin.CHARCOAL_LO, FlatSkin.RULE, 1, FlatSkin.MUTED)
		btn.text = ""
		var ic: TextureRect = btn.get_node_or_null("Center/HBox/Icon")
		if ic:
			ic.visible = false
		var hb: HBoxContainer = btn.get_node_or_null("Center/HBox")
		if hb == null:
			# cards 2-4 carry plain button text: give them the same icon + label row as card 1
			var center := CenterContainer.new()
			center.name = "Center"
			center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			center.mouse_filter = Control.MOUSE_FILTER_IGNORE
			btn.add_child(center)
			hb = HBoxContainer.new()
			hb.name = "HBox"
			hb.add_theme_constant_override("separation", 8)
			hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			center.add_child(hb)
			var new_lbl := Label.new()
			new_lbl.name = "Label"
			new_lbl.add_theme_font_size_override("font_size", 14)
			new_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hb.add_child(new_lbl)
		if hb:
			var mark := FlatSkin.icon("play" if open else "lock", 16, FlatSkin.CREAM if open else FlatSkin.MUTED)
			hb.add_child(mark)
			hb.move_child(mark, 0)
		var lbl: Label = btn.get_node_or_null("Center/HBox/Label")
		if lbl:
			lbl.text = "DEPLOY" if open else "TERKUNCI"
			FlatSkin.label(lbl, FlatSkin.CREAM if open else FlatSkin.MUTED)
