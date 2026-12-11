class_name CombatEngine
extends RefCounted

const NORMAL_COLS := 11
const NORMAL_ROWS := 6
const SKIRMISH_COLS := 15
const SKIRMISH_ROWS := 12
const AUTOSAVE_INTERVAL := 15.0

var grid := GridMath.new()
var ai_ally: AIAlly = null

var plants: Array[Dictionary] = []
var zombies: Array[Dictionary] = []
var projectiles: Array[Dictionary] = []
var suns: Array[Dictionary] = []
var explosions: Array[Dictionary] = []
var summon_effects: Array[Dictionary] = []
var orbital_strikes: Array[Dictionary] = []
var radiation_zones: Dictionary = {} # "col_row" -> {col, row, timer, duration, dps}
var soviet_units: Array[Dictionary] = []
var tesla_bolts: Array[Dictionary] = []
var pending_wave_spawns: Array[Dictionary] = []
var _pending_spawn_timer: float = 0.0

var comms_popup: Dictionary = {"active": false, "timer": 0.0, "title": "", "message": ""}
var overheat_warning_timer: float = 0.0
var prev_support_cooldown: float = 0.0
var shake_timer: float = 0.0
var shake_intensity: float = 0.0
var autosave_timer: float = 0.0

# Mission runtime
var mission_script_state: Dictionary = {}

# Battle Statistics (Phase 1)
var battle_stats: Dictionary = {"kills": 0, "damage_dealt": 0.0, "elapsed_time": 0.0, "damage_by_key": {}}

# Per-substep spatial caches for mobile FPS
var _row_max_zombie_x: PackedFloat32Array = PackedFloat32Array()
var _zombies_by_row: Dictionary = {} # int row -> Array[Dictionary]

func setup_new_match(win_w: float, win_h: float) -> void:
	_clear_entities()
	GameState.reset_match()
	reset_weather()

	if GameState.game_mode == "skirmish":
		grid.init_grid(win_w, win_h, SKIRMISH_COLS, SKIRMISH_ROWS)
		GameState.player_row_start = 1
		GameState.player_row_end = int(floor(float(grid.rows) / 2.0))
		GameState.ai_row_start = GameState.player_row_end + 1
		GameState.ai_row_end = grid.rows
		GameState.max_wave = 999999 if GameState.skirmish_endless else 10
		var cfg: Dictionary = AIAlly.DIFFICULTY.get(GameState.skirmish_difficulty, AIAlly.DIFFICULTY["normal"])
		GameState.ai_sun = int(cfg["startSun"])
		ai_ally = AIAlly.new(GameState.skirmish_difficulty)
	elif GameState.game_mode == "endless":
		var m_info: Dictionary = GameData.maps_by_id.get(GameState.endless_map, GameData.MAPS[0])
		grid.init_grid(win_w, win_h, int(m_info["cols"]), int(m_info["rows"]))
		GameState.player_row_start = 1
		GameState.player_row_end = grid.rows
		GameState.ai_row_start = 0
		GameState.ai_row_end = 0
		GameState.ai_sun = 0
		ai_ally = null
	elif GameState.game_mode == "boss_rush":
		grid.init_grid(win_w, win_h, NORMAL_COLS, NORMAL_ROWS)
		GameState.player_row_start = 1
		GameState.player_row_end = grid.rows
		GameState.ai_row_start = 0
		GameState.ai_row_end = 0
		GameState.ai_sun = 0
		ai_ally = null
		GameState.sun = 1200
		GameState.max_wave = 5
		GameState.zombies_to_spawn = 2
	elif GameState.game_mode == "custom":
		var m_info: Dictionary = GameData.maps_by_id.get(GameState.custom_map, GameData.MAPS[0])
		grid.init_grid(win_w, win_h, int(m_info["cols"]), int(m_info["rows"]))
		GameState.player_row_start = 1
		GameState.player_row_end = grid.rows
		GameState.ai_row_start = 0
		GameState.ai_row_end = 0
		GameState.ai_sun = 0
		ai_ally = null
		GameState.sun = GameState.custom_start_sun
		GameState.wave = GameState.custom_start_wave
		GameState.zombies_to_spawn = GameState.wave * 3
		GameState.max_wave = 999999 if GameState.custom_endless else (GameState.custom_start_wave + 9)
	else:
		grid.init_grid(win_w, win_h, NORMAL_COLS, NORMAL_ROWS)
		GameState.player_row_start = 1
		GameState.player_row_end = grid.rows
		GameState.ai_row_start = 0
		GameState.ai_row_end = 0
		GameState.ai_sun = 0
		ai_ally = null

func setup_mission(mission_id: String, win_w: float, win_h: float) -> void:
	var m: Dictionary = GameData.missions_by_id.get(mission_id, {})
	if m.is_empty():
		return
	_clear_entities()
	GameState.reset_match()
	GameState.sun = int(m.get("startSun", 200))
	GameState.game_mode = "missions"
	GameState.mission_mode = true
	GameState.current_mission = mission_id
	GameState.mission_kill_count = 0
	GameState.wave = 1
	GameState.player_row_start = 1
	GameState.player_row_end = NORMAL_ROWS
	GameState.ai_row_start = 0
	GameState.ai_row_end = 0
	ai_ally = null

	if m.has("weather"):
		GameState.weather = str(m["weather"])
		GameState.weather_timer = 0.0
		GameState.weather_duration = 999999.0
	else:
		reset_weather()

	grid.init_grid(win_w, win_h, NORMAL_COLS, NORMAL_ROWS)

	for pp in m.get("prePlace", []):
		place_plant_internal(int(pp["col"]), int(pp["row"]), str(pp["key"]), "player")

	mission_script_state = {
		"missionId": mission_id,
		"waveIdx": 0,
		"events": [],
		"elapsed": 0.0,
		"waveDone": false,
		"breakTimer": 0.0,
		"bossKilled": false,
	}
	_load_mission_wave(0)
	show_comms("MISSION ORDERS", "Deploying to %s. Good luck, Comrade General!" % str(m.get("subtitle", "the front")), 4.5, "voice_units_ready")

func _clear_entities() -> void:
	plants.clear()
	zombies.clear()
	projectiles.clear()
	suns.clear()
	explosions.clear()
	summon_effects.clear()
	orbital_strikes.clear()
	radiation_zones.clear()
	soviet_units.clear()
	tesla_bolts.clear()
	pending_wave_spawns.clear()
	_pending_spawn_timer = 0.0
	comms_popup = {"active": false, "timer": 0.0, "title": "", "message": ""}
	overheat_warning_timer = 0.0
	prev_support_cooldown = 0.0
	shake_timer = 0.0
	shake_intensity = 0.0
	autosave_timer = 0.0
	battle_stats = {"kills": 0, "damage_dealt": 0.0, "elapsed_time": 0.0, "damage_by_key": {}}

func reset_weather() -> void:
	GameState.weather = "sunny"
	GameState.weather_timer = 0.0
	GameState.weather_duration = randf_range(20.0, 35.0)

func force_acid_rain() -> void:
	GameState.weather = "acid_rain"
	GameState.weather_timer = 0.0
	GameState.weather_duration = float(GameData.WEATHER_TYPES["acid_rain"]["fixedDuration"])

func get_solar_multiplier() -> float:
	var w_def: Dictionary = GameData.WEATHER_TYPES.get(GameState.weather, {})
	return float(w_def.get("solarMult", 1.0))

func show_comms(title: String, msg: String, duration: float = 3.5, voice_key: String = "") -> void:
	comms_popup = {"active": true, "timer": duration, "title": title, "message": msg}
	if not voice_key.is_empty():
		AudioMgr.play_sound(voice_key)

func add_message(msg: String) -> void:
	GameState.message = msg
	GameState.message_timer = 2.2

func has_soviet_conyard(owner: String = "player") -> bool:
	for p in plants:
		if p["key"] == "soviet_conyard" and p.get("owner", "player") == owner and p["hp"] > 0.0:
			return true
	return false

func find_plant_at(col: int, row: int) -> Variant:
	for p in plants:
		if p["col"] == col and p["row"] == row:
			return p
		var def: Dictionary = GameData.plants.get(p["key"], {})
		if int(def.get("width", 1)) > 1 and p["row"] == row:
			if col >= p["col"] and col < p["col"] + int(def["width"]):
				return p
	for p in plants:
		if p["key"] == "infi_wall" and p["col"] == col and float(p.get("shieldHp", 0.0)) > 0.0:
			return p
	return null

func is_radiated(col: int, row: int) -> bool:
	return radiation_zones.has("%d_%d" % [col, row])

func try_place_plant(col: int, row: int, key: String) -> String:
	var def: Dictionary = GameData.plants.get(key, {})
	if def.is_empty():
		return "Invalid unit"
	if GameState.game_mode == "skirmish" and (row < GameState.player_row_start or row > GameState.player_row_end):
		return "That lane belongs to your ally!"
	var cost := int(def.get("cost", 0))
	if GameState.sun < cost:
		return "Not enough sun!"
	if find_plant_at(col, row) != null:
		return "Cell already occupied!"
	if bool(def.get("reqConYard", false)) and not has_soviet_conyard("player"):
		return "Requires Construction Yard!"
	if is_radiated(col, row):
		return "Radioactive ground! Cannot build here."

	var w := int(def.get("width", 1))
	if w > 1:
		for offset in range(1, w):
			if col + offset > grid.cols or find_plant_at(col + offset, row) != null:
				return "Not enough space!"
			if is_radiated(col + offset, row):
				return "Radioactive ground! Cannot build here."

	if bool(def.get("oneShot", false)):
		# Cherry Bomb
		GameState.sun -= cost
		var pos := grid.cell_to_pixel(col, row)
		var rad := float(def.get("radius", 1.2))
		var dmg := float(def.get("damage", 1200))
		apply_aoe_damage(pos.x, pos.y, rad, dmg)
		explosions.append({"x": pos.x, "y": pos.y, "radius": rad * grid.cell, "timer": 0.45, "duration": 0.45})
		AudioMgr.play_sound("m202_boom")
		return "placed"

	if place_plant_internal(col, row, key, "player"):
		GameState.sun -= cost
		if key == "soviet_conyard":
			show_comms("CONSTRUCTION", "Construction Yard deployed! New construction options available.", 4.0, "voice_new_options")
		elif bool(def.get("isSoviet", false)):
			AudioMgr.play_sound("voice_building")
		return "placed"
	return "Cannot place unit"

