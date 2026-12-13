extends Control

signal character_applied(preset_name: String, parts: Dictionary)

const FlatSkin = preload("res://scripts/ui/flat_skin.gd")
const Profile = preload("res://scripts/profile.gd")

signal shop_requested(char_id: String)

@onready var dimmer: ColorRect = $Dimmer
@onready var panel: PanelContainer = $Panel
@onready var close_btn: BaseButton = $Panel/Margin/VBox/Header/CloseBtn

# Tabs
@onready var tab_select_btn: Button = $Panel/Margin/VBox/TabBar/TabSelect
@onready var tab_edit_btn: Button = $Panel/Margin/VBox/TabBar/TabEdit
@onready var select_content: Control = $Panel/Margin/VBox/ContentHBox/RightPanel/SelectContent
@onready var edit_content: Control = $Panel/Margin/VBox/ContentHBox/RightPanel/EditContent

# 3D Preview elements
@onready var preview_viewport: SubViewport = $Panel/Margin/VBox/ContentHBox/LeftPanel/VBox/PreviewContainer/SubViewport
@onready var preview_rig_root: Node3D = $Panel/Margin/VBox/ContentHBox/LeftPanel/VBox/PreviewContainer/SubViewport/PreviewRig
@onready var preview_touch_area: Control = $Panel/Margin/VBox/ContentHBox/LeftPanel/VBox/PreviewContainer/TouchArea
@onready var char_name_label: Label = $Panel/Margin/VBox/ContentHBox/LeftPanel/VBox/InfoCard/VBox/CharName
@onready var char_title_label: Label = $Panel/Margin/VBox/ContentHBox/LeftPanel/VBox/InfoCard/VBox/CharTitle
@onready var char_desc_label: Label = $Panel/Margin/VBox/ContentHBox/LeftPanel/VBox/InfoCard/VBox/CharDesc
@onready var btn_apply: Button = $Panel/Margin/VBox/ContentHBox/LeftPanel/VBox/BtnApply

# Grid of character cards (Tab 1)
@onready var cards_grid: GridContainer = $Panel/Margin/VBox/ContentHBox/RightPanel/SelectContent/Scroll/CardsGrid

# Edit controls (Tab 2)
@onready var head_label: Label = $Panel/Margin/VBox/ContentHBox/RightPanel/EditContent/VBox/HeadRow.find_child("Value", true, false)
@onready var body_label: Label = $Panel/Margin/VBox/ContentHBox/RightPanel/EditContent/VBox/BodyRow.find_child("Value", true, false)
@onready var legs_label: Label = $Panel/Margin/VBox/ContentHBox/RightPanel/EditContent/VBox/LegsRow.find_child("Value", true, false)
@onready var feet_label: Label = $Panel/Margin/VBox/ContentHBox/RightPanel/EditContent/VBox/FeetRow.find_child("Value", true, false)
@onready var acc_label: Label = $Panel/Margin/VBox/ContentHBox/RightPanel/EditContent/VBox/AccRow.find_child("Value", true, false)
@onready var btn_randomize: Button = $Panel/Margin/VBox/ContentHBox/RightPanel/EditContent/VBox/Actions/BtnRandom
@onready var btn_reset: Button = $Panel/Margin/VBox/ContentHBox/RightPanel/EditContent/VBox/Actions/BtnReset

var _current_tab: int = 0
var _preview_parts: Dictionary = {}
var _preview_preset: String = "Punk"
var _is_dragging_preview: bool = false
var _anim_tween: Tween = null

const ACCESSORY_OPTIONS: Array[String] = ["none", "backpack"]

func _ready() -> void:
	visible = false
	if close_btn:
		close_btn.pressed.connect(close)
	if tab_select_btn:
		tab_select_btn.pressed.connect(_switch_tab.bind(0))
	if tab_edit_btn:
		tab_edit_btn.pressed.connect(_switch_tab.bind(1))
	if btn_apply:
		btn_apply.pressed.connect(_on_apply_pressed)
	if btn_randomize:
		btn_randomize.pressed.connect(_on_randomize_pressed)
	if btn_reset:
		btn_reset.pressed.connect(_on_reset_pressed)
		
	if preview_touch_area:
		preview_touch_area.gui_input.connect(_on_preview_gui_input)
		
	var preview_cam: Camera3D = find_child("Camera3D", true, false)
	if preview_cam:
		preview_cam.position = Vector3(0.0, 1.12, 3.48)
		preview_cam.look_at(Vector3(0.0, 0.94, 0.0))
		preview_cam.fov = 43.0
		
	_setup_edit_arrows()
	_setup_character_cards()
	_apply_flat_skin()

