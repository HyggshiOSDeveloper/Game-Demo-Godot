extends Control

var engine := CombatEngine.new()
var board_canvas: BoardCanvas = null
var ui_root: Control = null
var hud_root: Control = null

# Dynamic HUD references
var _hud_sun_label: Label = null
var _hud_wave_label: Label = null
var _hud_weather_label: Label = null
var _hud_msg_label: Label = null
var _hud_speed_btn: Button = null
var _hud_mission_label: Label = null
var _hud_comms_panel: PanelContainer = null
var _hud_comms_title: Label = null
var _hud_comms_msg: Label = null
var _hud_seed_buttons: Dictionary = {}
var _hud_shovel_btn: Button = null
var _hud_support_btns: Dictionary = {}
var _hud_share_btn: Button = null
var _hud_autoskip_btn: Button = null
var _hud_skip_btn: Button = null
var _overlay_panel: PanelContainer = null
var _fps_label: Label = null

# Screen state helpers
var _unit_list_category: String = "all"
var _briefing_timer: float = 0.0
var _briefing_label: RichTextLabel = null
var _gacha_msg: String = ""

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if AudioMgr.main_font:
		var t := Theme.new()
		t.default_font = AudioMgr.main_font
		t.default_font_size = 15
		theme = t

	board_canvas = get_node_or_null("BoardCanvas")
	if board_canvas == null:
		board_canvas = BoardCanvas.new()
		board_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(board_canvas)
	board_canvas.engine = engine
	board_canvas.board_clicked.connect(_on_board_clicked)

	hud_root = get_node_or_null("HUDRoot")
	if hud_root == null:
		hud_root = Control.new()
		hud_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(hud_root)

	ui_root = get_node_or_null("UIRoot")
	if ui_root == null:
		ui_root = Control.new()
		ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(ui_root)

	_fps_label = get_node_or_null("FPSLabel")
	if _fps_label == null:
		_fps_label = Label.new()
		_fps_label.position = Vector2(8, 8)
		add_child(_fps_label)
	_fps_label.add_theme_color_override("font_color", Color(0.3, 1.0, 0.3))

	resized.connect(_on_resized)
	_rebuild_screen()

func _on_resized() -> void:
	if GameState.game_state == "playing":
		engine.grid.init_grid(size.x, size.y)

func _process(delta: float) -> void:
	_fps_label.visible = GameState.show_fps
	if GameState.show_fps:
		_fps_label.text = "FPS: %d" % Engine.get_frames_per_second()

	if GameState.game_state == "mission_briefing" and _briefing_label != null:
		var m: Dictionary = GameData.missions_by_id.get(GameState.current_mission, {})
		var full_txt := "\n".join(PackedStringArray(m.get("briefing", [])))
		_briefing_timer += delta
		_briefing_label.visible_characters = mini(full_txt.length(), int(floor(_briefing_timer * 42.0)))

	if GameState.game_state == "playing":
		var prev_state := GameState.game_state
		engine.step(delta)
		_update_hud()
		if GameState.game_state != prev_state:
			_show_end_overlay()

var _paused_origin: bool = false

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if GameState.game_state == "playing":
			_paused_origin = true
			_goto_state("paused")
		elif GameState.game_state == "paused":
			_paused_origin = false
			_goto_state("playing")
		elif GameState.game_state == "unit_detail":
			_goto_state("unit_list")
		elif (GameState.game_state == "settings" or GameState.game_state == "unit_list") and _paused_origin:
			_goto_state("paused")
		elif GameState.game_state != "menu":
			_paused_origin = false
			_goto_state("menu")

func _goto_state(st: String) -> void:
	GameState.previous_state = GameState.game_state
	GameState.game_state = st
	_rebuild_screen()

func _clear_children(node: Node, keep_names: Array[String] = []) -> void:
	for c in node.get_children():
		if keep_names.has(c.name):
			if node == ui_root:
				c.visible = false
		else:
			c.queue_free()

func _rebuild_screen() -> void:
	_clear_children(ui_root, ["MainMenu", "ModeSelect", "PauseMenu"])
	_clear_children(hud_root, ["TopBar", "SideBar", "CommsPanel"])
	_overlay_panel = null
	_briefing_label = null
	board_canvas.visible = (GameState.game_state == "playing" or GameState.game_state == "paused" or GameState.game_state == "gameover" or GameState.game_state == "win" or GameState.game_state == "mission_complete" or GameState.game_state == "mission_failed")
	hud_root.visible = board_canvas.visible

	match GameState.game_state:
		"menu":
			_paused_origin = false
			_build_main_menu()
		"menu_select_mode":
			_build_mode_select()
		"menu_select_skirmish_length":
			_build_skirmish_length()
		"menu_select_difficulty":
			_build_skirmish_difficulty()
		"menu_select_endless_map":
			_build_map_select()
		"loadout_select":
			_build_loadout_select()
		"menu_missions":
			_build_mission_select()
		"mission_briefing":
			_build_mission_briefing()
		"unit_list":
			_build_unit_list()
		"unit_detail":
			_build_unit_detail()
		"tech_tree":
			_build_tech_tree()
		"menu_custom_battle":
			_build_custom_battle()
		"gacha":
			_build_gacha_screen()
		"settings":
			_build_settings_screen()
		"playing":
			_build_hud()
		"paused":
			_build_hud()
			_build_pause_menu()
		"gameover", "win", "mission_complete", "mission_failed":
			_build_hud()
			_show_end_overlay()

# =========================================================
# UI HELPERS
# =========================================================
func _add_bg(parent: Control, col: Color = Color(0.09, 0.11, 0.16)) -> void:
	var bg := ColorRect.new()
	bg.color = col
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(bg)

func _make_btn(text: String, min_size: Vector2 = Vector2(260, 46), accent: Color = Color(0.22, 0.34, 0.52)) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = min_size
	var sb := StyleBoxFlat.new()
	sb.bg_color = accent
	sb.set_corner_radius_all(8)
	sb.set_border_width_all(1)
	sb.border_color = accent.lightened(0.25)
	btn.add_theme_stylebox_override("normal", sb)
	var sb_h := sb.duplicate()
	sb_h.bg_color = accent.lightened(0.15)
	btn.add_theme_stylebox_override("hover", sb_h)
	return btn

func _make_unit_btn(unit_key: String, label_text: String, min_size: Vector2, accent: Color, icon_size: Vector2 = Vector2(44, 44), vertical: bool = false) -> Button:
	var btn := _make_btn("", min_size, accent)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 6)
	margin.add_theme_constant_override("margin_right", 6)
	margin.add_theme_constant_override("margin_top", 4)
	margin.add_theme_constant_override("margin_bottom", 4)
	btn.add_child(margin)

	var box: BoxContainer = VBoxContainer.new() if vertical else HBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 4 if vertical else 8)
	margin.add_child(box)

	var preview := UnitPreview.new(unit_key, icon_size)
	preview.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	preview.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.add_child(preview)

	var lbl := Label.new()
	lbl.name = "UnitLabel"
	lbl.text = label_text
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if vertical else HORIZONTAL_ALIGNMENT_LEFT
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if not vertical:
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		lbl.add_theme_font_size_override("font_size", 12)
	box.add_child(lbl)
	return btn

func _make_card(bg: Color = Color(0.14, 0.17, 0.24), border: Color = Color(0.28, 0.34, 0.45)) -> PanelContainer:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(14)
	pc.add_theme_stylebox_override("panel", sb)
	return pc

# =========================================================
# MAIN MENU & MODE FLOW
# =========================================================
var _menu_wired: bool = false