func place_plant_internal(col: int, row: int, key: String, owner: String) -> bool:
	var def: Dictionary = GameData.plants.get(key, {})
	if def.is_empty():
		return false
	var hp_mult := 1.0 + 0.10 * float(GameState.get_tech_level("armor_tech"))
	var base_hp := floorf(float(def.get("hp", 100)) * hp_mult)
	var entry: Dictionary = {
		"col": col, "row": row, "key": key,
		"hp": base_hp,
		"maxhp": base_hp,
		"baseMaxHp": base_hp,
		"timer": 0.0, "shootPose": 0.0,
		"cost": int(def.get("cost", 0)),
		"owner": owner,
	}
	var mag := GameData.get_mag_capacity(def)
	if mag > 0:
		entry["magazine"] = mag
		entry["maxmagazine"] = mag
		entry["reloadTimer"] = 0.0
		entry["shotCooldown"] = 0.0
		entry["reloading"] = false
	if bool(def.get("isReactor", false)):
		entry["heat"] = 0.0
		entry["maxHeat"] = float(def.get("maxHeat", 100.0))
	if key == "emergency_water":
		entry["waterCapacity"] = float(def.get("waterCapacity", 100.0))
		entry["refillTimer"] = 0.0
		entry["cooling"] = float(def.get("cooling", 15.0))
		entry["range"] = float(def.get("range", 2.0))
	if key == "infi_wall":
		var smax := floorf(float(def.get("shieldMax", 25000.0)) * hp_mult)
		entry["shieldHp"] = smax
		entry["shieldMax"] = smax
	if key == "laser_gun":
		entry["regenTimer"] = 0.0
		entry["auraHealTimer"] = 0.0
		entry["lockdownActive"] = false
		entry["lockdownTimer"] = 0.0
		entry["lockdownCooldownTimer"] = 0.0
		entry["autoRetreat"] = false
	plants.append(entry)
	return true

func try_shovel(col: int, row: int) -> String:
	for i in range(plants.size() - 1, -1, -1):
		var p: Dictionary = plants[i]
		if p["col"] == col and p["row"] == row:
			if p.get("owner", "player") == "ai":
				return "Cannot remove ally unit!"
			if p["key"] == "laser_gun" and bool(p.get("lockdownActive", false)):
				return "Laser Gun is in Emergency Lockdown!"
			if p["key"] == "laser_gun":
				var refund := int(GameData.plants["laser_gun"].get("refundSun", 1750))
				GameState.sun += refund
				add_message("Laser Gun retreated! +%d Sun refunded." % refund)
			plants.remove_at(i)
			return "removed"
	return ""

func fire_support_power(key: String, col: int, row: int, custom_msg: String = "") -> void:
	var def: Dictionary = GameData.plants.get(key, {})
	if def.is_empty():
		return
	var pos := grid.cell_to_pixel(col, row)
	orbital_strikes.append({
		"x": pos.x, "y": pos.y, "col": col, "row": row,
		"damage": float(def.get("damage", 999999)),
		"radius": int(def.get("radius", 15)),
		"phase": "warning",
		"timer": float(def.get("telegraphTime", 1.1)),
		"duration": float(def.get("telegraphTime", 1.1)),
		"beamDuration": float(def.get("beamDuration", 0.5)),
		"causesRadiation": bool(def.get("causesRadiation", false)),
		"radiationRadius": float(def.get("radiationRadius", 15.0)),
		"radiationDuration": float(def.get("radiationDuration", 30.0)),
		"radiationDps": float(def.get("radiationDps", 40.0)),
	})
	if not custom_msg.is_empty():
		add_message(custom_msg)

func step(raw_dt: float) -> void:
	if GameState.game_state != "playing":
		return
	var clamped_raw := minf(raw_dt, 0.05)
	var total_dt := clamped_raw * GameState.game_speed
	battle_stats["elapsed_time"] = float(battle_stats["elapsed_time"]) + total_dt
	var max_sub_dt := 0.04
	var steps := clampi(int(ceil(total_dt / max_sub_dt)), 1, 8)
	var sub_dt := total_dt / float(steps)
	for _s in range(steps):
		if GameState.game_state != "playing":
			break
		_step_sub(sub_dt)

func _rebuild_zombie_caches() -> void:
	var r_count := grid.rows + 2
	if _row_max_zombie_x.size() != r_count:
		_row_max_zombie_x.resize(r_count)
	_row_max_zombie_x.fill(-99999.0)
	_zombies_by_row.clear()
	for z in zombies:
		var r := int(z["row"])
		var zx := float(z["x"])
		if r >= 0 and r < r_count and zx > _row_max_zombie_x[r]:
			_row_max_zombie_x[r] = zx
		if not _zombies_by_row.has(r):
			_zombies_by_row[r] = []
		_zombies_by_row[r].append(z)

func _step_sub(dt: float) -> void:
	_rebuild_zombie_caches()

	if shake_timer > 0.0:
		shake_timer = maxf(0.0, shake_timer - dt)
		if shake_timer <= 0.0:
			shake_intensity = 0.0

	if GameState.support_power_cooldown > 0.0:
		var cryo_mult := 1.0 + 0.15 * float(GameState.get_tech_level("cryo_cooling"))
		GameState.support_power_cooldown = maxf(0.0, GameState.support_power_cooldown - dt * cryo_mult)
	if GameState.share_sun_cooldown > 0.0:
		GameState.share_sun_cooldown = maxf(0.0, GameState.share_sun_cooldown - dt)

	_update_weather(dt)
	_update_plants(dt)
	_update_projectiles(dt)
	_update_explosions(dt)
	_update_summon_effects(dt)
	_update_soviet_buildings(dt)
	_update_tesla_coils(dt)
	_update_soviet_units(dt)

	for i in range(tesla_bolts.size() - 1, -1, -1):
		tesla_bolts[i]["timer"] -= dt
		if tesla_bolts[i]["timer"] <= 0.0:
			tesla_bolts.remove_at(i)

	if comms_popup["active"] and comms_popup["timer"] > 0.0:
		comms_popup["timer"] -= dt
		if comms_popup["timer"] <= 0.0:
			comms_popup["active"] = false

	if prev_support_cooldown > 0.0 and GameState.support_power_cooldown <= 0.0:
		show_comms("SUPERWEAPON READY", "Superweapon is fully charged, Commander!", 4.0, "voice_superweapon_ready")
	prev_support_cooldown = GameState.support_power_cooldown

	overheat_warning_timer -= dt
	if overheat_warning_timer <= 0.0:
		for p in plants:
			var p_def: Dictionary = GameData.plants.get(p["key"], {})
			if bool(p_def.get("isReactor", false)) and float(p.get("heat", 0.0)) >= float(p_def.get("maxHeat", 100.0)) * 0.8 and p["hp"] > 0.0:
				show_comms("CRITICAL WARNING", "Reactor overheating! Cool it down immediately!", 3.5)
				overheat_warning_timer = 12.0
				break

	_update_orbital_strikes(dt)
	_update_radiation(dt)
	_update_zombies(dt)
	_update_suns(dt)

	if GameState.game_mode == "missions":
		_update_mission_mode(dt)
	else:
		_update_waves(dt)

	if GameState.game_mode == "skirmish" and ai_ally != null:
		ai_ally.update(dt, self)

	# Sky sun
	var skip_sky_sun := false
	if GameState.game_mode == "missions" and not GameState.current_mission.is_empty():
		var m: Dictionary = GameData.missions_by_id.get(GameState.current_mission, {})
		if not m.is_empty() and not bool(m.get("skySun", true)):
			skip_sky_sun = true
	if not skip_sky_sun:
		GameState.sky_sun_timer -= dt
		if GameState.sky_sun_timer <= 0.0:
			GameState.sky_sun_timer = randf_range(6.0, 10.0)
			var col := randi_range(1, grid.cols)
			var x := grid.cell_to_pixel(col, 1).x
			suns.append({
				"x": x, "y": -20.0,
				"targetY": randf_range(grid.grid_y + 40.0, grid.grid_y + grid.grid_h - 40.0),
				"vy": 60.0, "value": 25, "life": 8.0, "falling": true, "owner": "player",
			})

	# Autosave
	autosave_timer += dt
	if autosave_timer >= AUTOSAVE_INTERVAL:
		autosave_timer = 0.0
		if GameState.game_mode != "missions":
			save_match()

	if GameState.game_state == "gameover" or GameState.game_state == "win":
		GameState.delete_autosave()

	if GameState.message_timer > 0.0:
		GameState.message_timer -= dt
		if GameState.message_timer <= 0.0:
			GameState.message = ""
			GameState.message_timer = 0.0

func _update_weather(dt: float) -> void:
	if not GameData.WEATHER_TYPES.has(GameState.weather):
		reset_weather()
	else:
		GameState.weather_timer += dt
		if GameState.weather_timer >= GameState.weather_duration:
			GameState.weather_timer = 0.0
			GameState.weather = _pick_weighted_weather(GameState.weather)
			var w_def: Dictionary = GameData.WEATHER_TYPES[GameState.weather]
			GameState.weather_duration = float(w_def.get("fixedDuration", randf_range(20.0, 35.0)))

	if GameState.weather == "acid_rain":
		GameState.acid_rain_tick += dt
		while GameState.acid_rain_tick >= 1.0:
			GameState.acid_rain_tick -= 1.0
			for p in plants:
				p["hp"] -= 100.0
			for z in zombies:
				z["hp"] -= 100.0
	else:
		GameState.acid_rain_tick = 0.0

func _pick_weighted_weather(exclude: String) -> String:
	var total := 0.0
	for entry in GameData.WEATHER_POOL:
		if entry["key"] != exclude:
			total += float(entry["weight"])
	var r := randf() * total
	var acc := 0.0
	for entry in GameData.WEATHER_POOL:
		if entry["key"] != exclude:
			acc += float(entry["weight"])
			if r <= acc:
				return str(entry["key"])
	return "sunny"

