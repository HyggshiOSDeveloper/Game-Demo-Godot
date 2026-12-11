class_name BoardCanvas
extends Control

var engine: CombatEngine = null
var inspected_cell: Vector2i = Vector2i(-1, -1)
var _time: float = 0.0

signal board_clicked(pos: Vector2)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		board_clicked.emit(event.position)
	elif event is InputEventScreenTouch and event.pressed:
		board_clicked.emit(event.position)

func _process(delta: float) -> void:
	_time += delta
	queue_redraw()

func _draw() -> void:
	if engine == null or not (GameState.game_state in ["playing", "paused", "gameover", "win", "mission_complete", "mission_failed"]):
		return

	var g := engine.grid
	var sz := size

	# Screen shake offset
	if GameState.screen_shake_enabled and engine.shake_timer > 0.0:
		var sx := randf_range(-1.0, 1.0) * engine.shake_intensity
		var sy := randf_range(-1.0, 1.0) * engine.shake_intensity
		draw_set_transform(Vector2(sx, sy), 0.0, Vector2.ONE)
	else:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 1) Background & Map Grid
	var map_key := GameState.endless_map if GameState.game_mode == "endless" else "lawn"
	_draw_grid(g, map_key, sz)

	# 2) Radiation zones
	_draw_radiation_zones(g)

	# 3) Infi Wall column force fields (behind units)
	for p in engine.plants:
		if p["key"] == "infi_wall" and float(p.get("shieldHp", 0.0)) > 0.0:
			var cx := g.grid_x + float(p["col"] - 1) * g.cell
			var field_rect := Rect2(cx + 4.0, g.grid_y, g.cell - 8.0, g.grid_h)
			var pulse := 0.16 + 0.06 * sin(_time * 4.0)
			draw_rect(field_rect, Color(0.25, 0.75, 1.0, pulse))
			draw_rect(field_rect, Color(0.4, 0.9, 1.0, 0.55), false, 2.0)

	# 4) Plants & Soviet Buildings
	for p in engine.plants:
		_draw_plant(p, g)

	# 5) Marching Soviet Units
	for u in engine.soviet_units:
		_draw_soviet_unit(u, g)

	# 6) Zombies
	for z in engine.zombies:
		_draw_zombie(z, g)

	# 7) Projectiles & Laser Beams
	_draw_projectiles(g)

	# 8) Tesla Bolts
	for b in engine.tesla_bolts:
		var alpha := clampf(float(b["timer"]) / float(b["duration"]), 0.0, 1.0)
		var prev: Vector2 = b["start"]
		for tgt in b["targets"]:
			var tgt_v: Vector2 = tgt
			var mid: Vector2 = (prev + tgt_v) * 0.5 + Vector2(randf_range(-8.0, 8.0), randf_range(-12.0, 12.0))
			draw_line(prev, mid, Color(0.4, 0.85, 1.0, alpha), 3.0)
			draw_line(mid, tgt_v, Color(0.8, 0.98, 1.0, alpha), 2.5)
			prev = tgt_v

	# 9) Explosions & Summon Effects
	for e in engine.explosions:
		var ratio := clampf(float(e["timer"]) / float(e["duration"]), 0.0, 1.0)
		var col := Color(1.0, 0.5, 0.1, ratio * 0.75)
		if bool(e.get("isIce", false)):
			col = Color(0.3, 0.85, 1.0, ratio * 0.75)
		elif bool(e.get("isGolden", false)):
			col = Color(1.0, 0.9, 0.25, ratio * 0.8)
		draw_circle(Vector2(e["x"], e["y"]), float(e["radius"]) * (1.2 - ratio * 0.4), col)

	for se in engine.summon_effects:
		var ratio := clampf(float(se["timer"]) / float(se["duration"]), 0.0, 1.0)
		draw_arc(Vector2(se["x"], se["y"]), float(se["radius"]) * (1.3 - ratio * 0.5), 0.0, TAU, 24, Color(0.8, 0.2, 1.0, ratio), 3.0)

	# 10) Orbital Strikes & Nuke
	_draw_orbital_strikes(g)

	# 11) Suns
	for s in engine.suns:
		var sp := Vector2(float(s["x"]), float(s["y"]))
		draw_circle(sp, 18.0, Color(1.0, 0.85, 0.15, 0.95))
		draw_arc(sp, 21.0, 0.0, TAU, 20, Color(1.0, 0.98, 0.6, 0.7), 2.0)
		if AudioMgr.main_font:
			draw_string(AudioMgr.main_font, sp + Vector2(-10.0, 5.0), str(s["value"]), HORIZONTAL_ALIGNMENT_CENTER, 24, 12, Color(0.25, 0.15, 0.0))

	# 12) Weather Overlay
	_draw_weather_overlay(sz)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_grid(g: GridMath, map_key: String, sz: Vector2) -> void:
	var bg_col := Color(0.35, 0.58, 0.32)
	var c1 := Color(0.22, 0.52, 0.22)
	var c2 := Color(0.27, 0.59, 0.26)
	var border_col := Color(0.15, 0.38, 0.15)
	if map_key == "wasteland":
		bg_col = Color(0.14, 0.17, 0.13)
		c1 = Color(0.22, 0.28, 0.18)
		c2 = Color(0.26, 0.32, 0.20)
		border_col = Color(0.3, 0.85, 0.3)
	elif map_key == "siberia":
		bg_col = Color(0.15, 0.26, 0.38)
		c1 = Color(0.58, 0.74, 0.86)
		c2 = Color(0.65, 0.80, 0.92)
		border_col = Color(0.45, 0.75, 0.95)
	elif map_key == "industrial":
		bg_col = Color(0.16, 0.16, 0.18)
		c1 = Color(0.28, 0.29, 0.32)
		c2 = Color(0.33, 0.34, 0.37)
		border_col = Color(0.85, 0.65, 0.15)

	draw_rect(Rect2(Vector2.ZERO, sz), bg_col)

	# Draw base lawn rect once, then only checkerboard c2 cells + Skirmish AI tint
	draw_rect(Rect2(g.grid_x, g.grid_y, g.grid_w, g.grid_h), c1)
	if GameState.game_mode == "skirmish" and GameState.ai_row_start > 0:
		var ai_y := g.grid_y + float(GameState.ai_row_start - 1) * g.cell
		var ai_h := float(g.rows - GameState.ai_row_start + 1) * g.cell
		draw_rect(Rect2(g.grid_x, ai_y, g.grid_w, ai_h), c1.lerp(Color(0.2, 0.35, 0.55), 0.22))

	for r in range(1, g.rows + 1):
		for c in range(1, g.cols + 1):
			if (r + c) % 2 == 1:
				var x := g.grid_x + float(c - 1) * g.cell
				var y := g.grid_y + float(r - 1) * g.cell
				var cell_col := c2
				if GameState.game_mode == "skirmish" and GameState.ai_row_start > 0 and r >= GameState.ai_row_start:
					cell_col = cell_col.lerp(Color(0.2, 0.35, 0.55), 0.22)
				draw_rect(Rect2(x, y, g.cell, g.cell), cell_col)

	# Draw grid lines (cols + rows lines instead of cols*rows rects)
	var line_col := Color(0, 0, 0, 0.12)
	for c in range(1, g.cols):
		var lx := g.grid_x + float(c) * g.cell
		draw_line(Vector2(lx, g.grid_y), Vector2(lx, g.grid_y + g.grid_h), line_col, 1.0)
	for r in range(1, g.rows):
		var ly := g.grid_y + float(r) * g.cell
		draw_line(Vector2(g.grid_x, ly), Vector2(g.grid_x + g.grid_w, ly), line_col, 1.0)

	draw_rect(Rect2(g.grid_x, g.grid_y, g.grid_w, g.grid_h), border_col, false, 3.0)

	# Tactical Pause inspected unit highlight & range
	if GameState.game_state == "paused" and inspected_cell.x > 0 and inspected_cell.y > 0:
		var ix := g.grid_x + float(inspected_cell.x - 1) * g.cell
		var iy := g.grid_y + float(inspected_cell.y - 1) * g.cell
		draw_rect(Rect2(ix + 2.0, iy + 2.0, g.cell - 4.0, g.cell - 4.0), Color(1.0, 0.9, 0.2, 0.95), false, 3.0)
		var ip = engine.find_plant_at(inspected_cell.x, inspected_cell.y)
		if ip != null:
			var idef: Dictionary = GameData.plants.get(ip["key"], {})
			var ipos := g.cell_to_pixel(ip["col"], ip["row"])
			var rng_cells := float(idef.get("boosterRange", idef.get("auraRange", idef.get("zapRange", idef.get("range", 0.0)))))
			if rng_cells > 0.0:
				draw_arc(ipos, rng_cells * g.cell, 0.0, TAU, 20, Color(0.3, 0.9, 1.0, 0.65), 2.0)
			elif idef.has("damage"):
				draw_line(ipos, Vector2(g.grid_x + g.grid_w, ipos.y), Color(1.0, 0.45, 0.2, 0.45), g.cell * 0.35)

	if GameState.game_mode == "skirmish" and GameState.ai_row_start > 1:
		var div_y := g.grid_y + float(GameState.ai_row_start - 1) * g.cell
		draw_line(Vector2(g.grid_x, div_y), Vector2(g.grid_x + g.grid_w, div_y), Color(0.3, 0.85, 1.0, 0.85), 3.0)