func _build_main_menu() -> void:
	var mm := ui_root.get_node_or_null("MainMenu")
	if mm != null:
		mm.visible = true
		var vbox := mm.get_node("MenuCenter/MenuVBox")
		vbox.get_node("SubLabel").text = "Godot 4.7 Edition  |  Coins: $%d" % GameState.gacha_coins
		var cont_btn: Button = vbox.get_node("ContinueBtn")
		cont_btn.visible = GameState.has_save
		var gacha_btn: Button = vbox.get_node("GachaBtn")
		gacha_btn.text = "GACHA & UNLOCK UNITS ($%d)" % GameState.gacha_coins
		if not _menu_wired:
			_menu_wired = true
			cont_btn.pressed.connect(func():
				if engine.load_match(size.x, size.y):
					_rebuild_screen()
			)
			vbox.get_node("PlayBtn").pressed.connect(func(): _goto_state("menu_select_mode"))
			gacha_btn.pressed.connect(func():
				_gacha_msg = ""
				_goto_state("gacha")
			)
			vbox.get_node("UnitsBtn").pressed.connect(func(): _goto_state("unit_list"))
			if vbox.has_node("TechBtn"):
				vbox.get_node("TechBtn").pressed.connect(func(): _goto_state("tech_tree"))
			vbox.get_node("SettingsBtn").pressed.connect(func(): _goto_state("settings"))
			vbox.get_node("QuitBtn").pressed.connect(func(): get_tree().quit())
		return
	_add_bg(ui_root)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.add_child(center)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	center.add_child(vbox)

	var title := Label.new()
	title.text = "PLANTS VS ZOMBIES - SOVIET EDITION"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.25))
	vbox.add_child(title)

	var sub := Label.new()
	sub.text = "Godot 4.7 Edition  |  Coins: $%d" % GameState.gacha_coins
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_color_override("font_color", Color(0.75, 0.88, 1.0))
	vbox.add_child(sub)

	if GameState.has_save:
		var cont_btn := _make_btn("CONTINUE SAVED GAME", Vector2(320, 48), Color(0.18, 0.55, 0.28))
		cont_btn.pressed.connect(func():
			if engine.load_match(size.x, size.y):
				_rebuild_screen()
		)
		vbox.add_child(cont_btn)

	var play_btn := _make_btn("PLAY / SELECT MODE", Vector2(320, 48), Color(0.75, 0.22, 0.2))
	play_btn.pressed.connect(func(): _goto_state("menu_select_mode"))
	vbox.add_child(play_btn)

	var gacha_btn := _make_btn("GACHA & UNLOCK UNITS ($%d)" % GameState.gacha_coins, Vector2(320, 46), Color(0.55, 0.28, 0.68))
	gacha_btn.pressed.connect(func():
		_gacha_msg = ""
		_goto_state("gacha")
	)
	vbox.add_child(gacha_btn)

	var units_btn := _make_btn("UNIT ENCYCLOPEDIA & UPGRADES", Vector2(320, 46), Color(0.22, 0.42, 0.62))
	units_btn.pressed.connect(func(): _goto_state("unit_list"))
	vbox.add_child(units_btn)

	var tech_btn := _make_btn("TECHNOLOGY TREE", Vector2(320, 46), Color(0.20, 0.50, 0.56))
	tech_btn.pressed.connect(func(): _goto_state("tech_tree"))
	vbox.add_child(tech_btn)

	var settings_btn := _make_btn("SETTINGS", Vector2(320, 44), Color(0.26, 0.30, 0.38))
	settings_btn.pressed.connect(func(): _goto_state("settings"))
	vbox.add_child(settings_btn)

	var quit_btn := _make_btn("QUIT", Vector2(320, 42), Color(0.35, 0.18, 0.18))
	quit_btn.pressed.connect(func(): get_tree().quit())
	vbox.add_child(quit_btn)

var _mode_wired: bool = false

func _build_mode_select() -> void:
	var ms := ui_root.get_node_or_null("ModeSelect")
	if ms != null:
		ms.visible = true
		if not _mode_wired:
			_mode_wired = true
			var vbox := ms.get_node("Center/VBox")
			vbox.get_node("TradBtn").pressed.connect(func():
				GameState.game_mode = "traditional"
				_open_loadout()
			)
			vbox.get_node("EndlessBtn").pressed.connect(func():
				GameState.game_mode = "endless"
				_goto_state("menu_select_endless_map")
			)
			vbox.get_node("SkirmishBtn").pressed.connect(func():
				GameState.game_mode = "skirmish"
				_goto_state("menu_select_skirmish_length")
			)
			vbox.get_node("MissionsBtn").pressed.connect(func():
				GameState.game_mode = "missions"
				_goto_state("menu_missions")
			)
			if vbox.has_node("BossRushBtn"):
				vbox.get_node("BossRushBtn").pressed.connect(func():
					GameState.game_mode = "boss_rush"
					_open_loadout()
				)
			if vbox.has_node("CustomBtn"):
				vbox.get_node("CustomBtn").pressed.connect(func():
					GameState.game_mode = "custom"
					_goto_state("menu_custom_battle")
				)
			vbox.get_node("BackBtn").pressed.connect(func(): _goto_state("menu"))
		return
	_add_bg(ui_root)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.add_child(center)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	center.add_child(vbox)

	var h := Label.new()
	h.text = "SELECT GAME MODE"
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_theme_font_size_override("font_size", 28)
	vbox.add_child(h)

	var b_trad := _make_btn("TRADITIONAL (5 Waves + Boss)", Vector2(360, 50), Color(0.22, 0.52, 0.28))
	b_trad.pressed.connect(func():
		GameState.game_mode = "traditional"
		_open_loadout()
	)
	vbox.add_child(b_trad)

	var b_end := _make_btn("ENDLESS MODE (4 Maps)", Vector2(360, 50), Color(0.65, 0.38, 0.14))
	b_end.pressed.connect(func():
		GameState.game_mode = "endless"
		_goto_state("menu_select_endless_map")
	)
	vbox.add_child(b_end)

	var b_skir := _make_btn("SKIRMISH CO-OP (With AI Ally)", Vector2(360, 50), Color(0.20, 0.42, 0.68))
	b_skir.pressed.connect(func():
		GameState.game_mode = "skirmish"
		_goto_state("menu_select_skirmish_length")
	)
	vbox.add_child(b_skir)

	var b_miss := _make_btn("SOVIET CAMPAIGN MISSIONS (10 Missions)", Vector2(360, 50), Color(0.72, 0.18, 0.18))
	b_miss.pressed.connect(func():
		GameState.game_mode = "missions"
		_goto_state("menu_missions")
	)
	vbox.add_child(b_miss)

	var b_boss := _make_btn("BOSS RUSH (Consecutive Bosses)", Vector2(360, 50), Color(0.55, 0.22, 0.65))
	b_boss.pressed.connect(func():
		GameState.game_mode = "boss_rush"
		_open_loadout()
	)
	vbox.add_child(b_boss)

	var b_cust := _make_btn("CUSTOM BATTLE (Sandbox Setup)", Vector2(360, 50), Color(0.22, 0.45, 0.65))
	b_cust.pressed.connect(func():
		GameState.game_mode = "custom"
		_goto_state("menu_custom_battle")
	)
	vbox.add_child(b_cust)

	var back := _make_btn("BACK", Vector2(220, 42), Color(0.3, 0.3, 0.35))
	back.pressed.connect(func(): _goto_state("menu"))
	vbox.add_child(back)

func _build_skirmish_length() -> void:
	_add_bg(ui_root)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.add_child(center)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	center.add_child(vbox)

	var h := Label.new()
	h.text = "SKIRMISH MATCH LENGTH"
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_theme_font_size_override("font_size", 26)
	vbox.add_child(h)

	var b1 := _make_btn("STANDARD (10 Waves)", Vector2(320, 48), Color(0.22, 0.48, 0.68))
	b1.pressed.connect(func():
		GameState.skirmish_endless = false
		_goto_state("menu_select_difficulty")
	)
	vbox.add_child(b1)

	var b2 := _make_btn("ENDLESS SKIRMISH (No Wave Cap)", Vector2(320, 48), Color(0.65, 0.35, 0.15))
	b2.pressed.connect(func():
		GameState.skirmish_endless = true
		_goto_state("menu_select_difficulty")
	)
	vbox.add_child(b2)

	var back := _make_btn("BACK", Vector2(200, 40), Color(0.3, 0.3, 0.35))
	back.pressed.connect(func(): _goto_state("menu_select_mode"))
	vbox.add_child(back)

func _build_skirmish_difficulty() -> void:
	_add_bg(ui_root)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.add_child(center)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	center.add_child(vbox)

	var h := Label.new()
	h.text = "SELECT AI ALLY DIFFICULTY"
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_theme_font_size_override("font_size", 26)
	vbox.add_child(h)

	for d in AIAlly.ORDER:
		var cfg: Dictionary = AIAlly.DIFFICULTY[d]
		var btn := _make_btn("%s (%s)" % [cfg["label"], ", ".join(PackedStringArray(cfg["bullets"]))], Vector2(480, 48))
		btn.pressed.connect(func():
			GameState.skirmish_difficulty = d
			_open_loadout()
		)
		vbox.add_child(btn)

	var back := _make_btn("BACK", Vector2(200, 40), Color(0.3, 0.3, 0.35))
	back.pressed.connect(func(): _goto_state("menu_select_skirmish_length"))
	vbox.add_child(back)

