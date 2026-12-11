extends Node

const SAVE_PATH := "user://autosave.json"
const SETTINGS_PATH := "user://settings.json"
const GACHA_PATH := "user://gacha_save.json"
const UPGRADE_PATH := "user://upgrade_save.json"
const MISSION_PATH := "user://mission_save.json"
const TECH_PATH := "user://tech_save.json"

# Core screen / game state
var game_state: String = "menu"
var previous_state: String = "menu"
var game_mode: String = "traditional" # "traditional" | "endless" | "skirmish" | "missions"

# Match runtime
var sun: int = 150
var wave: int = 1
var max_wave: int = 5
var zombies_to_spawn: int = 0
var zombies_spawned: int = 0
var spawn_timer: float = 1.0
var spawn_interval: float = 4.0
var wave_break_timer: float = 0.0
var sky_sun_timer: float = 3.0
var message: String = ""
var message_timer: float = 0.0
var selected_seed: String = "" # "" or "shovel" or plant key
var infinite_mode: bool = false
var has_save: bool = false

# Weather & Meltdown chain
var weather: String = "sunny"
var weather_timer: float = 0.0
var weather_duration: float = 25.0
var acid_rain_tick: float = 0.0
var meltdown_count: int = 0
var meltdown_window_timer: float = 0.0

# Loadout & Map
var selected_seeds: Array[String] = []
var loadout_selection: Dictionary = {}
var endless_map: String = "lawn"
var game_speed: float = 1.0

# Settings
var sound_enabled: bool = true
var sfx_volume: float = 1.0
var music_volume: float = 0.7
var master_volume: float = 1.0
var voice_volume: float = 1.0
var auto_collect_sun: bool = true
var auto_skip_wave: bool = false
var screen_shake_enabled: bool = true
var show_fps: bool = false
var fullscreen_enabled: bool = false
var vsync_enabled: bool = true
var game_difficulty: String = "normal"
var confirm_nuke: bool = true
var ui_scale_override: float = 1.0
var large_ui: bool = false
var color_blind_mode: bool = false

# Gacha & Upgrades
var gacha_coins: int = 200
var gacha_unlocked: Dictionary = {"desert_eagle": true}
var gacha_stats: Dictionary = {"totalRolls": 0}
var gacha_results: Array[Dictionary] = []
var gacha_results_refund: int = 0
var upgrade_levels: Dictionary = {}
var tech_levels: Dictionary = {}
var selected_unit_detail: String = ""

# Custom Battle settings
var custom_start_sun: int = 500
var custom_start_wave: int = 1
var custom_map: String = "lawn"
var custom_endless: bool = true

# Support Powers
var selected_support_power: String = ""
var support_power_cooldown: float = 0.0

# Skirmish
var skirmish_difficulty: String = "normal"
var skirmish_endless: bool = false
var ai_sun: int = 0
var player_row_start: int = 1
var player_row_end: int = 6
var ai_row_start: int = 0
var ai_row_end: int = 0
var share_sun_cooldown: float = 0.0

# Missions
var mission_mode: bool = false
var current_mission: String = ""
var mission_kill_count: int = 0
var mission_unlocked: Dictionary = {"soviet_m1_reddawn": true}
var mission_completed: Dictionary = {}

func _ready() -> void:
	load_settings()
	load_gacha()
	load_upgrades()
	load_missions()
	load_tech()
	has_save = FileAccess.file_exists(SAVE_PATH)

func reset_match() -> void:
	game_state = "playing"
	sun = 150
	wave = 1
	max_wave = 5
	zombies_to_spawn = wave * 3
	zombies_spawned = 0
	spawn_timer = 1.0
	spawn_interval = 4.0
	wave_break_timer = 0.0
	sky_sun_timer = 3.0
	selected_seed = ""
	message = ""
	message_timer = 0.0
	infinite_mode = false
	selected_support_power = ""
	support_power_cooldown = 0.0
	share_sun_cooldown = 0.0
	meltdown_count = 0
	meltdown_window_timer = 0.0
	acid_rain_tick = 0.0

func get_active_seeds() -> Array[String]:
	var result: Array[String] = []
	for k in selected_seeds:
		if gacha_unlocked.get(k, false):
			result.append(k)
	if result.is_empty():
		for k in GameData.SEED_ORDER:
			if gacha_unlocked.get(k, false):
				result.append(k)
	if result.is_empty():
		result.append("desert_eagle")
	return result

