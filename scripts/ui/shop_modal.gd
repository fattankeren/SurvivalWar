extends "res://scripts/ui/flat_modal.gd"

## SHOP: characters other than the starters (Punk, Secret Agent) are bought here with BP.
## BUY asks for a second click to confirm; owned characters can be equipped straight away.

signal character_equipped(char_id: String)

const SKILLS := {
	"Swat": "Shotgun  +  Perisai Anti Huru-hara",
	"Worker": "Bor Impact  +  Mobil Rampage",
	"Adventurer": "Kapak  +  Molotov, medkit lebih kuat",
	"King": "Tongkat Kerajaan  +  Terbang & Sambaran Petir",
}

var _confirm_id: String = ""
var _confirm_t: float = 0.0

func _init() -> void:
	title_text = "SHOP"
	subtitle_text = "Punk dan Secret Agent adalah karakter awal. Karakter lain dibeli dengan Battle Point (BP)."
	panel_size = Vector2(1000, 600)

func _process(delta: float) -> void:
	if _confirm_id != "":
		_confirm_t -= delta
		if _confirm_t <= 0.0:
			_confirm_id = ""
			refresh()

func _build_body() -> void:
	var grid := HBoxContainer.new()
	grid.add_theme_constant_override("separation", 12)
	grid.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_child(grid)
	for id in CharacterManager.CHARACTER_LIST:
		if Profile.PRICES.has(id):
			grid.add_child(_card(id))

func _card(id: String) -> Control:
	var info: Dictionary = CharacterManager.get_character_info(id)
	var owned := Profile.is_owned(id)
	var equipped := CharacterManager.get_active_preset() == id
	var price := Profile.price(id)
	var card := PanelContainer.new()
	card.name = "Shop_" + id
	card.custom_minimum_size = Vector2(225, 0)
	card.add_theme_stylebox_override("panel", FlatSkin.box(FlatSkin.CHARCOAL_HI, FlatSkin.BRONZE if owned else FlatSkin.RULE, 1, 3, Vector2(14, 12)))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	card.add_child(v)
	var tag := _label("DIMILIKI" if owned else "DIJUAL", 11, FlatSkin.BRONZE if owned else FlatSkin.MUTED)
	v.add_child(tag)
	var pic := TextureRect.new()
	pic.custom_minimum_size = Vector2(0, 190)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var path := "res://assets/ui/portraits/portrait_%s.png" % id.to_lower()
	if ResourceLoader.exists(path):
		pic.texture = load(path)
	if not owned:
		pic.modulate = Color(0.55, 0.55, 0.55)
	v.add_child(pic)
	v.add_child(_label(String(info.get("name", id)), 20, FlatSkin.CREAM))
	v.add_child(_label(String(info.get("title", "")).to_upper(), 11, FlatSkin.BRONZE))
	var sk := _label(SKILLS.get(id, ""), 12, FlatSkin.MUTED)
	sk.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sk.custom_minimum_size = Vector2(197, 34)
	v.add_child(sk)
	var price_row := HBoxContainer.new()
	price_row.add_theme_constant_override("separation", 6)
	price_row.add_child(FlatSkin.icon("bp", 18, FlatSkin.BRONZE))
	price_row.add_child(_label("%d BP" % price, 18, FlatSkin.CREAM if not owned else FlatSkin.MUTED))
	v.add_child(price_row)
	var b := Button.new()
	b.name = "Buy_" + id
	b.custom_minimum_size = Vector2(0, 46)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 14)
	if owned:
		if equipped:
			b.text = "DIPAKAI"
			b.disabled = true
			FlatSkin.button(b, FlatSkin.CHARCOAL_LO, FlatSkin.CHARCOAL_LO, FlatSkin.CHARCOAL_LO, FlatSkin.BRONZE, 1, FlatSkin.BRONZE)
		else:
			b.text = "PAKAI"
			FlatSkin.dark_button(b, true)
			b.pressed.connect(func(): _equip(id))
	elif Profile.bp >= price:
		b.text = "YAKIN? BELI" if _confirm_id == id else "BELI  %d BP" % price
		FlatSkin.red_button(b)
		b.pressed.connect(func(): _buy(id))
	else:
		b.text = "BP KURANG (%d LAGI)" % (price - Profile.bp)
		b.disabled = true
		FlatSkin.button(b, FlatSkin.CHARCOAL_LO, FlatSkin.CHARCOAL_LO, FlatSkin.CHARCOAL_LO, FlatSkin.RULE, 1, FlatSkin.MUTED)
	v.add_child(b)
	return card

func _buy(id: String) -> void:
	if _confirm_id != id:
		# first click: ask to confirm (expires after 3 s)
		_confirm_id = id
		_confirm_t = 3.0
		SoundManager.play_tab(self)
		refresh()
		return
	_confirm_id = ""
	var res := Profile.buy(id)
	if res == "ok":
		SoundManager.play_skill_ready(self)
		_toast("%s dibeli! Pilih PAKAI untuk memakainya." % CharacterManager.get_character_info(id).get("name", id))
		bp_changed.emit()
	else:
		SoundManager.play_pop(self)
		_toast("BP tidak cukup." if res == "not_enough" else "Tidak bisa dibeli.")
	refresh()

func _equip(id: String) -> void:
	if not Profile.is_owned(id):
		return
	CharacterManager.select_full_character(id)
	SoundManager.play_click(self)
	character_equipped.emit(id)
	refresh()

func _toast(msg: String) -> void:
	var n: Node = self
	while n:
		if n.has_method("show_toast"):
			n.show_toast(msg)
			return
		n = n.get_parent()