func _update_plants(dt: float) -> void:
	if GameState.meltdown_window_timer > 0.0:
		GameState.meltdown_window_timer -= dt
		if GameState.meltdown_window_timer <= 0.0:
			GameState.meltdown_window_timer = 0.0
			GameState.meltdown_count = 0

	var boosters: Array[Dictionary] = []
	for b in plants:
		if (b["key"] == "desert_eagle" or b["key"] == "golden_deagle") and b["hp"] > 0.0:
			boosters.append(b)

	var solar_mult := get_solar_multiplier()
	var solar_tech := 1.0 + 0.08 * float(GameState.get_tech_level("solar_eff"))
	var mun_tech := 1.0 + 0.08 * float(GameState.get_tech_level("munitions"))
	var heat_tech := maxf(0.3, 1.0 - 0.10 * float(GameState.get_tech_level("cryo_cooling")))
	var meltdown_radius := 0.0

	for i in range(plants.size() - 1, -1, -1):
		var p: Dictionary = plants[i]
		var def: Dictionary = GameData.plants.get(p["key"], {})
		if def.is_empty():
			plants.remove_at(i)
			continue

		# Booster check
		var is_boosted := false
		var best_booster: Dictionary = {}
		for b in boosters:
			if b != p and b.get("owner", "player") == p.get("owner", "player"):
				var same_type: bool = bool(def.get("isBooster", false)) and (b["key"] == p["key"])
				if not same_type:
					var b_def: Dictionary = GameData.plants[b["key"]]
					var rng := float(b_def.get("boosterRange", 3.5))
					var dist := Vector2(b["col"] - p["col"], b["row"] - p["row"]).length()
					if dist <= rng:
						is_boosted = true
						if best_booster.is_empty() or float(b_def.get("buffDamage", 0.0)) > float(best_booster.get("buffDamage", 0.0)):
							best_booster = b_def
		p["boosterBuffed"] = is_boosted

		var base_max := float(p.get("baseMaxHp", def.get("hp", 100)))
		p["baseMaxHp"] = base_max
		if is_boosted and not best_booster.is_empty():
			var hp_buff := float(best_booster.get("buffHP", 0.10))
			var target_max := floorf(base_max * (1.0 + hp_buff) + 0.5)
			if not bool(p.get("boosterHpApplied", false)):
				p["boosterHpApplied"] = true
				p["maxhp"] = target_max
				p["hp"] = minf(target_max, float(p["hp"]) + (target_max - base_max))
			else:
				p["maxhp"] = target_max
		else:
			if bool(p.get("boosterHpApplied", false)):
				p["boosterHpApplied"] = false
				p["maxhp"] = base_max
				p["hp"] = minf(base_max, float(p["hp"]))
			else:
				p["maxhp"] = base_max

		var cd_bonus := absf(float(best_booster.get("buffCooldown", 0.0))) if (is_boosted and not best_booster.is_empty()) else 0.0
		var time_mult := 1.0 / maxf(0.1, 1.0 - cd_bonus)
		var p_dt := dt * time_mult
		p["timer"] = float(p.get("timer", 0.0)) + p_dt
		var dmg_mult := ((1.0 + float(best_booster.get("buffDamage", 0.05))) if (is_boosted and not best_booster.is_empty()) else 1.0) * mun_tech

		var k: String = p["key"]
		if k == "solar":
			if p["timer"] >= float(def["produceInterval"]):
				p["timer"] = 0.0
				if solar_mult > 0.0:
					var pos := grid.cell_to_pixel(p["col"], p["row"])
					var val := maxi(1, int(floor(float(def["sunValue"]) * solar_mult * solar_tech + 0.5)))
					suns.append({"x": pos.x, "y": pos.y - 20.0, "targetY": pos.y - 20.0, "vy": 0.0, "value": val, "life": 8.0, "falling": false, "owner": p.get("owner", "player")})
		elif bool(def.get("isReactor", false)):
			if float(p.get("heat", 0.0)) >= float(def["maxHeat"]):
				var pos := grid.cell_to_pixel(p["col"], p["row"])
				var blast_r := float(def.get("explosionRadius", 1.5))
				var blast_d := float(def.get("explosionDamage", 5000))
				for z in zombies:
					var zc := int(floor((z["x"] - grid.grid_x) / grid.cell)) + 1
					if Vector2(zc - p["col"], z["row"] - p["row"]).length() <= blast_r:
						z["hp"] -= blast_d
				for pl in plants:
					if Vector2(pl["col"] - p["col"], pl["row"] - p["row"]).length() <= blast_r:
						pl["hp"] -= blast_d
						if pl != p and bool(GameData.plants.get(pl["key"], {}).get("isReactor", false)):
							pl["heat"] = float(GameData.plants[pl["key"]]["maxHeat"])
				var vis_r := float(def.get("explosionVisualRadius", 120.0))
				var dur := float(def.get("explosionDuration", 0.8))
				explosions.append({"x": pos.x, "y": pos.y, "radius": vis_r, "timer": dur, "duration": dur})
				meltdown_radius = maxf(meltdown_radius, vis_r)
				AudioMgr.play_sound("m202_boom")
				if bool(def.get("causesRadiation", false)):
					contaminate(p["col"], p["row"], float(def.get("radiationRadius", blast_r)), float(def.get("radiationDuration", 30.0)), float(def.get("radiationDps", 40.0)))
					if GameState.weather == "storm":
						force_acid_rain()
				p["hp"] = 0.0
				GameState.meltdown_count += 1
				GameState.meltdown_window_timer = 2.0
				if GameState.meltdown_count >= 2:
					force_acid_rain()
					GameState.meltdown_count = 0
					GameState.meltdown_window_timer = 0.0
			else:
				var total_cool := float(def.get("cooling", 2.0))
				for op in plants:
					if op["key"] == "emergency_water" and float(op.get("waterCapacity", 0.0)) > 0.0:
						if Vector2(op["col"] - p["col"], op["row"] - p["row"]).length() <= float(op.get("range", 2.0)):
							total_cool += float(op.get("cooling", 15.0))
				if float(p.get("heat", 0.0)) > 0.0:
					p["heat"] = maxf(0.0, float(p["heat"]) - total_cool * dt)
				if p["timer"] >= float(def["produceInterval"]):
					p["timer"] = 0.0
					var pos := grid.cell_to_pixel(p["col"], p["row"])
					var r_val := maxi(1, int(floor(float(def["sunValue"]) * solar_tech + 0.5)))
					suns.append({"x": pos.x, "y": pos.y - 20.0, "targetY": pos.y - 20.0, "vy": 0.0, "value": r_val, "life": 8.0, "falling": false, "owner": p.get("owner", "player")})
					p["heat"] = minf(float(def["maxHeat"]), float(p.get("heat", 0.0)) + float(def["heatPerProduction"]) * heat_tech)
		elif k == "emergency_water":
			if float(p.get("waterCapacity", 0.0)) > 0.0:
				p["waterCapacity"] = maxf(0.0, float(p["waterCapacity"]) - float(def.get("consume", 1.0)) * dt)
				decontaminate(p["col"], p["row"], float(def.get("range", 2.0)))
			elif float(p.get("refillTimer", 0.0)) > 0.0:
				p["refillTimer"] -= p_dt
				if p["refillTimer"] <= 0.0:
					p["refillTimer"] = 0.0
					p["waterCapacity"] = float(def.get("waterCapacity", 100.0))
			else:
				p["refillTimer"] = float(def.get("refillTime", 15.0))
		elif k == "infi_wall":
			var rps := float(def.get("regenPerSecond", 25.0))
			if p["hp"] < p["maxhp"]:
				p["hp"] = minf(p["maxhp"], p["hp"] + rps * dt)
			var smax := float(p.get("shieldMax", def.get("shieldMax", 25000.0)))
			var shp := float(p.get("shieldHp", 0.0))
			if shp < smax:
				var shield_rps := maxf(rps * 10.0, smax * 0.02)
				p["shieldHp"] = minf(smax, shp + shield_rps * dt)
		elif k == "laser_gun":
			_update_laser_gun(p, def, dt, p_dt, dmg_mult)
		elif k == "ice_gun":
			if p["timer"] >= float(def.get("shootInterval", 0.2)):
				if _has_zombie_in_row(p["row"], p["col"]):
					p["timer"] = 0.0
					var pos := grid.cell_to_pixel(p["col"], p["row"])
					projectiles.append({
						"x": pos.x + 24.0, "y": pos.y, "row": p["row"],
						"dmg": floorf(float(def["damage"]) * dmg_mult + 0.5),
						"speed": 750.0, "isIceGun": true,
						"slowAmount": float(def.get("slowAmount", 0.40)),
						"slowDuration": float(def.get("slowDuration", 3.5)),
					})
					p["shootPose"] = 0.12
					AudioMgr.play_sound("ice_gun")
		elif k == "desert_eagle" or k == "golden_deagle" or k == "soviet_commander":
			_update_mag_shooter(p, def, p_dt, dmg_mult, k)
		elif k == "sniper":
			_update_sniper(p, def, p_dt, dmg_mult)
		elif k == "m202":
			_update_m202(p, def, p_dt, dmg_mult)
		elif k == "m1" or k == "cannon":
			if p["timer"] >= float(def["shootInterval"]):
				if _has_zombie_in_row(p["row"], p["col"]):
					p["timer"] = 0.0
					var pos := grid.cell_to_pixel(p["col"], p["row"])
					if k == "cannon":
						projectiles.append({"x": pos.x + 20.0, "y": pos.y, "row": p["row"], "dmg": floorf(float(def["damage"]) * dmg_mult + 0.5), "speed": 180.0, "isCannon": true, "aoeRadius": float(def.get("aoeRadius", 1.5))})
						p["shootPose"] = 0.48
						AudioMgr.play_sound("cannon")
					else:
						projectiles.append({"x": pos.x + 20.0, "y": pos.y, "row": p["row"], "dmg": floorf(float(def["damage"]) * dmg_mult + 0.5), "speed": 260.0})
						p["shootPose"] = 0.18
						AudioMgr.play_sound("m1")

		if float(p.get("shootPose", 0.0)) > 0.0:
			p["shootPose"] = maxf(0.0, float(p["shootPose"]) - dt)

		if k == "laser_gun" and bool(p.get("autoRetreat", false)):
			var refund := int(def.get("refundSun", 1750))
			GameState.sun += refund
			add_message("Laser Gun auto-retreated! +%d Sun refunded." % refund)
			plants.remove_at(i)
		elif p["hp"] <= 0.0:
			plants.remove_at(i)

	if meltdown_radius > 0.0 and GameState.screen_shake_enabled:
		shake_intensity = maxf(shake_intensity, minf(30.0, meltdown_radius / 40.0))
		shake_timer = maxf(shake_timer, minf(1.5, 0.3 + meltdown_radius / 1200.0))

func _has_zombie_in_row(row: int, col: int) -> bool:
	if row < 0 or row >= _row_max_zombie_x.size():
		return false
	var min_x := grid.grid_x + float(col - 1) * grid.cell
	return _row_max_zombie_x[row] > min_x