func get_active_support_powers() -> Array[String]:
	var result: Array[String] = []
	for sp in GameData.SUPPORT_POWERS:
		if gacha_unlocked.get(sp, false):
			result.append(sp)
	return result

var _gacha_dirty: bool = false

func add_coins(amount: int) -> void:
	gacha_coins += amount
	_gacha_dirty = true

func flush_gacha_if_dirty() -> void:
	if _gacha_dirty:
		_gacha_dirty = false
		save_gacha()

# --- Gacha ---
func roll_gacha(count: int) -> Dictionary:
	var n := 10 if count == 10 else 1
	var cost := GameData.GACHA_COST_TEN if n == 10 else GameData.GACHA_COST_SINGLE
	if gacha_coins < cost:
		return {"ok": false, "error": "Not enough coins! Need $%d (Have $%d)" % [cost, gacha_coins]}

	gacha_coins -= cost
	gacha_stats["totalRolls"] = int(gacha_stats.get("totalRolls", 0)) + n
	var results: Array[Dictionary] = []
	var total_refund := 0

	for i in range(n):
		var tier := _roll_random_tier()
		var units: Array = tier["units"]
		var u_key: String = units[randi() % units.size()]
		var def: Dictionary = GameData.plants.get(u_key, {})
		var u_name: String = def.get("name", u_key)
		var is_new := false
		var refund := 0
		if not gacha_unlocked.get(u_key, false):
			gacha_unlocked[u_key] = true
			is_new = true
		else:
			refund = int(tier["refund"])
			gacha_coins += refund
			total_refund += refund
		results.append({
			"unitKey": u_key, "unitName": u_name,
			"tier": tier["name"], "tierId": tier["id"],
			"tierColor": tier["color"], "tierBgColor": tier["bgColor"],
			"isNew": is_new, "refund": refund,
		})

	gacha_results = results
	gacha_results_refund = total_refund
	save_gacha()
	return {"ok": true, "results": results, "refund": total_refund}

func _roll_random_tier() -> Dictionary:
	var r := randi_range(1, 1000)
	var accum := 0
	for tier in GameData.GACHA_TIERS:
		accum += int(tier["weight"])
		if r <= accum:
			return tier
	return GameData.GACHA_TIERS[0]

# --- Upgrades ---
func get_unit_level(key: String) -> int:
	return int(upgrade_levels.get(key, 1))

func get_unit_max_level(key: String) -> int:
	var cfg: Dictionary = GameData.UPGRADE_CONFIGS.get(key, {})
	return int(cfg.get("maxLevel", 1))

func get_next_upgrade_cost(key: String) -> int:
	var cur_lv := get_unit_level(key)
	var max_lv := get_unit_max_level(key)
	if cur_lv >= max_lv:
		return -1
	var cfg: Dictionary = GameData.UPGRADE_CONFIGS.get(key, {})
	var lv_data: Dictionary = cfg["levels"][cur_lv - 1]
	var uc = lv_data.get("upgradeCost", null)
	return int(uc) if uc != null else -1

func upgrade_unit(key: String) -> Dictionary:
	var cur_lv := get_unit_level(key)
	var max_lv := get_unit_max_level(key)
	if cur_lv >= max_lv:
		return {"ok": false, "error": "Already at maximum level"}
	var cost := get_next_upgrade_cost(key)
	if cost <= 0:
		return {"ok": false, "error": "No upgrade available"}
	if gacha_coins < cost:
		return {"ok": false, "error": "Not enough money ($%d required)" % cost}

	gacha_coins -= cost
	save_gacha()
	upgrade_levels[key] = cur_lv + 1
	save_upgrades()
	GameData.apply_upgrades(upgrade_levels)
	return {"ok": true, "level": cur_lv + 1}

# --- Persistence ---
func _write_json(path: String, data: Dictionary) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data, "\t"))
		f.close()

func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if not f:
		return {}
	var text := f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(text)
	return parsed if parsed is Dictionary else {}

func save_settings() -> void:
	_write_json(SETTINGS_PATH, {
		"soundEnabled": sound_enabled,
		"sfxVolume": sfx_volume,
		"musicVolume": music_volume,
		"masterVolume": master_volume,
		"voiceVolume": voice_volume,
		"autoCollectSun": auto_collect_sun,
		"autoSkipWave": auto_skip_wave,
		"screenShakeEnabled": screen_shake_enabled,
		"showFPS": show_fps,
		"fullscreenEnabled": fullscreen_enabled,
		"vsyncEnabled": vsync_enabled,
		"gameDifficulty": game_difficulty,
		"confirmNuke": confirm_nuke,
		"uiScaleOverride": ui_scale_override,
		"largeUI": large_ui,
		"colorBlindMode": color_blind_mode,
	})
	apply_display_settings()

