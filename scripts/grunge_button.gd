@tool
extends Button
class_name GrungeButton

@export var button_text: String = "DEPLOY // START":
	set(val):
		button_text = val
		_update_content()

@export var show_icon: bool = true:
	set(val):
		show_icon = val
		_update_content()

@export var icon_texture: Texture2D:
	set(val):
		icon_texture = val
		_update_content()

@onready var _label_node: Label = get_node_or_null("Center/HBox/Label")
@onready var _icon_node: TextureRect = get_node_or_null("Center/HBox/Icon")

func _ready() -> void:
	_update_content()
	if not Engine.is_editor_hint():
		mouse_entered.connect(_on_mouse_entered)
		mouse_exited.connect(_on_mouse_exited)
		pressed.connect(_on_pressed)

func _update_content() -> void:
	if not _label_node:
		_label_node = get_node_or_null("Center/HBox/Label")
	if not _icon_node:
		_icon_node = get_node_or_null("Center/HBox/Icon")
		
	if _label_node:
		_label_node.text = button_text
	if _icon_node:
		_icon_node.visible = show_icon
		if icon_texture:
			_icon_node.texture = icon_texture

func _on_mouse_entered() -> void:
	pivot_offset = size * 0.5
	var tw = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "scale", Vector2(1.03, 1.03), 0.12)
	SoundManager.play_tab(self)

func _on_mouse_exited() -> void:
	var tw = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "scale", Vector2(1.0, 1.0), 0.12)

func _on_pressed() -> void:
	pivot_offset = size * 0.5
	var tw = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "scale", Vector2(0.94, 0.94), 0.06)
	tw.tween_property(self, "scale", Vector2(1.0, 1.0), 0.1)