func _update_mag_shooter(p: Dictionary, def: Dictionary, p_dt: float, dmg_mult: float, key: String) -> void:
	if float(p.get("reloadTimer", 0.0)) > 0.0:
		p["reloading"] = true
		p["reloadTimer"] -= p_dt
		if p["reloadTimer"] <= 0.0:
			p["reloadTimer"] = 0.0
			p["magazine"] = int(def["magazine"])
			p["reloading"] = false
	elif int(p.get("magazine", 0)) > 0:
		p["reloading"] = false
		if float(p.get("shotCooldown", 0.0)) > 0.0:
			p["shotCooldown"] -= p_dt
		elif _has_zombie_in_row(p["row"], p["col"]):
			p["magazine"] -= 1
			var pos := grid.cell_to_pixel(p["col"], p["row"])
			if key == "golden_deagle":
				projectiles.append({
					"x": pos.x + 20.0, "y": pos.y, "row": p["row"],
					"dmg": floorf(float(def["damage"]) * dmg_mult + 0.5),
					"speed": 800.0, "isGoldenDeagle": true,
					"pierceCount": int(def.get("pierceCount", 5)), "hitZombies": [],
				})
				p["shootPose"] = 0.15
			else:
				projectiles.append({
					"x": pos.x + 20.0, "y": pos.y, "row": p["row"],
					"dmg": floorf(float(def["damage"]) * dmg_mult + 0.5),
					"speed": 620.0, "isDesertEagle": true,
				})
				p["shootPose"] = 0.18
			AudioMgr.play_sound("desert_eagle")
			if p["magazine"] <= 0:
				p["reloadTimer"] = float(def["reloadTime"])
				p["reloading"] = true
			else:
				p["shotCooldown"] = float(def["shotInterval"])

func _update_sniper(p: Dictionary, def: Dictionary, p_dt: float, dmg_mult: float) -> void:
	if float(p.get("reloadTimer", 0.0)) > 0.0:
		p["reloadTimer"] -= p_dt
		if p["reloadTimer"] <= 0.0:
			p["reloadTimer"] = 0.0
			p["magazine"] = int(def["magazine"])
	elif int(p.get("magazine", 0)) > 0:
		if float(p.get("shotCooldown", 0.0)) > 0.0:
			p["shotCooldown"] -= p_dt
		else:
			var r_range := int(def.get("rowRange", 1))
			var search_rows: Array[int] = [p["row"]]
			if p["row"] + 1 <= mini(grid.rows, p["row"] + r_range):
				search_rows.append(p["row"] + 1)
			if p["row"] - 1 >= maxi(1, p["row"] - r_range):
				search_rows.append(p["row"] - 1)
			var target_row := -1
			for r in search_rows:
				if _has_zombie_in_row(r, p["col"]):
					target_row = r
					break
			if target_row > 0:
				var pos := grid.cell_to_pixel(p["col"], p["row"])
				var target_y := grid.cell_to_pixel(p["col"], target_row).y
				p["magazine"] -= 1
				projectiles.append({
					"x": pos.x + 20.0, "y": pos.y, "targetY": target_y, "row": target_row,
					"dmg": floorf(float(def["damage"]) * dmg_mult + 0.5),
					"speed": 500.0, "isSniper": true, "penetrate": int(def.get("penetrate", 3)), "hitZombies": [],
				})
				p["shootPose"] = 0.18
				AudioMgr.play_sound("sniper")
				if p["magazine"] <= 0:
					p["reloadTimer"] = float(def["reloadTime"])
				else:
					p["shotCooldown"] = float(def["shotInterval"])

func _update_m202(p: Dictionary, def: Dictionary, p_dt: float, dmg_mult: float) -> void:
	if float(p.get("reloadTimer", 0.0)) > 0.0:
		p["reloadTimer"] -= p_dt
		if p["reloadTimer"] <= 0.0:
			p["reloadTimer"] = 0.0
			p["magazine"] = int(def["rockets"])
	elif int(p.get("magazine", 0)) > 0:
		if float(p.get("shotCooldown", 0.0)) > 0.0:
			p["shotCooldown"] -= p_dt
		else:
			var half := int(floor(float(def.get("rowSupport", 3)) / 2.0))
			var min_r := maxi(1, p["row"] - half)
			var max_r := mini(grid.rows, p["row"] + half)
			var target_row := -1
			for r in range(min_r, max_r + 1):
				if _has_zombie_in_row(r, p["col"]):
					target_row = r
					break
			if target_row > 0:
				var pos := grid.cell_to_pixel(p["col"], target_row)
				p["magazine"] -= 1
				projectiles.append({
					"x": pos.x + 20.0, "y": pos.y, "row": target_row,
					"dmg": floorf(float(def["damage"]) * dmg_mult + 0.5),
					"speed": 420.0, "isM202": true, "blastRadius": float(def.get("splashRadius", 100.0)),
				})
				p["shootPose"] = 0.18
				AudioMgr.play_sound("m202_launch")
				if p["magazine"] <= 0:
					p["reloadTimer"] = float(def["reloadTime"])
				else:
					p["shotCooldown"] = float(def.get("shotInterval", 1.8))

func _update_laser_gun(p: Dictionary, def: Dictionary, dt: float, p_dt: float, dmg_mult: float) -> void:
	p["regenTimer"] = float(p.get("regenTimer", 0.0)) + dt
	if p["regenTimer"] >= float(def.get("regenInterval", 3.0)):
		p["regenTimer"] -= float(def.get("regenInterval", 3.0))
		if p["hp"] < p["maxhp"]:
			p["hp"] = minf(p["maxhp"], p["hp"] + float(def["hp"]) * float(def.get("regenPercent", 0.14)))

	p["auraHealTimer"] = float(p.get("auraHealTimer", 0.0)) + dt
	if p["auraHealTimer"] >= 1.0:
		p["auraHealTimer"] = 0.0
		for op in plants:
			if op != p and op["hp"] < op["maxhp"]:
				if Vector2(op["col"] - p["col"], op["row"] - p["row"]).length() <= float(def.get("auraRange", 2.0)):
					op["hp"] = minf(op["maxhp"], op["hp"] + float(def.get("auraHealPerSecond", 15.0)))

	if p["hp"] / p["maxhp"] < float(def.get("lockdownThreshold", 0.01)):
		if float(p.get("lockdownCooldownTimer", 0.0)) <= 0.0 and not bool(p.get("lockdownActive", false)):
			p["lockdownActive"] = true
			p["lockdownTimer"] = float(def.get("lockdownDuration", 15.0))
			p["lockdownCooldownTimer"] = float(def.get("lockdownCooldown", 90.0))

	if bool(p.get("lockdownActive", false)):
		p["lockdownTimer"] -= dt
		p["hp"] = maxf(1.0, p["hp"])
		if p["lockdownTimer"] <= 0.0:
			p["lockdownActive"] = false
			p["lockdownTimer"] = 0.0
			if p["hp"] < p["maxhp"]:
				p["autoRetreat"] = true

	if float(p.get("lockdownCooldownTimer", 0.0)) > 0.0:
		p["lockdownCooldownTimer"] -= dt

	if float(p.get("reloadTimer", 0.0)) > 0.0:
		p["reloadTimer"] -= p_dt
		if p["reloadTimer"] <= 0.0:
			p["reloadTimer"] = 0.0
			p["magazine"] = 1
	elif int(p.get("magazine", 0)) > 0:
		var min_x := grid.grid_x + float(p["col"] - 1) * grid.cell
		if _has_zombie_in_row(p["row"], p["col"]):
			p["magazine"] = 0
			p["reloadTimer"] = float(def["reloadTime"])
			var beam_dmg := floorf(float(def["damage"]) * dmg_mult + 0.5)
			for z in zombies:
				if z["row"] == p["row"] and z["x"] >= min_x:
					z["hp"] -= beam_dmg
					var zy := grid.cell_to_pixel(1, z["row"]).y
					explosions.append({"x": z["x"], "y": zy, "radius": 22.0, "timer": 0.35, "duration": 0.35})
			p["shootPose"] = float(def.get("beamDuration", 2.0))
			AudioMgr.play_sound("laser_gun")

func _find_zombies_in_sweep(row: int, x0: float, x1: float, margin: float) -> Array[Dictionary]:
	var lo := minf(x0, x1) - margin
	var hi := maxf(x0, x1) + margin
	var hits: Array[Dictionary] = []
	var row_list: Array = _zombies_by_row.get(row, [])
	for z in row_list:
		if z["hp"] > 0.0 and float(z["x"]) >= lo and float(z["x"]) <= hi:
			hits.append(z)
	if hits.size() > 1:
		hits.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["x"]) < float(b["x"]))
	return hits

func _update_projectiles(dt: float) -> void:
	for i in range(projectiles.size() - 1, -1, -1):
		var pr: Dictionary = projectiles[i]
		var prev_x := float(pr["x"])
		pr["x"] = prev_x + float(pr["speed"]) * dt
		var cur_x := float(pr["x"])
		var hit := false

		if bool(pr.get("isCannon", false)):
			var hits := _find_zombies_in_sweep(pr["row"], prev_x, cur_x, 20.0)
			if not hits.is_empty():
				var z: Dictionary = hits[0]
				var zy := grid.cell_to_pixel(1, z["row"]).y
				apply_aoe_damage(z["x"], zy, float(pr["aoeRadius"]), float(pr["dmg"]))
				explosions.append({"x": z["x"], "y": zy, "radius": float(pr["aoeRadius"]) * grid.cell, "timer": 0.4, "duration": 0.4})
				hit = true
			elif cur_x > grid.grid_x + grid.grid_w + 40.0:
				var zy := grid.cell_to_pixel(1, pr["row"]).y
				apply_aoe_damage(cur_x, zy, float(pr["aoeRadius"]), float(pr["dmg"]))
				explosions.append({"x": cur_x, "y": zy, "radius": float(pr["aoeRadius"]) * grid.cell, "timer": 0.4, "duration": 0.4})
				hit = true
		elif bool(pr.get("isM202", false)):
			var hits := _find_zombies_in_sweep(pr["row"], prev_x, cur_x, 18.0)
			if not hits.is_empty():
				var z: Dictionary = hits[0]
				var zy := grid.cell_to_pixel(1, z["row"]).y
				apply_aoe_damage(z["x"], zy, float(pr["blastRadius"]) / grid.cell, float(pr["dmg"]))
				explosions.append({"x": z["x"], "y": zy, "radius": float(pr["blastRadius"]), "timer": 0.45, "duration": 0.45})
				AudioMgr.play_sound("m202_boom")
				hit = true
			elif cur_x > grid.grid_x + grid.grid_w + 40.0:
				var zy := grid.cell_to_pixel(1, pr["row"]).y
				apply_aoe_damage(cur_x, zy, float(pr["blastRadius"]) / grid.cell, float(pr["dmg"]))
				explosions.append({"x": cur_x, "y": zy, "radius": float(pr["blastRadius"]), "timer": 0.45, "duration": 0.45})
				AudioMgr.play_sound("m202_boom")
				hit = true
		elif bool(pr.get("isSniper", false)) or bool(pr.get("isGoldenDeagle", false)):
			if pr.has("targetY"):
				var diff_y := float(pr["targetY"]) - float(pr["y"])
				if absf(diff_y) > 1.0:
					pr["y"] += (1.0 if diff_y > 0.0 else -1.0) * float(pr["speed"]) * dt * 0.6
				else:
					pr["y"] = float(pr["targetY"])
			var hit_list: Array = pr["hitZombies"]
			var max_p := int(pr.get("penetrate", pr.get("pierceCount", 3)))
			for z in _find_zombies_in_sweep(pr["row"], prev_x, cur_x, 20.0):
				var zid := int(z.get("id", 0))
				if not hit_list.has(zid):
					var dmg := float(pr["dmg"])
					if float(z.get("energyShield", 0.0)) > 0.0:
						dmg *= (1.0 - float(z["energyShield"]))
					z["hp"] -= dmg
					hit_list.append(zid)
					var zy := grid.cell_to_pixel(1, z["row"]).y
					explosions.append({"x": z["x"], "y": zy, "radius": 10.0, "timer": 0.16, "duration": 0.16, "isGolden": bool(pr.get("isGoldenDeagle", false))})
					if hit_list.size() >= max_p:
						hit = true
						break
			if cur_x > grid.grid_x + grid.grid_w + 40.0:
				hit = true
		elif bool(pr.get("isIceGun", false)):
			var hits := _find_zombies_in_sweep(pr["row"], prev_x, cur_x, 20.0)
			if not hits.is_empty():
				var z: Dictionary = hits[0]
				var dmg := float(pr["dmg"])
				if float(z.get("energyShield", 0.0)) > 0.0:
					dmg *= (1.0 - float(z["energyShield"]))
				z["hp"] -= dmg
				z["slowFactor"] = minf(float(z.get("slowFactor", 1.0)), 1.0 - float(pr.get("slowAmount", 0.40)))
				z["slowTimer"] = maxf(float(z.get("slowTimer", 0.0)), float(pr.get("slowDuration", 3.5)))
				var zy := grid.cell_to_pixel(1, z["row"]).y
				explosions.append({"x": z["x"], "y": zy, "radius": 16.0, "timer": 0.25, "duration": 0.25, "isIce": true})
				hit = true
			elif cur_x > grid.grid_x + grid.grid_w + 40.0:
				hit = true
		else:
			var hits := _find_zombies_in_sweep(pr["row"], prev_x, cur_x, 18.0)
			if not hits.is_empty():
				var z: Dictionary = hits[0]
				var dmg := float(pr["dmg"])
				if float(z.get("energyShield", 0.0)) > 0.0:
					dmg *= (1.0 - float(z["energyShield"]))
				z["hp"] -= dmg
				hit = true
			elif cur_x > grid.grid_x + grid.grid_w + 40.0:
				hit = true

		if hit:
			projectiles.remove_at(i)

