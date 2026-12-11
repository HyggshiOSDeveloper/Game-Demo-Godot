extends Node

const SUPPORT_POWER_COOLDOWN := 600.0
const SHARE_SUN_AMOUNT := 50
const SHARE_SUN_COOLDOWN := 8.0

const SEED_ORDER: Array[String] = [
	"solar", "desert_eagle", "wallnut", "cherrybomb", "m1", "cannon",
	"m202", "sniper", "mini_reactor", "nuclear_reactor", "emergency_water", "infi_wall",
	"laser_gun", "ice_gun", "golden_deagle",
	"soviet_conyard", "soviet_barracks", "soviet_war_factory", "soviet_tesla_coil", "soviet_commander"
]

const SUPPORT_POWERS: Array[String] = ["orbital_strike", "nuke_attack"]

const BASE_PLANTS: Dictionary = {
	"solar": {
		"name": "Solar Panel", "icon": "SP", "cost": 50, "hp": 125,
		"color": Color(0.2, 0.6, 0.9), "produceInterval": 6.5, "sunValue": 75,
		"armor": 0.1, "category": "defense",
	},
	"desert_eagle": {
		"name": "Desert Eagle", "icon": "DE", "cost": 100, "hp": 100,
		"color": Color(0.6, 0.5, 0.3), "damage": 100,
		"magazine": 10, "reloadTime": 3.0, "shotInterval": 1.5,
		"role": "Booster", "isBooster": true,
		"boosterRange": 3.5, "buffCooldown": -0.05, "buffDamage": 0.05, "buffHP": 0.10,
		"stackable": false, "category": "weapons",
	},
	"wallnut": {
		"name": "Wall-nut", "icon": "WN", "cost": 50, "hp": 1200,
		"color": Color(0.55, 0.35, 0.15), "category": "defense",
	},
	"cherrybomb": {
		"name": "Cherry Bomb", "icon": "CB", "cost": 150, "hp": 1,
		"color": Color(0.8, 0.1, 0.1), "oneShot": true, "radius": 1.2, "damage": 1200,
		"category": "weapons",
	},
	"m1": {
		"name": "M1 Abrams", "icon": "M1", "cost": 250, "hp": 250,
		"color": Color(0.3, 0.5, 0.8), "shootInterval": 3.2, "damage": 450,
		"category": "weapons",
	},
	"m202": {
		"name": "M202 FLASH", "icon": "M202", "cost": 500, "hp": 750,
		"color": Color(0.7, 0.3, 0.2), "damage": 2000,
		"rockets": 4, "reloadTime": 25.0, "shotInterval": 1.8,
		"splashRadius": 100.0, "rowSupport": 3, "category": "weapons",
	},
	"cannon": {
		"name": "Cannon", "icon": "CN", "cost": 300, "hp": 200,
		"color": Color(0.4, 0.2, 0.1), "shootInterval": 4.5, "damage": 1600,
		"aoeRadius": 1.5, "category": "weapons",
	},
	"sniper": {
		"name": "Sniper", "icon": "SNP", "cost": 350, "hp": 250,
		"color": Color(0.3, 0.2, 0.5), "damage": 3200,
		"magazine": 3, "reloadTime": 22.0, "shotInterval": 2.0, "penetrate": 3, "rowRange": 1,
		"category": "weapons",
	},
	"mini_reactor": {
		"name": "Mini Reactor", "icon": "MR", "cost": 350, "hp": 200,
		"color": Color(0.3, 0.8, 0.9), "produceInterval": 3.0, "sunValue": 75,
		"heat": 0.0, "maxHeat": 100.0, "cooling": 2.0, "heatPerProduction": 15.0,
		"isReactor": true, "explosionRadius": 1.5, "explosionDamage": 5000,
		"explosionVisualRadius": 120.0, "explosionDuration": 0.8, "category": "defense",
	},
	"nuclear_reactor": {
		"name": "Nuclear Reactor", "icon": "NR", "cost": 900, "hp": 400,
		"color": Color(0.6, 0.9, 0.3), "produceInterval": 3.0, "sunValue": 150,
		"heat": 0.0, "maxHeat": 100.0, "cooling": 2.0, "heatPerProduction": 15.0,
		"isReactor": true, "explosionRadius": 15.0, "explosionDamage": 99999,
		"explosionVisualRadius": 1200.0, "explosionDuration": 1.4,
		"causesRadiation": true, "radiationRadius": 15.0, "radiationDuration": 30.0, "radiationDps": 40.0,
		"category": "defense",
	},
	"emergency_water": {
		"name": "Emergency Water", "icon": "EW", "cost": 125, "hp": 250,
		"color": Color(0.2, 0.5, 0.9), "energy": false, "support": true,
		"width": 2, "height": 1, "cooling": 15.0, "range": 2.0,
		"waterCapacity": 100.0, "consume": 1.0, "refillTime": 15.0, "category": "defense",
	},
	"infi_wall": {
		"name": "Infi Wall", "icon": "IW", "cost": 2250, "hp": 500,
		"color": Color(0.55, 0.6, 0.75), "regenPerSecond": 25.0,
		"blocksColumn": true, "shieldMax": 25000.0, "category": "defense",
	},
	"laser_gun": {
		"name": "Laser Gun", "icon": "LG", "cost": 4500, "hp": 500,
		"color": Color(0.1, 0.85, 0.95), "damage": 20000,
		"magazine": 1, "reloadTime": 120.0, "beamDuration": 2.0, "dps": 10000,
		"refundSun": 1750, "auraRange": 2.0, "auraHealPerSecond": 15.0,
		"regenPercent": 0.14, "regenInterval": 3.0,
		"lockdownThreshold": 0.01, "lockdownDuration": 15.0, "lockdownCooldown": 90.0,
		"category": "weapons",
	},
	"ice_gun": {
		"name": "Ice Gun", "icon": "IG", "cost": 2375, "hp": 750,
		"color": Color(0.25, 0.75, 0.95), "damage": 4375,
		"shootInterval": 0.2, "reloadTime": 0.2,
		"slowAmount": 0.40, "slowDuration": 3.5, "dps": 21875,
		"category": "weapons",
	},
	"orbital_strike": {
		"name": "Orbital Strike", "icon": "OS", "cost": 0, "hp": 1,
		"color": Color(0.95, 0.45, 0.12), "oneShot": true, "supportPower": true,
		"radius": 15, "damage": 999999, "telegraphTime": 1.1, "beamDuration": 0.5,
		"cooldown": 600.0, "category": "support",
	},
	"nuke_attack": {
		"name": "Nuke Attack", "icon": "NK", "cost": 0, "hp": 1,
		"color": Color(0.55, 0.85, 0.2), "oneShot": true, "supportPower": true,
		"radius": 15, "damage": 999999999, "telegraphTime": 1.6, "beamDuration": 1.2,
		"causesRadiation": true, "radiationRadius": 15.0, "radiationDuration": 30.0, "radiationDps": 400000000.0,
		"cooldown": 600.0, "category": "support",
	},
	"soviet_conyard": {
		"name": "Construction Yard", "icon": "CY", "cost": 200, "hp": 1200,
		"color": Color(0.85, 0.25, 0.2), "isConYard": true, "isSoviet": true,
		"category": "soviet",
	},
	"soviet_barracks": {
		"name": "Soviet Barracks", "icon": "SB", "cost": 150, "hp": 600,
		"color": Color(0.75, 0.2, 0.2), "isSoviet": true, "reqConYard": true,
		"trainType": "soviet_infantry", "trainInterval": 10.0, "category": "soviet",
	},
	"soviet_war_factory": {
		"name": "Soviet War Factory", "icon": "SWF", "cost": 350, "hp": 900,
		"color": Color(0.7, 0.15, 0.15), "isSoviet": true, "reqConYard": true,
		"trainType": "soviet_tank", "trainInterval": 18.0, "spawnPool": ["soviet_tank"],
		"category": "soviet",
	},
	"soviet_tesla_coil": {
		"name": "Tesla Coil", "icon": "TC", "cost": 250, "hp": 450,
		"color": Color(0.3, 0.6, 0.95), "isSoviet": true, "reqConYard": true,
		"damage": 800, "zapInterval": 2.5, "zapRange": 3.2, "chainTargets": 2,
		"category": "soviet",
	},
	"soviet_commander": {
		"name": "Soviet Commander", "icon": "CMD", "cost": 350, "hp": 500,
		"color": Color(0.2, 0.4, 0.85), "isSoviet": true, "isCommander": true, "reqConYard": true,
		"damage": 150, "shotInterval": 1.2, "magazine": 12, "reloadTime": 2.5,
		"auraRange": 2.8, "auraDmgBuff": 0.40, "auraSpeedBuff": 0.30, "category": "soviet",
	},
	"golden_deagle": {
		"name": "Golden Deagle", "icon": "GDE", "cost": 6275, "hp": 150,
		"color": Color(1.0, 0.85, 0.15), "damage": 250,
		"magazine": 3, "reloadTime": 2.5, "shotInterval": 2.0,
		"role": "Celestial Booster", "isBooster": true,
		"boosterRange": 0.5, "buffCooldown": 0.0, "buffDamage": 0.02, "buffHP": 0.05,
		"stackable": false, "pierceCount": 1, "isCelestial": true, "category": "weapons",
	},
}

var plants: Dictionary = {}

