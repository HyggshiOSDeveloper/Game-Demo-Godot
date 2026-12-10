class_name AIAlly
extends RefCounted

const DIFFICULTY: Dictionary = {
	"easy": {
		"label": "Easy",
		"bullets": ["Slow build", "Infrequent use of Nuclear Reactors"],
		"startSun": 1000,
		"decisionMin": 7.0, "decisionMax": 11.0,
		"idleSun": 260,
		"econTarget": 1,
		"nuclearChance": 0.05,
		"supportSkill": 0.12,
		"reactive": false,
		"defensePool": [
			{"key": "wallnut", "weight": 3.0},
			{"key": "desert_eagle", "weight": 2.0},
			{"key": "cannon", "weight": 0.4},
		],
	},
	"normal": {
		"label": "Normal",
		"bullets": ["Normal", "Balanced"],
		"startSun": 1000,
		"decisionMin": 4.0, "decisionMax": 6.0,
		"idleSun": 170,
		"econTarget": 2,
		"nuclearChance": 0.20,
		"supportSkill": 0.45,
		"reactive": false,
		"defensePool": [
			{"key": "wallnut", "weight": 2.0},
			{"key": "desert_eagle", "weight": 2.5},
			{"key": "cannon", "weight": 1.5},
			{"key": "m1", "weight": 1.0},
		],
	},
	"hard": {
		"label": "Hard",
		"bullets": ["Spam Cannons", "Use Orbital Strikes at the right time", "Use Nuke when bosses appear"],
		"startSun": 1000,
		"decisionMin": 1.5, "decisionMax": 2.5,
		"idleSun": 90,
		"econTarget": 3,
		"nuclearChance": 0.30,
		"supportSkill": 0.80,
		"reactive": true,
		"defensePool": [
			{"key": "cannon", "weight": 4.0},
			{"key": "desert_eagle", "weight": 1.2},
			{"key": "sniper", "weight": 1.0},
			{"key": "m202", "weight": 0.8},
			{"key": "wallnut", "weight": 0.5},
		],
	},
	"nightmare": {
		"label": "Nightmare",
		"bullets": ["Almost no wasted Suns", "Optimized build", "Extremely fast reaction"],
		"startSun": 15000,
		"decisionMin": 0.25, "decisionMax": 0.55,
		"idleSun": 25,
		"econTarget": 3,
		"nuclearChance": 0.28,
		"supportSkill": 0.98,
		"reactive": true,
		"defensePool": [
			{"key": "cannon", "weight": 2.2},
			{"key": "sniper", "weight": 1.8},
			{"key": "m202", "weight": 1.4},
			{"key": "infi_wall", "weight": 0.5},
			{"key": "desert_eagle", "weight": 1.0},
		],
	},
}

const ORDER: Array[String] = ["easy", "normal", "hard", "nightmare"]
const SHARE_SURPLUS_MULT := 2.2
const SHARE_SURPLUS_DURATION := 4.0
const SHARE_FRACTION := 0.4
const SHARE_MAX_AMOUNT := 150
const SHARE_SELF_COOLDOWN := 20.0

var difficulty: String = "normal"
var timer: float = 2.0
var support_cooldown: float = 0.0
var soft_cooldown: float = 0.0
var sun_surplus_timer: float = 0.0
var share_cooldown: float = 0.0
var pending_water_for: Vector2i = Vector2i(-1, -1)

func _init(diff: String = "normal") -> void:
	difficulty = diff if DIFFICULTY.has(diff) else "normal"
	var cfg: Dictionary = DIFFICULTY[difficulty]
	timer = float(cfg["decisionMin"]) * 0.5

func update(dt: float, engine) -> void:
	var cfg: Dictionary = DIFFICULTY[difficulty]
	if support_cooldown > 0.0:
		support_cooldown = maxf(0.0, support_cooldown - dt)
	if soft_cooldown > 0.0:
		soft_cooldown = maxf(0.0, soft_cooldown - dt)
	if share_cooldown > 0.0:
		share_cooldown = maxf(0.0, share_cooldown - dt)

	# Auto share surplus Sun to player
	var surplus_threshold := float(cfg["idleSun"]) * SHARE_SURPLUS_MULT
	if float(GameState.ai_sun) >= surplus_threshold:
		sun_surplus_timer += dt
		if sun_surplus_timer >= SHARE_SURPLUS_DURATION and share_cooldown <= 0.0:
			var excess := float(GameState.ai_sun) - float(cfg["idleSun"])
			var gift := mini(SHARE_MAX_AMOUNT, int(floor(excess * SHARE_FRACTION)))
			if gift >= 25:
				GameState.ai_sun -= gift
				GameState.sun += gift
				engine.add_message("Ally shared %d Sun with you!" % gift)
				share_cooldown = SHARE_SELF_COOLDOWN
				sun_surplus_timer = 0.0
	else:
		sun_surplus_timer = 0.0

	timer -= dt
	if timer > 0.0:
		return
	timer = randf_range(float(cfg["decisionMin"]), float(cfg["decisionMax"]))

	# 1) Support Power check
	if support_cooldown <= 0.0 and soft_cooldown <= 0.0:
		if _try_support_power(cfg, engine):
			return

	# 2) Nuclear Reactor safety: ensure Emergency Water if needed
	var nuc_count := _count_by_key(engine.plants, "nuclear_reactor")
	var water_count := _count_by_key(engine.plants, "emergency_water")
	if nuc_count > water_count:
		if _try_build_unit("emergency_water", engine, true):
			return

	# 3) Economy phase
	var econ_count := _count_economy(engine.plants)
	if econ_count < int(cfg["econTarget"]) * 2:
		var econ_key := "solar"
		if randf() < float(cfg["nuclearChance"]) and GameState.ai_sun >= int(GameData.plants["nuclear_reactor"]["cost"]) and nuc_count <= water_count:
			econ_key = "nuclear_reactor"
		elif GameState.ai_sun >= int(GameData.plants["mini_reactor"]["cost"]) and randf() < 0.35:
			econ_key = "mini_reactor"
		if _try_build_unit(econ_key, engine, false):
			return

	# 4) Reactive defense on threatened AI rows or weighted defense pick
	var target_row := _find_threatened_row(engine) if bool(cfg["reactive"]) else -1
	var pool: Array = cfg["defensePool"]
	var chosen := _pick_weighted(pool)
	if not chosen.is_empty():
		_try_build_unit(chosen, engine, false, target_row)