func apply_aoe_damage(x: float, y: float, radius_cells: float, damage: float) -> void:
	var radius_px := radius_cells * grid.cell
	for z in zombies:
		var zy := grid.cell_to_pixel(1, z["row"]).y
		if Vector2(z["x"] - x, zy - y).length() <= radius_px:
			var dmg := damage
			if float(z.get("energyShield", 0.0)) > 0.0:
				dmg *= (1.0 - float(z["energyShield"]))
			z["hp"] -= dmg

func _update_explosions(dt: float) -> void:
	for i in range(explosions.size() - 1, -1, -1):
		explosions[i]["timer"] -= dt
		if explosions[i]["timer"] <= 0.0:
			explosions.remove_at(i)

func _update_summon_effects(dt: float) -> void:
	for i in range(summon_effects.size() - 1, -1, -1):
		summon_effects[i]["timer"] -= dt
		if summon_effects[i]["timer"] <= 0.0:
			summon_effects.remove_at(i)

func _update_orbital_strikes(dt: float) -> void:
	for i in range(orbital_strikes.size() - 1, -1, -1):
		var s: Dictionary = orbital_strikes[i]
		if s["phase"] == "warning":
			s["timer"] -= dt
			if s["timer"] <= 0.0:
				for z in zombies:
					if abs(z["row"] - s["row"]) <= int(s["radius"]):
						var zc := int(floor((z["x"] - grid.grid_x) / grid.cell)) + 1
						if abs(zc - s["col"]) <= int(s["radius"]):
							z["hp"] -= float(s["damage"])
				explosions.append({"x": s["x"], "y": s["y"], "radius": 140.0, "timer": 0.9, "duration": 0.9})
				AudioMgr.play_sound("m202_boom")
				if bool(s.get("causesRadiation", false)):
					contaminate(s["col"], s["row"], float(s["radiationRadius"]), float(s["radiationDuration"]), float(s["radiationDps"]))
				s["phase"] = "beam"
				s["timer"] = float(s["beamDuration"])
				if GameState.screen_shake_enabled:
					shake_intensity = maxf(shake_intensity, 25.0)
					shake_timer = maxf(shake_timer, 1.1)
		elif s["phase"] == "beam":
			s["timer"] -= dt
			if s["timer"] <= 0.0:
				orbital_strikes.remove_at(i)

func contaminate(c_col: int, c_row: int, radius_cells: float, duration: float, dps: float) -> void:
	for r in range(1, grid.rows + 1):
		for c in range(1, grid.cols + 1):
			if Vector2(c - c_col, r - c_row).length() <= radius_cells:
				var k := "%d_%d" % [c, r]
				if not radiation_zones.has(k) or float(radiation_zones[k]["timer"]) < duration:
					radiation_zones[k] = {"col": c, "row": r, "timer": duration, "duration": duration, "dps": dps}

func decontaminate(c_col: int, c_row: int, radius_cells: float) -> void:
	for k in radiation_zones.keys():
		var z: Dictionary = radiation_zones[k]
		if Vector2(z["col"] - c_col, z["row"] - c_row).length() <= radius_cells:
			radiation_zones.erase(k)

func _update_radiation(dt: float) -> void:
	for k in radiation_zones.keys():
		radiation_zones[k]["timer"] -= dt
		if radiation_zones[k]["timer"] <= 0.0:
			radiation_zones.erase(k)
	for z in zombies:
		var zc := int(floor((z["x"] - grid.grid_x) / grid.cell)) + 1
		var k := "%d_%d" % [zc, z["row"]]
		if radiation_zones.has(k):
			if bool(z.get("isIrradiated", false)):
				z["hp"] = minf(z["maxhp"], z["hp"] + 25.0 * dt)
			else:
				z["hp"] -= float(radiation_zones[k]["dps"]) * dt

func _update_soviet_buildings(dt: float) -> void:
	for p in plants:
		if p["hp"] <= 0.0:
			continue
		var b_dt := (1.05263 if bool(p.get("boosterBuffed", false)) else 1.0) * dt
		if p["key"] == "soviet_barracks":
			p["trainTimer"] = float(p.get("trainTimer", 0.0)) + b_dt
			var interval := float(GameData.plants["soviet_barracks"].get("trainInterval", 10.0))
			if p["trainTimer"] >= interval:
				p["trainTimer"] = 0.0
				var pos := grid.cell_to_pixel(p["col"], p["row"])
				_spawn_soviet_unit("soviet_infantry", p["row"], p["col"], pos.x + grid.cell * 0.4, pos.y, p.get("owner", "player"))
				AudioMgr.play_sound("voice_units_ready")
				if p.get("owner", "player") == "player":
					add_message("Soviet Conscript deployed!")
		elif p["key"] == "soviet_war_factory":
			p["trainTimer"] = float(p.get("trainTimer", 0.0)) + b_dt
			var def: Dictionary = GameData.plants["soviet_war_factory"]
			var interval := float(def.get("trainInterval", 18.0))
			if p["trainTimer"] >= interval:
				p["trainTimer"] = 0.0
				var pool: Array = def.get("spawnPool", ["soviet_tank"])
				var kind: String = pool[randi() % pool.size()]
				var pos := grid.cell_to_pixel(p["col"], p["row"])
				_spawn_soviet_unit(kind, p["row"], p["col"], pos.x + grid.cell * 0.4, pos.y, p.get("owner", "player"))
				AudioMgr.play_sound("voice_units_ready")
				if p.get("owner", "player") == "player":
					add_message("%s deployed!" % str(GameData.SOVIET_UNITS[kind]["name"]))

func _spawn_soviet_unit(kind: String, row: int, col: int, sx: float, sy: float, owner: String) -> void:
	var def: Dictionary = GameData.SOVIET_UNITS.get(kind, {})
	if def.is_empty():
		return
	var hp_mult := 1.0 + 0.10 * float(GameState.get_tech_level("armor_tech"))
	var mun_mult := 1.0 + 0.08 * float(GameState.get_tech_level("munitions"))
	var s_hp := floorf(float(def["hp"]) * hp_mult)
	soviet_units.append({
		"kind": kind, "row": row, "col": col, "x": sx, "y": sy,
		"hp": s_hp, "maxhp": s_hp, "baseMaxHp": s_hp,
		"damage": floorf(float(def["damage"]) * mun_mult), "speed": float(def["speed"]),
		"attackRange": float(def["attackRange"]), "attackInterval": float(def["attackInterval"]),
		"attackTimer": 0.0, "shootPose": 0.0, "state": "moving",
		"aoeRadius": float(def.get("aoeRadius", 0.0)), "owner": owner,
		"buffed": false, "boosterBuffed": false,
	})

func _update_tesla_coils(dt: float) -> void:
	var mun_mult := 1.0 + 0.08 * float(GameState.get_tech_level("munitions"))
	for p in plants:
		if p["key"] == "soviet_tesla_coil" and p["hp"] > 0.0:
			var def: Dictionary = GameData.plants["soviet_tesla_coil"]
			var t_dt := (1.05263 if bool(p.get("boosterBuffed", false)) else 1.0) * dt
			var t_dmg := floorf(float(def["damage"]) * (1.05 if bool(p.get("boosterBuffed", false)) else 1.0) * mun_mult + 0.5)
			p["zapTimer"] = float(p.get("zapTimer", 0.0)) + t_dt
			if p["zapTimer"] >= float(def.get("zapInterval", 2.5)):
				var p_pos := grid.cell_to_pixel(p["col"], p["row"])
				var max_px := float(def.get("zapRange", 3.2)) * grid.cell
				var primary: Dictionary = {}
				var min_d := INF
				for z in zombies:
					if z["hp"] <= 0.0:
						continue
					var zy := grid.cell_to_pixel(1, z["row"]).y
					var d := Vector2(z["x"] - p_pos.x, zy - p_pos.y).length()
					if d <= max_px and d < min_d:
						min_d = d
						primary = z
				if not primary.is_empty():
					p["zapTimer"] = 0.0
					var pzy := grid.cell_to_pixel(1, primary["row"]).y
					primary["hp"] -= t_dmg
					var chain_list: Array[Vector2] = [Vector2(primary["x"], pzy)]
					var max_chain := int(def.get("chainTargets", 2))
					for oz in zombies:
						if oz != primary and oz["hp"] > 0.0 and chain_list.size() <= max_chain:
							var ozy := grid.cell_to_pixel(1, oz["row"]).y
							if Vector2(oz["x"] - primary["x"], ozy - pzy).length() <= 2.2 * grid.cell:
								oz["hp"] -= t_dmg * 0.6
								chain_list.append(Vector2(oz["x"], ozy))
					tesla_bolts.append({"start": Vector2(p_pos.x, p_pos.y - 16.0), "targets": chain_list, "timer": 0.35, "duration": 0.35})
					AudioMgr.play_sound("m202_launch")