const SOVIET_UNITS: Dictionary = {
	"soviet_infantry": {
		"name": "Soviet Conscript", "hp": 250.0, "damage": 60.0, "speed": 45.0,
		"attackRange": 140.0, "attackInterval": 1.2, "color": Color(0.85, 0.25, 0.2), "size": 14.0,
	},
	"soviet_tank": {
		"name": "Rhino Heavy Tank", "hp": 950.0, "damage": 400.0, "speed": 32.0,
		"attackRange": 180.0, "attackInterval": 2.2, "aoeRadius": 1.0,
		"color": Color(0.65, 0.15, 0.15), "size": 22.0,
	},
	"tesla_tank": {
		"name": "Tesla Tank", "hp": 850.0, "damage": 550.0, "speed": 36.0,
		"attackRange": 190.0, "attackInterval": 1.8, "chainTargets": 2,
		"color": Color(0.3, 0.7, 1.0), "size": 20.0,
	},
	"boom_airship": {
		"name": "Boom Airship", "hp": 1800.0, "damage": 800.0, "speed": 22.0,
		"attackRange": 160.0, "attackInterval": 2.5, "aoeRadius": 1.5,
		"color": Color(0.85, 0.35, 0.15), "size": 26.0,
	},
	"rocket_launcher": {
		"name": "Rocket Launcher", "hp": 600.0, "damage": 700.0, "speed": 28.0,
		"attackRange": 260.0, "attackInterval": 3.0, "aoeRadius": 1.2,
		"color": Color(0.75, 0.4, 0.2), "size": 22.0,
	},
}

const ZOMBIES: Dictionary = {
	"basic": {"name": "Basic Zombie", "hp": 200.0, "speed": 22.0, "bite": 22.0, "biteInterval": 0.8, "color": Color(0.5, 0.55, 0.5)},
	"cone": {"name": "Conehead Zombie", "hp": 450.0, "speed": 20.0, "bite": 22.0, "biteInterval": 0.8, "color": Color(0.75, 0.6, 0.4)},
	"boss": {"name": "Zomboss", "hp": 15000.0, "speed": 12.0, "bite": 600.0, "biteInterval": 0.6, "color": Color(0.6, 0.2, 0.2)},
	"bucket": {"name": "Buckethead Zombie", "hp": 800.0, "speed": 18.0, "bite": 35.0, "biteInterval": 0.7, "color": Color(0.4, 0.4, 0.45)},
	"football": {"name": "Football Zombie", "hp": 1200.0, "speed": 28.0, "bite": 40.0, "biteInterval": 0.6, "color": Color(0.2, 0.5, 0.2)},
	"screen_door": {"name": "Screen Door Zombie", "hp": 650.0, "speed": 20.0, "bite": 28.0, "biteInterval": 0.75, "color": Color(0.6, 0.6, 0.55), "frontalShield": 0.25},
	"pole_vault": {"name": "Pole Vaulting Zombie", "hp": 500.0, "speed": 30.0, "bite": 30.0, "biteInterval": 0.7, "color": Color(0.7, 0.5, 0.3), "canVault": true},
	"newspaper": {"name": "Newspaper Zombie", "hp": 400.0, "speed": 22.0, "bite": 25.0, "biteInterval": 0.65, "color": Color(0.8, 0.75, 0.6)},
	"dancer": {"name": "Dancer Zombie", "hp": 700.0, "speed": 24.0, "bite": 32.0, "biteInterval": 0.55, "color": Color(0.9, 0.3, 0.5)},
	"boss_ultimate": {"name": "Ultimate Boss", "hp": 50000.0, "speed": 15.0, "bite": 1000.0, "biteInterval": 0.4, "color": Color(0.8, 0.1, 0.1)},
	"zombie_irradiated": {"name": "Irradiated Zombie", "hp": 950.0, "speed": 24.0, "bite": 35.0, "biteInterval": 0.65, "color": Color(0.2, 0.95, 0.3), "isIrradiated": true},
	"boss_irradiated": {"name": "Irradiated Zomboss", "hp": 38000.0, "speed": 14.0, "bite": 850.0, "biteInterval": 0.45, "color": Color(0.3, 1.0, 0.25), "isIrradiated": true},
	"gargantuar": {"name": "Gargantuar Zombie", "hp": 3200.0, "speed": 14.0, "bite": 120.0, "biteInterval": 1.2, "color": Color(0.45, 0.4, 0.35), "isGargantuar": true},
	"cyborg": {"name": "Cyborg Zombie", "hp": 1600.0, "speed": 20.0, "bite": 40.0, "biteInterval": 0.7, "color": Color(0.35, 0.5, 0.7), "isCyborg": true, "energyShield": 0.30},
	"imp": {"name": "Imp Zombie", "hp": 150.0, "speed": 38.0, "bite": 16.0, "biteInterval": 0.6, "color": Color(0.55, 0.6, 0.45), "isImp": true},
}

const MAPS: Array[Dictionary] = [
	{
		"id": "lawn", "name": "Green Lawn", "title": "Green Lawn", "subtitle": "Classic Frontline",
		"desc": "Standard 11x6 battlefield with lush green grass. Balanced terrain for reliable defensive lines.",
		"badge": "11x6 CLASSIC", "cols": 11, "rows": 6,
		"color": Color(0.25, 0.55, 0.25), "borderColor": Color(0.4, 0.85, 0.35),
	},
	{
		"id": "wasteland", "name": "Radioactive Wasteland", "title": "Radioactive Wasteland", "subtitle": "Chernobyl Exclusion Zone",
		"desc": "Scorched radioactive soil with high mutant density. Beware of toxic radiation hazards.",
		"badge": "11x6 TOXIC", "cols": 11, "rows": 6,
		"color": Color(0.18, 0.35, 0.2), "borderColor": Color(0.3, 0.95, 0.3),
	},
	{
		"id": "siberia", "name": "Siberian Outpost", "title": "Siberian Outpost", "subtitle": "Sub-Zero Blizzard",
		"desc": "Harsh arctic fortress with 7 attack lanes. Requires wide defensive coverage.",
		"badge": "12x7 ARCTIC", "cols": 12, "rows": 7,
		"color": Color(0.2, 0.45, 0.65), "borderColor": Color(0.5, 0.8, 1.0),
	},
	{
		"id": "industrial", "name": "Soviet Industrial Base", "title": "Soviet Industrial Base", "subtitle": "Heavy Armor Depot",
		"desc": "13-column steel and concrete factory. Superior range for Snipers, Tanks & Laser Gun.",
		"badge": "13x6 ARMOR", "cols": 13, "rows": 6,
		"color": Color(0.45, 0.25, 0.2), "borderColor": Color(0.9, 0.45, 0.3),
	},
]

const WEATHER_TYPES: Dictionary = {
	"sunny": {"key": "sunny", "name": "Sunny", "solarMult": 1.0, "overlay": Color(1.0, 0.95, 0.60, 0.0)},
	"cloudy": {"key": "cloudy", "name": "Cloudy", "solarMult": 0.4, "overlay": Color(0.55, 0.55, 0.60, 0.25)},
	"rain": {"key": "rain", "name": "Rainy", "solarMult": 0.2, "overlay": Color(0.25, 0.35, 0.50, 0.35)},
	"storm": {"key": "storm", "name": "Storm", "solarMult": 0.0, "overlay": Color(0.15, 0.15, 0.25, 0.55)},
	"night": {"key": "night", "name": "Night", "solarMult": 0.0, "overlay": Color(0.05, 0.05, 0.20, 0.55)},
	"acid_rain": {"key": "acid_rain", "name": "Acid Rain", "solarMult": 0.0, "overlay": Color(0.55, 0.85, 0.15, 0.40), "fixedDuration": 20.0, "damagePerSecond": 100.0},
}

const WEATHER_POOL: Array[Dictionary] = [
	{"key": "sunny", "weight": 35},
	{"key": "cloudy", "weight": 25},
	{"key": "rain", "weight": 20},
	{"key": "storm", "weight": 10},
	{"key": "night", "weight": 10},
]

const GACHA_COST_SINGLE := 100
const GACHA_COST_TEN := 900

const GACHA_TIERS: Array[Dictionary] = [
	{"id": "rare", "name": "Rare", "rate": 0.450, "weight": 450, "color": Color(0.25, 0.65, 1.0), "bgColor": Color(0.10, 0.22, 0.38), "refund": 35, "units": ["solar", "wallnut", "cherrybomb", "emergency_water", "desert_eagle"]},
	{"id": "epic", "name": "Epic", "rate": 0.250, "weight": 250, "color": Color(0.72, 0.35, 0.95), "bgColor": Color(0.26, 0.12, 0.38), "refund": 60, "units": ["m1", "cannon", "soviet_barracks", "soviet_conyard"]},
	{"id": "legendary", "name": "Legendary", "rate": 0.150, "weight": 150, "color": Color(1.00, 0.75, 0.15), "bgColor": Color(0.38, 0.28, 0.06), "refund": 120, "units": ["m202", "sniper", "mini_reactor", "soviet_war_factory"]},
	{"id": "mythical", "name": "Mythical", "rate": 0.075, "weight": 75, "color": Color(0.95, 0.22, 0.25), "bgColor": Color(0.38, 0.08, 0.10), "refund": 200, "units": ["nuclear_reactor", "soviet_tesla_coil", "soviet_commander"]},
	{"id": "exclusive", "name": "Exclusive", "rate": 0.045, "weight": 45, "color": Color(0.05, 0.90, 0.75), "bgColor": Color(0.05, 0.30, 0.26), "refund": 350, "units": ["infi_wall", "orbital_strike"]},
	{"id": "godly", "name": "Godly", "rate": 0.020, "weight": 20, "color": Color(1.00, 0.20, 0.60), "bgColor": Color(0.38, 0.06, 0.22), "refund": 600, "units": ["ice_gun", "nuke_attack"]},
	{"id": "ultimate", "name": "Ultimate", "rate": 0.008, "weight": 8, "color": Color(1.00, 0.45, 0.05), "bgColor": Color(0.38, 0.16, 0.02), "refund": 1200, "units": ["laser_gun"]},
	{"id": "celestial", "name": "Celestial", "rate": 0.002, "weight": 2, "color": Color(1.00, 0.92, 0.35), "bgColor": Color(0.42, 0.36, 0.12), "refund": 3000, "units": ["golden_deagle"]},
]

