extends Node

## Autoload (DisplayManager): the game starts fullscreen (project setting display/window/size/mode)
## and F11 or Alt+Enter toggles between fullscreen and a window at any time, on every screen.

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS # works on the pause menu too

func _input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var key := (event as InputEventKey).keycode
	if key == KEY_F11 or (key == KEY_ENTER and (event as InputEventKey).alt_pressed):
		toggle_fullscreen()
		get_viewport().set_input_as_handled()

static func toggle_fullscreen() -> void:
	var mode := DisplayServer.window_get_mode()
	if mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