func _update_soviet_units(dt: float) -> void:
	for i in range(soviet_units.size() - 1, -1, -1):
		var u: Dictionary = soviet_units[i]
		var mults := _apply_commander_buff(u)
		var dmg_m: float = mults[0]
		var spd_m: float = mults[1]
		var atk_m: float = mults[2]

		var target: Dictionary = {}
		var min_d := INF
		for z in zombies:
			if z["row"] == u["row"] and z["x"] >= u["x"] and z["hp"] > 0.0:
				var d := float(z["x"] - u["x"])
				if d < min_d:
					min_d = d
					target = z

		if not target.is_empty() and min_d <= float(u["attackRange"]):
			u["state"] = "attacking"
			u["attackTimer"] += dt * atk_m
			if u["attackTimer"] >= float(u["attackInterval"]):
				u["attackTimer"] = 0.0
				u["shootPose"] = 0.2
				var k: String = u["kind"]
				var zy := grid.cell_to_pixel(1, u["row"]).y
				if k == "soviet_tank" or k == "boom_airship" or k == "rocket_launcher":
					var r := float(u.get("aoeRadius", 1.0))
					apply_aoe_damage(target["x"], zy, r, float(u["damage"]) * dmg_m)
					explosions.append({"x": target["x"], "y": zy, "radius": r * grid.cell, "timer": 0.38, "duration": 0.38})
					AudioMgr.play_sound("cannon")
				elif k == "tesla_tank":
					target["hp"] -= float(u["damage"]) * dmg_m
					var chained := 0
					for z2 in zombies:
						if z2 != target and z2["hp"] > 0.0 and abs(z2["row"] - u["row"]) <= 1 and absf(z2["x"] - target["x"]) <= 120.0:
							z2["hp"] -= float(u["damage"]) * dmg_m * 0.6
							chained += 1
							if chained >= 2:
								break
					explosions.append({"x": target["x"], "y": u["y"], "radius": 16.0, "timer": 0.20, "duration": 0.20})
					AudioMgr.play_sound("laser_gun")
				else:
					target["hp"] -= float(u["damage"]) * dmg_m
					explosions.append({"x": target["x"], "y": u["y"], "radius": 8.0, "timer": 0.12, "duration": 0.12})
					AudioMgr.play_sound("desert_eagle")
		else:
			u["state"] = "moving"
			u["x"] += float(u["speed"]) * spd_m * dt

		if float(u.get("shootPose", 0.0)) > 0.0:
			u["shootPose"] = maxf(0.0, float(u["shootPose"]) - dt)

		if u["hp"] <= 0.0 or u["x"] > grid.grid_x + grid.grid_w + 80.0:
			soviet_units.remove_at(i)

func _apply_commander_buff(u: Dictionary) -> Array[float]:
	var has_cmd := false
	var has_booster := false
	var cmd_def: Dictionary = GameData.plants["soviet_commander"]
	var b_def: Dictionary = GameData.plants["desert_eagle"]
	for p in plants:
		if p["hp"] > 0.0 and p.get("owner", "player") == u.get("owner", "player"):
			if p["key"] == "soviet_commander" and not has_cmd:
				var cp := grid.cell_to_pixel(p["col"], p["row"])
				if Vector2(u["x"] - cp.x, u["y"] - cp.y).length() <= float(cmd_def.get("auraRange", 2.8)) * grid.cell:
					has_cmd = true
			elif p["key"] == "desert_eagle" and not has_booster:
				var bp := grid.cell_to_pixel(p["col"], p["row"])
				if Vector2(u["x"] - bp.x, u["y"] - bp.y).length() <= float(b_def.get("boosterRange", 3.5)) * grid.cell:
					has_booster = true
	var dmg_m := 1.0
	var spd_m := 1.0
	var atk_m := 1.0
	if has_cmd:
		dmg_m *= (1.0 + float(cmd_def.get("auraDmgBuff", 0.40)))
		spd_m *= (1.0 + float(cmd_def.get("auraSpeedBuff", 0.30)))
		atk_m *= (1.0 + float(cmd_def.get("auraSpeedBuff", 0.30)))
	if has_booster:
		dmg_m *= 1.05
		atk_m *= 1.05263
	u["buffed"] = has_cmd
	u["boosterBuffed"] = has_booster
	return [dmg_m, spd_m, atk_m]

var _next_zombie_id: int = 1

func create_zombie(kind: String, row: int, hp_mult: float = 1.0, dmg_mult: float = 1.0, spd_mult: float = 1.0, custom_x: float = -1.0, rising: bool = false) -> Dictionary:
	var t: Dictionary = GameData.ZOMBIES.get(kind, GameData.ZOMBIES["basic"])
	var zy := grid.cell_to_pixel(1, row).y
	var scaled_hp := floorf(float(t["hp"]) * hp_mult)
	var zx := custom_x if custom_x >= 0.0 else (grid.grid_x + grid.grid_w + 40.0)
	_next_zombie_id += 1
	return {
		"id": _next_zombie_id,
		"kind": kind, "row": row, "x": zx,
		"hp": scaled_hp, "maxhp": scaled_hp,
		"dmgMult": dmg_mult, "speedMult": spd_mult,
		"slowTimer": 0.0, "slowFactor": 1.0,
		"state": "walking", "biteTimer": 0.0,
		"isIrradiated": bool(t.get("isIrradiated", false)),
		"energyShield": float(t.get("energyShield", 0.0)),
		"vaulted": false, "enraged": false, "impThrown": false,
		"bossSummonTimer": 0.0, "bossPhase": "normal",
		"isRising": rising, "riseTimer": 0.5 if rising else 0.0, "riseY": zy + 40.0,
	}

func _update_zombies(dt: float) -> void:
	for i in range(zombies.size() - 1, -1, -1):
		var z: Dictionary = zombies[i]
		var t: Dictionary = GameData.ZOMBIES.get(z["kind"], GameData.ZOMBIES["basic"])

		if float(z.get("slowTimer", 0.0)) > 0.0:
			z["slowTimer"] -= dt
			if z["slowTimer"] <= 0.0:
				z["slowTimer"] = 0.0
				z["slowFactor"] = 1.0

		if bool(z.get("isRising", false)):
			z["riseTimer"] -= dt
			if z["riseTimer"] <= 0.0:
				z["isRising"] = false
				z["riseTimer"] = 0.0
			continue

		if z["hp"] <= 0.0:
			battle_stats["kills"] = int(battle_stats["kills"]) + 1
			battle_stats["damage_dealt"] = float(battle_stats["damage_dealt"]) + float(z.get("maxhp", 0.0))
			var zk: String = z["kind"]
			if zk == "boss" or zk == "boss_ultimate" or zk == "boss_irradiated":
				GameState.sun += 100
				add_message("Boss defeated! +100 Sun!")
				if GameState.game_mode == "missions":
					mission_script_state["bossKilled"] = true
			if GameState.game_mode == "missions":
				GameState.mission_kill_count += 1
			var reward := 5
			if zk == "boss" or zk == "boss_ultimate" or zk == "boss_irradiated":
				reward = 250
			elif zk == "gargantuar":
				reward = 60
			elif zk == "football" or zk == "cyborg" or zk == "zombie_irradiated":
				reward = 25
			elif zk == "bucket" or zk == "screen_door" or zk == "dancer":
				reward = 15
			elif zk == "cone" or zk == "newspaper" or zk == "imp":
				reward = 8
			GameState.add_coins(reward)
			zombies.remove_at(i)
			continue

		# Boss phases
		var k: String = z["kind"]
		var cur_spd := float(t["speed"])
		var cur_bite := float(t["bite"])
		var cur_bite_int := float(t["biteInterval"])
		if k == "boss" or k == "boss_ultimate" or k == "boss_irradiated":
			var ratio := float(z["hp"]) / float(z["maxhp"])
			var is_ult := (k == "boss_ultimate")
			var is_irr := (k == "boss_irradiated")
			if ratio <= 0.05:
				if z["bossPhase"] != "frenzy":
					z["bossPhase"] = "frenzy"
					add_message("BOSS IS ENRAGED!")
					AudioMgr.play_sound("boss_roar")
				cur_spd = 22.0 if is_irr else (24.0 if is_ult else 18.0)
				cur_bite = 1200.0 if is_irr else (1500.0 if is_ult else 1000.0)
				cur_bite_int = 0.35 if is_irr else (0.3 if is_ult else 0.4)
			elif ratio <= 0.40:
				if z["bossPhase"] != "cone_summon":
					z["bossPhase"] = "cone_summon"
					add_message("Boss unleashes horde!")
				z["bossSummonTimer"] += dt
				if z["bossSummonTimer"] >= (2.2 if is_irr else (2.0 if is_ult else 3.0)):
					z["bossSummonTimer"] = 0.0
					AudioMgr.play_sound("boss_roar")
					var by := grid.cell_to_pixel(1, z["row"]).y
					summon_effects.append({"x": z["x"], "y": by, "timer": 0.6, "duration": 0.6, "radius": 45.0})
					var sr := randi_range(1, grid.rows)
					zombies.append(create_zombie("zombie_irradiated" if is_irr else "cone", sr, 1.0, 1.0, 1.0, z["x"] - 50.0, true))
			elif ratio <= 0.70:
				if z["bossPhase"] != "basic_summon":
					z["bossPhase"] = "basic_summon"
					add_message("Boss starts summoning Zombies!")
				z["bossSummonTimer"] += dt
				if z["bossSummonTimer"] >= (2.8 if is_irr else (2.5 if is_ult else 4.0)):
					z["bossSummonTimer"] = 0.0
					AudioMgr.play_sound("boss_roar")
					var by := grid.cell_to_pixel(1, z["row"]).y
					summon_effects.append({"x": z["x"], "y": by, "timer": 0.5, "duration": 0.5, "radius": 40.0})
					var sr := randi_range(1, grid.rows)
					zombies.append(create_zombie("zombie_irradiated" if is_irr else "basic", sr, 1.0, 1.0, 1.0, z["x"] - 50.0, true))

		# Gargantuar Imp throw
		if k == "gargantuar" and not bool(z.get("impThrown", false)) and z["hp"] <= z["maxhp"] * 0.5:
			z["impThrown"] = true
			var imp_r := clampi(z["row"] + (1 if randf() < 0.5 else -1), 1, grid.rows)
			zombies.append(create_zombie("imp", imp_r, 1.0, 1.0, 1.0, maxf(grid.grid_x + 40.0, z["x"] - 60.0), true))
			add_message("Gargantuar throws an Imp!")

		# Newspaper enrage
		if k == "newspaper" and not bool(z.get("enraged", false)) and z["hp"] <= z["maxhp"] * 0.5:
			z["enraged"] = true
			add_message("Newspaper Zombie is ENRAGED!")
		if bool(z.get("enraged", false)):
			cur_spd = 40.0
			cur_bite = 45.0
			cur_bite_int = 0.4

		# Blocking Soviet Unit
		var blocked_by_unit := false
		for u in soviet_units:
			if u["row"] == z["row"] and u["hp"] > 0.0 and absf(z["x"] - u["x"]) <= 30.0:
				blocked_by_unit = true
				z["state"] = "eating"
				z["biteTimer"] += dt
				if z["biteTimer"] >= cur_bite_int:
					z["biteTimer"] = 0.0
					u["hp"] -= cur_bite * float(z.get("dmgMult", 1.0))
				break
		if blocked_by_unit:
			continue

		# Blocking Plant
		var col := int(floor((z["x"] - grid.grid_x) / grid.cell)) + 1
		var blocking = find_plant_at(col, z["row"])
		var eat_thresh := grid.cell * (1.0 if (k == "boss" or k == "boss_ultimate" or k == "boss_irradiated" or k == "gargantuar") else 0.8)

		if blocking != null and k == "pole_vault" and not bool(z.get("vaulted", false)):
			z["vaulted"] = true
			blocking = null
			z["x"] -= grid.cell

		if blocking != null and z["x"] - (grid.grid_x + float(col - 1) * grid.cell) <= eat_thresh:
			z["state"] = "eating"
			z["biteTimer"] += dt
			if z["biteTimer"] >= cur_bite_int:
				z["biteTimer"] = 0.0
				var dmg := cur_bite * float(z.get("dmgMult", 1.0))
				if blocking["key"] == "infi_wall" and float(blocking.get("shieldHp", 0.0)) > 0.0:
					blocking["shieldHp"] = maxf(0.0, float(blocking["shieldHp"]) - dmg)
				else:
					var b_def: Dictionary = GameData.plants.get(blocking["key"], {})
					if b_def.has("armor"):
						dmg *= (1.0 - float(b_def["armor"]))
					if blocking["key"] == "laser_gun" and bool(blocking.get("lockdownActive", false)):
						blocking["hp"] = maxf(1.0, float(blocking["hp"]) - dmg)
					elif blocking["key"] == "laser_gun" and (float(blocking["hp"]) - dmg) <= float(blocking["maxhp"]) * 0.01 and float(blocking.get("lockdownCooldownTimer", 0.0)) <= 0.0:
						blocking["hp"] = maxf(1.0, float(blocking["hp"]) - dmg)
						blocking["lockdownActive"] = true
						blocking["lockdownTimer"] = 15.0
						blocking["lockdownCooldownTimer"] = 90.0
						add_message("Laser Gun HP critical (<1%)! Emergency lockdown 15s!")
					else:
						blocking["hp"] -= dmg
		else:
			z["state"] = "walking"
			var spd := cur_spd * float(z.get("speedMult", 1.0)) * float(z.get("slowFactor", 1.0))
			z["x"] -= spd * dt
			if z["x"] <= grid.grid_x:
				if GameState.game_mode == "missions":
					GameState.game_state = "mission_failed"
				else:
					GameState.game_state = "gameover"
					GameState.message = "A zombie ate your brains!"
					GameState.message_timer = 999.0
					if GameState.screen_shake_enabled:
						shake_timer = 0.4
						shake_intensity = 8.0
				return

