class_name CharacterManager
extends Object

## Manages active character selection, modular customization, and persistence.

const SAVE_PATH = "user://character_data.json"

const CHARACTERS: Dictionary = {
	"Punk": {
		"id": "Punk",
		"name": "Punk",
		"title": "Cyber Rebel",
		"desc": "Agile street warrior equipped for quick reflex melee skirmishes.",
		"default_accessory": "none",
		"accent_color": Color(0.9, 0.2, 0.4),
		"weapon": "katana"
	},
	"Swat": {
		"id": "Swat",
		"name": "S.W.A.T.",
		"title": "Tactical Assault",
		"desc": "Armored police commando with reinforced kevlar and tactical visor.",
		"default_accessory": "none",
		"accent_color": Color(0.15, 0.6, 0.95),
		"weapon": "shotgun"
	},
	"Worker": {
		"id": "Worker",
		"name": "Builder",
		"title": "Heavy Duty",
		"desc": "Rugged construction veteran armed with a heavy-duty impact drill to bore through zombie hordes.",
		"default_accessory": "none",
		"accent_color": Color(0.95, 0.65, 0.1),
		"weapon": "drill"
	},
	"Suit": {
		"id": "Suit",
		"name": "Secret Agent",
		"title": "Covert Operative",
		"desc": "Sleek undercover operative wielding silent precision and sharp intellect.",
		"default_accessory": "none",
		"accent_color": Color(0.3, 0.85, 0.6),
		"weapon": "pistol"
	},
	"King": {
		"id": "King",
		"name": "The King",
		"title": "Royal Sovereign",
		"desc": "Majestic monarch leading humanity's resistance with golden fortitude.",
		"default_accessory": "none",
		"accent_color": Color(0.95, 0.8, 0.2),
		"weapon": "scepter"
	},
	"Adventurer": {
		"id": "Adventurer",
		"name": "Adventurer",
		"title": "Wasteland Explorer",
		"desc": "Seasoned wilderness survivor geared with expedition pack and boots.",
		"default_accessory": "backpack",
		"accent_color": Color(0.85, 0.45, 0.2)
	}
}

const CHARACTER_LIST: Array[String] = ["Punk", "Swat", "Worker", "Suit", "King", "Adventurer"]
const PART_SLOTS: Array[String] = ["head", "body", "legs", "feet", "accessory"]

# Static persistence state across game scenes
static var current_preset: String = "Punk"
static var current_parts: Dictionary = {
	"head": "Punk",
	"body": "Punk",
	"legs": "Punk",
	"feet": "Punk",
	"accessory": "none"
}
static var _is_initialized: bool = false

static func init() -> void:
	if _is_initialized:
		return
	_is_initialized = true
	load_data()

static func get_character_names() -> Array[String]:
	return CHARACTER_LIST

static func get_character_info(char_id: String) -> Dictionary:
	return CHARACTERS.get(char_id, CHARACTERS["Punk"])

static func get_active_parts() -> Dictionary:
	init()
	return current_parts.duplicate()

static func get_active_preset() -> String:
	init()
	return current_preset

static func get_active_weapon() -> String:
	init()
	if current_preset == "Worker" or current_parts.get("body") == "Worker" or current_parts.get("head") == "Worker":
		return "drill"
	if current_preset == "Swat" or current_parts.get("body") == "Swat" or current_parts.get("head") == "Swat":
		return "shotgun"
	if current_preset == "Suit" or current_parts.get("body") == "Suit" or current_parts.get("head") == "Suit":
		return "pistol"
	if current_preset == "King" or current_parts.get("head") == "King":
		return "scepter"
	if current_preset == "Punk" or current_parts.get("head") == "Punk":
		return "katana"
	return "axe"

static func select_full_character(char_id: String) -> void:
	init()
	if not CHARACTERS.has(char_id):
		return
	current_preset = char_id
	var default_acc = CHARACTERS[char_id].get("default_accessory", "none")
	current_parts = {
		"head": char_id,
		"body": char_id,
		"legs": char_id,
		"feet": char_id,
		"accessory": default_acc
	}
	save_data()

