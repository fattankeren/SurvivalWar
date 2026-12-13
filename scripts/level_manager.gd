extends Object

## Level selection, per-level tuning and unlock progress (saved to user://progress.json).
## Used via preload (no class_name), e.g.  const Levels = preload("res://scripts/level_manager.gd")

const SAVE_PATH := "user://progress.json"
const MAX_LEVEL := 4

## Per-level tuning read by gameplay_scene.gd. Level 2 is harder on every axis and adds
## the falling-material hazard from the tower cranes.
const LEVELS: Dictionary = {
	1: {
		"name": "KOTA MATI",
		"tagline": "Kota gelap yang ditelan tanaman liar",
		"theme": "city",
		"victory_score": 3000,
		"base_speed": 4.0,
		"max_speed": 5.6,
		"base_zombies": 3,
		"max_zombies": 9,
		"ramp_time": 150.0,
		"zombie_speed_mult": 1.0,
		"medkit_interval": 105.0,
		"falling_beams": false,
		"obstacle_gap": Vector2(0.0, 0.0), # 0 = original random respawn
	},
	2: {
		"name": "PROYEK KONSTRUKSI",
		"tagline": "Awas material jatuh dari crane!",
		"theme": "construction",
		"victory_score": 4500,
		"base_speed": 4.6,
		"max_speed": 6.4,
		"base_zombies": 5,
		"max_zombies": 12,
		"ramp_time": 120.0,
		"zombie_speed_mult": 1.15,
		"medkit_interval": 150.0,
		"falling_beams": true,
		# Obstacles respawn one after another with 6.5-9 m between rows: dense but always passable
		"obstacle_gap": Vector2(6.5, 9.0),
	},
	3: {
		"name": "THE CURSED WILDERNESS",
		"tagline": "Hutan, rawa, dan sungai yang terkutuk",
		"theme": "wilderness",
		# Victory comes from beating the phase 3 boss (scripts/level3/level3_director.gd), not from score
		"victory_score": 99999999,
		"base_speed": 4.4,
		"max_speed": 5.8,
		"base_zombies": 3,
		"max_zombies": 7,
		"ramp_time": 110.0,
		"zombie_speed_mult": 1.0,
		"medkit_interval": 120.0,
		"falling_beams": false,
		"obstacle_gap": Vector2(7.5, 10.5),
		# 12 HP so a boss hit worth "25% of max HP" is exactly 3
		"max_hp": 12,
	},
	4: {
		"name": "CARNIVAL OF CHAOS",
		"tagline": "Karnaval meriah yang dikuasai robot kuno",
		"theme": "carnival",
		# Victory comes from beating the Ferris Wheel Titan (scripts/level4/level4_director.gd)
		"victory_score": 99999999,
		"base_speed": 5.0,
		"max_speed": 6.6,
		"base_zombies": 3,
		"max_zombies": 8,
		"ramp_time": 100.0,
		"zombie_speed_mult": 1.1,
		"medkit_interval": 165.0,
		"falling_beams": false,
		"obstacle_gap": Vector2(6.5, 9.0),
		"max_hp": 12,
	},
}

static var current_level: int = 1
## Level 3 phase checkpoint (1 = forest, 2 = swamp, 3 = river). Dying restarts at the phase
## reached; cleared when Level 3 is won.
static var level3_checkpoint: int = 1
## Level 4 phase checkpoint (1 = clown carnival, 2 = funhouse, 3 = grand carnival)
static var level4_checkpoint: int = 1
static var highest_unlocked: int = 1
static var _loaded: bool = false

static func init() -> void:
	if _loaded:
		return
	_loaded = true
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not f:
		return
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if data is Dictionary and data.has("highest_unlocked"):
		highest_unlocked = clampi(int(data["highest_unlocked"]), 1, MAX_LEVEL)

static func save() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"highest_unlocked": highest_unlocked}, "\t"))
		f.close()

static func config(level_id: int = -1) -> Dictionary:
	if level_id < 0:
		level_id = current_level
	return LEVELS.get(level_id, LEVELS[1])

static func is_unlocked(level_id: int) -> bool:
	init()
	return level_id <= highest_unlocked

static func select(level_id: int) -> void:
	current_level = clampi(level_id, 1, MAX_LEVEL)

## Called on victory: opens the next level and persists it.
static func complete(level_id: int) -> void:
	init()
	var next := mini(level_id + 1, MAX_LEVEL)
	if next > highest_unlocked:
		highest_unlocked = next
		save()

static func has_next(level_id: int) -> bool:
	return level_id < MAX_LEVEL