func _update_suns(dt: float) -> void:
	for i in range(suns.size() - 1, -1, -1):
		var s: Dictionary = suns[i]
		if s.get("owner", "player") == "ai" and not bool(s.get("falling", false)):
			GameState.ai_sun += int(s["value"])
			suns.remove_at(i)
		elif bool(s.get("falling", false)) and float(s["y"]) < float(s["targetY"]):
			s["y"] += float(s["vy"]) * dt
		elif GameState.auto_collect_sun:
			if not bool(s.get("collecting", false)):
				s["collectDelay"] = float(s.get("collectDelay", 0.3)) - dt
				if s["collectDelay"] <= 0.0:
					s["collecting"] = true
					s["collectTimer"] = 0.0
					s["collectDuration"] = 0.35
					s["startX"] = s["x"]
					s["startY"] = s["y"]
			else:
				s["collectTimer"] += dt
				var t := minf(1.0, float(s["collectTimer"]) / float(s["collectDuration"]))
				var ease := t * t
				s["x"] = float(s["startX"]) + (55.0 - float(s["startX"])) * ease
				s["y"] = float(s["startY"]) + (98.0 - float(s["startY"])) * ease
				if t >= 1.0:
					GameState.sun += int(s["value"])
					suns.remove_at(i)
		else:
			s["life"] -= dt
			if s["life"] <= 0.0:
				suns.remove_at(i)

func _update_waves(dt: float) -> void:
	var finite_run := (GameState.game_mode == "traditional") or (GameState.game_mode == "boss_rush") or (GameState.game_mode == "skirmish" and not GameState.skirmish_endless) or (GameState.game_mode == "custom" and not GameState.custom_endless)
	if finite_run and GameState.wave > GameState.max_wave:
		if zombies.is_empty():
			GameState.game_state = "win"
			GameState.message = "You survived all waves! VICTORY!"
			GameState.message_timer = 999.0
			GameState.add_coins(600 if GameState.game_mode == "boss_rush" else 300)
			GameState.flush_gacha_if_dirty()
		return

	if not pending_wave_spawns.is_empty():
		_pending_spawn_timer -= dt
		if _pending_spawn_timer <= 0.0:
			var item: Dictionary = pending_wave_spawns.pop_front()
			_spawn_wave_zombie(int(item["wave"]), int(item["idx"]), int(item["total"]))
			_pending_spawn_timer = 0.15 if pending_wave_spawns.size() > 10 else 0.25

	if GameState.zombies_spawned < GameState.zombies_to_spawn:
		GameState.spawn_timer -= dt
		if GameState.spawn_timer <= 0.0:
			_spawn_wave_zombie()
			GameState.zombies_spawned += 1
			GameState.spawn_timer = maxf(1.2, GameState.spawn_interval - float(GameState.wave) * 0.2)
	elif GameState.is_endless_mode() and GameState.auto_skip_wave and (zombies.size() + pending_wave_spawns.size()) < 80:
		_advance_to_next_wave()
	elif zombies.is_empty() and pending_wave_spawns.is_empty():
		GameState.wave_break_timer += dt
		GameState.message = "Wave %d complete! Next wave in %.0fs" % [GameState.wave, maxf(0.0, 4.0 - GameState.wave_break_timer)]
		GameState.message_timer = 3.0
		if GameState.wave_break_timer >= 4.0:
			_advance_to_next_wave()

func skip_wave_now() -> bool:
	if not GameState.is_endless_mode() or (zombies.size() + pending_wave_spawns.size()) >= 80:
		return false
	_advance_to_next_wave()
	return true

func _advance_to_next_wave() -> void:
	if GameState.zombies_spawned < GameState.zombies_to_spawn:
		for i in range(GameState.zombies_spawned, GameState.zombies_to_spawn):
			pending_wave_spawns.append({
				"wave": GameState.wave,
				"idx": i,
				"total": GameState.zombies_to_spawn,
			})
	GameState.wave_break_timer = 0.0
	GameState.wave += 1
	GameState.add_coins((GameState.wave - 1) * 20)
	var count := (GameState.wave + 1) if GameState.game_mode == "boss_rush" else (GameState.wave * 3)
	if GameState.is_endless_mode():
		count = int(floor(float(count) * (1.0 + floor(float(GameState.wave) / 10.0) * 0.1)))
	GameState.zombies_to_spawn = count
	GameState.zombies_spawned = 0
	GameState.spawn_timer = 1.0 if (GameState.is_endless_mode() and GameState.auto_skip_wave) else 1.5
	add_message("Wave %d begins!" % GameState.wave)
	if GameState.wave > 20 and not GameState.infinite_mode:
		GameState.infinite_mode = true
		add_message("INFINITE MODE ACTIVATED! Wave %d!" % GameState.wave)

func _spawn_wave_zombie(w_num: int = -1, spawn_idx: int = -1, spawn_total: int = -1) -> void:
	var cur_wave := GameState.wave if w_num < 0 else w_num
	var cur_idx := GameState.zombies_spawned if spawn_idx < 0 else spawn_idx
	var cur_total := GameState.zombies_to_spawn if spawn_total < 0 else spawn_total
	var row := randi_range(1, grid.rows)
	if GameState.game_mode == "boss_rush":
		var boss_pool: Array[String] = ["boss", "boss_irradiated", "boss_ultimate"]
		var b_kind: String = boss_pool[mini(boss_pool.size() - 1, int(floor(float(cur_wave - 1) / 2.0)))]
		if cur_idx < cur_total - 1 and cur_wave < 4:
			b_kind = "boss" if randf() < 0.6 else "boss_irradiated"
		zombies.append(create_zombie(b_kind, row, 1.0 + 0.15 * float(cur_wave - 1)))
		return
	var kind := "basic"
	var endless_style := (GameState.game_mode == "endless") or (GameState.game_mode == "skirmish" and GameState.skirmish_endless) or (GameState.game_mode == "custom" and GameState.custom_endless)

	if cur_wave >= 3 and randf() < 0.35: kind = "cone"
	if cur_wave >= 5 and randf() < 0.20: kind = "bucket"
	if cur_wave >= 7 and randf() < 0.15: kind = "football"
	if cur_wave >= 9 and randf() < 0.15: kind = "screen_door"
	if cur_wave >= 11 and randf() < 0.15: kind = "pole_vault"
	if cur_wave >= 13 and randf() < 0.15: kind = "newspaper"
	if cur_wave >= 15 and randf() < 0.15: kind = "dancer"
	if cur_wave >= 17 and randf() < 0.12: kind = "cyborg"
	if cur_wave >= 19 and randf() < 0.08: kind = "gargantuar"

	if cur_wave == 20 or cur_wave > 20 or GameState.infinite_mode:
		var r := randf()
		if r < 0.12: kind = "dancer"
		elif r < 0.22: kind = "pole_vault"
		elif r < 0.32: kind = "newspaper"
		elif r < 0.42: kind = "screen_door"
		elif r < 0.52: kind = "football"
		elif r < 0.62: kind = "bucket"
		elif r < 0.72: kind = "cyborg"
		elif r < 0.80: kind = "gargantuar"
		else: kind = "cone"

	var is_milestone := false
	var boss_mult := 1.0
	if endless_style and cur_idx == cur_total - 1:
		if cur_wave % 50 == 0:
			kind = "boss_ultimate"
			is_milestone = true
			boss_mult = 2.5
		elif cur_wave % 20 == 0:
			kind = "boss"
			is_milestone = true
			boss_mult = 1.5
		elif cur_wave % 5 == 0:
			kind = "boss"
	elif GameState.game_mode == "traditional" and cur_wave == GameState.max_wave and cur_idx == cur_total - 1:
		kind = "boss"

	var hp_m := 1.0
	var dmg_m := 1.0
	var spd_m := 1.0
	if endless_style:
		hp_m = pow(1.06, cur_wave - 1)
		dmg_m = pow(1.025, cur_wave - 1)
		spd_m = pow(1.0075, floor(float(cur_wave) / 10.0))
		if is_milestone:
			hp_m *= boss_mult
			dmg_m *= boss_mult
	else:
		hp_m = 1.0 + maxf(0.0, float(cur_wave - 5)) * 0.05

	zombies.append(create_zombie(kind, row, hp_m, dmg_m, spd_m))