func _build_map_select() -> void:
	_add_bg(ui_root)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 40)
	margin.add_theme_constant_override("margin_right", 40)
	margin.add_theme_constant_override("margin_top", 30)
	margin.add_theme_constant_override("margin_bottom", 30)
	ui_root.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 18)
	margin.add_child(vbox)

	var h := Label.new()
	h.text = "SELECT ENDLESS BATTLEFIELD"
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_theme_font_size_override("font_size", 26)
	vbox.add_child(h)

	var grid_c := GridContainer.new()
	grid_c.columns = 2
	grid_c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid_c.add_theme_constant_override("h_separation", 16)
	grid_c.add_theme_constant_override("v_separation", 16)
	vbox.add_child(grid_c)

	for m in GameData.MAPS:
		var card := _make_card(Color(0.12, 0.15, 0.22), m["borderColor"])
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 8)
		card.add_child(cv)

		var t := Label.new()
		t.text = "%s  [%s]" % [m["title"], m["badge"]]
		t.add_theme_font_size_override("font_size", 20)
		t.add_theme_color_override("font_color", m["borderColor"])
		cv.add_child(t)

		var d := Label.new()
		d.text = m["desc"]
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cv.add_child(d)

		var sel_btn := _make_btn("DEPLOY HERE", Vector2(200, 40), m["color"])
		sel_btn.pressed.connect(func():
			GameState.endless_map = m["id"]
			_open_loadout()
		)
		cv.add_child(sel_btn)
		grid_c.add_child(card)

	var back := _make_btn("BACK", Vector2(200, 40), Color(0.3, 0.3, 0.35))
	back.pressed.connect(func(): _goto_state("menu_select_mode"))
	vbox.add_child(back)

func _open_loadout() -> void:
	GameState.loadout_selection.clear()
	for k in GameState.get_active_seeds():
		if GameState.loadout_selection.size() < 10:
			GameState.loadout_selection[k] = true
	_goto_state("loadout_select")

func _build_loadout_select() -> void:
	_add_bg(ui_root)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 32)
	margin.add_theme_constant_override("margin_right", 32)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 24)
	ui_root.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	margin.add_child(vbox)

	var header := Label.new()
	header.text = "SELECT LOADOUT (Max 10 Units) — Selected: %d / 10" % GameState.loadout_selection.size()
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_theme_font_size_override("font_size", 24)
	vbox.add_child(header)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(scroll)

	var grid_c := GridContainer.new()
	grid_c.columns = 4
	grid_c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid_c.add_theme_constant_override("h_separation", 10)
	grid_c.add_theme_constant_override("v_separation", 10)
	scroll.add_child(grid_c)

	for k in GameData.SEED_ORDER:
		var def: Dictionary = GameData.plants[k]
		var unlocked := bool(GameState.gacha_unlocked.get(k, false))
		var selected := bool(GameState.loadout_selection.get(k, false))
		var col := Color(0.18, 0.55, 0.28) if selected else (Color(0.20, 0.24, 0.32) if unlocked else Color(0.12, 0.12, 0.15))
		var btn := _make_unit_btn(k, "%s\n%d Sun%s" % [def["name"], int(def["cost"]), "" if unlocked else " [LOCKED]"], Vector2(230, 68), col, Vector2(44, 44), false)
		btn.disabled = not unlocked
		btn.pressed.connect(func():
			if GameState.loadout_selection.get(k, false):
				GameState.loadout_selection.erase(k)
			elif GameState.loadout_selection.size() < 10:
				GameState.loadout_selection[k] = true
			_rebuild_screen()
		)
		grid_c.add_child(btn)

	var hbox := HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 16)
	vbox.add_child(hbox)

	var back := _make_btn("BACK", Vector2(180, 44), Color(0.3, 0.3, 0.35))
	back.pressed.connect(func(): _goto_state("menu_select_mode"))
	hbox.add_child(back)

	var start_btn := _make_btn("START BATTLE!", Vector2(260, 44), Color(0.75, 0.22, 0.2))
	start_btn.pressed.connect(func():
		GameState.selected_seeds.clear()
		for k in GameData.SEED_ORDER:
			if GameState.loadout_selection.get(k, false):
				GameState.selected_seeds.append(k)
		if GameState.game_mode == "missions" and not GameState.current_mission.is_empty():
			engine.setup_mission(GameState.current_mission, size.x, size.y)
		else:
			engine.setup_new_match(size.x, size.y)
		_goto_state("playing")
	)
	hbox.add_child(start_btn)

# =========================================================
# MISSIONS
# =========================================================
func _build_mission_select() -> void:
	_add_bg(ui_root)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 32)
	margin.add_theme_constant_override("margin_right", 32)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 24)
	ui_root.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	margin.add_child(vbox)

	var h := Label.new()
	h.text = "SOVIET CAMPAIGN MISSIONS"
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_theme_font_size_override("font_size", 26)
	h.add_theme_color_override("font_color", Color(1.0, 0.35, 0.3))
	vbox.add_child(h)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(scroll)

	var grid_c := GridContainer.new()
	grid_c.columns = 2
	grid_c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid_c.add_theme_constant_override("h_separation", 12)
	grid_c.add_theme_constant_override("v_separation", 12)
	scroll.add_child(grid_c)

	for i in range(GameData.missions.size()):
		var m: Dictionary = GameData.missions[i]
		var mid: String = m["id"]
		var unlocked := bool(GameState.mission_unlocked.get(mid, false))
		var completed := bool(GameState.mission_completed.get(mid, false))
		var status := " [COMPLETED]" if completed else ("" if unlocked else " [LOCKED]")
		var btn := _make_btn("M%d: %s%s\n%s" % [i + 1, m["title"], status, m["subtitle"]], Vector2(420, 68), Color(0.2, 0.45, 0.25) if completed else (m["color"] if unlocked else Color(0.15, 0.15, 0.18)))
		btn.disabled = not unlocked
		btn.pressed.connect(func():
			GameState.current_mission = mid
			_briefing_timer = 0.0
			_goto_state("mission_briefing")
		)
		grid_c.add_child(btn)

	var back := _make_btn("BACK", Vector2(200, 42), Color(0.3, 0.3, 0.35))
	back.pressed.connect(func(): _goto_state("menu_select_mode"))
	vbox.add_child(back)

func _build_mission_briefing() -> void:
	_add_bg(ui_root, Color(0.08, 0.05, 0.05))
	var m: Dictionary = GameData.missions_by_id.get(GameState.current_mission, {})
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.add_child(center)

	var card := _make_card(Color(0.12, 0.08, 0.08), Color(0.85, 0.25, 0.2))
	card.custom_minimum_size = Vector2(760, 460)
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	card.add_child(vbox)

	var t := Label.new()
	t.text = "TOP SECRET BRIEFING: %s" % str(m.get("title", ""))
	t.add_theme_font_size_override("font_size", 24)
	t.add_theme_color_override("font_color", Color(1.0, 0.4, 0.3))
	vbox.add_child(t)

	_briefing_label = RichTextLabel.new()
	_briefing_label.text = "\n".join(PackedStringArray(m.get("briefing", [])))
	_briefing_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_briefing_label.visible_characters = 0
	vbox.add_child(_briefing_label)

	var hbox := HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_END
	hbox.add_theme_constant_override("separation", 12)
	vbox.add_child(hbox)

	var back := _make_btn("BACK", Vector2(140, 42), Color(0.3, 0.3, 0.35))
	back.pressed.connect(func(): _goto_state("menu_missions"))
	hbox.add_child(back)

	var deploy := _make_btn("SELECT LOADOUT & DEPLOY", Vector2(260, 42), Color(0.75, 0.2, 0.2))
	deploy.pressed.connect(func(): _open_loadout())
	hbox.add_child(deploy)