func _count_by_key(plants: Array[Dictionary], key: String) -> int:
	var n := 0
	for p in plants:
		if p.get("owner", "player") == "ai" and p["key"] == key and p["hp"] > 0:
			n += 1
	return n

func _count_economy(plants: Array[Dictionary]) -> int:
	var n := 0
	for p in plants:
		if p.get("owner", "player") == "ai" and p["hp"] > 0:
			var k: String = p["key"]
			if k == "solar" or k == "mini_reactor" or k == "nuclear_reactor":
				n += 1
	return n

func _find_threatened_row(engine) -> int:
	var best_row := -1
	var min_x := INF
	for z in engine.zombies:
		if z["row"] >= GameState.ai_row_start and z["row"] <= GameState.ai_row_end:
			if z["x"] < min_x:
				min_x = z["x"]
				best_row = z["row"]
	return best_row

func _pick_weighted(pool: Array) -> String:
	var total := 0.0
	for entry in pool:
		total += float(entry["weight"])
	if total <= 0.0:
		return ""
	var r := randf() * total
	var acc := 0.0
	for entry in pool:
		acc += float(entry["weight"])
		if r <= acc:
			return str(entry["key"])
	return str(pool[0]["key"])

func _try_build_unit(key: String, engine, is_water: bool, preferred_row: int = -1) -> bool:
	var def: Dictionary = GameData.plants.get(key, {})
	if def.is_empty():
		return false
	var cost := int(def.get("cost", 0))
	if GameState.ai_sun < cost:
		return false

	var r_start := GameState.ai_row_start
	var r_end := GameState.ai_row_end
	if r_start <= 0 or r_end < r_start:
		return false

	var is_econ := (key == "solar" or key == "mini_reactor" or key == "nuclear_reactor" or key == "emergency_water")
	var col_min := 1 if is_econ else 3
	var col_max := 4 if is_econ else mini(engine.grid.cols - 2, 9)
	if key == "wallnut" or key == "infi_wall":
		col_min = maxi(5, engine.grid.cols - 5)
		col_max = engine.grid.cols - 1

	var rows_to_try: Array[int] = []
	if preferred_row >= r_start and preferred_row <= r_end:
		rows_to_try.append(preferred_row)
	var other_rows: Array[int] = []
	for r in range(r_start, r_end + 1):
		if r != preferred_row:
			other_rows.append(r)
	other_rows.shuffle()
	rows_to_try.append_array(other_rows)

	var width := int(def.get("width", 1))
	for r in rows_to_try:
		var cols_to_try: Array[int] = []
		for c in range(col_min, col_max + 1):
			cols_to_try.append(c)
		if not is_water:
			cols_to_try.shuffle()
		for c in cols_to_try:
			if c + width - 1 > engine.grid.cols:
				continue
			var blocked := false
			for w in range(width):
				if engine.find_plant_at(c + w, r) != null or engine.is_radiated(c + w, r):
					blocked = true
					break
			if not blocked:
				var placed: bool = engine.place_plant_internal(c, r, key, "ai")
				if placed:
					GameState.ai_sun -= cost
					if key == "nuclear_reactor":
						pending_water_for = Vector2i(c, r)
					return true
	return false

func _try_support_power(cfg: Dictionary, engine) -> bool:
	var has_boss := false
	var boss_pos := Vector2i(6, GameState.ai_row_start)
	var cluster_count := 0
	var cluster_pos := Vector2i(6, GameState.ai_row_start)

	for z in engine.zombies:
		var zk: String = z["kind"]
		if zk == "boss" or zk == "boss_ultimate" or zk == "boss_irradiated":
			has_boss = true
			var zc := clampi(int(floor((z["x"] - engine.grid.grid_x) / engine.grid.cell)) + 1, 1, engine.grid.cols)
			boss_pos = Vector2i(zc, z["row"])
		cluster_count += 1
		var c2 := clampi(int(floor((z["x"] - engine.grid.grid_x) / engine.grid.cell)) + 1, 1, engine.grid.cols)
		cluster_pos = Vector2i(c2, z["row"])

	if has_boss and randf() < float(cfg["supportSkill"]):
		engine.fire_support_power("nuke_attack", boss_pos.x, boss_pos.y, "Ally Nuke inbound!")
		support_cooldown = GameData.SUPPORT_POWER_COOLDOWN
		soft_cooldown = 35.0
		return true
	if cluster_count >= 12 and randf() < float(cfg["supportSkill"]) * 0.7:
		engine.fire_support_power("orbital_strike", cluster_pos.x, cluster_pos.y, "Ally Orbital Strike inbound!")
		support_cooldown = GameData.SUPPORT_POWER_COOLDOWN
		soft_cooldown = 35.0
		return true
	return false
