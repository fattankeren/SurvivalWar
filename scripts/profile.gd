extends Object

## Player profile: Battle Points (BP), owned characters, mission progress and claimed rewards.
## Saved to user://profile.json. Used via preload (no class_name):
##     const Profile = preload("res://scripts/profile.gd")
##
## Economy
##   - Starter characters: Punk and Secret Agent. The others are bought in the SHOP with BP.
##   - BP sources: every enemy killed gives BP_PER_KILL; beating a boss doubles the BP earned from
##     kills during that phase (bonus = that amount, at least BOSS_MIN_BONUS); finished missions are
##     claimed manually in the MISSION screen.
##
## Safety: when the game runs a tool/test script (`--script`, the SceneTree has a script attached),
## nothing is written to disk unless save_path_override is set - automated runs never touch the
## player's real BP.

const SAVE_PATH := "user://profile.json"
const STARTERS: Array[String] = ["Punk", "Suit"]
const PRICES := {"Swat": 400, "Worker": 500, "Adventurer": 600, "King": 900}
const BP_PER_KILL := 2
const BOSS_MIN_BONUS := 30

# Missions: progress comes from the lifetime stats; rewards are claimed by hand. Rewards are kept
# small (550 BP for all of them) so heroes are mostly earned by fighting, not handed out.
const MISSIONS := [
	{"id": "kill_25", "title": "PEMBASMI PEMULA", "desc": "Bunuh 25 musuh", "stat": "kills", "goal": 25, "reward": 15},
	{"id": "medkit_5", "title": "PERTOLONGAN PERTAMA", "desc": "Ambil 5 medkit", "stat": "medkits", "goal": 5, "reward": 10},
	{"id": "dist_1000", "title": "PELARI JAUH", "desc": "Tempuh total 1.000 m", "stat": "distance", "goal": 1000, "reward": 15},
	{"id": "lvl_1", "title": "KOTA MATI", "desc": "Selesaikan Level 1", "stat": "level_1", "goal": 1, "reward": 30},
	{"id": "kill_100", "title": "PEMBURU ZOMBIE", "desc": "Bunuh 100 musuh", "stat": "kills", "goal": 100, "reward": 35},
	{"id": "lvl_2", "title": "PROYEK KONSTRUKSI", "desc": "Selesaikan Level 2", "stat": "level_2", "goal": 1, "reward": 45},
	{"id": "boss_1", "title": "PEMBURU BOS", "desc": "Kalahkan 1 bos", "stat": "boss_kills", "goal": 1, "reward": 30},
	{"id": "lvl_3", "title": "THE CURSED WILDERNESS", "desc": "Selesaikan Level 3", "stat": "level_3", "goal": 1, "reward": 70},
	{"id": "kill_300", "title": "MESIN PERANG", "desc": "Bunuh 300 musuh", "stat": "kills", "goal": 300, "reward": 80},
	{"id": "boss_6", "title": "PENAKLUK BOS", "desc": "Kalahkan 6 bos", "stat": "boss_kills", "goal": 6, "reward": 100},
	{"id": "lvl_4", "title": "CARNIVAL OF CHAOS", "desc": "Selesaikan Level 4", "stat": "level_4", "goal": 1, "reward": 120},
]

static var bp: int = 0
static var owned: Array = ["Punk", "Suit"]
static var stats: Dictionary = {"kills": 0, "boss_kills": 0, "distance": 0.0, "medkits": 0, "levels_done": {}}
static var claimed: Dictionary = {}
static var save_path_override: String = "" # tests: write here instead of the real profile
static var _loaded: bool = false

static func _path() -> String:
	return save_path_override if save_path_override != "" else SAVE_PATH

static func _persist_allowed() -> bool:
	if save_path_override != "":
		return true
	var ml := Engine.get_main_loop()
	return ml == null or ml.get_script() == null