# =========================================================
# UNIT ENCYCLOPEDIA & UPGRADES
# =========================================================
func _build_unit_list() -> void:
	_add_bg(ui_root)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	ui_root.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	margin.add_child(vbox)

	var top := HBoxContainer.new()
	vbox.add_child(top)
	var h := Label.new()
	h.text = "UNIT ENCYCLOPEDIA & UPGRADES  (Coins: $%d)" % GameState.gacha_coins
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_theme_font_size_override("font_size", 22)
	top.add_child(h)

	var back := _make_btn("BACK", Vector2(120, 38), Color(0.3, 0.3, 0.35))
	back.pressed.connect(func():
		if _paused_origin:
			_goto_state("paused")
		elif GameState.previous_state == "playing":
			_goto_state("playing")
		else:
			_goto_state("menu")
	)
	top.add_child(back)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	vbox.add_child(tabs)
	for cat in ["all", "weapons", "defense", "soviet", "support"]:
		var tb := _make_btn(cat.to_upper(), Vector2(110, 34), Color(0.28, 0.52, 0.78) if _unit_list_category == cat else Color(0.2, 0.24, 0.3))
		tb.pressed.connect(func():
			_unit_list_category = cat
			_rebuild_screen()
		)
		tabs.add_child(tb)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(scroll)

	var grid_c := GridContainer.new()
	grid_c.columns = 3
	grid_c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid_c.add_theme_constant_override("h_separation", 10)
	grid_c.add_theme_constant_override("v_separation", 10)
	scroll.add_child(grid_c)

	var all_keys: Array[String] = []
	all_keys.append_array(GameData.SEED_ORDER)
	all_keys.append_array(GameData.SUPPORT_POWERS)
	for k in all_keys:
		var def: Dictionary = GameData.plants[k]
		if _unit_list_category != "all" and str(def.get("category", "")) != _unit_list_category:
			continue
		var lv := GameState.get_unit_level(k)
		var max_lv := GameState.get_unit_max_level(k)
		var unlocked := bool(GameState.gacha_unlocked.get(k, false))
		var tier := GameData.get_gacha_tier(k)
		var btn := _make_unit_btn(k, "%s (Lv %d/%d)\n%d Sun | HP %d%s" % [def["name"], lv, max_lv, int(def["cost"]), int(def["hp"]), "" if unlocked else " [LOCKED]"], Vector2(290, 74), tier["bgColor"], Vector2(48, 48), false)
		btn.pressed.connect(func():
			GameState.selected_unit_detail = k
			_goto_state("unit_detail")
		)
		grid_c.add_child(btn)

func _build_unit_detail() -> void:
	_add_bg(ui_root)
	var k := GameState.selected_unit_detail
	var def: Dictionary = GameData.plants.get(k, {})
	var cfg: Dictionary = GameData.UPGRADE_CONFIGS.get(k, {})
	var lv := GameState.get_unit_level(k)
	var max_lv := GameState.get_unit_max_level(k)
	var next_cost := GameState.get_next_upgrade_cost(k)
	var lv_desc := ""
	if not cfg.is_empty():
		lv_desc = str(cfg["levels"][lv - 1].get("desc", ""))

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.add_child(center)

	var card := _make_card()
	card.custom_minimum_size = Vector2(640, 420)
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	card.add_child(vbox)

	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 18)
	vbox.add_child(header_row)

	var preview_box := _make_card(Color(0.10, 0.12, 0.18), Color(0.35, 0.45, 0.6))
	preview_box.custom_minimum_size = Vector2(110, 110)
	header_row.add_child(preview_box)
	preview_box.add_child(UnitPreview.new(k, Vector2(88, 88)))

	var title_v := VBoxContainer.new()
	title_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_v.alignment = BoxContainer.ALIGNMENT_CENTER
	header_row.add_child(title_v)

	var t := Label.new()
	t.text = "%s — Level %d / %d" % [def.get("name", k), lv, max_lv]
	t.add_theme_font_size_override("font_size", 26)
	t.add_theme_color_override("font_color", Color(1.0, 0.85, 0.25))
	title_v.add_child(t)

	var sub_t := Label.new()
	sub_t.text = "Cost: %d Sun   |   HP: %d   |   Damage: %s" % [int(def.get("cost", 0)), int(def.get("hp", 0)), str(def.get("damage", "-"))]
	sub_t.add_theme_color_override("font_color", Color(0.8, 0.9, 1.0))
	title_v.add_child(sub_t)

	var stats := Label.new()
	stats.text = lv_desc
	stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stats.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(stats)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 12)
	vbox.add_child(hbox)

	var back := _make_btn("BACK", Vector2(150, 42), Color(0.3, 0.3, 0.35))
	back.pressed.connect(func(): _goto_state("unit_list"))
	hbox.add_child(back)

	if next_cost > 0:
		var upg := _make_btn("UPGRADE ($%d)  [Have: $%d]" % [next_cost, GameState.gacha_coins], Vector2(320, 42), Color(0.2, 0.58, 0.3))
		upg.disabled = GameState.gacha_coins < next_cost
		upg.pressed.connect(func():
			GameState.upgrade_unit(k)
			_rebuild_screen()
		)
		hbox.add_child(upg)
	else:
		var max_lbl := Label.new()
		max_lbl.text = "MAX LEVEL REACHED"
		max_lbl.add_theme_color_override("font_color", Color(0.3, 1.0, 0.4))
		hbox.add_child(max_lbl)

# =========================================================
# TECHNOLOGY TREE
# =========================================================
func _build_tech_tree() -> void:
	_add_bg(ui_root)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 36)
	margin.add_theme_constant_override("margin_right", 36)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_bottom", 28)
	ui_root.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 16)
	margin.add_child(vbox)

	var top := HBoxContainer.new()
	vbox.add_child(top)
	var h := Label.new()
	h.text = "TECHNOLOGY TREE  |  Coins: $%d" % GameState.gacha_coins
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_theme_font_size_override("font_size", 26)
	h.add_theme_color_override("font_color", Color(0.4, 0.9, 1.0))
	top.add_child(h)

	var back := _make_btn("BACK", Vector2(120, 40), Color(0.3, 0.3, 0.35))
	back.pressed.connect(func(): _goto_state("menu"))
	top.add_child(back)

	var techs: Array[Dictionary] = [
		{"key": "solar_eff", "name": "Solar Efficiency", "desc": "+8% Sun production per level (Solar Panel & Reactors)."},
		{"key": "armor_tech", "name": "Reinforced Armor", "desc": "+10% Max HP per level for all Units, Buildings & Soviet troops."},
		{"key": "munitions", "name": "Advanced Munitions", "desc": "+8% Damage per level for all Units, Tesla Coils & Soviet troops."},
		{"key": "cryo_cooling", "name": "Cryo Cooling Systems", "desc": "-10% Reactor heat/cycle & +15% faster Superweapon cooldown per level."},
	]

	var grid_c := GridContainer.new()
	grid_c.columns = 2
	grid_c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid_c.add_theme_constant_override("h_separation", 16)
	grid_c.add_theme_constant_override("v_separation", 16)
	vbox.add_child(grid_c)

	for td in techs:
		var k: String = str(td["key"])
		var lv: int = GameState.get_tech_level(k)
		var card := _make_card(Color(0.12, 0.16, 0.24), Color(0.32, 0.52, 0.72))
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		grid_c.add_child(card)

		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 10)
		card.add_child(cv)

		var title := Label.new()
		title.text = "%s  —  Level %d / 5" % [str(td["name"]), lv]
		title.add_theme_font_size_override("font_size", 20)
		title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
		cv.add_child(title)

		var desc := Label.new()
		desc.text = str(td["desc"])
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cv.add_child(desc)

		if lv < 5:
			var cost: int = 300 * (lv + 1)
			var btn := _make_btn("RESEARCH LV %d ($%d)" % [lv + 1, cost], Vector2(240, 44), Color(0.18, 0.58, 0.36))
			btn.disabled = GameState.gacha_coins < cost
			btn.pressed.connect(func():
				if GameState.upgrade_tech(k):
					_rebuild_screen()
			)
			cv.add_child(btn)
		else:
			var max_l := Label.new()
			max_l.text = "RESEARCH COMPLETE (MAX)"
			max_l.add_theme_color_override("font_color", Color(0.3, 1.0, 0.45))
			cv.add_child(max_l)

