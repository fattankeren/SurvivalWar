extends Node3D

const Levels = preload("res://scripts/level_manager.gd")
const HomeHud = preload("res://scripts/ui/home_hud.gd")
const FlatSkin = preload("res://scripts/ui/flat_skin.gd")

@onready var hero_rig: Node3D = $HeroRig
@onready var settings_modal: PanelContainer = $UI/SettingsModal
@onready var toast_panel: PanelContainer = $UI/ToastPanel
@onready var toast_label: Label = $UI/ToastPanel/ToastLabel
@onready var dialog_bubble: PanelContainer = $UI/DialogBubble
@onready var dialog_label: Label = $UI/DialogBubble/Margin/Label
@onready var level_select_modal: Control = $UI/LevelSelectModal
@onready var character_modal: Control = $UI.get_node_or_null("CharacterSelectModal")
@onready var fade: ColorRect = $ScreenFade/Fade

var _toast_tween: Tween = null
var _dialog_tween: Tween = null
var _is_transitioning: bool = false
var hud: Control = null
var play_btn: Button = null

func _ready() -> void:
	# Initial setup
	settings_modal.visible = false
	toast_panel.modulate.a = 0.0
	dialog_bubble.modulate.a = 0.0
	fade.modulate.a = 1.0
	
	# Load customized character on dais
	CharacterManager.init()
	_update_dais_character()
	
	# Flat, hand-drawn HUD (scripts/ui/home_hud.gd) - sits under the dialogs and modals
	hud = HomeHud.new()
	hud.name = "HomeHud"
	$UI.add_child(hud)
	$UI.move_child(hud, 0)
	play_btn = hud.play_button
	hud.play_pressed.connect(_on_play_button_pressed)
	hud.settings_pressed.connect(_on_settings_btn_pressed)
	hud.tab_pressed.connect(_on_bottom_tab_pressed)
	_apply_flat_skin()
	_setup_economy()
	# Connect character select modal
	if character_modal and character_modal.has_signal("character_applied"):
		character_modal.character_applied.connect(_on_character_applied)
	
	# Connect hero tap signal
	if hero_rig and hero_rig.has_signal("hero_tapped"):
		hero_rig.hero_tapped.connect(_on_hero_tapped)
		
	# Connect level select modal
	if level_select_modal and level_select_modal.has_signal("level_selected"):
		level_select_modal.level_selected.connect(_on_level_selected)
		
	# Smooth fade-in on scene start
	var tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(fade, "modulate:a", 0.0, 0.5)

func _on_play_button_pressed() -> void:
	if _is_transitioning:
		return
	SoundManager.play_click(self)
	
	# Open Level Select screen
	if level_select_modal and level_select_modal.has_method("open"):
		level_select_modal.open()

func _on_level_selected(level_id: int) -> void:
	if _is_transitioning:
		return
	if Levels.is_unlocked(level_id) and level_id <= Levels.MAX_LEVEL:
		Levels.select(level_id)
		_is_transitioning = true
		SoundManager.play_play_press(self)
		# Fade screen out and transition to gameplay scene
		var fade_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		fade_tween.tween_property(fade, "modulate:a", 1.0, 0.42)
		await fade_tween.finished
		get_tree().change_scene_to_file("res://scenes/gameplay_scene.tscn")


func _on_settings_btn_pressed() -> void:
	SoundManager.play_click(self)
	settings_modal.visible = true
	settings_modal.scale = Vector2(0.8, 0.8)
	settings_modal.pivot_offset = settings_modal.size * 0.5
	var tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(settings_modal, "scale", Vector2(1.0, 1.0), 0.2)

func _on_settings_close_pressed() -> void:
	SoundManager.play_click(self)
	var tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(settings_modal, "scale", Vector2(0.8, 0.8), 0.15)
	await tween.finished
	settings_modal.visible = false

func _on_hero_tapped(dialog_text: String) -> void:
	show_hero_dialog(dialog_text)

func show_hero_dialog(text: String) -> void:
	if _dialog_tween and _dialog_tween.is_valid():
		_dialog_tween.kill()
		
	dialog_label.text = text
	dialog_bubble.visible = true
	dialog_bubble.scale = Vector2(0.7, 0.7)
	dialog_bubble.pivot_offset = Vector2(0, dialog_bubble.size.y)
	
	_dialog_tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_dialog_tween.tween_property(dialog_bubble, "modulate:a", 1.0, 0.15)
	_dialog_tween.parallel().tween_property(dialog_bubble, "scale", Vector2(1.0, 1.0), 0.2)
	_dialog_tween.tween_interval(3.0)
	_dialog_tween.tween_property(dialog_bubble, "modulate:a", 0.0, 0.3)

func show_toast(msg: String) -> void:
	SoundManager.play_pop(self)
	if _toast_tween and _toast_tween.is_valid():
		_toast_tween.kill()
		
	toast_label.text = msg
	toast_panel.visible = true
	toast_panel.position.y = 80.0
	
	_toast_tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_toast_tween.tween_property(toast_panel, "modulate:a", 1.0, 0.15)
	_toast_tween.parallel().tween_property(toast_panel, "position:y", 110.0, 0.2)
	_toast_tween.tween_interval(2.0)
	_toast_tween.tween_property(toast_panel, "modulate:a", 0.0, 0.25)