func _draw_radiation_zones(g: GridMath) -> void:
	for k in engine.radiation_zones:
		var z: Dictionary = engine.radiation_zones[k]
		var x := g.grid_x + float(int(z["col"]) - 1) * g.cell
		var y := g.grid_y + float(int(z["row"]) - 1) * g.cell
		var pulse := 0.28 + 0.12 * sin(_time * 5.0)
		draw_rect(Rect2(x + 2.0, y + 2.0, g.cell - 4.0, g.cell - 4.0), Color(0.2, 0.95, 0.25, pulse))

func _draw_plant(p: Dictionary, g: GridMath) -> void:
	var def: Dictionary = GameData.plants.get(p["key"], {})
	var pos := g.cell_to_pixel(p["col"], p["row"])
	var k: String = p["key"]
	var shooting := float(p.get("shootPose", 0.0)) > 0.0

	# Aura rings for Booster / Commander / Laser Gun
	if k == "desert_eagle" or k == "golden_deagle":
		var rng := float(def.get("boosterRange", 3.5)) * g.cell
		var aura_c := Color(1.0, 0.85, 0.2, 0.15) if k == "golden_deagle" else Color(0.9, 0.75, 0.3, 0.10)
		draw_arc(pos, rng, 0.0, TAU, 20, aura_c, 1.5)
	elif k == "soviet_commander":
		var rng := float(def.get("auraRange", 2.8)) * g.cell
		draw_arc(pos, rng, 0.0, TAU, 18, Color(0.95, 0.25, 0.25, 0.22), 2.0)

	# Texture lookup
	var tex_key := k + ("_shoot" if shooting else "_idle")
	if k == "emergency_water":
		tex_key = "emergency_water_active" if float(p.get("waterCapacity", 0.0)) > 0.0 else "emergency_water_idle"
	elif k.begins_with("soviet_") and k != "soviet_commander":
		tex_key = k
	elif k == "infi_wall":
		tex_key = "infi_wall_idle"

	var tex := AudioMgr.get_texture(tex_key)
	if tex == null:
		tex = AudioMgr.get_texture(k + "_idle")

	var draw_size := g.cell * 0.82
	if tex != null:
		var tw := float(tex.get_width())
		var th := float(tex.get_height())
		var cell_w := float(def.get("width", 1))
		var max_w := g.cell * (0.90 * cell_w)
		var max_h := g.cell * 0.90
		var scale_f := minf(max_w / maxf(1.0, tw), max_h / maxf(1.0, th))
		var draw_sz := Vector2(tw * scale_f, th * scale_f)
		var center_pos := pos
		if cell_w > 1.0:
			center_pos.x += g.cell * 0.5 * (cell_w - 1.0)
		var rect := Rect2(center_pos - draw_sz * 0.5, draw_sz)
		var tint := Color.WHITE
		if bool(p.get("lockdownActive", false)):
			tint = Color(1.0, 0.4, 0.4)
		draw_texture_rect(tex, rect, false, tint)
	elif k == "wallnut":
		var r := g.cell * 0.34
		draw_circle(pos, r, Color(0.58, 0.36, 0.16))
		draw_arc(pos, r, 0.0, TAU, 24, Color(0.35, 0.2, 0.08), 2.0)
		draw_circle(pos + Vector2(-r * 0.28, -r * 0.15), r * 0.14, Color.WHITE)
		draw_circle(pos + Vector2(r * 0.28, -r * 0.15), r * 0.14, Color.WHITE)
		draw_circle(pos + Vector2(-r * 0.26, -r * 0.15), r * 0.07, Color.BLACK)
		draw_circle(pos + Vector2(r * 0.30, -r * 0.15), r * 0.07, Color.BLACK)
	elif k == "cherrybomb":
		var r := g.cell * 0.32
		draw_circle(pos + Vector2(-r * 0.42, r * 0.2), r * 0.45, Color(0.85, 0.1, 0.1))
		draw_circle(pos + Vector2(r * 0.42, r * 0.2), r * 0.45, Color(0.85, 0.1, 0.1))
		draw_line(pos + Vector2(-r * 0.42, -r * 0.15), pos + Vector2(0.0, -r * 0.8), Color(0.2, 0.7, 0.2), 2.5)
		draw_line(pos + Vector2(r * 0.42, -r * 0.15), pos + Vector2(0.0, -r * 0.8), Color(0.2, 0.7, 0.2), 2.5)
	else:
		draw_circle(pos, g.cell * 0.35, def.get("color", Color.GRAY))
		if AudioMgr.main_font:
			draw_string(AudioMgr.main_font, pos + Vector2(-14.0, 5.0), str(def.get("icon", "?")), HORIZONTAL_ALIGNMENT_CENTER, 28, 13, Color.WHITE)

	# Health bar
	var hp_ratio := clampf(float(p["hp"]) / maxf(1.0, float(p["maxhp"])), 0.0, 1.0)
	var bar_w := g.cell * 0.72
	var bar_pos := Vector2(pos.x - bar_w * 0.5, pos.y + g.cell * 0.36)
	draw_rect(Rect2(bar_pos, Vector2(bar_w, 5.0)), Color(0.1, 0.1, 0.1, 0.8))
	draw_rect(Rect2(bar_pos, Vector2(bar_w * hp_ratio, 5.0)), Color(0.2, 0.9, 0.3) if p.get("owner", "player") == "player" else Color(0.3, 0.75, 1.0))

	# Reactor heat bar
	if bool(def.get("isReactor", false)):
		var heat_ratio := clampf(float(p.get("heat", 0.0)) / maxf(1.0, float(def.get("maxHeat", 100.0))), 0.0, 1.0)
		var h_pos := bar_pos + Vector2(0.0, -7.0)
		draw_rect(Rect2(h_pos, Vector2(bar_w, 4.0)), Color(0.15, 0.1, 0.1, 0.8))
		draw_rect(Rect2(h_pos, Vector2(bar_w * heat_ratio, 4.0)), Color(1.0, 0.55 - heat_ratio * 0.45, 0.1))

	# Infi Wall shield bar
	if k == "infi_wall" and float(p.get("shieldMax", 0.0)) > 0.0:
		var sh_ratio := clampf(float(p.get("shieldHp", 0.0)) / float(p["shieldMax"]), 0.0, 1.0)
		var s_pos := bar_pos + Vector2(0.0, -7.0)
		draw_rect(Rect2(s_pos, Vector2(bar_w, 4.0)), Color(0.1, 0.15, 0.25, 0.8))
		draw_rect(Rect2(s_pos, Vector2(bar_w * sh_ratio, 4.0)), Color(0.3, 0.85, 1.0))

	# Reloading indicator
	if float(p.get("reloadTimer", 0.0)) > 0.0 and AudioMgr.main_font:
		draw_string(AudioMgr.main_font, pos + Vector2(-18.0, -g.cell * 0.34), "%.0fs" % ceilf(float(p["reloadTimer"])), HORIZONTAL_ALIGNMENT_CENTER, 36, 11, Color(1.0, 0.85, 0.3))