func load_settings() -> void:
	var d := _read_json(SETTINGS_PATH)
	if d.is_empty():
		return
	sound_enabled = bool(d.get("soundEnabled", true))
	sfx_volume = float(d.get("sfxVolume", 1.0))
	music_volume = float(d.get("musicVolume", 0.7))
	master_volume = float(d.get("masterVolume", 1.0))
	voice_volume = float(d.get("voiceVolume", 1.0))
	auto_collect_sun = bool(d.get("autoCollectSun", true))
	auto_skip_wave = bool(d.get("autoSkipWave", false))
	screen_shake_enabled = bool(d.get("screenShakeEnabled", true))
	show_fps = bool(d.get("showFPS", false))
	fullscreen_enabled = bool(d.get("fullscreenEnabled", false))
	vsync_enabled = bool(d.get("vsyncEnabled", true))
	game_difficulty = str(d.get("gameDifficulty", "normal"))
	confirm_nuke = bool(d.get("confirmNuke", true))
	ui_scale_override = float(d.get("uiScaleOverride", 1.0))
	large_ui = bool(d.get("largeUI", false))
	color_blind_mode = bool(d.get("colorBlindMode", false))
	apply_display_settings()

func is_endless_mode() -> bool:
	return (game_mode == "endless") or (game_mode == "skirmish" and skirmish_endless) or (game_mode == "custom" and custom_endless)

func apply_display_settings() -> void:
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen_enabled else DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync_enabled else DisplayServer.VSYNC_DISABLED)

func save_gacha() -> void:
	_write_json(GACHA_PATH, {
		"coins": gacha_coins,
		"unlocked": gacha_unlocked,
		"stats": gacha_stats,
	})

func load_gacha() -> void:
	var d := _read_json(GACHA_PATH)
	if d.is_empty():
		return
	gacha_coins = int(d.get("coins", 200))
	var ul = d.get("unlocked", {})
	if ul is Dictionary and not ul.is_empty():
		gacha_unlocked = ul
	var st = d.get("stats", {})
	if st is Dictionary:
		gacha_stats = st

func save_upgrades() -> void:
	_write_json(UPGRADE_PATH, {"levels": upgrade_levels})

func load_upgrades() -> void:
	var d := _read_json(UPGRADE_PATH)
	var lv = d.get("levels", {})
	if lv is Dictionary:
		upgrade_levels = lv
	GameData.apply_upgrades(upgrade_levels)

func save_missions() -> void:
	_write_json(MISSION_PATH, {
		"unlocked": mission_unlocked,
		"completed": mission_completed,
	})

func load_missions() -> void:
	var d := _read_json(MISSION_PATH)
	if d.is_empty():
		return
	var ul = d.get("unlocked", {})
	if ul is Dictionary and not ul.is_empty():
		mission_unlocked = ul
	var comp = d.get("completed", {})
	if comp is Dictionary:
		mission_completed = comp

func complete_mission(mission_id: String) -> void:
	mission_completed[mission_id] = true
	for i in range(GameData.missions.size()):
		if GameData.missions[i]["id"] == mission_id and i + 1 < GameData.missions.size():
			mission_unlocked[GameData.missions[i + 1]["id"]] = true
			break
	save_missions()

func get_tech_level(tech_id: String) -> int:
	return int(tech_levels.get(tech_id, 0))

func upgrade_tech(tech_id: String, max_lv: int = 5, base_cost: int = 300) -> Dictionary:
	var cur := get_tech_level(tech_id)
	if cur >= max_lv:
		return {"ok": false, "error": "Max level"}
	var cost := base_cost * (cur + 1)
	if gacha_coins < cost:
		return {"ok": false, "error": "Need $%d" % cost}
	gacha_coins -= cost
	save_gacha()
	tech_levels[tech_id] = cur + 1
	save_tech()
	return {"ok": true, "level": cur + 1}

func save_tech() -> void:
	_write_json(TECH_PATH, {"levels": tech_levels})

func load_tech() -> void:
	var d := _read_json(TECH_PATH)
	var lv = d.get("levels", {})
	if lv is Dictionary:
		tech_levels = lv

func save_autosave(payload: Dictionary) -> void:
	_write_json(SAVE_PATH, payload)
	has_save = true

func load_autosave() -> Dictionary:
	return _read_json(SAVE_PATH)

func delete_autosave() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)
	has_save = false