# =========================================================
# CUSTOM BATTLE SETUP
# =========================================================
func _build_custom_battle() -> void:
	_add_bg(ui_root)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.add_child(center)

	var card := _make_card(Color(0.12, 0.15, 0.22), Color(0.32, 0.48, 0.72))
	card.custom_minimum_size = Vector2(560, 420)
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	card.add_child(vbox)

	var h := Label.new()
	h.text = "CUSTOM BATTLE (SANDBOX)"
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_theme_font_size_override("font_size", 24)
	h.add_theme_color_override("font_color", Color(0.4, 0.9, 1.0))
	vbox.add_child(h)

	var sun_row := HBoxContainer.new()
	vbox.add_child(sun_row)
	var sun_lbl := Label.new()
	sun_lbl.text = "Starting Sun: %d" % GameState.custom_start_sun
	sun_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sun_row.add_child(sun_lbl)
	for val in [150, 500, 2000, 10000]:
		var b := _make_btn(str(val), Vector2(76, 36), Color(0.55, 0.42, 0.16) if GameState.custom_start_sun == val else Color(0.24, 0.28, 0.36))
		b.pressed.connect(func():
			GameState.custom_start_sun = val
			_rebuild_screen()
		)
		sun_row.add_child(b)

	var wave_row := HBoxContainer.new()
	vbox.add_child(wave_row)
	var wave_lbl := Label.new()
	wave_lbl.text = "Starting Wave: %d" % GameState.custom_start_wave
	wave_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wave_row.add_child(wave_lbl)
	for wv in [1, 5, 10, 20]:
		var b := _make_btn("W%d" % wv, Vector2(76, 36), Color(0.55, 0.25, 0.25) if GameState.custom_start_wave == wv else Color(0.24, 0.28, 0.36))
		b.pressed.connect(func():
			GameState.custom_start_wave = wv
			_rebuild_screen()
		)
		wave_row.add_child(b)

	var map_row := HBoxContainer.new()
	vbox.add_child(map_row)
	var map_lbl := Label.new()
	map_lbl.text = "Map: %s" % GameState.custom_map.capitalize()
	map_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_row.add_child(map_lbl)
	for mk in ["lawn", "wasteland", "siberia", "industrial"]:
		var b := _make_btn(mk.substr(0, 4).to_upper(), Vector2(76, 36), Color(0.22, 0.52, 0.32) if GameState.custom_map == mk else Color(0.24, 0.28, 0.36))
		b.pressed.connect(func():
			GameState.custom_map = mk
			_rebuild_screen()
		)
		map_row.add_child(b)

	var end_row := HBoxContainer.new()
	vbox.add_child(end_row)
	var end_lbl := Label.new()
	end_lbl.text = "Endless Waves:"
	end_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	end_row.add_child(end_lbl)
	var end_chk := CheckButton.new()
	end_chk.button_pressed = GameState.custom_endless
	end_chk.toggled.connect(func(on: bool): GameState.custom_endless = on)
	end_row.add_child(end_chk)

	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 16)
	vbox.add_child(btns)

	var back := _make_btn("BACK", Vector2(160, 44), Color(0.3, 0.3, 0.35))
	back.pressed.connect(func(): _goto_state("menu_select_mode"))
	btns.add_child(back)

	var start_b := _make_btn("SELECT LOADOUT ->", Vector2(240, 44), Color(0.20, 0.58, 0.32))
	start_b.pressed.connect(func():
		GameState.game_mode = "custom"
		_open_loadout()
	)
	btns.add_child(start_b)

# =========================================================
# GACHA SCREEN
# =========================================================
func _build_gacha_screen() -> void:
	_add_bg(ui_root)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 32)
	margin.add_theme_constant_override("margin_right", 32)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 24)
	ui_root.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	margin.add_child(vbox)

	var top := HBoxContainer.new()
	vbox.add_child(top)
	var h := Label.new()
	h.text = "UNIT GACHA SUPPLY DROP  |  Coins: $%d" % GameState.gacha_coins
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_theme_font_size_override("font_size", 24)
	h.add_theme_color_override("font_color", Color(1.0, 0.85, 0.25))
	top.add_child(h)

	var back := _make_btn("BACK", Vector2(120, 38), Color(0.3, 0.3, 0.35))
	back.pressed.connect(func(): _goto_state("menu"))
	top.add_child(back)

	var roll_box := HBoxContainer.new()
	roll_box.alignment = BoxContainer.ALIGNMENT_CENTER
	roll_box.add_theme_constant_override("separation", 20)
	vbox.add_child(roll_box)

	var r1 := _make_btn("ROLL 1x ($100)", Vector2(220, 48), Color(0.25, 0.55, 0.85))
	r1.pressed.connect(func():
		var res := GameState.roll_gacha(1)
		_gacha_msg = str(res.get("error", "")) if not bool(res["ok"]) else "Rolled 1x!"
		_rebuild_screen()
	)
	roll_box.add_child(r1)

	var r10 := _make_btn("ROLL 10x ($900)", Vector2(220, 48), Color(0.68, 0.25, 0.78))
	r10.pressed.connect(func():
		var res := GameState.roll_gacha(10)
		_gacha_msg = str(res.get("error", "")) if not bool(res["ok"]) else ("Rolled 10x! Duplicate Refund: +$%d" % int(res.get("refund", 0)))
		_rebuild_screen()
	)
	roll_box.add_child(r10)

	if not _gacha_msg.is_empty():
		var ml := Label.new()
		ml.text = _gacha_msg
		ml.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vbox.add_child(ml)

	var grid_c := GridContainer.new()
	grid_c.columns = 5
	grid_c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid_c.add_theme_constant_override("h_separation", 10)
	grid_c.add_theme_constant_override("v_separation", 10)
	vbox.add_child(grid_c)

	for item in GameState.gacha_results:
		var card := _make_card(item["tierBgColor"], item["tierColor"])
		var cv := VBoxContainer.new()
		cv.alignment = BoxContainer.ALIGNMENT_CENTER
		card.add_child(cv)
		var gp := UnitPreview.new(item["unitKey"], Vector2(54, 54))
		gp.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		cv.add_child(gp)
		var tl := Label.new()
		tl.text = "[%s]" % item["tier"]
		tl.add_theme_color_override("font_color", item["tierColor"])
		cv.add_child(tl)
		var nl := Label.new()
		nl.text = item["unitName"]
		nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cv.add_child(nl)
		var sl := Label.new()
		sl.text = "NEW UNLOCK!" if bool(item["isNew"]) else ("DUP +$%d" % int(item["refund"]))
		sl.add_theme_color_override("font_color", Color(0.3, 1.0, 0.4) if bool(item["isNew"]) else Color(1.0, 0.85, 0.3))
		cv.add_child(sl)
		grid_c.add_child(card)

# =========================================================
# SETTINGS SCREEN
# =========================================================
func _build_settings_screen() -> void:
	_add_bg(ui_root)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.add_child(center)

	var card := _make_card()
	card.custom_minimum_size = Vector2(640, 560)
	center.add_child(card)

	var main_v := VBoxContainer.new()
	main_v.add_theme_constant_override("separation", 10)
	card.add_child(main_v)

	var h := Label.new()
	h.text = "SETTINGS"
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_theme_font_size_override("font_size", 26)
	h.add_theme_color_override("font_color", Color(1.0, 0.85, 0.25))
	main_v.add_child(h)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0, 420)
	main_v.add_child(scroll)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 8)
	scroll.add_child(vbox)

	_add_section_header(vbox, "AUDIO")
	_add_toggle(vbox, "Sound Enabled", GameState.sound_enabled, func(v): GameState.sound_enabled = v)
	_add_slider(vbox, "Master Volume", GameState.master_volume, 0.0, 1.0, 0.05, "%d%%", 100.0, func(v): GameState.master_volume = v)
	_add_slider(vbox, "SFX Volume", GameState.sfx_volume, 0.0, 1.0, 0.05, "%d%%", 100.0, func(v): GameState.sfx_volume = v)
	_add_slider(vbox, "Music Volume", GameState.music_volume, 0.0, 1.0, 0.05, "%d%%", 100.0, func(v): GameState.music_volume = v)
	_add_slider(vbox, "EVA Voice Volume", GameState.voice_volume, 0.0, 1.0, 0.05, "%d%%", 100.0, func(v): GameState.voice_volume = v)

	var test_audio_row := HBoxContainer.new()
	test_audio_row.add_theme_constant_override("separation", 10)
	vbox.add_child(test_audio_row)
	var test_sfx := _make_btn("Test SFX", Vector2(140, 32), Color(0.24, 0.42, 0.6))
	test_sfx.pressed.connect(func(): AudioMgr.play_sound("desert_eagle"))
	test_audio_row.add_child(test_sfx)
	var test_voice := _make_btn("Test EVA Voice", Vector2(160, 32), Color(0.55, 0.24, 0.24))
	test_voice.pressed.connect(func(): AudioMgr.play_sound("voice_units_ready"))
	test_audio_row.add_child(test_voice)

	_add_section_header(vbox, "GAMEPLAY")
	_add_cycle_row(vbox, "Game Difficulty", ["easy", "normal", "hard", "nightmare"], GameState.game_difficulty, func(v): GameState.game_difficulty = v)
	_add_cycle_row(vbox, "Default Game Speed", ["1", "2", "4", "6"], str(int(GameState.game_speed)), func(v): GameState.game_speed = float(v))
	_add_toggle(vbox, "Auto Collect Sun", GameState.auto_collect_sun, func(v): GameState.auto_collect_sun = v)
	_add_toggle(vbox, "Auto Skip Wave (Endless)", GameState.auto_skip_wave, func(v): GameState.auto_skip_wave = v)
	_add_toggle(vbox, "Confirm Nuke / Orbital Strike", GameState.confirm_nuke, func(v): GameState.confirm_nuke = v)

	_add_section_header(vbox, "DISPLAY & ACCESSIBILITY")
	_add_toggle(vbox, "Fullscreen", GameState.fullscreen_enabled, func(v): GameState.fullscreen_enabled = v)
	_add_toggle(vbox, "VSync", GameState.vsync_enabled, func(v): GameState.vsync_enabled = v)
	_add_toggle(vbox, "Screen Shake", GameState.screen_shake_enabled, func(v): GameState.screen_shake_enabled = v)
	_add_toggle(vbox, "Show FPS", GameState.show_fps, func(v): GameState.show_fps = v)
	_add_slider(vbox, "UI Scale", GameState.ui_scale_override, 0.75, 1.5, 0.05, "%.2fx", 1.0, func(v): GameState.ui_scale_override = v)
	_add_toggle(vbox, "Large UI", GameState.large_ui, func(v): GameState.large_ui = v)
	_add_toggle(vbox, "Color Blind Mode", GameState.color_blind_mode, func(v): GameState.color_blind_mode = v)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 16)
	main_v.add_child(btn_row)

	var reset_btn := _make_btn("RESET DEFAULTS", Vector2(180, 42), Color(0.55, 0.25, 0.22))
	reset_btn.pressed.connect(func():
		GameState.sound_enabled = true
		GameState.master_volume = 1.0
		GameState.sfx_volume = 1.0
		GameState.music_volume = 0.7
		GameState.voice_volume = 1.0
		GameState.auto_collect_sun = true
		GameState.auto_skip_wave = false
		GameState.screen_shake_enabled = true
		GameState.show_fps = false
		GameState.fullscreen_enabled = false
		GameState.vsync_enabled = true
		GameState.game_difficulty = "normal"
		GameState.game_speed = 1.0
		GameState.confirm_nuke = true
		GameState.ui_scale_override = 1.0
		GameState.large_ui = false
		GameState.color_blind_mode = false
		GameState.save_settings()
		_rebuild_screen()
	)
	btn_row.add_child(reset_btn)

	var back := _make_btn("SAVE & BACK", Vector2(220, 42), Color(0.2, 0.55, 0.3))
	back.pressed.connect(func():
		GameState.save_settings()
		_goto_state("paused" if _paused_origin else "menu")
	)
	btn_row.add_child(back)