const UPGRADE_CONFIGS: Dictionary = {
	"golden_deagle": {
		"name": "Golden Deagle", "category": "combat", "maxLevel": 7,
		"levels": [
			{"cost": 6275, "hp": 150, "damage": 250, "magazine": 3, "shotInterval": 2.0, "reloadTime": 2.5, "boosterRange": 0.5, "buffCooldown": 0.0, "buffDamage": 0.02, "buffHP": 0.05, "pierceCount": 1, "upgradeCost": 2500, "desc": "Celestial sidearm prototype. Fires single golden rounds with a compact 0.5-tile aura."},
			{"cost": 5500, "hp": 300, "damage": 600, "magazine": 4, "shotInterval": 1.6, "reloadTime": 2.2, "boosterRange": 1.2, "buffCooldown": -0.02, "buffDamage": 0.04, "buffHP": 0.08, "pierceCount": 2, "upgradeCost": 5000, "desc": "Enhanced celestial core. Pierces 2 zombies, expanding aura to 1.2 tiles."},
			{"cost": 4800, "hp": 550, "damage": 1200, "magazine": 6, "shotInterval": 1.3, "reloadTime": 2.0, "boosterRange": 2.0, "buffCooldown": -0.05, "buffDamage": 0.06, "buffHP": 0.12, "pierceCount": 3, "upgradeCost": 10000, "desc": "Radiant golden rounds. Pierces 3 zombies with 2.0-tile combat support aura."},
			{"cost": 4200, "hp": 850, "damage": 2000, "magazine": 7, "shotInterval": 1.0, "reloadTime": 1.8, "boosterRange": 2.8, "buffCooldown": -0.08, "buffDamage": 0.08, "buffHP": 0.16, "pierceCount": 4, "upgradeCost": 15000, "desc": "High-energy capacitor. Rapid fire rate (1.0s) piercing 4 targets, 2.8-tile aura."},
			{"cost": 3600, "hp": 1200, "damage": 3000, "magazine": 9, "shotInterval": 0.75, "reloadTime": 1.6, "boosterRange": 3.5, "buffCooldown": -0.10, "buffDamage": 0.10, "buffHP": 0.20, "pierceCount": 4, "upgradeCost": 20000, "desc": "Supreme celestial discharge. 3000 DMG, 9-round magazine, 3.5-tile aura."},
			{"cost": 3000, "hp": 1600, "damage": 4000, "magazine": 10, "shotInterval": 0.55, "reloadTime": 1.4, "boosterRange": 4.2, "buffCooldown": -0.12, "buffDamage": 0.12, "buffHP": 0.22, "pierceCount": 5, "upgradeCost": 22500, "desc": "Near-divine celestial sidearm. 4000 DMG (0.55s rate), massive 4.2-tile aura."},
			{"cost": 2500, "hp": 2000, "damage": 5000, "magazine": 12, "shotInterval": 0.4, "reloadTime": 1.2, "boosterRange": 5.0, "buffCooldown": -0.15, "buffDamage": 0.15, "buffHP": 0.25, "pierceCount": 5, "upgradeCost": null, "desc": "Supreme Celestial Masterpiece. Pierces 5 targets for 5000 DMG (0.4s rate) with 5.0-tile Celestial Aura."},
		]
	},
	"soviet_war_factory": {
		"name": "Soviet War Factory", "category": "soviet", "maxLevel": 2,
		"levels": [
			{"cost": 350, "hp": 900, "trainInterval": 18.0, "spawnPool": ["soviet_tank"], "upgradeCost": 12000, "desc": "Manufactures and deploys a Rhino Heavy Tank down its lane every 18 seconds."},
			{"cost": 300, "hp": 1400, "trainInterval": 14.0, "spawnPool": ["soviet_tank", "tesla_tank", "boom_airship", "rocket_launcher"], "upgradeCost": null, "desc": "Heavy Armor Arsenal: Continuously manufactures Rhino Heavy Tanks, Tesla Tanks, Boom Airships, and Rocket Launchers every 14 seconds!"},
		]
	},
	"desert_eagle": {
		"name": "Desert Eagle", "category": "combat", "maxLevel": 5,
		"levels": [
			{"cost": 100, "hp": 100, "damage": 100, "magazine": 10, "shotInterval": 1.5, "reloadTime": 3.0, "boosterRange": 3.5, "buffCooldown": -0.05, "buffDamage": 0.05, "buffHP": 0.10, "upgradeCost": 500, "desc": "Tactical sidearm. 3.5-tile Booster Aura (-5% CD, +5% DMG, +10% HP)."},
			{"cost": 95, "hp": 135, "damage": 130, "magazine": 11, "shotInterval": 1.35, "reloadTime": 2.8, "boosterRange": 3.7, "buffCooldown": -0.06, "buffDamage": 0.06, "buffHP": 0.12, "upgradeCost": 1200, "desc": "Match-grade barrel: 130 DMG, 1.35s rate, 3.7-tile aura."},
			{"cost": 90, "hp": 175, "damage": 170, "magazine": 12, "shotInterval": 1.2, "reloadTime": 2.5, "boosterRange": 4.0, "buffCooldown": -0.07, "buffDamage": 0.08, "buffHP": 0.15, "upgradeCost": 2500, "desc": "Tactical compensator: 170 DMG, 12-round mag, 4.0-tile aura."},
			{"cost": 85, "hp": 215, "damage": 215, "magazine": 14, "shotInterval": 1.1, "reloadTime": 2.2, "boosterRange": 4.2, "buffCooldown": -0.08, "buffDamage": 0.10, "buffHP": 0.18, "upgradeCost": 4500, "desc": "High-velocity ammo: 215 DMG, 14-round mag, 4.2-tile aura."},
			{"cost": 75, "hp": 260, "damage": 265, "magazine": 15, "shotInterval": 0.95, "reloadTime": 2.0, "boosterRange": 4.5, "buffCooldown": -0.10, "buffDamage": 0.12, "buffHP": 0.20, "upgradeCost": null, "desc": "Elite Officer Sidearm: 265 DMG, 15-round mag, 4.5-tile aura (-10% CD, +12% DMG, +20% HP)."},
		]
	},
	"wallnut": {
		"name": "Wall-nut", "category": "defense", "maxLevel": 4,
		"levels": [
			{"cost": 50, "hp": 1200, "upgradeCost": 600, "desc": "Frontline defense. Absorbs up to 1,200 zombie damage."},
			{"cost": 50, "hp": 2000, "upgradeCost": 1500, "desc": "Hardened shell: Absorbs up to 2,000 zombie damage."},
			{"cost": 50, "hp": 3200, "upgradeCost": 3500, "desc": "Reinforced walnut: Absorbs up to 3,200 zombie damage."},
			{"cost": 50, "hp": 5000, "upgradeCost": null, "desc": "Titan Shell: Absorbs up to 5,000 zombie damage with incredible stalling durability."},
		]
	},
	"cherrybomb": {
		"name": "Cherry Bomb", "category": "combat", "maxLevel": 3,
		"levels": [
			{"cost": 150, "damage": 1200, "radius": 1.2, "upgradeCost": 1200, "desc": "Instant explosive. Deals 1,200 damage in a 3x3 grid area."},
			{"cost": 125, "damage": 2000, "radius": 1.5, "upgradeCost": 3000, "desc": "High explosive: Deals 2,000 damage in a wider 1.5-tile radius."},
			{"cost": 100, "damage": 3500, "radius": 1.8, "upgradeCost": null, "desc": "Thermobaric blast: Deals 3,500 damage in an expansive 1.8-tile area."},
		]
	},
	"m1": {
		"name": "M1 Abrams", "category": "combat", "maxLevel": 4,
		"levels": [
			{"cost": 250, "hp": 250, "damage": 450, "shootInterval": 3.2, "upgradeCost": 800, "desc": "Battle tank firing 450 damage sabot shells down the lane."},
			{"cost": 225, "hp": 350, "damage": 620, "shootInterval": 2.8, "upgradeCost": 2000, "desc": "Upgraded smoothbore gun: 620 DMG, 2.8s reload."},
			{"cost": 200, "hp": 450, "damage": 850, "shootInterval": 2.4, "upgradeCost": 4200, "desc": "Depleted uranium sabots: 850 DMG, 2.4s reload."},
			{"cost": 175, "hp": 600, "damage": 1150, "shootInterval": 2.0, "upgradeCost": null, "desc": "M1A2 SEPv3: 1,150 DMG direct-fire sabot shells every 2.0 seconds."},
		]
	},
	"m202": {
		"name": "M202 FLASH", "category": "combat", "maxLevel": 4,
		"levels": [
			{"cost": 500, "hp": 750, "damage": 2000, "rockets": 4, "reloadTime": 25.0, "shotInterval": 1.8, "splashRadius": 100.0, "upgradeCost": 1500, "desc": "Quad rocket launcher. 2,000 splash DMG (100px radius), covers 3 rows."},
			{"cost": 460, "hp": 900, "damage": 2600, "rockets": 4, "reloadTime": 22.0, "shotInterval": 1.6, "splashRadius": 115.0, "upgradeCost": 3500, "desc": "Incendiary warheads: 2,600 splash DMG, 22s reload."},
			{"cost": 420, "hp": 1100, "damage": 3300, "rockets": 5, "reloadTime": 19.0, "shotInterval": 1.4, "splashRadius": 130.0, "upgradeCost": 7000, "desc": "5-rocket volley: 3,300 splash DMG, 19s reload, 130px radius."},
			{"cost": 380, "hp": 1350, "damage": 4200, "rockets": 6, "reloadTime": 16.0, "shotInterval": 1.2, "splashRadius": 145.0, "upgradeCost": null, "desc": "M202 Super Volley: 6 rockets, 4,200 DMG, 16s reload, 145px massive radius."},
		]
	},
	"cannon": {
		"name": "Cannon", "category": "combat", "maxLevel": 4,
		"levels": [
			{"cost": 300, "hp": 200, "damage": 1600, "shootInterval": 4.5, "aoeRadius": 1.5, "upgradeCost": 1000, "desc": "Heavy artillery. 1,600 AOE damage with 1.5-tile blast radius."},
			{"cost": 275, "hp": 280, "damage": 2200, "shootInterval": 4.0, "aoeRadius": 1.6, "upgradeCost": 2500, "desc": "Reinforced bore: 2,200 AOE damage, 4.0s fire rate."},
			{"cost": 250, "hp": 360, "damage": 2900, "shootInterval": 3.5, "aoeRadius": 1.8, "upgradeCost": 5000, "desc": "Howitzer upgrade: 2,900 AOE damage, 1.8-tile blast radius."},
			{"cost": 220, "hp": 460, "damage": 3800, "shootInterval": 3.0, "aoeRadius": 2.0, "upgradeCost": null, "desc": "Siege Mortar: 3,800 massive AOE damage with 2.0-tile devastating blast."},
		]
	},
	"sniper": {
		"name": "Sniper", "category": "combat", "maxLevel": 13,
		"levels": [
			{"cost": 350, "hp": 250, "damage": 3200, "magazine": 3, "reloadTime": 22.0, "shotInterval": 2.0, "penetrate": 3, "upgradeCost": 1200, "desc": "Heavy rifle. Bullets pierce up to 3 zombies in a line across 3 rows."},
			{"cost": 310, "hp": 320, "damage": 4200, "magazine": 4, "reloadTime": 19.0, "shotInterval": 1.8, "penetrate": 4, "upgradeCost": 3000, "desc": "Armor-piercing sabot: 4,200 DMG, pierces 4 zombies, 19s reload."},
			{"cost": 280, "hp": 400, "damage": 5400, "magazine": 4, "reloadTime": 16.0, "shotInterval": 1.6, "penetrate": 4, "upgradeCost": 6000, "desc": "High-caliber match: 5,400 DMG, 16s reload, supersonic speed."},
			{"cost": 240, "hp": 500, "damage": 7000, "magazine": 5, "reloadTime": 13.0, "shotInterval": 1.4, "penetrate": 5, "upgradeCost": 9500, "desc": "Anti-Materiel Elite: 5-round clip, 7,000 DMG, pierces 5 targets, 13s reload."},
			{"cost": 230, "hp": 580, "damage": 9000, "magazine": 5, "reloadTime": 12.0, "shotInterval": 1.3, "penetrate": 6, "upgradeCost": 13000, "desc": "Tungsten Sabot: 9,000 DMG, pierces 6 targets, 12s reload."},
			{"cost": 220, "hp": 660, "damage": 11500, "magazine": 6, "reloadTime": 11.0, "shotInterval": 1.25, "penetrate": 7, "upgradeCost": 17000, "desc": "Depleted Core: 11,500 DMG, pierces 7 targets, 6-round clip."},
			{"cost": 210, "hp": 750, "damage": 14500, "magazine": 6, "reloadTime": 10.0, "shotInterval": 1.2, "penetrate": 8, "upgradeCost": 22000, "desc": "Rail-assisted Barrel: 14,500 DMG, pierces 8 targets, 10s reload."},
			{"cost": 200, "hp": 850, "damage": 18000, "magazine": 7, "reloadTime": 9.0, "shotInterval": 1.15, "penetrate": 9, "upgradeCost": 28000, "desc": "Hypervelocity Slug: 18,000 DMG, pierces 9 targets, 7-round clip."},
			{"cost": 190, "hp": 960, "damage": 22000, "magazine": 7, "reloadTime": 8.2, "shotInterval": 1.1, "penetrate": 10, "upgradeCost": 35000, "desc": "Gauss Sniper: 22,000 DMG, pierces 10 targets, 8.2s reload."},
			{"cost": 180, "hp": 1080, "damage": 27000, "magazine": 8, "reloadTime": 7.5, "shotInterval": 1.0, "penetrate": 12, "upgradeCost": 43000, "desc": "Orbital Ballistics: 27,000 DMG, pierces 12 targets, 8-round clip."},
			{"cost": 170, "hp": 1220, "damage": 33000, "magazine": 8, "reloadTime": 6.8, "shotInterval": 0.95, "penetrate": 14, "upgradeCost": 52000, "desc": "Plasma Penetrator: 33,000 DMG, pierces 14 targets, 6.8s reload."},
			{"cost": 160, "hp": 1380, "damage": 40000, "magazine": 9, "reloadTime": 6.0, "shotInterval": 0.9, "penetrate": 16, "upgradeCost": 65000, "desc": "Singularity Rifle: 40,000 DMG, pierces 16 targets, 9-round clip."},
			{"cost": 150, "hp": 1600, "damage": 50000, "magazine": 10, "reloadTime": 5.0, "shotInterval": 0.8, "penetrate": 20, "upgradeCost": null, "desc": "Apex Railgun: 50,000 DMG, pierces 20 targets, 10-round clip, 5s reload."},
		]
	},
	"solar": {
		"name": "Solar Panel", "category": "defense", "maxLevel": 4,
		"levels": [
			{"cost": 50, "hp": 125, "produceInterval": 6.5, "sunValue": 75, "armor": 0.1, "upgradeCost": 400, "desc": "Generates 75 Sun every 6.5s. 10% armor."},
			{"cost": 45, "hp": 160, "produceInterval": 5.8, "sunValue": 85, "armor": 0.15, "upgradeCost": 1000, "desc": "High-efficiency photovoltaic: 85 Sun every 5.8s."},
			{"cost": 40, "hp": 200, "produceInterval": 5.0, "sunValue": 100, "armor": 0.2, "upgradeCost": 2200, "desc": "Solar concentrator: 100 Sun every 5.0s, 20% armor."},
			{"cost": 30, "hp": 260, "produceInterval": 4.2, "sunValue": 125, "armor": 0.25, "upgradeCost": null, "desc": "Quantum Solar Array: 125 Sun every 4.2s with 25% armor."},
		]
	},
	"mini_reactor": {
		"name": "Mini Reactor", "category": "defense", "maxLevel": 3,
		"levels": [
			{"cost": 350, "hp": 200, "produceInterval": 3.0, "sunValue": 75, "cooling": 2.0, "upgradeCost": 1500, "desc": "Generates 75 Sun every 3s. Accumulates heat (+15C/cycle)."},
			{"cost": 300, "hp": 300, "produceInterval": 2.8, "sunValue": 100, "cooling": 3.0, "upgradeCost": 3500, "desc": "Cryo-jacket cooling: 100 Sun every 2.8s, +3C/s cooling."},
			{"cost": 250, "hp": 420, "produceInterval": 2.5, "sunValue": 125, "cooling": 4.0, "upgradeCost": null, "desc": "Superconductor Reactor: 125 Sun every 2.5s with rapid +4C/s cooling."},
		]
	},
	"nuclear_reactor": {
		"name": "Nuclear Reactor", "category": "defense", "maxLevel": 3,
		"levels": [
			{"cost": 900, "hp": 400, "produceInterval": 3.0, "sunValue": 150, "cooling": 2.0, "upgradeCost": 3000, "desc": "Generates 150 Sun every 3s. Meltdown wipes entire battlefield (99,999 DMG)."},
			{"cost": 800, "hp": 600, "produceInterval": 2.8, "sunValue": 200, "cooling": 3.0, "upgradeCost": 7500, "desc": "Thorium Core: 200 Sun every 2.8s, reinforced 600 HP."},
			{"cost": 700, "hp": 850, "produceInterval": 2.5, "sunValue": 275, "cooling": 4.0, "upgradeCost": null, "desc": "Fusion Core: 275 Sun every 2.5s with reinforced containment (850 HP)."},
		]
	},
	"emergency_water": {
		"name": "Emergency Water", "category": "defense", "maxLevel": 3,
		"levels": [
			{"cost": 125, "hp": 250, "cooling": 15.0, "refillTime": 15.0, "upgradeCost": 800, "desc": "Cools nearby reactors (-15C/s in 2 tiles) and cleanses radiation."},
			{"cost": 100, "hp": 380, "cooling": 20.0, "refillTime": 12.0, "upgradeCost": 2000, "desc": "High-pressure coolant: -20C/s cooling, 12s refill time."},
			{"cost": 75, "hp": 550, "cooling": 28.0, "refillTime": 9.0, "upgradeCost": null, "desc": "Cryo-Decon System: -28C/s massive cooling, 9s fast refill, cleanses 3 tiles."},
		]
	},
	"infi_wall": {
		"name": "Infi Wall", "category": "defense", "maxLevel": 9,
		"levels": [
			{"cost": 2250, "hp": 500, "shieldMax": 25000.0, "regenPerSecond": 25.0, "upgradeCost": 4000, "desc": "Column force field (25,000 shield HP). Self-regenerates HP & Shield."},
			{"cost": 2000, "hp": 700, "shieldMax": 38000.0, "regenPerSecond": 35.0, "upgradeCost": 8000, "desc": "Dual projector: 38,000 shield HP, faster HP & Shield regen."},
			{"cost": 1800, "hp": 950, "shieldMax": 52000.0, "regenPerSecond": 48.0, "upgradeCost": 14000, "desc": "Cyber barrier: 52,000 shield HP, 48 HP/s + Shield regen."},
			{"cost": 1500, "hp": 1300, "shieldMax": 70000.0, "regenPerSecond": 65.0, "upgradeCost": 20000, "desc": "Aegis Matrix: 70,000 shield HP blocking entire column, 65 HP/s + Shield regen."},
			{"cost": 1450, "hp": 1600, "shieldMax": 92000.0, "regenPerSecond": 85.0, "upgradeCost": 28000, "desc": "Plasma Bastion: 92,000 shield HP, 85 HP/s + Shield regen."},
			{"cost": 1400, "hp": 1950, "shieldMax": 118000.0, "regenPerSecond": 110.0, "upgradeCost": 36000, "desc": "Quantum Bulwark: 118,000 shield HP, 110 HP/s + Shield regen."},
			{"cost": 1350, "hp": 2350, "shieldMax": 148000.0, "regenPerSecond": 140.0, "upgradeCost": 46000, "desc": "Hyper-Shield Wall: 148,000 shield HP, 140 HP/s + Shield regen."},
			{"cost": 1300, "hp": 2800, "shieldMax": 182000.0, "regenPerSecond": 175.0, "upgradeCost": 58000, "desc": "Titan Dome: 182,000 shield HP, 175 HP/s + Shield regen."},
			{"cost": 1200, "hp": 3400, "shieldMax": 225000.0, "regenPerSecond": 220.0, "upgradeCost": null, "desc": "Eternal Fortress: 225,000 shield HP, 220 HP/s + rapid Shield regen."},
		]
	},
	"laser_gun": {
		"name": "Laser Gun", "category": "combat", "maxLevel": 5,
		"levels": [
			{"cost": 4500, "hp": 500, "damage": 20000, "reloadTime": 120.0, "dps": 10000, "refundSun": 1750, "auraHealPerSecond": 15.0, "upgradeCost": 3500, "desc": "Piercing continuous beam (20,000 DMG). +15 HP/s heal aura, regens 14% max HP/3s."},
			{"cost": 4200, "hp": 650, "damage": 25000, "reloadTime": 105.0, "dps": 12500, "refundSun": 1900, "auraHealPerSecond": 20.0, "upgradeCost": 7500, "desc": "Overcharged emitter: 25,000 DMG, 105s reload, +20 HP/s heal aura."},
			{"cost": 3900, "hp": 800, "damage": 31000, "reloadTime": 90.0, "dps": 15500, "refundSun": 2100, "auraHealPerSecond": 25.0, "upgradeCost": 13000, "desc": "Prismatic focuser: 31,000 DMG, 90s reload, +25 HP/s heal aura."},
			{"cost": 3600, "hp": 1000, "damage": 38000, "reloadTime": 75.0, "dps": 19000, "refundSun": 2300, "auraHealPerSecond": 30.0, "upgradeCost": 20000, "desc": "Tachyon lens: 38,000 DMG, 75s reload, +30 HP/s heal aura."},
			{"cost": 3200, "hp": 1300, "damage": 48000, "reloadTime": 60.0, "dps": 24000, "refundSun": 2600, "auraHealPerSecond": 40.0, "upgradeCost": null, "desc": "Death Ray Supreme: 48,000 DMG continuous beam, 60s reload, +40 HP/s heal aura."},
		]
	},
	"ice_gun": {
		"name": "Ice Gun", "category": "combat", "maxLevel": 10,
		"levels": [
			{"cost": 2375, "hp": 750, "damage": 4375, "shootInterval": 0.2, "reloadTime": 0.2, "slowAmount": 0.40, "slowDuration": 3.5, "upgradeCost": 2500, "desc": "Rapid cryo weapon (5 shots/s). Slows zombies by 40% for 3.5s."},
			{"cost": 2200, "hp": 950, "damage": 5200, "shootInterval": 0.19, "reloadTime": 0.19, "slowAmount": 0.45, "slowDuration": 3.8, "upgradeCost": 5500, "desc": "Blizzard chamber: 5,200 DMG, slows zombies by 45% for 3.8s."},
			{"cost": 2000, "hp": 1200, "damage": 6200, "shootInterval": 0.18, "reloadTime": 0.18, "slowAmount": 0.50, "slowDuration": 4.2, "upgradeCost": 9500, "desc": "Sub-zero cryo: 6,200 DMG, slows zombies by 50% for 4.2s."},
			{"cost": 1850, "hp": 1450, "damage": 7300, "shootInterval": 0.17, "reloadTime": 0.17, "slowAmount": 0.55, "slowDuration": 4.6, "upgradeCost": 15000, "desc": "Absolute Zero: 7,300 DMG, slows zombies by 55% for 4.6s."},
			{"cost": 1650, "hp": 1800, "damage": 8800, "shootInterval": 0.15, "reloadTime": 0.15, "slowAmount": 0.65, "slowDuration": 5.2, "upgradeCost": 22000, "desc": "Glacial Tempest: 8,800 DMG (6.7 shots/s), slows zombies by 65% for 5.2s."},
			{"cost": 1600, "hp": 2150, "damage": 10800, "shootInterval": 0.14, "reloadTime": 0.14, "slowAmount": 0.68, "slowDuration": 5.6, "upgradeCost": 29000, "desc": "Permafrost Core: 10,800 DMG, 68% slow for 5.6s."},
			{"cost": 1550, "hp": 2550, "damage": 13200, "shootInterval": 0.13, "reloadTime": 0.13, "slowAmount": 0.72, "slowDuration": 6.0, "upgradeCost": 37000, "desc": "Cryo Vortex: 13,200 DMG, 72% slow for 6.0s."},
			{"cost": 1500, "hp": 3000, "damage": 16000, "shootInterval": 0.12, "reloadTime": 0.12, "slowAmount": 0.75, "slowDuration": 6.5, "upgradeCost": 46000, "desc": "Arctic Annihilator: 16,000 DMG, 75% slow for 6.5s."},
			{"cost": 1450, "hp": 3500, "damage": 19500, "shootInterval": 0.11, "reloadTime": 0.11, "slowAmount": 0.78, "slowDuration": 7.0, "upgradeCost": 58000, "desc": "Absolute Kelvin: 19,500 DMG, 78% slow for 7.0s."},
			{"cost": 1400, "hp": 4200, "damage": 24000, "shootInterval": 0.10, "reloadTime": 0.10, "slowAmount": 0.82, "slowDuration": 8.0, "upgradeCost": null, "desc": "Eternal Ice Age: 24,000 DMG (10 shots/s), 82% slow for 8.0s."},
		]
	},
	"soviet_conyard": {
		"name": "Construction Yard", "category": "soviet", "maxLevel": 2,
		"levels": [
			{"cost": 200, "hp": 1200, "upgradeCost": 2500, "desc": "Soviet Headquarters. Prerequisite to construct Barracks, War Factory, and Tesla Coil."},
			{"cost": 150, "hp": 2000, "upgradeCost": null, "desc": "Fortified Citadel: 2,000 HP, reduced Sun cost (150 Sun)."},
		]
	},
	"soviet_barracks": {
		"name": "Soviet Barracks", "category": "soviet", "maxLevel": 3,
		"levels": [
			{"cost": 150, "hp": 600, "trainInterval": 10.0, "upgradeCost": 1800, "desc": "Trains and deploys a Soviet Conscript soldier every 10 seconds."},
			{"cost": 125, "hp": 900, "trainInterval": 7.5, "upgradeCost": 4500, "desc": "Advanced drills: Deploys Conscript soldiers every 7.5 seconds."},
			{"cost": 100, "hp": 1300, "trainInterval": 5.5, "upgradeCost": null, "desc": "Conscription Surge: Rapidly deploys reinforced Conscripts every 5.5 seconds."},
		]
	},
	"soviet_tesla_coil": {
		"name": "Tesla Coil", "category": "soviet", "maxLevel": 8,
		"levels": [
			{"cost": 250, "hp": 450, "damage": 800, "zapInterval": 2.5, "chainTargets": 2, "zapRange": 3.2, "upgradeCost": 1500, "desc": "Discharges high-voltage electric arcs (800 DMG) chaining to 2 targets."},
			{"cost": 225, "hp": 600, "damage": 1100, "zapInterval": 2.2, "chainTargets": 3, "zapRange": 3.5, "upgradeCost": 3500, "desc": "Tesla capacitor: 1,100 DMG, chains to 3 targets, 2.2s rate."},
			{"cost": 200, "hp": 780, "damage": 1500, "zapInterval": 1.9, "chainTargets": 4, "zapRange": 3.8, "upgradeCost": 6500, "desc": "Magnetic dynamo: 1,500 DMG, chains to 4 targets, 1.9s rate."},
			{"cost": 175, "hp": 1000, "damage": 2100, "zapInterval": 1.6, "chainTargets": 5, "zapRange": 4.2, "upgradeCost": 10500, "desc": "Supercharged Tesla Array: 2,100 DMG, chains to 5 targets every 1.6s."},
			{"cost": 170, "hp": 1250, "damage": 3000, "zapInterval": 1.5, "chainTargets": 6, "zapRange": 4.4, "upgradeCost": 15500, "desc": "Storm Dynamo: 3,000 DMG, chains to 6 targets, 4.4-tile range."},
			{"cost": 160, "hp": 1550, "damage": 4200, "zapInterval": 1.4, "chainTargets": 7, "zapRange": 4.6, "upgradeCost": 22000, "desc": "Ion Arc Tower: 4,200 DMG, chains to 7 targets, 1.4s rate."},
			{"cost": 150, "hp": 1900, "damage": 5800, "zapInterval": 1.3, "chainTargets": 8, "zapRange": 4.8, "upgradeCost": 30000, "desc": "Mega-Volt Spire: 5,800 DMG, chains to 8 targets, 1.3s rate."},
			{"cost": 140, "hp": 2300, "damage": 8000, "zapInterval": 1.15, "chainTargets": 10, "zapRange": 5.2, "upgradeCost": null, "desc": "Soviet Storm Sovereign: 8,000 DMG, chains to 10 targets every 1.15s."},
		]
	},
	"soviet_commander": {
		"name": "Soviet Commander", "category": "soviet", "maxLevel": 10,
		"levels": [
			{"cost": 350, "hp": 500, "damage": 150, "shotInterval": 1.2, "auraRange": 2.8, "auraDmgBuff": 0.40, "auraSpeedBuff": 0.30, "upgradeCost": 2000, "desc": "Combat commander. Aura (+40% DMG, +30% Speed) to Soviet infantry & armor."},
			{"cost": 310, "hp": 680, "damage": 220, "shotInterval": 1.1, "auraRange": 3.2, "auraDmgBuff": 0.50, "auraSpeedBuff": 0.35, "upgradeCost": 4500, "desc": "Field Marshal: 220 DMG, 3.2-tile aura (+50% DMG, +35% Speed)."},
			{"cost": 275, "hp": 880, "damage": 300, "shotInterval": 1.0, "auraRange": 3.6, "auraDmgBuff": 0.60, "auraSpeedBuff": 0.42, "upgradeCost": 8500, "desc": "Supreme Commissar: 300 DMG, 3.6-tile aura (+60% DMG, +42% Speed)."},
			{"cost": 230, "hp": 1150, "damage": 420, "shotInterval": 0.85, "auraRange": 4.2, "auraDmgBuff": 0.75, "auraSpeedBuff": 0.50, "upgradeCost": 13000, "desc": "Hero of the Union: 1,150 HP, 420 DMG, 4.2-tile aura (+75% DMG, +50% Speed)."},
			{"cost": 220, "hp": 1500, "damage": 620, "shotInterval": 0.80, "auraRange": 4.4, "auraDmgBuff": 0.85, "auraSpeedBuff": 0.55, "upgradeCost": 18500, "desc": "Red Guard General: 1,500 HP, 620 DMG, +85% DMG aura."},
			{"cost": 210, "hp": 1950, "damage": 880, "shotInterval": 0.75, "auraRange": 4.6, "auraDmgBuff": 0.95, "auraSpeedBuff": 0.60, "upgradeCost": 25000, "desc": "Iron Marshal: 1,950 HP, 880 DMG, +95% DMG aura."},
			{"cost": 200, "hp": 2500, "damage": 1200, "shotInterval": 0.70, "auraRange": 4.8, "auraDmgBuff": 1.05, "auraSpeedBuff": 0.65, "upgradeCost": 33000, "desc": "Frontline Vanguard: 2,500 HP, 1,200 DMG, +105% DMG aura."},
			{"cost": 190, "hp": 3200, "damage": 1650, "shotInterval": 0.65, "auraRange": 5.0, "auraDmgBuff": 1.20, "auraSpeedBuff": 0.70, "upgradeCost": 42000, "desc": "Grand Strategist: 3,200 HP, 1,650 DMG, +120% DMG aura."},
			{"cost": 180, "hp": 4000, "damage": 2200, "shotInterval": 0.60, "auraRange": 5.2, "auraDmgBuff": 1.35, "auraSpeedBuff": 0.75, "upgradeCost": 54000, "desc": "Supreme Marshal: 4,000 HP, 2,200 DMG, +135% DMG aura."},
			{"cost": 160, "hp": 5000, "damage": 3000, "shotInterval": 0.55, "auraRange": 5.5, "auraDmgBuff": 1.50, "auraSpeedBuff": 0.85, "upgradeCost": null, "desc": "Immortal Generalissimo: 5,000 HP, 3,000 DMG, 5.5-tile aura (+150% DMG, +85% Speed)."},
		]
	},
	"orbital_strike": {
		"name": "Orbital Strike", "category": "support", "maxLevel": 5,
		"levels": [
			{"cooldown": 600.0, "telegraphTime": 1.1, "damage": 999999, "upgradeCost": 5000, "desc": "Orbital ion beam. 600s cooldown, 1.1s telegraph."},
			{"cooldown": 510.0, "telegraphTime": 1.0, "damage": 999999, "upgradeCost": 10000, "desc": "Rapid calibration: 510s cooldown, 1.0s telegraph."},
			{"cooldown": 420.0, "telegraphTime": 0.85, "damage": 999999, "upgradeCost": 18000, "desc": "Direct satellite link: 420s cooldown, 0.85s telegraph."},
			{"cooldown": 330.0, "telegraphTime": 0.7, "damage": 999999, "upgradeCost": 28000, "desc": "Constellation priority: 330s cooldown, 0.7s telegraph."},
			{"cooldown": 240.0, "telegraphTime": 0.5, "damage": 999999, "upgradeCost": null, "desc": "Global Defense Grid: 240s ultra-fast cooldown, 0.5s instantaneous strike."},
		]
	},
	"nuke_attack": {
		"name": "Nuke Attack", "category": "support", "maxLevel": 5,
		"levels": [
			{"cooldown": 600.0, "telegraphTime": 1.6, "radiationDuration": 30.0, "radiationDps": 400000000.0, "upgradeCost": 5000, "desc": "Tactical ICBM nuke. 600s cooldown, 30s radiation fallout."},
			{"cooldown": 510.0, "telegraphTime": 1.4, "radiationDuration": 35.0, "radiationDps": 600000000.0, "upgradeCost": 10000, "desc": "Enriched payload: 510s cooldown, 1.4s telegraph, 35s fallout."},
			{"cooldown": 420.0, "telegraphTime": 1.2, "radiationDuration": 40.0, "radiationDps": 800000000.0, "upgradeCost": 18000, "desc": "High-yield warhead: 420s cooldown, 1.2s telegraph, 40s fallout."},
			{"cooldown": 330.0, "telegraphTime": 1.0, "radiationDuration": 45.0, "radiationDps": 1000000000.0, "upgradeCost": 28000, "desc": "Tsar ICBM: 330s cooldown, 1.0s telegraph, 45s fallout."},
			{"cooldown": 240.0, "telegraphTime": 0.8, "radiationDuration": 60.0, "radiationDps": 1500000000.0, "upgradeCost": null, "desc": "Armageddon Protocol: 240s cooldown, 0.8s telegraph, 60s devastating fallout."},
		]
	},
}