func _process(delta: float) -> void:
	if visible and preview_rig_root and not _is_dragging_preview:
		preview_rig_root.rotation.y += delta * 0.45

func open() -> void:
	CharacterManager.init()
	_preview_parts = CharacterManager.get_active_parts()
	_preview_preset = CharacterManager.get_active_preset()
	
	visible = true
	dimmer.modulate.a = 0.0
	panel.scale = Vector2(0.85, 0.85)
	panel.pivot_offset = panel.size * 0.5
	
	if _anim_tween and _anim_tween.is_valid():
		_anim_tween.kill()
	_anim_tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_anim_tween.tween_property(dimmer, "modulate:a", 1.0, 0.2)
	_anim_tween.parallel().tween_property(panel, "scale", Vector2(1.0, 1.0), 0.24)
	
	_switch_tab(0)
	_update_edit_labels()
	_refresh_cards_ui()
	_rebuild_preview_rig()
	_update_info_card()

func close() -> void:
	SoundManager.play_pop(self)
	if _anim_tween and _anim_tween.is_valid():
		_anim_tween.kill()
	_anim_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_anim_tween.tween_property(panel, "scale", Vector2(0.85, 0.85), 0.16)
	_anim_tween.parallel().tween_property(dimmer, "modulate:a", 0.0, 0.16)
	await _anim_tween.finished
	visible = false

func _switch_tab(tab_idx: int) -> void:
	SoundManager.play_tab(self)
	_current_tab = tab_idx
	if tab_select_btn:
		tab_select_btn.flat = (tab_idx != 0)
	if tab_edit_btn:
		tab_edit_btn.flat = (tab_idx != 1)
		
	if select_content:
		select_content.visible = (tab_idx == 0)
	if edit_content:
		edit_content.visible = (tab_idx == 1)
		
	if tab_idx == 1:
		_update_edit_labels()

func _setup_character_cards() -> void:
	if not cards_grid:
		return
	for c in cards_grid.get_children():
		c.queue_free()
		
	for char_id in CharacterManager.get_character_names():
		var info = CharacterManager.get_character_info(char_id)
		var card = _create_card(char_id, info)
		cards_grid.add_child(card)

func _create_card(char_id: String, info: Dictionary) -> Control:
	var btn = Button.new()
	btn.name = "Card_" + char_id
	btn.custom_minimum_size = Vector2(212, 146)
	btn.focus_mode = Control.FOCUS_NONE
	
	var style_normal = StyleBoxFlat.new()
	style_normal.bg_color = FlatSkin.CHARCOAL_HI
	style_normal.border_width_left = 1
	style_normal.border_width_top = 1
	style_normal.border_width_right = 1
	style_normal.border_width_bottom = 1
	style_normal.border_color = FlatSkin.RULE
	style_normal.set_corner_radius_all(3)
	btn.add_theme_stylebox_override("normal", style_normal)
	var style_hover: StyleBoxFlat = style_normal.duplicate()
	style_hover.bg_color = Color(0.16, 0.16, 0.15, 0.98)
	btn.add_theme_stylebox_override("hover", style_hover)
	btn.add_theme_stylebox_override("pressed", style_hover)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	
	var margin = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(margin)
	
	var hbox = HBoxContainer.new()
	hbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	hbox.add_theme_constant_override("separation", 8)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(hbox)
	
	var vbox = VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 4)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(vbox)
	
	# Status badge
	var badge = Label.new()
	badge.name = "Badge"
	badge.text = "TERSEDIA"
	badge.add_theme_font_size_override("font_size", 10)
	badge.add_theme_color_override("font_color", FlatSkin.MUTED)
	vbox.add_child(badge)
	
	# Name
	var name_lbl = Label.new()
	name_lbl.text = info.name
	var name_font_size: int = 16 if info.name.length() > 10 else 18
	name_lbl.add_theme_font_size_override("font_size", name_font_size)
	name_lbl.add_theme_color_override("font_color", FlatSkin.CREAM)
	name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(name_lbl)
	
	# Title
	var title_lbl = Label.new()
	title_lbl.text = info.title
	title_lbl.add_theme_font_size_override("font_size", 11)
	title_lbl.add_theme_color_override("font_color", FlatSkin.MUTED)
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(title_lbl)
	
	# Right: Preview Character Portrait (clean without border lines)
	var portrait_tex = TextureRect.new()
	portrait_tex.name = "Portrait"
	portrait_tex.custom_minimum_size = Vector2(92, 126)
	portrait_tex.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	portrait_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	
	var portrait_path = "res://assets/ui/portraits/portrait_%s.png" % char_id.to_lower()
	if ResourceLoader.exists(portrait_path):
		portrait_tex.texture = load(portrait_path)
	hbox.add_child(portrait_tex)
	
	btn.pressed.connect(_on_card_pressed.bind(char_id))
	return btn