var _pause_wired: bool = false

func _build_pause_menu() -> void:
	var pm := ui_root.get_node_or_null("PauseMenu")
	if pm != null:
		pm.visible = true
		if not _pause_wired:
			_pause_wired = true
			var vbox := pm.get_node("Center/Panel/VBox")
			vbox.get_node("ResumeBtn").pressed.connect(func():
				_paused_origin = false
				_goto_state("playing")
			)
			vbox.get_node("UnitsBtn").pressed.connect(func():
				_paused_origin = true
				_goto_state("unit_list")
			)
			vbox.get_node("SettingsBtn").pressed.connect(func():
				_paused_origin = true
				_goto_state("settings")
			)
			vbox.get_node("MainMenuBtn").pressed.connect(func():
				_paused_origin = false
				if GameState.game_mode != "missions":
					engine.save_match()
				_goto_state("menu")
			)

func _add_section_header(parent: Control, title_txt: String) -> void:
	var lbl := Label.new()
	lbl.text = "— %s —" % title_txt
	lbl.add_theme_font_size_override("font_size", 16)
	lbl.add_theme_color_override("font_color", Color(0.45, 0.8, 1.0))
	parent.add_child(lbl)

func _add_toggle(parent: Control, label_txt: String, init_val: bool, cb: Callable) -> void:
	var cb_btn := CheckButton.new()
	cb_btn.text = label_txt
	cb_btn.button_pressed = init_val
	cb_btn.toggled.connect(cb)
	parent.add_child(cb_btn)

func _add_slider(parent: Control, label_txt: String, init_val: float, min_v: float, max_v: float, step_v: float, fmt: String, disp_mult: float, cb: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)
	var lbl := Label.new()
	lbl.text = label_txt
	lbl.custom_minimum_size = Vector2(180, 0)
	row.add_child(lbl)
	var slider := HSlider.new()
	slider.min_value = min_v
	slider.max_value = max_v
	slider.step = step_v
	slider.value = init_val
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size = Vector2(200, 24)
	row.add_child(slider)
	var val_lbl := Label.new()
	val_lbl.custom_minimum_size = Vector2(64, 0)
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val_lbl.text = fmt % (init_val * disp_mult)
	row.add_child(val_lbl)
	slider.value_changed.connect(func(v: float):
		val_lbl.text = fmt % (v * disp_mult)
		cb.call(v)
	)

func _add_cycle_row(parent: Control, label_txt: String, options: Array[String], cur_val: String, cb: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)
	var lbl := Label.new()
	lbl.text = label_txt
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lbl)
	var idx := maxi(0, options.find(cur_val))
	var btn := _make_btn(options[idx].to_upper(), Vector2(160, 32), Color(0.24, 0.34, 0.48))
	btn.pressed.connect(func():
		var next_i := (options.find(btn.text.to_lower()) + 1) % options.size()
		var nv: String = options[next_i]
		btn.text = nv.to_upper()
		cb.call(nv)
	)
	row.add_child(btn)

# =========================================================
# IN-GAME HUD & BOARD INPUT
# =========================================================
var _hud_wired: bool = false

