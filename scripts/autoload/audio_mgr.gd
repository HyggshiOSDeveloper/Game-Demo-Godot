extends Node

var textures: Dictionary = {}
var sounds: Dictionary = {}
var main_font: Font = null
var bold_font: Font = null

var _sfx_players: Array[AudioStreamPlayer] = []

const IMAGE_PATHS: Dictionary = {
	"m1_idle": "res://assets/images/unit_placeholder.png",
	"m1_shoot": "res://assets/images/unit_placeholder_1.png",
	"m1_projectile": "res://assets/images/bullet.png",
	"m202_idle": "res://assets/images/M202.png",
	"m202_shoot": "res://assets/images/M202_1.png",
	"boss": "res://assets/images/Zombie_Boss.png",
	"cannon_idle": "res://assets/images/cannon.png",
	"cannon_shoot": "res://assets/images/cannon_1.png",
	"sniper_idle": "res://assets/images/Sniper.png",
	"sniper_shoot": "res://assets/images/Sniper_1.png",
	"desert_eagle_idle": "res://assets/images/Desert_Eagle.png",
	"desert_eagle_shoot": "res://assets/images/Desert_Eagle_1.png",
	"golden_deagle_idle": "res://assets/images/Golden_Deagle.png",
	"golden_deagle_shoot": "res://assets/images/Golden_Deagle_1.png",
	"solar_idle": "res://assets/images/Solar.png",
	"solar_shoot": "res://assets/images/Solar.png",
	"mini_reactor_idle": "res://assets/images/Mini_Reactor.png",
	"mini_reactor_shoot": "res://assets/images/Mini_Reactor.png",
	"nuclear_reactor_idle": "res://assets/images/Nuclear_reactor.png",
	"nuclear_reactor_shoot": "res://assets/images/Nuclear_reactor.png",
	"emergency_water_idle": "res://assets/images/emergency_water.png",
	"emergency_water_active": "res://assets/images/emergency_water_1.png",
	"infi_wall_idle": "res://assets/images/Infi_Wall.png",
	"laser_gun_idle": "res://assets/images/Laser_Gun.png",
	"laser_gun_shoot": "res://assets/images/Laser_Gun_1.png",
	"ice_gun_idle": "res://assets/images/Ice_Gun.png",
	"ice_gun_shoot": "res://assets/images/Ice_Gun_1.png",
	"orbital_strike_idle": "res://assets/images/Orbital_Strike.png",
	"nuke_attack_idle": "res://assets/images/Nuke_Attack.png",
	"soviet_conyard": "res://assets/images/soviet/Soviet_construction_yard.png",
	"soviet_barracks": "res://assets/images/soviet/Soviet_Barracks.png",
	"soviet_war_factory": "res://assets/images/soviet/Soviet_War_Factory.png",
	"soviet_tesla_coil": "res://assets/images/soviet/Soviet_Tesla_Coil.png",
	"soviet_commander_idle": "res://assets/images/unit_placeholder.png",
	"soviet_commander_shoot": "res://assets/images/unit_placeholder_1.png",
}

const SOUND_PATHS: Dictionary = {
	"m1": "res://assets/sounds/M1.mp3",
	"m202_launch": "res://assets/sounds/Rocket.mp3",
	"m202_boom": "res://assets/sounds/Boom_Rocket.mp3",
	"boss_roar": "res://assets/sounds/Boom_Rocket.mp3",
	"cannon": "res://assets/sounds/cannon.mp3",
	"sniper": "res://assets/sounds/Sniper.mp3",
	"desert_eagle": "res://assets/sounds/Desert_Eagle.mp3",
	"laser_gun": "res://assets/sounds/Laser_Gun.mp3",
	"ice_gun": "res://assets/sounds/Desert_Eagle.mp3",
	"voice_building": "res://assets/sounds/soviet/Building.mp3",
	"voice_construction_complete": "res://assets/sounds/soviet/construction_complete.mp3",
	"voice_new_options": "res://assets/sounds/soviet/New_construction_options.mp3",
	"voice_units_ready": "res://assets/sounds/soviet/units_ready.mp3",
	"voice_superweapon_ready": "res://assets/sounds/soviet/superweapon_ready.mp3",
	"voice_select_target": "res://assets/sounds/soviet/Select_target.mp3",
	"voice_base_attack": "res://assets/sounds/soviet/Our_base_is_under_attack.mp3",
	"voice_unit_attack": "res://assets/sounds/soviet/Unit_under_attack.mp3",
}

func _ready() -> void:
	if ResourceLoader.exists("res://assets/fonts/Fredoka.ttf"):
		main_font = load("res://assets/fonts/Fredoka.ttf")
	elif ResourceLoader.exists("res://assets/fonts/NotoSans.ttf"):
		main_font = load("res://assets/fonts/NotoSans.ttf")
	if ResourceLoader.exists("res://assets/fonts/NotoSans-Bold.ttf"):
		bold_font = load("res://assets/fonts/NotoSans-Bold.ttf")

	for k in IMAGE_PATHS:
		var p: String = IMAGE_PATHS[k]
		if ResourceLoader.exists(p):
			textures[k] = load(p)

	for k in SOUND_PATHS:
		var p: String = SOUND_PATHS[k]
		if ResourceLoader.exists(p):
			sounds[k] = load(p)

	for i in range(16):
		var player := AudioStreamPlayer.new()
		add_child(player)
		_sfx_players.append(player)

func get_texture(key: String) -> Texture2D:
	return textures.get(key, null)

func play_sound(key: String) -> void:
	if not GameState.sound_enabled:
		return
	var stream: AudioStream = sounds.get(key, null)
	if stream == null:
		return
	var is_voice := key.begins_with("voice_")
	var vol_lin := GameState.master_volume * (GameState.voice_volume if is_voice else GameState.sfx_volume)
	if vol_lin <= 0.001:
		return
	for p in _sfx_players:
		if not p.playing:
			p.stream = stream
			p.volume_db = linear_to_db(clampf(vol_lin, 0.001, 1.0))
			p.play()
			return
	# Fallback: reuse first player
	var p0 := _sfx_players[0]
	p0.stream = stream
	p0.volume_db = linear_to_db(clampf(vol_lin, 0.001, 1.0))
	p0.play()