var unit_to_tier: Dictionary = {}
var maps_by_id: Dictionary = {}
var missions: Array[Dictionary] = []
var missions_by_id: Dictionary = {}

func _ready() -> void:
	_rebuild_plants_with_upgrades({})
	for tier in GACHA_TIERS:
		for u_key in tier["units"]:
			unit_to_tier[u_key] = tier
	for m in MAPS:
		maps_by_id[m["id"]] = m
	_build_missions()
	for ms in missions:
		missions_by_id[ms["id"]] = ms

func _rebuild_plants_with_upgrades(levels: Dictionary) -> void:
	plants.clear()
	for k in BASE_PLANTS:
		plants[k] = BASE_PLANTS[k].duplicate(true)
		var cfg: Dictionary = UPGRADE_CONFIGS.get(k, {})
		if not cfg.is_empty():
			var lv: int = clampi(int(levels.get(k, 1)), 1, int(cfg.get("maxLevel", 1)))
			var lv_data: Dictionary = cfg["levels"][lv - 1]
			for stat_k in lv_data:
				if stat_k != "upgradeCost" and stat_k != "desc":
					plants[k][stat_k] = lv_data[stat_k]

func apply_upgrades(levels: Dictionary) -> void:
	_rebuild_plants_with_upgrades(levels)