func _build_hud() -> void:
	_hud_seed_buttons.clear()
	_hud_support_btns.clear()
	_hud_autoskip_btn = null
	_hud_skip_btn = null

	var top_panel := hud_root.get_node_or_null("TopBar")
	if top_panel != null:
		var row1 := top_panel.get_node("TopVBox/Row1")
		var row2 := top_panel.get_node("TopVBox/Row2")
		_hud_sun_label = row1.get_node("SunLabel")
		var seed_bar := row1.get_node("SeedScroll/SeedBar")
		_clear_children(seed_bar)
		for k in GameState.get_active_seeds():
			var def: Dictionary = GameData.plants[k]
			var btn := _make_unit_btn(k, "%d" % int(def["cost"]), Vector2(74, 68), def["color"].darkened(0.35), Vector2(36, 36), true)
			btn.pressed.connect(func():
				GameState.selected_support_power = ""
				GameState.selected_seed = "" if GameState.selected_seed == k else k
			)
			seed_bar.add_child(btn)
			_hud_seed_buttons[k] = btn

		_hud_shovel_btn = row1.get_node("ShovelBtn")
		_hud_speed_btn = row1.get_node("SpeedBtn")
		var u_btn: Button = row1.get_node("UnitsBtn")
		var m_btn: Button = row1.get_node("MenuBtn")
		if not _hud_wired:
			_hud_wired = true
			_hud_shovel_btn.pressed.connect(func():
				GameState.selected_support_power = ""
				GameState.selected_seed = "" if GameState.selected_seed == "shovel" else "shovel"
			)
			_hud_speed_btn.pressed.connect(func():
				if GameState.game_speed == 1.0: GameState.game_speed = 2.0
				elif GameState.game_speed == 2.0: GameState.game_speed = 4.0
				elif GameState.game_speed == 4.0: GameState.game_speed = 6.0
				else: GameState.game_speed = 1.0
			)
			u_btn.pressed.connect(func(): _goto_state("unit_list"))
			m_btn.pressed.connect(func():
				if GameState.game_mode != "missions":
					engine.save_match()
				_goto_state("menu")
			)

		_hud_wave_label = row2.get_node("WaveLabel")
		_hud_weather_label = row2.get_node("WeatherLabel")
		_hud_mission_label = row2.get_node("MissionLabel")
		_hud_msg_label = row2.get_node("MsgLabel")

		var side := hud_root.get_node("SideBar")
		_clear_children(side)
		for sp in GameState.get_active_support_powers():
			var def: Dictionary = GameData.plants[sp]
			var sbtn := _make_unit_btn(sp, def["icon"], Vector2(92, 68), def["color"].darkened(0.3), Vector2(36, 36), true)
			sbtn.pressed.connect(func():
				if GameState.support_power_cooldown > 0.0:
					return
				GameState.selected_seed = ""
				GameState.selected_support_power = "" if GameState.selected_support_power == sp else sp
				if not GameState.selected_support_power.is_empty():
					AudioMgr.play_sound("voice_select_target")
			)
			side.add_child(sbtn)
			_hud_support_btns[sp] = sbtn

		if GameState.game_mode == "skirmish":
			_hud_share_btn = _make_btn("Share\n50 Sun", Vector2(92, 54), Color(0.22, 0.52, 0.65))
			_hud_share_btn.pressed.connect(func():
				if GameState.share_sun_cooldown <= 0.0 and GameState.sun >= GameData.SHARE_SUN_AMOUNT:
					GameState.sun -= GameData.SHARE_SUN_AMOUNT
					GameState.ai_sun += GameData.SHARE_SUN_AMOUNT
					GameState.share_sun_cooldown = GameData.SHARE_SUN_COOLDOWN
					engine.add_message("Shared %d Sun with AI Ally!" % GameData.SHARE_SUN_AMOUNT)
			)
			side.add_child(_hud_share_btn)

		_add_endless_hud_buttons(side)

		_hud_comms_panel = hud_root.get_node("CommsPanel")
		_hud_comms_title = _hud_comms_panel.get_node("CommsVBox/CommsTitle")
		_hud_comms_msg = _hud_comms_panel.get_node("CommsVBox/CommsMsg")
		_update_hud()
		return

	# Fallback if TopBar not in scene
	var fb_top_panel := PanelContainer.new()
	fb_top_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	fb_top_panel.offset_left = 8
	fb_top_panel.offset_top = 6
	fb_top_panel.offset_right = -8
	fb_top_panel.offset_bottom = 124
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.10, 0.13, 0.19, 0.90)
	sb.set_corner_radius_all(8)
	fb_top_panel.add_theme_stylebox_override("panel", sb)
	hud_root.add_child(fb_top_panel)

	var top_v := VBoxContainer.new()
	top_v.add_theme_constant_override("separation", 4)
	fb_top_panel.add_child(top_v)

	# Row 1: Sun + Seed Toolbar + Shovel + Speed + Units + Menu
	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 6)
	top_v.add_child(row1)

	_hud_sun_label = Label.new()
	_hud_sun_label.custom_minimum_size = Vector2(96, 68)
	_hud_sun_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hud_sun_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_sun_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.25))
	_hud_sun_label.add_theme_font_size_override("font_size", 18)
	row1.add_child(_hud_sun_label)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0, 72)
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	row1.add_child(scroll)

	var seed_bar := HBoxContainer.new()
	seed_bar.add_theme_constant_override("separation", 6)
	scroll.add_child(seed_bar)

	for k in GameState.get_active_seeds():
		var def: Dictionary = GameData.plants[k]
		var btn := _make_unit_btn(k, "%d" % int(def["cost"]), Vector2(74, 68), def["color"].darkened(0.35), Vector2(36, 36), true)
		btn.pressed.connect(func():
			GameState.selected_support_power = ""
			GameState.selected_seed = "" if GameState.selected_seed == k else k
		)
		seed_bar.add_child(btn)
		_hud_seed_buttons[k] = btn

	_hud_shovel_btn = _make_btn("SHOVEL", Vector2(76, 66), Color(0.45, 0.28, 0.16))
	_hud_shovel_btn.pressed.connect(func():
		GameState.selected_support_power = ""
		GameState.selected_seed = "" if GameState.selected_seed == "shovel" else "shovel"
	)
	row1.add_child(_hud_shovel_btn)

	_hud_speed_btn = _make_btn("1x", Vector2(54, 66), Color(0.22, 0.35, 0.55))
	_hud_speed_btn.pressed.connect(func():
		if GameState.game_speed == 1.0: GameState.game_speed = 2.0
		elif GameState.game_speed == 2.0: GameState.game_speed = 4.0
		elif GameState.game_speed == 4.0: GameState.game_speed = 6.0
		else: GameState.game_speed = 1.0
	)
	row1.add_child(_hud_speed_btn)

	var u_btn := _make_btn("Units", Vector2(64, 66), Color(0.24, 0.42, 0.55))
	u_btn.pressed.connect(func(): _goto_state("unit_list"))
	row1.add_child(u_btn)

	var m_btn := _make_btn("Menu", Vector2(64, 66), Color(0.38, 0.22, 0.22))
	m_btn.pressed.connect(func():
		if GameState.game_mode != "missions":
			engine.save_match()
		_goto_state("menu")
	)
	row1.add_child(m_btn)

	# Row 2: Info bar
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 18)
	top_v.add_child(row2)

	_hud_wave_label = Label.new()
	row2.add_child(_hud_wave_label)

	_hud_weather_label = Label.new()
	row2.add_child(_hud_weather_label)

	_hud_mission_label = Label.new()
	_hud_mission_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	row2.add_child(_hud_mission_label)

	_hud_msg_label = Label.new()
	_hud_msg_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hud_msg_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hud_msg_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.35))
	row2.add_child(_hud_msg_label)

	# Right Sidebar: Support Powers & Share Sun
	var side := VBoxContainer.new()
	side.anchor_left = 1.0
	side.anchor_right = 1.0
	side.offset_left = -102
	side.offset_right = -10
	side.offset_top = 138
	side.add_theme_constant_override("separation", 10)
	hud_root.add_child(side)

	for sp in GameState.get_active_support_powers():
		var def: Dictionary = GameData.plants[sp]
		var sbtn := _make_unit_btn(sp, def["icon"], Vector2(92, 68), def["color"].darkened(0.3), Vector2(36, 36), true)
		sbtn.pressed.connect(func():
			if GameState.support_power_cooldown > 0.0:
				return
			GameState.selected_seed = ""
			GameState.selected_support_power = "" if GameState.selected_support_power == sp else sp
			if not GameState.selected_support_power.is_empty():
				AudioMgr.play_sound("voice_select_target")
		)
		side.add_child(sbtn)
		_hud_support_btns[sp] = sbtn

	if GameState.game_mode == "skirmish":
		_hud_share_btn = _make_btn("Share\n50 Sun", Vector2(92, 54), Color(0.22, 0.52, 0.65))
		_hud_share_btn.pressed.connect(func():
			if GameState.share_sun_cooldown <= 0.0 and GameState.sun >= GameData.SHARE_SUN_AMOUNT:
				GameState.sun -= GameData.SHARE_SUN_AMOUNT
				GameState.ai_sun += GameData.SHARE_SUN_AMOUNT
				GameState.share_sun_cooldown = GameData.SHARE_SUN_COOLDOWN
				engine.add_message("Shared %d Sun with AI Ally!" % GameData.SHARE_SUN_AMOUNT)
		)
		side.add_child(_hud_share_btn)

	_add_endless_hud_buttons(side)

	# EVA Comms Popup
	_hud_comms_panel = _make_card(Color(0.10, 0.06, 0.06, 0.92), Color(0.95, 0.25, 0.2))
	_hud_comms_panel.position = Vector2(14, size.y - 110)
	_hud_comms_panel.custom_minimum_size = Vector2(380, 90)
	_hud_comms_panel.visible = false
	hud_root.add_child(_hud_comms_panel)
	var cv := VBoxContainer.new()
	_hud_comms_panel.add_child(cv)
	_hud_comms_title = Label.new()
	_hud_comms_title.add_theme_color_override("font_color", Color(1.0, 0.35, 0.3))
	cv.add_child(_hud_comms_title)
	_hud_comms_msg = Label.new()
	_hud_comms_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cv.add_child(_hud_comms_msg)

	_update_hud()

func _add_endless_hud_buttons(side: Control) -> void:
	if not GameState.is_endless_mode():
		return
	_hud_autoskip_btn = _make_btn("Auto Skip:\nON" if GameState.auto_skip_wave else "Auto Skip:\nOFF", Vector2(92, 50), Color(0.18, 0.58, 0.34) if GameState.auto_skip_wave else Color(0.28, 0.32, 0.40))
	_hud_autoskip_btn.add_theme_font_size_override("font_size", 12)
	_hud_autoskip_btn.pressed.connect(func():
		GameState.auto_skip_wave = not GameState.auto_skip_wave
		GameState.save_settings()
		_hud_autoskip_btn.text = "Auto Skip:\nON" if GameState.auto_skip_wave else "Auto Skip:\nOFF"
		var col := Color(0.18, 0.58, 0.34) if GameState.auto_skip_wave else Color(0.28, 0.32, 0.40)
		var sb := StyleBoxFlat.new()
		sb.bg_color = col
		sb.set_corner_radius_all(8)
		sb.set_border_width_all(1)
		sb.border_color = col.lightened(0.25)
		_hud_autoskip_btn.add_theme_stylebox_override("normal", sb)
		engine.add_message("Auto Skip Wave: %s" % ("ON" if GameState.auto_skip_wave else "OFF"))
	)
	side.add_child(_hud_autoskip_btn)

	_hud_skip_btn = _make_btn("Skip\nWave >>", Vector2(92, 46), Color(0.55, 0.38, 0.16))
	_hud_skip_btn.add_theme_font_size_override("font_size", 12)
	_hud_skip_btn.pressed.connect(func():
		if not engine.skip_wave_now():
			engine.add_message("Too many zombies on board (>= 80) to skip!")
	)
	side.add_child(_hud_skip_btn)