func _draw_soviet_unit(u: Dictionary, g: GridMath) -> void:
	var def: Dictionary = GameData.SOVIET_UNITS.get(u["kind"], {})
	var pos := Vector2(float(u["x"]), float(u["y"]))
	var r := float(def.get("size", 16.0)) * clampf(g.cell / 64.0, 0.65, 1.2)
	var col: Color = def.get("color", Color.RED)

	if bool(u.get("buffed", false)):
		draw_arc(pos, r + 5.0, 0.0, TAU, 18, Color(1.0, 0.3, 0.2, 0.7), 2.0)

	if u["kind"] == "soviet_infantry":
		draw_circle(pos, r * 0.75, col)
		draw_rect(Rect2(pos + Vector2(4.0, -3.0), Vector2(r * 0.8, 4.0)), Color(0.25, 0.25, 0.25))
	else:
		draw_rect(Rect2(pos - Vector2(r, r * 0.65), Vector2(r * 2.0, r * 1.3)), col)
		draw_rect(Rect2(pos + Vector2(4.0, -3.0), Vector2(r * 1.1, 6.0)), Color(0.2, 0.2, 0.2))

	var hp_ratio := clampf(float(u["hp"]) / maxf(1.0, float(u["maxhp"])), 0.0, 1.0)
	draw_rect(Rect2(pos + Vector2(-16.0, r + 4.0), Vector2(32.0, 4.0)), Color(0.1, 0.1, 0.1, 0.8))
	draw_rect(Rect2(pos + Vector2(-16.0, r + 4.0), Vector2(32.0 * hp_ratio, 4.0)), Color(0.95, 0.25, 0.2))