func _load_mission_wave(idx: int) -> void:
	var m: Dictionary = GameData.missions_by_id.get(mission_script_state["missionId"], {})
	var script: Array = m.get("script", [])
	mission_script_state["waveIdx"] = idx
	mission_script_state["elapsed"] = 0.0
	mission_script_state["waveDone"] = false
	if idx < script.size():
		mission_script_state["events"] = script[idx].duplicate(true)
	else:
		mission_script_state["events"] = []

func _update_mission_mode(dt: float) -> void:
	var m: Dictionary = GameData.missions_by_id.get(GameState.current_mission, {})
	if m.is_empty():
		return
	var script: Array = m.get("script", [])
	var total_waves := script.size()
	mission_script_state["elapsed"] += dt

	var remaining: Array = []
	for ev in mission_script_state["events"]:
		if mission_script_state["elapsed"] >= float(ev["delay"]):
			var r := clampi(int(ev["row"]), 1, grid.rows)
			var boost := bool(ev.get("yuriBoost", false))
			var z := create_zombie(str(ev["kind"]), r, 1.5 if boost else 1.0, 1.0, 1.5 if boost else 1.0)
			zombies.append(z)
		else:
			remaining.append(ev)
	mission_script_state["events"] = remaining

	if remaining.is_empty() and not bool(mission_script_state["waveDone"]):
		mission_script_state["waveDone"] = true

	if bool(mission_script_state["waveDone"]) and zombies.is_empty():
		if int(mission_script_state["waveIdx"]) + 1 < total_waves:
			mission_script_state["breakTimer"] += dt
			var countdown := int(ceil(4.0 - float(mission_script_state["breakTimer"])))
			if countdown > 0:
				GameState.message = "Wave %d complete! Next in %ds..." % [int(mission_script_state["waveIdx"]) + 1, countdown]
				GameState.message_timer = 1.5
			if float(mission_script_state["breakTimer"]) >= 4.0:
				mission_script_state["breakTimer"] = 0.0
				var next_w := int(mission_script_state["waveIdx"]) + 1
				_load_mission_wave(next_w)
				GameState.wave = next_w + 1
				add_message("Wave %d begins!" % GameState.wave)
				if next_w == total_waves - 1:
					show_comms("EVA ALERT", "Final wave incoming! All Soviet units, stand by!", 4.0, "voice_base_attack")

	# Win / Lose check
	var obj: Dictionary = m["objective"]
	var won := false
	if obj["type"] == "survive_waves":
		won = (int(mission_script_state["waveIdx"]) + 1 >= total_waves) and bool(mission_script_state["waveDone"]) and zombies.is_empty()
	elif obj["type"] == "kill_count":
		won = GameState.mission_kill_count >= int(obj["kills"])
	elif obj["type"] == "protect_structure":
		var alive := false
		for p in plants:
			if p["key"] == obj["structureKey"] and p["hp"] > 0.0:
				alive = true
				break
		if not alive:
			GameState.game_state = "mission_failed"
			return
		won = (int(mission_script_state["waveIdx"]) + 1 >= total_waves) and bool(mission_script_state["waveDone"]) and zombies.is_empty()
	elif obj["type"] == "kill_boss":
		won = bool(mission_script_state["bossKilled"])

	if won:
		GameState.game_state = "mission_complete"
		GameState.complete_mission(GameState.current_mission)
		GameState.add_coins(200)
		GameState.flush_gacha_if_dirty()
		show_comms("MISSION ACCOMPLISHED", str(m.get("victoryMsg", "Mission complete!")), 5.0)

func get_wave_preview() -> String:
	var w := GameState.wave
	if GameState.game_mode == "missions":
		return "Mission W%d  |  Alive: %d" % [w, zombies.size()]
	var endless_style := GameState.is_endless_mode()
	var is_boss := (endless_style and w % 5 == 0) or (GameState.game_mode == "traditional" and w == GameState.max_wave) or (GameState.game_mode == "boss_rush")
	var tags: Array[String] = ["Basic"]
	if w >= 3: tags.append("Cone")
	if w >= 5: tags.append("Bucket")
	if w >= 7: tags.append("Football")
	if w >= 17: tags.append("Cyborg")
	if w >= 19: tags.append("Garg")
	if GameState.game_mode == "boss_rush":
		tags = ["Boss", "Irradiated", "Ultimate"]
	var total := GameState.zombies_to_spawn
	var unspawned := maxi(0, total - GameState.zombies_spawned) + pending_wave_spawns.size()
	var left := zombies.size() + unspawned
	var preview := "Wave: %s | Left: %d/%d" % [", ".join(PackedStringArray(tags.slice(maxi(0, tags.size() - 3)))), left, total]
	if is_boss:
		preview += " [BOSS!]"
	return preview

func save_match() -> void:
	GameState.flush_gacha_if_dirty()
	GameState.save_autosave({
		"state": {
			"wave": GameState.wave,
			"gameMode": GameState.game_mode,
			"zombiesToSpawn": GameState.zombies_to_spawn,
			"zombiesSpawned": GameState.zombies_spawned,
			"spawnTimer": GameState.spawn_timer,
			"spawnInterval": GameState.spawn_interval,
			"waveBreakTimer": GameState.wave_break_timer,
			"skySunTimer": GameState.sky_sun_timer,
			"infiniteMode": GameState.infinite_mode,
			"sun": GameState.sun,
			"weather": GameState.weather,
			"weatherTimer": GameState.weather_timer,
			"weatherDuration": GameState.weather_duration,
			"selectedSupportPower": GameState.selected_support_power,
			"supportPowerCooldown": GameState.support_power_cooldown,
			"shareSunCooldown": GameState.share_sun_cooldown,
			"skirmishDifficulty": GameState.skirmish_difficulty,
			"skirmishEndless": GameState.skirmish_endless,
			"endlessMap": GameState.endless_map,
			"aiSun": GameState.ai_sun,
			"playerRowStart": GameState.player_row_start,
			"playerRowEnd": GameState.player_row_end,
			"aiRowStart": GameState.ai_row_start,
			"aiRowEnd": GameState.ai_row_end,
		},
		"selectedSeeds": GameState.selected_seeds,
		"plants": plants,
		"zombies": zombies,
		"sovietUnits": soviet_units,
		"radiationZones": radiation_zones,
	})

func load_match(win_w: float, win_h: float) -> bool:
	var data := GameState.load_autosave()
	if data.is_empty():
		return false
	_clear_entities()
	var s: Dictionary = data.get("state", {})
	GameState.wave = int(s.get("wave", 1))
	GameState.game_mode = str(s.get("gameMode", "traditional"))
	GameState.skirmish_difficulty = str(s.get("skirmishDifficulty", "normal"))
	GameState.skirmish_endless = bool(s.get("skirmishEndless", false))
	GameState.endless_map = str(s.get("endlessMap", "lawn"))
	GameState.ai_sun = int(s.get("aiSun", 0))
	GameState.player_row_start = int(s.get("playerRowStart", 1))
	GameState.player_row_end = int(s.get("playerRowEnd", 6))
	GameState.ai_row_start = int(s.get("aiRowStart", 0))
	GameState.ai_row_end = int(s.get("aiRowEnd", 0))
	GameState.zombies_to_spawn = int(s.get("zombiesToSpawn", 3))
	GameState.zombies_spawned = int(s.get("zombiesSpawned", 0))
	GameState.spawn_timer = float(s.get("spawnTimer", 1.0))
	GameState.spawn_interval = float(s.get("spawnInterval", 4.0))
	GameState.wave_break_timer = float(s.get("waveBreakTimer", 0.0))
	GameState.sky_sun_timer = float(s.get("skySunTimer", 3.0))
	GameState.infinite_mode = bool(s.get("infiniteMode", false))
	GameState.sun = int(s.get("sun", 150))
	GameState.weather = str(s.get("weather", "sunny"))
	GameState.weather_timer = float(s.get("weatherTimer", 0.0))
	GameState.weather_duration = float(s.get("weatherDuration", 25.0))
	GameState.support_power_cooldown = float(s.get("supportPowerCooldown", 0.0))
	GameState.share_sun_cooldown = float(s.get("shareSunCooldown", 0.0))

	if GameState.game_mode == "skirmish":
		grid.init_grid(win_w, win_h, SKIRMISH_COLS, SKIRMISH_ROWS)
		GameState.max_wave = 999999 if GameState.skirmish_endless else 10
		ai_ally = AIAlly.new(GameState.skirmish_difficulty)
	elif GameState.game_mode == "endless":
		var m_info: Dictionary = GameData.maps_by_id.get(GameState.endless_map, GameData.MAPS[0])
		grid.init_grid(win_w, win_h, int(m_info["cols"]), int(m_info["rows"]))
		ai_ally = null
	else:
		grid.init_grid(win_w, win_h, NORMAL_COLS, NORMAL_ROWS)
		ai_ally = null

	for p in data.get("plants", []):
		plants.append(p)
	for z in data.get("zombies", []):
		zombies.append(z)
	for u in data.get("sovietUnits", []):
		soviet_units.append(u)
	radiation_zones = data.get("radiationZones", {})
	GameState.game_state = "playing"
	add_message("Resumed from autosave")
	return true