func _refresh_cards_ui() -> void:
	if not cards_grid:
		return
	var active_id = CharacterManager.get_active_preset()
	for char_id in CharacterManager.get_character_names():
		var card: Button = cards_grid.get_node_or_null("Card_" + char_id)
		if card:
			var info = CharacterManager.get_character_info(char_id)
			var badge: Label = card.find_child("Badge", true, false)
			var is_selected = (_preview_preset == char_id)
			var is_saved = (active_id == char_id)
			
			var st: StyleBoxFlat = card.get_theme_stylebox("normal").duplicate()
			if is_selected:
				st.border_width_left = 2
				st.border_width_top = 2
				st.border_width_right = 2
				st.border_width_bottom = 2
				st.border_color = FlatSkin.BRONZE
				st.bg_color = Color(0.16, 0.16, 0.15, 0.98)
			else:
				st.border_width_left = 1
				st.border_width_top = 1
				st.border_width_right = 1
				st.border_width_bottom = 1
				st.border_color = FlatSkin.RULE
				st.bg_color = FlatSkin.CHARCOAL_HI
			card.add_theme_stylebox_override("normal", st)
			
			if badge:
				if is_saved:
					badge.text = "[ DIGUNAKAN ]"
					badge.add_theme_color_override("font_color", FlatSkin.BRONZE)
				elif is_selected:
					badge.text = "[ PRATINJAU ]"
					badge.add_theme_color_override("font_color", FlatSkin.CREAM)
				else:
					badge.text = "SIAP TEMPUR"
					badge.add_theme_color_override("font_color", FlatSkin.MUTED)

func _on_card_pressed(char_id: String) -> void:
	SoundManager.play_pop(self)
	_preview_preset = char_id
	var info = CharacterManager.get_character_info(char_id)
	_preview_parts = {
		"head": char_id,
		"body": char_id,
		"legs": char_id,
		"feet": char_id,
		"accessory": info.get("default_accessory", "none")
	}
	_refresh_cards_ui()
	_update_edit_labels()
	_rebuild_preview_rig()
	_update_info_card()

func _setup_edit_arrows() -> void:
	var slots = ["Head", "Body", "Legs", "Feet", "Acc"]
	for s in slots:
		var prev_btn: BaseButton = edit_content.find_child("BtnPrev" + s, true, false)
		var next_btn: BaseButton = edit_content.find_child("BtnNext" + s, true, false)
		var slot_key = s.to_lower()
		if slot_key == "acc":
			slot_key = "accessory"
		if prev_btn:
			prev_btn.pressed.connect(_cycle_part.bind(slot_key, -1))
		if next_btn:
			next_btn.pressed.connect(_cycle_part.bind(slot_key, 1))

func _cycle_part(slot_key: String, step: int) -> void:
	SoundManager.play_tab(self)
	if slot_key == "accessory":
		var cur = _preview_parts.get("accessory", "none")
		var idx = ACCESSORY_OPTIONS.find(cur)
		if idx == -1: idx = 0
		var next_idx = (idx + step + ACCESSORY_OPTIONS.size()) % ACCESSORY_OPTIONS.size()
		_preview_parts["accessory"] = ACCESSORY_OPTIONS[next_idx]
	else:
		var chars = _owned_chars() # only parts of characters the player owns
		var cur = _preview_parts.get(slot_key, "Punk")
		var idx = chars.find(cur)
		if idx == -1: idx = 0
		var next_idx = (idx + step + chars.size()) % chars.size()
		_preview_parts[slot_key] = chars[next_idx]
		
	_check_preset_match()
	_update_edit_labels()
	_refresh_cards_ui()
	_rebuild_preview_rig()
	_update_info_card()