func get_gacha_tier(unit_key: String) -> Dictionary:
	return unit_to_tier.get(unit_key, GACHA_TIERS[0])

func get_mag_capacity(def: Dictionary) -> int:
	if def.has("rockets"):
		return int(def["rockets"])
	if def.has("magazine"):
		return int(def["magazine"])
	return 0

func _gen_wave(count: int, kinds: Array[String], delay_step: float, yuri_boost: bool = false) -> Array[Dictionary]:
	var w: Array[Dictionary] = []
	for i in range(count):
		w.append({
			"kind": kinds[i % kinds.size()],
			"row": (i % 6) + 1,
			"delay": float(i) * delay_step,
			"yuriBoost": yuri_boost,
		})
	return w

func _build_missions() -> void:
	missions = [
		{
			"id": "soviet_m1_reddawn",
			"title": "Operation Red Dawn",
			"subtitle": "Washington D.C. - Pentagon Perimeter",
			"color": Color(0.85, 0.25, 0.2),
			"briefing": [
				"Comrade General! The capitalist undead outbreak has engulfed",
				"Washington D.C., threatening our frontline expansion.",
				"",
				"Our Soviet Construction Yard has been pre-deployed at your location.",
				"Deploy Soviet Barracks, train Conscripts, and form a defensive wall.",
				"",
				"OBJECTIVE: Survive 4 waves of enemy infantry zombies.",
				"Do not allow a single zombie to breach the Motherland's defense!",
				"",
				"EVA: New construction options are available. Good luck, General.",
			],
			"objective": {"type": "survive_waves", "waves": 4},
			"startSun": 250, "skySun": true,
			"prePlace": [{"key": "soviet_conyard", "col": 1, "row": 3}],
			"script": [
				_gen_wave(6, ["basic"], 1.0),
				_gen_wave(8, ["basic", "cone"], 1.0),
				_gen_wave(11, ["cone", "basic"], 0.8),
				_gen_wave(14, ["bucket", "cone", "cone", "basic"], 0.8),
			],
			"victoryMsg": "MISSION ACCOMPLISHED! The Pentagon perimeter is under Soviet control!",
			"failMsg": "MISSION FAILED. The capitalist zombie horde has overrun our command.",
		},
		{
			"id": "soviet_m2_hostileshore",
			"title": "Hostile Shore",
			"subtitle": "Florida Coastline - Landing Zone",
			"color": Color(0.85, 0.35, 0.15),
			"briefing": [
				"Comrade General! Our amphibious landing on the Florida coast is",
				"facing heavy resistance from aggressive zombie swarms.",
				"",
				"Conscripts alone cannot hold the beach. Deploy Soviet War Factories",
				"to roll out Rhino Heavy Tanks! Their 120mm explosive shells will",
				"obliterate massed enemy formations with splash damage.",
				"",
				"OBJECTIVE: Eliminate 50 enemy zombies.",
				"EVA: Reinforce your tank production lines immediately!",
			],
			"objective": {"type": "kill_count", "kills": 50},
			"startSun": 350, "skySun": true,
			"prePlace": [
				{"key": "soviet_conyard", "col": 1, "row": 2},
				{"key": "soviet_barracks", "col": 1, "row": 4},
			],
			"script": [
				_gen_wave(12, ["basic", "basic", "cone"], 0.8),
				_gen_wave(15, ["basic", "cone", "bucket", "cone", "basic", "bucket"], 0.7),
				_gen_wave(18, ["bucket", "football", "cone", "bucket", "football", "basic"], 0.6),
				_gen_wave(15, ["football", "bucket", "screen_door", "football", "bucket"], 0.55),
			],
			"victoryMsg": "MISSION ACCOMPLISHED! The beachhead is secured. Glory to the Soviet armored division!",
			"failMsg": "MISSION FAILED. Our landing forces were wiped out on the beach.",
		},
		{
			"id": "soviet_m3_teslaslegacy",
			"title": "Tesla's Legacy",
			"subtitle": "Volgograd Power Grid, Russia",
			"color": Color(0.3, 0.6, 0.95),
			"briefing": [
				"Comrade General! Yuri's mutant strike teams are attempting to",
				"sabotage our high-voltage power relay in Volgograd.",
				"",
				"A prototype Soviet Tesla Coil has been constructed at Grid (3, 3).",
				"Harness its electrical chain-lightning to zap armored targets!",
				"",
				"OBJECTIVE: Protect the Tesla Coil through 4 assault waves.",
				"If the Tesla Coil is destroyed, the mission is FAILED!",
				"",
				"EVA: High voltage online. Do not let the enemy get close.",
			],
			"objective": {"type": "protect_structure", "structureKey": "soviet_tesla_coil", "waves": 4},
			"startSun": 320, "skySun": true,
			"prePlace": [
				{"key": "soviet_conyard", "col": 1, "row": 3},
				{"key": "soviet_tesla_coil", "col": 3, "row": 3},
			],
			"script": [
				_gen_wave(10, ["screen_door", "cone", "cone", "bucket"], 1.0),
				_gen_wave(12, ["bucket", "screen_door", "football"], 0.8),
				_gen_wave(14, ["pole_vault", "football", "screen_door", "bucket"], 0.8),
				_gen_wave(16, ["football", "bucket", "screen_door", "pole_vault"], 0.6),
			],
			"victoryMsg": "MISSION ACCOMPLISHED! The Tesla grid is secure. Soviet lightning will consume our foes!",
			"failMsg": "MISSION FAILED. The Tesla Coil was destroyed by the enemy.",
		},
		{
			"id": "soviet_m4_romanovsshield",
			"title": "Romanov's Shield",
			"subtitle": "Kremlin Fortress, Moscow",
			"color": Color(0.9, 0.2, 0.25),
			"briefing": [
				"Comrade General! Premier Romanov's senior battle commander is",
				"overseeing frontline defenses directly at the Kremlin gates.",
				"",
				"The Soviet Commander emits an inspirational combat aura:",
				"+40% DAMAGE and +30% SPEED to all nearby marching Soviet units!",
				"",
				"OBJECTIVE: Protect the Soviet Commander at Grid (2, 3) through 4 waves.",
				"If the Commander falls, Moscow will fall with him!",
				"",
				"EVA: Command aura active. Rally your forces around the General!",
			],
			"objective": {"type": "protect_structure", "structureKey": "soviet_commander", "waves": 4},
			"startSun": 400, "skySun": true,
			"prePlace": [
				{"key": "soviet_conyard", "col": 1, "row": 1},
				{"key": "soviet_commander", "col": 2, "row": 3},
				{"key": "soviet_barracks", "col": 1, "row": 5},
			],
			"script": [
				_gen_wave(10, ["dancer", "basic", "cone"], 0.9),
				_gen_wave(12, ["pole_vault", "newspaper", "dancer", "football"], 0.8),
				_gen_wave(14, ["football", "dancer", "bucket", "pole_vault", "newspaper"], 0.65),
				_gen_wave(16, ["football", "dancer", "bucket", "pole_vault", "newspaper"], 0.6),
			],
			"victoryMsg": "MISSION ACCOMPLISHED! The Kremlin stands proud. Premier Romanov sends his highest commendations!",
			"failMsg": "MISSION FAILED. The Soviet Commander has fallen in battle.",
		},
		{
			"id": "soviet_m5_redstorm",
			"title": "Red Storm Rising",
			"subtitle": "Urals Industrial Complex, Siberia",
			"color": Color(0.75, 0.45, 0.1),
			"briefing": [
				"Comrade General! A massive electrical storm has blanketed the Ural",
				"Mountains, cutting solar generation to ZERO!",
				"",
				"Deploy Soviet Mini Reactors with Emergency Water cooling systems to",
				"maintain our base economy. Heavy Rocket Artillery and Tesla defenses",
				"will be essential to halt the endless winter horde.",
				"",
				"OBJECTIVE: Eliminate 75 enemy zombies.",
				"WEATHER: Severe Storm (0% Solar Power). Use Mini Reactors!",
				"",
				"EVA: Energy grid under stress. Manage reactor heat with Emergency Water.",
			],
			"objective": {"type": "kill_count", "kills": 75},
			"startSun": 450, "skySun": true, "weather": "storm",
			"prePlace": [
				{"key": "soviet_conyard", "col": 1, "row": 3},
				{"key": "mini_reactor", "col": 2, "row": 1},
				{"key": "emergency_water", "col": 2, "row": 2},
			],
			"script": [
				_gen_wave(15, ["basic", "cone"], 0.7),
				_gen_wave(20, ["cone", "bucket", "screen_door", "basic", "bucket"], 0.6),
				_gen_wave(22, ["football", "bucket", "screen_door", "football", "cone"], 0.55),
				_gen_wave(25, ["football", "dancer", "bucket", "pole_vault", "screen_door"], 0.5),
			],
			"victoryMsg": "MISSION ACCOMPLISHED! The Ural industrial complex is secured. Siberian steel burns bright!",
			"failMsg": "MISSION FAILED. The storm horde crushed our Siberian defenses.",
		},
		{
			"id": "soviet_m6_nuclear",
			"title": "Nuclear Retaliation",
			"subtitle": "Baikonur Cosmodrome, Kazakhstan",
			"color": Color(0.35, 0.9, 0.2),
			"briefing": [
				"Comrade General! Our strategic Nuclear Reactor at Baikonur is",
				"generating isotope payload for high-yield ICBM strikes.",
				"",
				"Irradiated mutant zombies are storming the perimeter! Keep the active",
				"Nuclear Reactor cooled using Emergency Water. A meltdown will trigger",
				"a lethal radiation zone that prevents rebuilding!",
				"",
				"OBJECTIVE: Protect the Nuclear Reactor at Grid (2, 3) through 4 waves.",
				"EVA: Radiation levels critical. Do not let the reactor overheat!",
			],
			"objective": {"type": "protect_structure", "structureKey": "nuclear_reactor", "waves": 4},
			"startSun": 500, "skySun": true,
			"prePlace": [
				{"key": "soviet_conyard", "col": 1, "row": 3},
				{"key": "nuclear_reactor", "col": 2, "row": 3},
				{"key": "emergency_water", "col": 2, "row": 4},
			],
			"script": [
				_gen_wave(12, ["zombie_irradiated", "bucket", "cone", "football"], 0.8),
				_gen_wave(14, ["zombie_irradiated", "football", "screen_door", "bucket"], 0.8),
				_gen_wave(16, ["zombie_irradiated", "dancer", "football", "bucket"], 0.7),
				[
					{"kind": "boss_irradiated", "row": 3, "delay": 0.0, "yuriBoost": false},
					{"kind": "zombie_irradiated", "row": 2, "delay": 1.0, "yuriBoost": false},
					{"kind": "zombie_irradiated", "row": 4, "delay": 1.0, "yuriBoost": false},
					{"kind": "football", "row": 1, "delay": 1.8, "yuriBoost": false},
					{"kind": "football", "row": 5, "delay": 1.8, "yuriBoost": false},
					{"kind": "dancer", "row": 6, "delay": 2.6, "yuriBoost": false},
					{"kind": "zombie_irradiated", "row": 3, "delay": 3.4, "yuriBoost": false},
					{"kind": "bucket", "row": 2, "delay": 4.2, "yuriBoost": false},
					{"kind": "bucket", "row": 4, "delay": 4.2, "yuriBoost": false},
					{"kind": "football", "row": 1, "delay": 5.0, "yuriBoost": false},
					{"kind": "zombie_irradiated", "row": 5, "delay": 5.8, "yuriBoost": false},
					{"kind": "dancer", "row": 6, "delay": 6.6, "yuriBoost": false},
				],
			],
			"victoryMsg": "MISSION ACCOMPLISHED! The Baikonur reactor is secure. Soviet nuclear dominance is assured!",
			"failMsg": "MISSION FAILED. The Nuclear Reactor has suffered a catastrophic meltdown.",
		},
		{
			"id": "soviet_m7_ironcurtain",
			"title": "Iron Curtain",
			"subtitle": "Black Forest, Germany",
			"color": Color(0.4, 0.7, 0.85),
			"briefing": [
				"Comrade General! Yuri's dancer summoners and pole vaulters are",
				"infiltrating our European perimeter through the Black Forest.",
				"",
				"Our engineers have erected Infi-Wall energy force-fields spanning",
				"entire columns. Use these impenetrable barriers to absorb heavy impacts",
				"while your Tesla Coils and Rhino Tanks crush the invaders.",
				"",
				"OBJECTIVE: Survive 4 waves of agile infiltration zombies.",
				"EVA: Force field barriers operational. Hold the Iron Curtain!",
			],
			"objective": {"type": "survive_waves", "waves": 4},
			"startSun": 400, "skySun": true,
			"prePlace": [
				{"key": "soviet_conyard", "col": 1, "row": 2},
				{"key": "infi_wall", "col": 3, "row": 1},
				{"key": "infi_wall", "col": 3, "row": 5},
			],
			"script": [
				_gen_wave(12, ["pole_vault", "dancer", "newspaper"], 0.8),
				_gen_wave(15, ["dancer", "football", "pole_vault"], 0.8),
				_gen_wave(18, ["pole_vault", "dancer", "football", "screen_door", "bucket"], 0.6),
				_gen_wave(20, ["football", "dancer", "pole_vault", "bucket"], 0.6),
			],
			"victoryMsg": "MISSION ACCOMPLISHED! The Iron Curtain held firm. The European theater is pacified!",
			"failMsg": "MISSION FAILED. Enemy infiltrators broke through our energy barrier.",
		},
		{
			"id": "soviet_m8_yurisclones",
			"title": "Yuri's Clones",
			"subtitle": "London Underground, United Kingdom",
			"color": Color(0.75, 0.25, 0.85),
			"briefing": [
				"Comrade General! Yuri's psychic clones have surfaced throughout",
				"the London Underground in massive numbers.",
				"",
				"These psychic mutants are enhanced with +50% SPEED and +50% HEALTH!",
				"Deploy your full Soviet industrial base: Construction Yard, Barracks,",
				"War Factories, and heavy armor to purge the city.",
				"",
				"OBJECTIVE: Eliminate 70 enhanced Yuri clone zombies.",
				"EVA: Psychic signatures detected. High-threat targets approaching!",
			],
			"objective": {"type": "kill_count", "kills": 70},
			"startSun": 500, "skySun": true, "yuriMode": true,
			"prePlace": [
				{"key": "soviet_conyard", "col": 1, "row": 3},
				{"key": "soviet_war_factory", "col": 1, "row": 2},
				{"key": "soviet_barracks", "col": 1, "row": 4},
			],
			"script": [
				_gen_wave(15, ["basic", "cone"], 0.7, true),
				_gen_wave(18, ["cone", "bucket", "screen_door", "bucket", "cone"], 0.6, true),
				_gen_wave(20, ["football", "dancer", "bucket", "pole_vault", "football"], 0.55, true),
				_gen_wave(22, ["football", "bucket", "dancer", "football", "screen_door", "pole_vault"], 0.5, true),
			],
			"victoryMsg": "MISSION ACCOMPLISHED! Yuri's clone army in London has been eradicated by Soviet firepower!",
			"failMsg": "MISSION FAILED. Yuri's psychic clones overwhelmed our positions.",
		},
		{
			"id": "soviet_m9_alcatraz",
			"title": "Assault on Alcatraz",
			"subtitle": "Psychic Dominator - San Francisco",
			"color": Color(0.85, 0.45, 0.1),
			"briefing": [
				"Comrade General! Yuri has activated his primary Psychic Dominator",
				"on Alcatraz Island, surrounded by giant mutant titan Bosses.",
				"",
				"All Soviet Superweapons are fully authorized! Deploy Tesla Coils and",
				"Rhino Tanks, arm your Nuclear Strike support powers, and survive all",
				"4 devastating assault waves to shatter Yuri's island stronghold!",
				"",
				"OBJECTIVE: Survive all 4 Boss assault waves.",
				"EVA: Superweapon countdown initiated. Total destruction authorized!",
			],
			"objective": {"type": "survive_waves", "waves": 4},
			"startSun": 600, "skySun": true,
			"prePlace": [
				{"key": "soviet_conyard", "col": 1, "row": 3},
				{"key": "soviet_tesla_coil", "col": 2, "row": 2},
				{"key": "soviet_tesla_coil", "col": 2, "row": 4},
			],
			"script": [
				_gen_wave(14, ["football", "bucket", "screen_door", "dancer", "pole_vault"], 0.7),
				[
					{"kind": "boss", "row": 3, "delay": 0.0, "yuriBoost": false},
					{"kind": "football", "row": 1, "delay": 0.8, "yuriBoost": false},
					{"kind": "bucket", "row": 2, "delay": 1.6, "yuriBoost": false},
					{"kind": "dancer", "row": 4, "delay": 2.4, "yuriBoost": false},
					{"kind": "football", "row": 5, "delay": 3.2, "yuriBoost": false},
					{"kind": "screen_door", "row": 6, "delay": 4.0, "yuriBoost": false},
					{"kind": "pole_vault", "row": 2, "delay": 4.8, "yuriBoost": false},
					{"kind": "bucket", "row": 4, "delay": 5.6, "yuriBoost": false},
				],
				[
					{"kind": "boss", "row": 2, "delay": 0.0, "yuriBoost": false},
					{"kind": "boss", "row": 5, "delay": 0.5, "yuriBoost": false},
					{"kind": "football", "row": 1, "delay": 1.2, "yuriBoost": false},
					{"kind": "dancer", "row": 3, "delay": 2.0, "yuriBoost": false},
					{"kind": "bucket", "row": 4, "delay": 2.8, "yuriBoost": false},
					{"kind": "football", "row": 6, "delay": 3.6, "yuriBoost": false},
				],
				[
					{"kind": "boss", "row": 1, "delay": 0.0, "yuriBoost": false},
					{"kind": "boss_irradiated", "row": 3, "delay": 0.5, "yuriBoost": false},
					{"kind": "boss", "row": 5, "delay": 1.0, "yuriBoost": false},
					{"kind": "football", "row": 2, "delay": 1.8, "yuriBoost": false},
					{"kind": "football", "row": 4, "delay": 1.8, "yuriBoost": false},
					{"kind": "dancer", "row": 6, "delay": 2.6, "yuriBoost": false},
					{"kind": "bucket", "row": 2, "delay": 3.4, "yuriBoost": false},
					{"kind": "bucket", "row": 4, "delay": 3.4, "yuriBoost": false},
				],
			],
			"victoryMsg": "MISSION ACCOMPLISHED! Alcatraz has fallen. Yuri's Psychic Dominator has been reduced to ash!",
			"failMsg": "MISSION FAILED. The island titan bosses crushed our invasion force.",
		},
		{
			"id": "soviet_m10_moonbase",
			"title": "Moon Base Z",
			"subtitle": "Yuri's Lunar Command Base - The Moon",
			"color": Color(0.95, 0.15, 0.15),
			"briefing": [
				"Comrade General! We have pursued Yuri to his final lunar bastion.",
				"This is the decisive battle for the destiny of mankind!",
				"",
				"In the airless void of the Moon, NO SUN WILL FALL FROM THE SKY!",
				"You must rely entirely on Nuclear Reactors and Soviet industrial",
				"might while protecting Premier Romanov's Soviet Commander.",
				"",
				"OBJECTIVE: Eliminate Yuri's Ultimate Super Boss (Boss Ultimate).",
				"WARNING: Zero sky sun drops. Manage your economy with utmost precision.",
				"",
				"EVA: All superweapon restrictions lifted. For the Soviet Union! Strike!",
			],
			"objective": {"type": "kill_boss", "bossKind": "boss_ultimate"},
			"startSun": 750, "skySun": false,
			"prePlace": [
				{"key": "soviet_conyard", "col": 1, "row": 3},
				{"key": "soviet_commander", "col": 2, "row": 3},
				{"key": "nuclear_reactor", "col": 1, "row": 1},
				{"key": "emergency_water", "col": 2, "row": 1},
			],
			"script": [
				_gen_wave(15, ["football", "bucket", "screen_door", "dancer", "pole_vault"], 0.7),
				[
					{"kind": "boss", "row": 2, "delay": 0.0, "yuriBoost": false},
					{"kind": "boss_irradiated", "row": 5, "delay": 0.5, "yuriBoost": false},
					{"kind": "football", "row": 1, "delay": 1.2, "yuriBoost": false},
					{"kind": "dancer", "row": 3, "delay": 2.0, "yuriBoost": false},
					{"kind": "bucket", "row": 4, "delay": 2.8, "yuriBoost": false},
					{"kind": "football", "row": 6, "delay": 3.6, "yuriBoost": false},
				],
				[
					{"kind": "boss_ultimate", "row": 3, "delay": 0.0, "yuriBoost": false},
					{"kind": "boss", "row": 1, "delay": 1.0, "yuriBoost": false},
					{"kind": "boss_irradiated", "row": 5, "delay": 1.0, "yuriBoost": false},
					{"kind": "football", "row": 2, "delay": 1.8, "yuriBoost": false},
					{"kind": "dancer", "row": 4, "delay": 1.8, "yuriBoost": false},
					{"kind": "bucket", "row": 6, "delay": 2.6, "yuriBoost": false},
					{"kind": "football", "row": 1, "delay": 3.4, "yuriBoost": false},
					{"kind": "screen_door", "row": 2, "delay": 4.2, "yuriBoost": false},
					{"kind": "dancer", "row": 3, "delay": 5.0, "yuriBoost": false},
				],
			],
			"victoryMsg": "MISSION ACCOMPLISHED! Yuri is defeated forever! The red banner of the Soviet Union flies across the stars!",
			"failMsg": "MISSION FAILED. Yuri's lunar superweapon crushed our final offensive.",
		},
	]
