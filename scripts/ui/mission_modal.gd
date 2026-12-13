extends "res://scripts/ui/flat_modal.gd"

## MISI: lifetime missions with a progress bar each. A finished mission does not pay out by itself:
## the player claims its BP here by hand. Claimable missions are listed first.

func _init() -> void:
	title_text = "MISI"
	subtitle_text = "Selesaikan misi lalu klaim Battle Point (BP) di sini. BP dipakai membeli karakter di SHOP."
	panel_size = Vector2(900, 600)

func _build_body() -> void:
	var list: Array = Profile.missions()
	# claimable first, then in progress, claimed last
	list.sort_custom(func(a, b): return _rank(a) < _rank(b))
	for m in list:
		body.add_child(_row(m))

func _rank(m: Dictionary) -> int:
	if m["done"] and not m["claimed"]:
		return 0
	if not m["done"]:
		return 1
	return 2

func _row(m: Dictionary) -> Control:
	var claimable: bool = m["done"] and not m["claimed"]
	var row := PanelContainer.new()
	row.add_theme_stylebox_override("panel", FlatSkin.box(FlatSkin.CHARCOAL_HI if not m["claimed"] else FlatSkin.CHARCOAL_LO, FlatSkin.BRONZE if claimable else FlatSkin.RULE, 1, 3, Vector2(16, 10)))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	row.add_child(h)
	var icon_name := "check" if m["claimed"] else ("flag" if not m["done"] else "bp")
	h.add_child(FlatSkin.icon(icon_name, 28, FlatSkin.BRONZE if claimable else (FlatSkin.MUTED if m["claimed"] else FlatSkin.CREAM)))
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 4)
	h.add_child(info)
	info.add_child(_label(m["title"], 16, FlatSkin.MUTED if m["claimed"] else FlatSkin.CREAM))
	info.add_child(_label(m["desc"], 12, FlatSkin.MUTED))
	var prog := HBoxContainer.new()
	prog.add_theme_constant_override("separation", 10)
	info.add_child(prog)
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(280, 8)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.show_percentage = false
	bar.max_value = float(m["goal"])
	bar.value = float(m["progress"])
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(1, 1, 1, 0.1)
	var fill := StyleBoxFlat.new()
	fill.bg_color = FlatSkin.BRONZE if not m["claimed"] else FlatSkin.MUTED
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
	prog.add_child(bar)
	prog.add_child(_label("%d / %d" % [int(m["progress"]), int(m["goal"])], 12, FlatSkin.MUTED))
	var rew := HBoxContainer.new()
	rew.add_theme_constant_override("separation", 6)
	rew.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rew.add_child(FlatSkin.icon("bp", 18, FlatSkin.BRONZE))
	rew.add_child(_label("+%d" % int(m["reward"]), 16, FlatSkin.BRONZE))
	h.add_child(rew)
	var b := Button.new()
	b.name = "Claim_" + String(m["id"])
	b.custom_minimum_size = Vector2(130, 44)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 14)
	if claimable:
		b.text = "KLAIM"
		FlatSkin.red_button(b)
		var mid: String = m["id"]
		b.pressed.connect(func(): _claim(mid))
	elif m["claimed"]:
		b.text = "DIKLAIM"
		b.disabled = true
		FlatSkin.button(b, FlatSkin.CHARCOAL_LO, FlatSkin.CHARCOAL_LO, FlatSkin.CHARCOAL_LO, FlatSkin.RULE, 1, FlatSkin.MUTED)
	else:
		b.text = "BELUM SELESAI"
		b.disabled = true
		FlatSkin.button(b, FlatSkin.CHARCOAL_LO, FlatSkin.CHARCOAL_LO, FlatSkin.CHARCOAL_LO, FlatSkin.RULE, 1, FlatSkin.MUTED)
	h.add_child(b)
	return row

func _claim(mission_id: String) -> void:
	var got := Profile.claim(mission_id)
	if got > 0:
		SoundManager.play_skill_ready(self)
		refresh()
		bp_changed.emit()
		_toast("+%d BP diklaim!" % got)

func _toast(msg: String) -> void:
	var n: Node = self
	while n:
		if n.has_method("show_toast"):
			n.show_toast(msg)
			return
		n = n.get_parent()