var _last_hud_sun: int = -1
var _last_hud_wave: String = ""
var _last_hud_weather: String = ""
var _last_hud_mission: String = ""
var _last_hud_msg: String = ""
var _last_hud_speed: float = -1.0

func _update_hud() -> void:
	if _hud_sun_label == null:
		return
	if _last_hud_sun != GameState.sun:
		_last_hud_sun = GameState.sun
		_hud_sun_label.text = "SUN\n%d" % GameState.sun
	if _last_hud_speed != GameState.game_speed:
		_last_hud_speed = GameState.game_speed
		_hud_speed_btn.text = "%dx" % int(GameState.game_speed)

	var wave_txt := "Wave %d" % GameState.wave
	if GameState.game_mode == "traditional":
		wave_txt = "Wave %d / %d" % [GameState.wave, GameState.max_wave]
	elif GameState.game_mode == "skirmish":
		wave_txt += "  |  Ally Sun: %d" % GameState.ai_sun
	if _last_hud_wave != wave_txt:
		_last_hud_wave = wave_txt
		_hud_wave_label.text = wave_txt

	var w_def: Dictionary = GameData.WEATHER_TYPES.get(GameState.weather, {})
	var solar_pct := int(round(float(w_def.get("solarMult", 1.0)) * 100.0))
	var weather_txt := "Weather: %s (Solar %d%%)" % [w_def.get("name", "Sunny"), solar_pct]
	if _last_hud_weather != weather_txt:
		_last_hud_weather = weather_txt
		_hud_weather_label.text = weather_txt

	if _last_hud_msg != GameState.message:
		_last_hud_msg = GameState.message
		_hud_msg_label.text = GameState.message

	var mission_txt := ""
	if GameState.game_mode == "missions" and not GameState.current_mission.is_empty():
		var m: Dictionary = GameData.missions_by_id.get(GameState.current_mission, {})
		var obj: Dictionary = m.get("objective", {})
		if obj.get("type", "") == "kill_count":
			mission_txt = "Kills: %d / %d" % [GameState.mission_kill_count, int(obj["kills"])]
		else:
			mission_txt = "Mission: %s" % m.get("title", "")
	else:
		mission_txt = engine.get_wave_preview()
	if _last_hud_mission != mission_txt:
		_last_hud_mission = mission_txt
		_hud_mission_label.text = mission_txt

	for k in _hud_seed_buttons:
		var btn: Button = _hud_seed_buttons[k]
		var cost := int(GameData.plants[k]["cost"])
		var target_col := Color(1.3, 1.3, 0.7) if GameState.selected_seed == k else (Color.WHITE if GameState.sun >= cost else Color(0.55, 0.55, 0.55))
		if btn.modulate != target_col:
			btn.modulate = target_col
	var shovel_col := Color(1.3, 1.0, 0.6) if GameState.selected_seed == "shovel" else Color.WHITE
	if _hud_shovel_btn.modulate != shovel_col:
		_hud_shovel_btn.modulate = shovel_col

	for sp in _hud_support_btns:
		var sbtn: Button = _hud_support_btns[sp]
		var slbl := sbtn.find_child("UnitLabel", true, false) as Label
		if GameState.support_power_cooldown > 0.0:
			if slbl:
				slbl.text = "%.0fs" % ceilf(GameState.support_power_cooldown)
			if sbtn.modulate != Color(0.5, 0.5, 0.5):
				sbtn.modulate = Color(0.5, 0.5, 0.5)
		else:
			if slbl and slbl.text != GameData.plants[sp]["icon"]:
				slbl.text = GameData.plants[sp]["icon"]
			var scol := Color(1.3, 1.3, 0.7) if GameState.selected_support_power == sp else Color.WHITE
			if sbtn.modulate != scol:
				sbtn.modulate = scol

	if _hud_comms_panel != null:
		var active := bool(engine.comms_popup.get("active", false))
		if _hud_comms_panel.visible != active:
			_hud_comms_panel.visible = active
		if active:
			_hud_comms_title.text = str(engine.comms_popup.get("title", ""))
			_hud_comms_msg.text = str(engine.comms_popup.get("message", ""))

func _on_board_clicked(pos: Vector2) -> void:
	if GameState.game_state == "paused":
		var p_cell := engine.grid.pixel_to_cell(pos)
		board_canvas.inspected_cell = p_cell
		if p_cell.x > 0 and p_cell.y > 0:
			var pl = engine.find_plant_at(p_cell.x, p_cell.y)
			if pl != null:
				var def: Dictionary = GameData.plants.get(pl["key"], {})
				_hud_msg_label.text = "[Tactical] %s Lv%d | HP: %d/%d | DMG: %s" % [def.get("name", pl["key"]), GameState.get_unit_level(pl["key"]), int(pl["hp"]), int(pl["maxhp"]), str(def.get("damage", "-"))]
		return
	if GameState.game_state != "playing":
		return

	# Check manual sun click first
	for i in range(engine.suns.size() - 1, -1, -1):
		var s: Dictionary = engine.suns[i]
		if Vector2(float(s["x"]), float(s["y"])).distance_to(pos) <= 28.0:
			GameState.sun += int(s["value"])
			engine.suns.remove_at(i)
			return

	var cell := engine.grid.pixel_to_cell(pos)
	if cell.x < 1 or cell.y < 1:
		return

	if not GameState.selected_support_power.is_empty():
		var sp := GameState.selected_support_power
		engine.fire_support_power(sp, cell.x, cell.y, "%s inbound!" % GameData.plants[sp]["name"])
		GameState.selected_support_power = ""
		GameState.support_power_cooldown = float(GameData.plants[sp].get("cooldown", GameData.SUPPORT_POWER_COOLDOWN))
		return

	if GameState.selected_seed == "shovel":
		var res := engine.try_shovel(cell.x, cell.y)
		if res != "" and res != "removed":
			engine.add_message(res)
		GameState.selected_seed = ""
		return

	if not GameState.selected_seed.is_empty():
		var res := engine.try_place_plant(cell.x, cell.y, GameState.selected_seed)
		if res != "placed":
			engine.add_message(res)
		else:
			GameState.selected_seed = ""

func _show_end_overlay() -> void:
	if _overlay_panel != null:
		return
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.add_child(center)

	_overlay_panel = _make_card(Color(0.08, 0.10, 0.15, 0.95), Color(1.0, 0.85, 0.25))
	_overlay_panel.custom_minimum_size = Vector2(460, 240)
	center.add_child(_overlay_panel)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 14)
	_overlay_panel.add_child(vbox)

	var title := Label.new()
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	if GameState.game_state == "win" or GameState.game_state == "mission_complete":
		title.text = "VICTORY!"
		title.add_theme_color_override("font_color", Color(0.3, 1.0, 0.4))
	else:
		title.text = "DEFEAT"
		title.add_theme_color_override("font_color", Color(1.0, 0.3, 0.3))
	vbox.add_child(title)

	var msg := Label.new()
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var mins := int(float(engine.battle_stats["elapsed_time"]) / 60.0)
	var secs := int(fmod(float(engine.battle_stats["elapsed_time"]), 60.0))
	var stats_str := "\n\nBattle Stats — Kills: %d  |  Damage: %d  |  Time: %02d:%02d" % [int(engine.battle_stats["kills"]), int(engine.battle_stats["damage_dealt"]), mins, secs]
	msg.text = (GameState.message if not GameState.message.is_empty() else "Battle finished.") + stats_str
	vbox.add_child(msg)

	var btn_menu := _make_btn("RETURN TO MENU", Vector2(220, 44), Color(0.25, 0.42, 0.65))
	btn_menu.pressed.connect(func(): _goto_state("menu"))
	vbox.add_child(btn_menu)