static func init() -> void:
	if _loaded:
		return
	_loaded = true
	_reset_defaults()
	var p := _path()
	if FileAccess.file_exists(p):
		var f := FileAccess.open(p, FileAccess.READ)
		if f:
			var data = JSON.parse_string(f.get_as_text())
			f.close()
			if data is Dictionary:
				bp = int(data.get("bp", 0))
				if data.get("owned") is Array:
					owned = data["owned"].duplicate()
				if data.get("stats") is Dictionary:
					for k in data["stats"]:
						stats[k] = data["stats"][k]
				if data.get("claimed") is Dictionary:
					claimed = data["claimed"].duplicate()
	else:
		# first run with the economy: levels already beaten count toward their missions
		var Levels = load("res://scripts/level_manager.gd")
		Levels.init()
		for l in range(1, Levels.highest_unlocked):
			stats["levels_done"][str(l)] = true
	for s in STARTERS:
		if not owned.has(s):
			owned.append(s)

static func _reset_defaults() -> void:
	bp = 0
	owned = STARTERS.duplicate()
	stats = {"kills": 0, "boss_kills": 0, "distance": 0.0, "medkits": 0, "levels_done": {}}
	claimed = {}

# Tests: start from a clean in-memory profile (optionally with a scratch save file)
static func reset_for_tests(path: String = "") -> void:
	save_path_override = path
	_loaded = true
	_reset_defaults()

static func save() -> void:
	if not _persist_allowed():
		return
	var f := FileAccess.open(_path(), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"bp": bp, "owned": owned, "stats": stats, "claimed": claimed}, "\t"))
		f.close()

# ---------------------------------------------------------------- BP

static func add_bp(n: int) -> void:
	init()
	bp += maxi(n, 0)

static func spend_bp(n: int) -> bool:
	init()
	if n > bp:
		return false
	bp -= n
	return true

# ---------------------------------------------------------------- characters

static func is_owned(char_id: String) -> bool:
	init()
	return owned.has(char_id)

static func price(char_id: String) -> int:
	return int(PRICES.get(char_id, 0))

## "ok", "owned", "not_enough" or "not_for_sale"
static func buy(char_id: String) -> String:
	init()
	if owned.has(char_id):
		return "owned"
	if not PRICES.has(char_id):
		return "not_for_sale"
	if not spend_bp(price(char_id)):
		return "not_enough"
	owned.append(char_id)
	save()
	return "ok"

# A character (or a custom mix) can only be used when every part comes from an owned character
static func can_use_parts(parts: Dictionary) -> bool:
	init()
	for slot in ["head", "body", "legs", "feet"]:
		if not owned.has(String(parts.get(slot, "Punk"))):
			return false
	return true

# ---------------------------------------------------------------- stats

static func record_kill(n: int = 1) -> void:
	init()
	stats["kills"] = int(stats.get("kills", 0)) + n

static func record_boss() -> void:
	init()
	stats["boss_kills"] = int(stats.get("boss_kills", 0)) + 1

static func record_medkit() -> void:
	init()
	stats["medkits"] = int(stats.get("medkits", 0)) + 1

static func record_distance(m: float) -> void:
	init()
	stats["distance"] = float(stats.get("distance", 0.0)) + maxf(m, 0.0)

static func record_level_complete(level_id: int) -> void:
	init()
	stats["levels_done"][str(level_id)] = true

# ---------------------------------------------------------------- missions

static func _stat_value(stat: String) -> float:
	if stat.begins_with("level_"):
		return 1.0 if stats.get("levels_done", {}).has(stat.trim_prefix("level_")) else 0.0
	return float(stats.get(stat, 0))

static func missions() -> Array:
	init()
	var out := []
	for m in MISSIONS:
		var prog := minf(_stat_value(m["stat"]), float(m["goal"]))
		var e: Dictionary = m.duplicate()
		e["progress"] = prog
		e["done"] = prog >= float(m["goal"])
		e["claimed"] = claimed.has(m["id"])
		out.append(e)
	return out

static func claimable_count() -> int:
	var n := 0
	for m in missions():
		if m["done"] and not m["claimed"]:
			n += 1
	return n

## Returns the BP paid out (0 when the mission is not finished or already claimed)
static func claim(mission_id: String) -> int:
	for m in missions():
		if m["id"] == mission_id and m["done"] and not m["claimed"]:
			claimed[mission_id] = true
			bp += int(m["reward"])
			save()
			return int(m["reward"])
	return 0