static func set_active_preset(char_id: String) -> void:
	select_full_character(char_id)

static func set_part(slot: String, val: String) -> void:
	init()
	if not current_parts.has(slot):
		return
	current_parts[slot] = val
	# Check if matches any full character preset
	var all_match = true
	var match_id = current_parts["head"]
	for s in ["head", "body", "legs", "feet"]:
		if current_parts[s] != match_id:
			all_match = false
			break
	if all_match:
		current_preset = match_id
	else:
		current_preset = "Custom"
	save_data()

static func save_data() -> void:
	# never from automated tool/test scripts (they run with a script on the SceneTree)
	var ml := Engine.get_main_loop()
	if ml and ml.get_script() != null:
		return
	var data = {
		"preset": current_preset,
		"parts": current_parts
	}
	var f = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data, "\t"))
		f.close()

static func load_data() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not f:
		return
	var json_str = f.get_as_text()
	f.close()
	var res = JSON.parse_string(json_str)
	if res is Dictionary:
		if res.has("preset") and res["preset"] is String:
			current_preset = res["preset"]
		if res.has("parts") and res["parts"] is Dictionary:
			var parts_dict: Dictionary = res["parts"]
			for k in ["head", "body", "legs", "feet", "accessory"]:
				if parts_dict.has(k) and parts_dict[k] is String:
					current_parts[k] = parts_dict[k]

## Dynamically constructs or updates a character rig under root_container with flawless 79-bone skinning
static func assemble_character_rig(root_container: Node3D, custom_config: Dictionary = {}) -> Node3D:
	init()
	var config: Dictionary = current_parts if custom_config.is_empty() else custom_config
	
	# Always ensure clean root container without obsolete/corrupted skeletons
	# Check if current skeleton in root_container has less than 79 bones
	var existing_skel: Skeleton3D = root_container.find_child("Skeleton3D", true, false)
	if existing_skel != null and existing_skel.get_bone_count() < 79:
		# Purge obsolete skeleton
		for c in root_container.get_children():
			if not (c is Light3D or c is Camera3D or c is BoneAttachment3D):
				root_container.remove_child(c)
				c.queue_free()
		existing_skel = null

	# Check if this is an exact match for a 79-bone full character preset
	var head = config.get("head", "Punk")
	var is_pure_full = false
	if head in ["Swat", "Worker", "Suit", "King", "Adventurer"]:
		if config.get("body", "") == head and config.get("legs", "") == head and config.get("feet", "") == head:
			var def_acc = CHARACTERS.get(head, {}).get("default_accessory", "none")
			if config.get("accessory", "none") == def_acc:
				is_pure_full = true

	var char_root: Node3D = null
	
	if is_pure_full:
		# Instantiate official full character FBX with its own pristine meshes & skeleton
		for c in root_container.get_children():
			if not (c is Light3D or c is Camera3D or c is BoneAttachment3D):
				root_container.remove_child(c)
				c.queue_free()
				
		var full_path = "res://assetMantep/3d/characters/full/%s.fbx" % head
		var full_scene = load(full_path)
		if full_scene:
			char_root = full_scene.instantiate()
			root_container.add_child(char_root)
	else:
		# Modular assembly or Punk (uses the 79-bone Swat armature as the universal master base)
		var armature_inst: Node3D = root_container.find_child("CharacterArmature", true, false)
		if not armature_inst or existing_skel == null or existing_skel.get_bone_count() < 79:
			for c in root_container.get_children():
				if not (c is Light3D or c is Camera3D or c is BoneAttachment3D):
					root_container.remove_child(c)
					c.queue_free()
			var base_fbx = load("res://assetMantep/3d/characters/full/Swat.fbx")
			if base_fbx:
				char_root = base_fbx.instantiate()
				root_container.add_child(char_root)
				armature_inst = char_root.find_child("CharacterArmature", true, false)
		else:
			char_root = armature_inst.get_parent()
			
		var skel: Skeleton3D = armature_inst.find_child("Skeleton3D", true, false)
		if skel:
			# Remove all current meshes under Skeleton3D
			for child in skel.get_children():
				if child is MeshInstance3D:
					skel.remove_child(child)
					child.queue_free()
					
			# Attach modular parts
			var part_slots = [
				{"slot": "head", "dir": "head", "suffix": "_Head.fbx"},
				{"slot": "body", "dir": "body", "suffix": "_Body.fbx"},
				{"slot": "legs", "dir": "legs", "suffix": "_Legs.fbx"},
				{"slot": "feet", "dir": "feet", "suffix": "_Feet.fbx"}
			]
			for p in part_slots:
				var char_name: String = config.get(p.slot, "Punk")
				var fbx_path: String = "res://assetMantep/3d/characters/parts/%s/%s%s" % [p.dir, char_name, p.suffix]
				var part_scene = load(fbx_path)
				if part_scene:
					var part_inst = part_scene.instantiate()
					var part_skel = part_inst.find_child("Skeleton3D", true, false)
					if part_skel:
						for mesh_node in part_skel.get_children():
							if mesh_node is MeshInstance3D:
								part_skel.remove_child(mesh_node)
								skel.add_child(mesh_node)
								mesh_node.skeleton = NodePath("..")
					part_inst.queue_free()
					
			# Accessory slot (e.g. Backpack)
			var acc: String = config.get("accessory", "none").to_lower()
			if acc == "backpack":
				var bp_path: String = "res://assetMantep/3d/characters/parts/accessory/Adventurer_Backpack.fbx"
				var bp_scene = load(bp_path)
				if bp_scene:
					var bp_inst = bp_scene.instantiate()
					var bp_skel = bp_inst.find_child("Skeleton3D", true, false)
					if bp_skel:
						for mesh_node in bp_skel.get_children():
							if mesh_node is MeshInstance3D:
								bp_skel.remove_child(mesh_node)
								skel.add_child(mesh_node)
								mesh_node.skeleton = NodePath("..")
					bp_inst.queue_free()

	# Configure native AnimationPlayer with clean standard aliases
	var ap: AnimationPlayer = root_container.find_child("AnimationPlayer", true, false)
	if ap:
		_setup_anim_aliases(ap)
		if not ap.is_playing() and ap.has_animation("idle"):
			ap.play("idle")
			
	return root_container