func _draw_zombie(z: Dictionary, g: GridMath) -> void:
	var t: Dictionary = GameData.ZOMBIES.get(z["kind"], GameData.ZOMBIES["basic"])
	var zy := g.cell_to_pixel(1, z["row"]).y
	if bool(z.get("isRising", false)):
		var prog := 1.0 - (float(z["riseTimer"]) / 0.5)
		zy = float(z.get("riseY", zy)) - prog * 40.0
	var pos := Vector2(float(z["x"]), zy)
	var k: String = z["kind"]
	var is_boss := (k == "boss" or k == "boss_ultimate" or k == "boss_irradiated")
	var chilled := float(z.get("slowTimer", 0.0)) > 0.0

	if is_boss:
		var boss_tex := AudioMgr.get_texture("boss")
		var b_size := g.cell * 1.15
		if boss_tex != null:
			var tint := Color(0.3, 1.0, 0.3) if k == "boss_irradiated" else (Color(1.0, 0.4, 0.4) if k == "boss_ultimate" else Color.WHITE)
			if chilled:
				tint = tint.lerp(Color(0.4, 0.85, 1.0), 0.5)
			draw_texture_rect(boss_tex, Rect2(pos - Vector2(b_size * 0.5, b_size * 0.55), Vector2(b_size, b_size)), false, tint)
		else:
			draw_circle(pos, b_size * 0.45, t["color"])
	else:
		var radius := g.cell * (0.42 if k == "gargantuar" else (0.24 if k == "imp" else 0.31))
		var col: Color = t.get("color", Color.GRAY)
		if chilled:
			col = col.lerp(Color(0.35, 0.85, 1.0), 0.55)
		if bool(z.get("isIrradiated", false)):
			draw_circle(pos, radius + 4.0, Color(0.2, 1.0, 0.3, 0.28))
		draw_circle(pos, radius, col)
		draw_arc(pos, radius, 0.0, TAU, 16, Color(0.1, 0.1, 0.1, 0.6), 1.5)
		if float(z.get("energyShield", 0.0)) > 0.0:
			draw_arc(pos, radius + 3.0, 0.0, TAU, 16, Color(0.3, 0.75, 1.0, 0.8), 2.0)

	# HP bar
	var bar_w := g.cell * (0.95 if is_boss else 0.65)
	var y_off := -g.cell * (0.62 if is_boss else 0.40)
	var hp_ratio := clampf(float(z["hp"]) / maxf(1.0, float(z["maxhp"])), 0.0, 1.0)
	draw_rect(Rect2(pos + Vector2(-bar_w * 0.5, y_off), Vector2(bar_w, 5.0)), Color(0.1, 0.1, 0.1, 0.85))
	draw_rect(Rect2(pos + Vector2(-bar_w * 0.5, y_off), Vector2(bar_w * hp_ratio, 5.0)), Color(0.95, 0.2, 0.2))