func _check_preset_match() -> void:
	var first = _preview_parts.get("head", "")
	var all_match = true
	for s in ["head", "body", "legs", "feet"]:
		if _preview_parts.get(s, "") != first:
			all_match = false
			break
	if all_match:
		_preview_preset = first
	else:
		_preview_preset = "Custom"

func _update_edit_labels() -> void:
	if head_label: head_label.text = _preview_parts.get("head", "Punk")
	if body_label: body_label.text = _preview_parts.get("body", "Punk")
	if legs_label: legs_label.text = _preview_parts.get("legs", "Punk")
	if feet_label: feet_label.text = _preview_parts.get("feet", "Punk")
	if acc_label:
		var acc = _preview_parts.get("accessory", "none")
		acc_label.text = "Backpack" if acc == "backpack" else "Tidak Ada"

func _on_randomize_pressed() -> void:
	SoundManager.play_pop(self)
	var chars = _owned_chars()
	_preview_parts["head"] = chars[randi() % chars.size()]
	_preview_parts["body"] = chars[randi() % chars.size()]
	_preview_parts["legs"] = chars[randi() % chars.size()]
	_preview_parts["feet"] = chars[randi() % chars.size()]
	_preview_parts["accessory"] = ACCESSORY_OPTIONS[randi() % ACCESSORY_OPTIONS.size()]
	_check_preset_match()
	_update_edit_labels()
	_refresh_cards_ui()
	_rebuild_preview_rig()
	_update_info_card()

func _on_reset_pressed() -> void:
	SoundManager.play_pop(self)
	_preview_parts = CharacterManager.get_active_parts()
	_preview_preset = CharacterManager.get_active_preset()
	_update_edit_labels()
	_refresh_cards_ui()
	_rebuild_preview_rig()
	_update_info_card()

func _on_apply_pressed() -> void:
	if not Profile.can_use_parts(_preview_parts):
		# a character the player does not own yet: go and buy it
		SoundManager.play_pop(self)
		shop_requested.emit(_locked_part_owner())
		return
	SoundManager.play_hit(self)
	if _preview_preset != "Custom":
		CharacterManager.select_full_character(_preview_preset)
		CharacterManager.set_part("accessory", _preview_parts.get("accessory", "none"))
	else:
		for s in ["head", "body", "legs", "feet", "accessory"]:
			CharacterManager.set_part(s, _preview_parts[s])
		CharacterManager.save_data()
		
	character_applied.emit(CharacterManager.get_active_preset(), CharacterManager.get_active_parts())
	_refresh_cards_ui()
	_update_info_card()
	
	if btn_apply:
		var orig_text = btn_apply.text
		btn_apply.text = "BERHASIL DITERAPKAN!"
		btn_apply.disabled = true
		await get_tree().create_timer(1.2).timeout
		if is_instance_valid(btn_apply):
			btn_apply.text = orig_text
			btn_apply.disabled = false

func _rebuild_preview_rig() -> void:
	if not preview_rig_root:
		return
	CharacterManager.assemble_character_rig(preview_rig_root, _preview_parts)

func _update_info_card() -> void:
	_update_lock_ui()
	if not char_name_label:
		return
	if _preview_preset == "Custom":
		char_name_label.text = "Karakter Kustom"
		char_name_label.add_theme_color_override("font_color", FlatSkin.BRONZE)
		if char_title_label:
			char_title_label.text = "[ RAKITAN MODULAR ]"
		if char_desc_label:
			char_desc_label.text = "Kombinasi unik dari berbagai perlengkapan pahlawan tempur."
	else:
		var info = CharacterManager.get_character_info(_preview_preset)
		char_name_label.text = info.name
		char_name_label.add_theme_color_override("font_color", FlatSkin.BRONZE)
		if char_title_label:
			char_title_label.text = "[ " + info.title.to_upper() + " ]"
		if char_desc_label:
			char_desc_label.text = info.desc

func _on_preview_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_is_dragging_preview = event.pressed
	elif event is InputEventMouseMotion and _is_dragging_preview:
		if preview_rig_root:
			preview_rig_root.rotation.y += event.relative.x * 0.015