func _on_bottom_tab_pressed(tab_name: String) -> void:
	SoundManager.play_tab(self)
	if tab_name == "Heroes":
		if character_modal and character_modal.has_method("open"):
			character_modal.open()
		return
	if tab_name == "Missions":
		mission_modal.open()
		return
	if tab_name == "Shop":
		shop_modal.open()
		return
	# "Base" (HOME) is this screen - nothing to open

# ---------------------------------------------------------------- Battle Points: missions + shop
const Profile = preload("res://scripts/profile.gd")
const MissionModal = preload("res://scripts/ui/mission_modal.gd")
const ShopModal = preload("res://scripts/ui/shop_modal.gd")
var mission_modal: Control
var shop_modal: Control

func _setup_economy() -> void:
	Profile.init()
	# only owned characters can be used: a saved pick that is not owned falls back to Punk
	if not Profile.can_use_parts(CharacterManager.get_active_parts()):
		CharacterManager.select_full_character("Punk")
		_update_dais_character()
	mission_modal = MissionModal.new()
	mission_modal.name = "MissionModal"
	$UI.add_child(mission_modal)
	shop_modal = ShopModal.new()
	shop_modal.name = "ShopModal"
	$UI.add_child(shop_modal)
	# keep the toast above the new dialogs
	$UI.move_child(toast_panel, $UI.get_child_count() - 1)
	mission_modal.bp_changed.connect(_refresh_economy)
	shop_modal.bp_changed.connect(_refresh_economy)
	shop_modal.character_equipped.connect(func(id):
		_update_dais_character()
		show_toast("%s siap bertempur!" % CharacterManager.get_character_info(id).get("name", id)))
	mission_modal.closed.connect(_refresh_economy)
	shop_modal.closed.connect(_refresh_economy)
	if character_modal and character_modal.has_signal("shop_requested"):
		character_modal.shop_requested.connect(func(_id):
			if character_modal.has_method("close"):
				character_modal.close()
			shop_modal.open())
	_refresh_economy()

func _refresh_economy() -> void:
	if hud:
		hud.set_bp(Profile.bp)
		hud.set_mission_badge(Profile.claimable_count())

func _on_character_applied(preset_name: String, _parts: Dictionary) -> void:
	_update_dais_character()
	show_toast("Karakter %s siap bertempur!" % preset_name)

func _update_dais_character() -> void:
	if not hero_rig:
		return
	var model_node = hero_rig.get_node_or_null("CharacterModel")
	if model_node:
		CharacterManager.assemble_character_rig(model_node)
		if hero_rig.has_method("refresh_anim_player"):
			hero_rig.refresh_anim_player()

# ---------------------------------------------------------------- flat look for the home overlays
# Settings, toast and the hero's speech bubble in the same style as the HUD (scripts/ui/flat_skin.gd)
func _apply_flat_skin() -> void:
	FlatSkin.panel(settings_modal, FlatSkin.CHARCOAL_SOLID)
	var st: StyleBox = settings_modal.get_theme_stylebox("panel")
	FlatSkin.brackets(settings_modal, Vector2(st.content_margin_left, st.content_margin_top))
	var v := "Margin/VBox/"
	FlatSkin.label(settings_modal.get_node_or_null(v + "Header/Title"), FlatSkin.CREAM)
	FlatSkin.flat_texture_button(settings_modal.get_node_or_null(v + "Header/CloseBtn"), "close", 38)
	for row in ["MusicHBox", "SfxHBox", "GraphicsHBox"]:
		FlatSkin.label(settings_modal.get_node_or_null(v + row + "/Label"), FlatSkin.MUTED)
	FlatSkin.slider(settings_modal.get_node_or_null(v + "MusicHBox/MusicSlider"))
	FlatSkin.slider(settings_modal.get_node_or_null(v + "SfxHBox/SfxSlider"))
	var opt: OptionButton = settings_modal.get_node_or_null(v + "GraphicsHBox/OptionBtn")
	if opt:
		FlatSkin.dark_button(opt)
	var done: TextureButton = settings_modal.get_node_or_null(v + "DoneBtn")
	if done:
		FlatSkin.flat_texture_button(done, "", 48, true, "OK")
		done.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	# toast: a charcoal strip with a bronze rule
	toast_panel.add_theme_stylebox_override("panel", FlatSkin.box(FlatSkin.CHARCOAL_SOLID, FlatSkin.BRONZE, 1, 3, Vector2(18, 10)))
	FlatSkin.label(toast_label, FlatSkin.CREAM)
	# hero speech: a cream note card with ink text
	dialog_bubble.add_theme_stylebox_override("panel", FlatSkin.box(FlatSkin.CREAM, FlatSkin.BRONZE, 1, 3, Vector2(14, 10)))
	FlatSkin.label(dialog_label, FlatSkin.INK)