func _draw_projectiles(g: GridMath) -> void:
	# Laser Gun beams
	for p in engine.plants:
		if p["key"] == "laser_gun" and float(p.get("shootPose", 0.0)) > 0.0:
			var pos := g.cell_to_pixel(p["col"], p["row"])
			var end_x := g.grid_x + g.grid_w + 40.0
			var alpha := clampf(float(p["shootPose"]) / 2.0, 0.2, 1.0)
			draw_line(pos + Vector2(18.0, 0.0), Vector2(end_x, pos.y), Color(0.1, 0.9, 1.0, alpha * 0.55), 14.0)
			draw_line(pos + Vector2(18.0, 0.0), Vector2(end_x, pos.y), Color(0.85, 1.0, 1.0, alpha), 5.0)

	for pr in engine.projectiles:
		var pos := Vector2(float(pr["x"]), float(pr["y"]))
		if bool(pr.get("isCannon", false)):
			draw_circle(pos, 9.0, Color(0.15, 0.15, 0.15))
		elif bool(pr.get("isM202", false)):
			draw_rect(Rect2(pos - Vector2(10.0, 4.0), Vector2(20.0, 8.0)), Color(0.95, 0.45, 0.1))
		elif bool(pr.get("isSniper", false)):
			draw_line(pos - Vector2(14.0, 0.0), pos + Vector2(8.0, 0.0), Color(0.8, 0.5, 1.0), 3.5)
		elif bool(pr.get("isGoldenDeagle", false)):
			draw_line(pos - Vector2(12.0, 0.0), pos + Vector2(8.0, 0.0), Color(1.0, 0.9, 0.2), 4.0)
		elif bool(pr.get("isIceGun", false)):
			draw_circle(pos, 6.0, Color(0.35, 0.9, 1.0))
		else:
			draw_circle(pos, 5.5, Color(1.0, 0.85, 0.2))