# ---------------------------------------------------------------- flat look (scripts/ui/flat_skin.gd)
# Same visual language as the home HUD: charcoal panels with thin rules, bronze for the selected /
# equipped state, flat buttons, a flat close icon - instead of the neon-blue rounded glass look.
func _apply_flat_skin() -> void:
	if dimmer:
		dimmer.color = FlatSkin.DIMMER
	FlatSkin.panel(panel, FlatSkin.CHARCOAL_SOLID)
	if panel:
		var st: StyleBox = panel.get_theme_stylebox("panel")
		FlatSkin.brackets(panel, Vector2(st.content_margin_left, st.content_margin_top))
	var v := "Margin/VBox/"
	FlatSkin.label(panel.get_node_or_null(v + "Header/TitleVBox/Title"), FlatSkin.CREAM)
	FlatSkin.label(panel.get_node_or_null(v + "Header/TitleVBox/Subtitle"), FlatSkin.MUTED)
	if close_btn is TextureButton:
		FlatSkin.flat_texture_button(close_btn, "close", 38)
	for t in [tab_select_btn, tab_edit_btn]:
		FlatSkin.dark_button(t, true)
	var c := v + "ContentHBox/"
	FlatSkin.panel(panel.get_node_or_null(c + "LeftPanel"), Color(0, 0, 0, 0.28))
	FlatSkin.panel(panel.get_node_or_null(c + "RightPanel"), Color(0, 0, 0, 0.28))
	FlatSkin.label(panel.get_node_or_null(c + "LeftPanel/VBox/PreviewContainer/TouchArea/Hint"), FlatSkin.MUTED)
	FlatSkin.label(char_title_label, FlatSkin.CREAM)
	FlatSkin.label(char_desc_label, FlatSkin.MUTED)
	FlatSkin.red_button(btn_apply)
	FlatSkin.dark_button(btn_randomize)
	FlatSkin.dark_button(btn_reset)
	var rows := panel.get_node_or_null(c + "RightPanel/EditContent/VBox")
	if rows:
		FlatSkin.label(rows.get_node_or_null("HeaderLbl"), FlatSkin.BRONZE)
		for row in rows.get_children():
			if row is PanelContainer:
				FlatSkin.panel(row, FlatSkin.CHARCOAL_HI)
				for n in row.find_children("*", "", true, false):
					if n is Button:
						FlatSkin.dark_button(n)
					elif n is Label:
						FlatSkin.label(n, FlatSkin.BRONZE if n.name == "SlotName" else FlatSkin.CREAM)

# ---------------------------------------------------------------- ownership (scripts/profile.gd)
# Only Punk and Secret Agent are free; the rest are previewed here but bought in the SHOP.
func _owned_chars() -> Array:
	var out := []
	for c in CharacterManager.get_character_names():
		if Profile.is_owned(c):
			out.append(c)
	return out

func _locked_part_owner() -> String:
	for s in ["head", "body", "legs", "feet"]:
		var c := String(_preview_parts.get(s, "Punk"))
		if not Profile.is_owned(c):
			return c
	return ""

func _update_lock_ui() -> void:
	if cards_grid:
		for char_id in CharacterManager.get_character_names():
			var card: Button = cards_grid.get_node_or_null("Card_" + char_id)
			if card == null:
				continue
			var locked := not Profile.is_owned(char_id)
			var portrait: CanvasItem = card.find_child("Portrait", true, false)
			if portrait:
				portrait.modulate = Color(0.45, 0.45, 0.45) if locked else Color.WHITE
			var lk: Control = card.get_node_or_null("LockIcon")
			if lk == null:
				lk = FlatSkin.icon("lock", 22, FlatSkin.MUTED)
				lk.name = "LockIcon"
				lk.position = Vector2(card.custom_minimum_size.x - 34, 10)
				card.add_child(lk)
			lk.visible = locked
			var badge: Label = card.find_child("Badge", true, false)
			if badge and locked:
				badge.text = "SHOP  %d BP" % Profile.price(char_id)
				badge.add_theme_color_override("font_color", FlatSkin.MUTED)
	if btn_apply:
		var usable := Profile.can_use_parts(_preview_parts)
		if usable:
			btn_apply.text = "TERAPKAN KARAKTER"
			FlatSkin.red_button(btn_apply)
		else:
			var who := _locked_part_owner()
			btn_apply.text = "BELI DI SHOP  (%d BP)" % Profile.price(who)
			FlatSkin.dark_button(btn_apply, true)