static func _setup_anim_aliases(ap: AnimationPlayer) -> void:
	if not ap:
		return
	var lib = ap.get_animation_library("")
	if not lib:
		return
		
	var aliases = {
		"idle": "CharacterArmature|Idle",
		"idle_neutral": "CharacterArmature|Idle_Neutral",
		"run": "CharacterArmature|Run",
		"walk": "CharacterArmature|Walk",
		"wave": "CharacterArmature|Wave",
		"death": "CharacterArmature|Death",
		"sword_slash": "CharacterArmature|Sword_Slash",
		"axe_slash": "CharacterArmature|Sword_Slash",
		"punch_right": "CharacterArmature|Punch_Right",
		"drill_thrust": "CharacterArmature|Punch_Right",
		"hit": "CharacterArmature|HitRecieve"
	}
	
	for alias in aliases:
		var target = aliases[alias]
		if not lib.has_animation(alias) and lib.has_animation(target):
			var anim = lib.get_animation(target)
			lib.add_animation(alias, anim)
			
	# Ensure proper loop modes
	for loop_name in ["idle", "idle_neutral", "run", "walk", "CharacterArmature|Idle", "CharacterArmature|Run"]:
		if lib.has_animation(loop_name):
			lib.get_animation(loop_name).loop_mode = Animation.LOOP_LINEAR
			
	for oneshot_name in ["death", "wave", "sword_slash", "axe_slash", "punch_right", "drill_thrust", "CharacterArmature|Death", "CharacterArmature|Wave", "CharacterArmature|Sword_Slash", "CharacterArmature|Punch_Right"]:
		if lib.has_animation(oneshot_name):
			lib.get_animation(oneshot_name).loop_mode = Animation.LOOP_NONE