func _draw_orbital_strikes(g: GridMath) -> void:
	for s in engine.orbital_strikes:
		var pos := Vector2(float(s["x"]), float(s["y"]))
		if s["phase"] == "warning":
			var prog := 1.0 - clampf(float(s["timer"]) / maxf(0.01, float(s["duration"])), 0.0, 1.0)
			var r := 55.0 * (1.0 - prog * 0.5)
			var col := Color(0.45, 0.95, 0.2, 0.85) if bool(s.get("causesRadiation", false)) else Color(1.0, 0.45, 0.1, 0.85)
			draw_arc(pos, r, 0.0, TAU, 28, col, 3.0)
			draw_line(pos + Vector2(-r, 0.0), pos + Vector2(r, 0.0), col, 1.5)
			draw_line(pos + Vector2(0.0, -r), pos + Vector2(0.0, r), col, 1.5)
		elif s["phase"] == "beam":
			var alpha := clampf(float(s["timer"]) / maxf(0.01, float(s["beamDuration"])), 0.0, 1.0)
			var col := Color(0.5, 1.0, 0.25, alpha * 0.85) if bool(s.get("causesRadiation", false)) else Color(1.0, 0.6, 0.2, alpha * 0.85)
			draw_line(Vector2(pos.x, 0.0), pos, col, 48.0 * alpha)
			draw_circle(pos, 110.0 * (1.2 - alpha * 0.3), col)

func _draw_weather_overlay(sz: Vector2) -> void:
	var w_def: Dictionary = GameData.WEATHER_TYPES.get(GameState.weather, {})
	var ov: Color = w_def.get("overlay", Color(0, 0, 0, 0))
	if ov.a > 0.001:
		draw_rect(Rect2(Vector2.ZERO, sz), ov)
	if GameState.weather == "rain" or GameState.weather == "storm" or GameState.weather == "acid_rain":
		var drop_col := Color(0.65, 0.95, 0.2, 0.45) if GameState.weather == "acid_rain" else Color(0.7, 0.85, 1.0, 0.35)
		for idx in range(18):
			var rx := fmod(float(idx * 97) + _time * 180.0, sz.x)
			var ry := fmod(float(idx * 61) + _time * 520.0, sz.y)
			draw_line(Vector2(rx, ry), Vector2(rx - 6.0, ry + 18.0), drop_col, 1.5)
