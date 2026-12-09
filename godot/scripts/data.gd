# بيانات اللعبة الثابتة: الأسلحة، الجنود، البيئات، أوقات اليوم، المحافظات
# (نفس قيم نسخة الويب حتى اللعب يبقى بنفس الإحساس)
extends Node

const VERSION := "2.0.0-beta.1"
const REPO := "ibrata2/ibra-tank"

const WEAPONS := [
	{"id": "cannon", "name": "المدفع الرئيسي", "short": "مدفع 125", "icon": "🎯", "reload": 1.15, "speed": 52.0, "g": 9.8, "dmg": 55.0, "splash": 3.4, "size": 1.0, "ammo": -1, "sound": "cannon", "recoil": 1.0, "kind": "shell"},
	{"id": "mg", "name": "الرشاش المحوري", "short": "رشاش", "icon": "⁂", "reload": 0.085, "speed": 85.0, "g": 1.5, "dmg": 7.0, "splash": 0.0, "spread": 0.025, "ammo": -1, "sound": "mg", "recoil": 0.05, "kind": "bullet"},
	{"id": "he", "name": "قذيفة شديدة الانفجار", "short": "قذيفة كبيرة", "icon": "💥", "reload": 2.0, "speed": 44.0, "g": 9.8, "dmg": 115.0, "splash": 7.0, "size": 1.7, "ammo": 12, "maxAmmo": 12, "sound": "cannon", "recoil": 1.4, "kind": "shell"},
	{"id": "rockets", "name": "راجمة صواريخ موجهة", "short": "صواريخ", "icon": "🚀", "reload": 2.4, "burst": 4, "burstGap": 0.13, "speed": 30.0, "g": 2.0, "dmg": 42.0, "splash": 3.6, "size": 0.9, "ammo": 10, "maxAmmo": 10, "sound": "rocket", "recoil": 0.2, "kind": "rocket", "homing": true},
	{"id": "cluster", "name": "قذيفة عنقودية", "short": "عنقودية", "icon": "✳", "reload": 2.6, "speed": 40.0, "g": 9.8, "dmg": 34.0, "splash": 3.6, "size": 1.2, "ammo": 8, "maxAmmo": 8, "sound": "cannon", "recoil": 1.1, "kind": "cluster"},
	{"id": "rail", "name": "المدفع الكهرومغناطيسي", "short": "ليزر", "icon": "⚡", "reload": 3.0, "dmg": 230.0, "ammo": 6, "maxAmmo": 6, "sound": "rail", "recoil": 1.6, "kind": "rail"},
]

const SOLDIER_TYPES := {
	"rifleman": {"name": "جندي بندقية", "hp": 20.0, "speed": 2.2, "fire": 1.4, "dmg": 1.6, "proj": "bullet", "xp": 10, "weapon": "rifle"},
	"mg": {"name": "رامي رشاش", "hp": 32.0, "speed": 1.6, "fire": 0.1, "burst": 8, "burstPause": 2.2, "dmg": 1.0, "proj": "bullet", "xp": 14, "weapon": "mg", "scale": 1.08},
	"rpg": {"name": "رامي آر بي جي", "hp": 22.0, "speed": 2.0, "fire": 4.6, "dmg": 12.0, "proj": "rocket", "xp": 18, "weapon": "rpg"},
	"grenadier": {"name": "رامي قنابل", "hp": 22.0, "speed": 2.6, "fire": 3.0, "dmg": 9.0, "proj": "grenade", "xp": 14, "weapon": "rifle"},
	"sniper": {"name": "قناص", "hp": 16.0, "speed": 1.8, "fire": 3.4, "dmg": 6.0, "proj": "snipe", "xp": 16, "weapon": "sniper"},
	"officer": {"name": "ضابط", "hp": 30.0, "speed": 2.0, "fire": 1.0, "dmg": 1.4, "proj": "bullet", "xp": 22, "weapon": "rifle"},
	"heavy": {"name": "جندي مدرع", "hp": 70.0, "speed": 1.3, "fire": 0.12, "burst": 12, "burstPause": 2.6, "dmg": 1.3, "proj": "bullet", "xp": 30, "weapon": "mg", "scale": 1.22},
}
const RANGE := {"rifleman": [11, 21], "mg": [13, 23], "rpg": [14, 25], "grenadier": [8, 14], "sniper": [23, 31], "officer": [12, 20], "heavy": [9, 17]}
# أي مجسم لكل نوع جندي عدو، وأي مجسمات للجنود العراقيين
const ENEMY_MODEL := {"rifleman": ["enemy_fighter"], "mg": ["enemy_fighter"], "rpg": ["enemy_fighter"], "grenadier": ["enemy_fighter"], "sniper": ["enemy_sniper"], "officer": ["enemy_officer"], "heavy": ["enemy_heavy"]}
const IRAQI_MODELS := ["soldier_iq_1", "soldier_iq_2", "soldier_iq_3", "soldier_iq_4", "soldier_iq_5"]

const TANK_FAMILIES := ["T-62", "M1 Abrams", "T-90", "M1A2 SEP", "Future MBT"]

const BIOMES := {
	"desert": {"name": "صحراء", "hills": 1.1, "ground": "sand", "tint": Color("#d8b47a"), "track": Color("#b8935e"), "fog": Color("#e8cfa0"), "sky": "dunes", "weather": "dust",
		"props": {"tree_eucalyptus": 0.6, "rocks_set": 2.0, "plant_shrub": 3.0, "veh_wreck_car": 1.0, "st_sandbags": 1.0}, "enemy": Color("#9c8a62")},
	"ruins": {"name": "منطقة مدمرة", "hills": 0.8, "ground": "rubble", "tint": Color("#8c7c62"), "track": Color("#5e5040"), "fog": Color("#a89a84"), "sky": "baghdad", "weather": "ash",
		"props": {"veh_wreck_car": 3.0, "veh_wreck_pickup": 2.0, "st_sandbags": 2.0, "rocks_set": 1.0, "st_pole": 1.0, "st_twall": 1.5}, "enemy": Color("#4b5338")},
	"city": {"name": "مدينة", "hills": 0.35, "ground": "asphalt", "tint": Color("#6e6862"), "track": Color("#3e3a36"), "fog": Color("#8c8680"), "sky": "baghdad", "weather": "",
		"props": {"st_pole": 2.0, "park_yellow": 1.0, "park_silver": 1.0, "car_taxi": 1.0, "veh_kia_pickup": 0.6, "st_sandbags": 0.6, "veh_wreck_car": 0.6}, "enemy": Color("#6d6d6a")},
	"countryside": {"name": "ريف", "hills": 1.3, "ground": "grass", "tint": Color("#6d8f43"), "track": Color("#7a6542"), "fog": Color("#b8cfc0"), "sky": "palms", "weather": "",
		"props": {"tree_eucalyptus": 4.0, "plant_shrub": 4.0, "rocks_set": 1.0, "bld_rural": 1.0}, "enemy": Color("#4b5338")},
	"palms": {"name": "بساتين النخيل", "hills": 0.7, "ground": "grass", "tint": Color("#8f8158"), "track": Color("#7a6542"), "fog": Color("#d8c8a0"), "sky": "palms", "weather": "",
		"props": {"palm": 8.0, "plant_shrub": 2.0, "bld_rural": 1.0}, "enemy": Color("#9c8a62")},
	"marsh": {"name": "أهوار", "hills": 0.25, "ground": "cracked", "tint": Color("#6f7a4a"), "track": Color("#6a5e3e"), "fog": Color("#c8d0b8"), "sky": "marsh", "weather": "",
		"props": {"reeds": 8.0, "palm": 1.0, "plant_shrub": 2.0}, "enemy": Color("#4b5338")},
	"mountains": {"name": "جبال", "hills": 1.8, "ground": "rock", "tint": Color("#7f7a5a"), "track": Color("#6e5e44"), "fog": Color("#c0ccc8"), "sky": "mountains", "weather": "",
		"props": {"rocks_set": 4.0, "tree_pine": 4.0, "plant_shrub": 3.0, "bld_rural": 0.5}, "enemy": Color("#4b5338")},
	"ice": {"name": "ثلوج", "hills": 1.2, "ground": "snow", "tint": Color("#eef3f7"), "track": Color("#b9c6d2"), "fog": Color("#dfe8f0"), "sky": "mountains", "weather": "snow",
		"props": {"tree_pine": 6.0, "rocks_set": 2.0, "veh_wreck_car": 0.5}, "enemy": Color("#c9ccc8")},
}

# أوقات اليوم: ارتفاع الشمس/اتجاهها، ألوان، ضباب، تعريض
const TIMES := {
	"dawn": {"name": "فجر", "sun_elev": 12.0, "sun_az": -60.0, "sun": Color("#ffbf8a"), "sun_e": 1.8, "sky_top": Color("#33416e"), "sky_hor": Color("#f6c39a"), "ground_hor": Color("#8a6e58"), "amb": 0.55, "fog": Color("#e2c0a4"), "fog_d": 0.006, "exposure": 1.05},
	"day": {"name": "نهار", "sun_elev": 52.0, "sun_az": -35.0, "sun": Color("#fff2dc"), "sun_e": 2.6, "sky_top": Color("#2f72c4"), "sky_hor": Color("#cfe2f1"), "ground_hor": Color("#8a7a5a"), "amb": 0.45, "fog": Color("#cfdeea"), "fog_d": 0.0035, "exposure": 1.0},
	"noon": {"name": "ظهر", "sun_elev": 74.0, "sun_az": -15.0, "sun": Color("#fffaf0"), "sun_e": 2.9, "sky_top": Color("#4d8fd8"), "sky_hor": Color("#efe6d2"), "ground_hor": Color("#a08a62"), "amb": 0.5, "fog": Color("#ecdfc2"), "fog_d": 0.0045, "exposure": 0.98},
	"sunset": {"name": "غروب", "sun_elev": 9.0, "sun_az": 55.0, "sun": Color("#ffb27a"), "sun_e": 2.1, "sky_top": Color("#241f45"), "sky_hor": Color("#f39a52"), "ground_hor": Color("#8c6a54"), "amb": 0.6, "fog": Color("#d49a7a"), "fog_d": 0.0065, "exposure": 1.1},
	"night": {"name": "ليل", "sun_elev": 40.0, "sun_az": 30.0, "sun": Color("#9fb4ff"), "sun_e": 0.55, "sky_top": Color("#02040c"), "sky_hor": Color("#22335a"), "ground_hor": Color("#1a1a24"), "amb": 0.35, "fog": Color("#101a30"), "fog_d": 0.008, "exposure": 1.35, "night": true},
}

var IRAQ: Dictionary = {}
var _river: RegEx

func _ready() -> void:
	var f := FileAccess.open("res://data/iraq.json", FileAccess.READ)
	IRAQ = JSON.parse_string(f.get_as_text())
	_river = RegEx.new(); _river.compile(IRAQ.RIVER)

func rng(seed_: int) -> Rng: return Rng.new(seed_)

# المنطقة لكل مرحلة: أول 15 مرحلة من الحملة المكتوبة، وبعدها تتولد من مدن وأقضية العراق بلا نهاية
func region_for_level(L: int) -> Dictionary:
	var regs: Array = IRAQ.IRAQ_REGIONS
	if L <= regs.size():
		var r: Dictionary = regs[L - 1].duplicate(true); r.id = L
		if not r.has("features"): r.features = []
		return r
	var R := rng(L * 7717 + 99)
	var places: Array = IRAQ.PLACES
	var p: Array = R.pick(places)
	var others := places.filter(func(x): return x[1] != p[1])
	var q: Array = R.pick(others)
	var base: String = p[2]
	var tpl := R.f()
	var name: String
	if base == "city": name = (p[0] if p[1] == p[0] else p[1] + " – " + p[0]) if tpl < 0.45 else ("سوق " + p[0] if tpl < 0.75 else "أحياء " + p[0])
	elif base == "desert": name = "بادية " + p[0] if tpl < 0.5 else ("طريق %s – %s" % [p[0], q[0]] if tpl < 0.8 else "أطراف " + p[0])
	elif base == "marsh": name = "أهوار " + p[0]
	elif base == "mountains" or base == "ice": name = ("جبال " if tpl < 0.5 else "وادي ") + p[0]
	else: name = ("بساتين " if tpl < 0.4 else ("قرى " if tpl < 0.7 else "ضواحي ")) + p[0]
	if base == "mountains" and R.f() < 0.3: base = "ice"
	var features := ["road"]
	if base == "city" or base == "ruins":
		features = ["street"]
		if R.f() < 0.35: features.append("shanasheel")
	if p[1] in IRAQ.OIL_GOVS and base != "city" and R.f() < 0.6: features.append("oil")
	if _river.search(p[0]) and base != "marsh" and base != "ice":
		features.append("river")
	if base == "marsh": features.append_array(["marsh", "mudhif", "boats"])
	var time: String = "day" if (base == "ice" and R.f() < 0.5) else R.pick(IRAQ.TIME_KEYS)
	return {"name": name, "gov": p[1], "base": base, "time": time, "features": features, "damaged": base == "ruins" or R.f() < 0.25, "generated": true, "id": L}

func level_env(L: int) -> Dictionary:
	var region := region_for_level(L)
	var time: Dictionary = TIMES.get(region.time, TIMES.day)
	return {"biome": BIOMES.get(region.base, BIOMES.desert), "biome_id": region.base if BIOMES.has(region.base) else "desert", "time": time, "time_id": region.time, "region": region}

func soldier_type_for(L: int, r: Callable) -> String:
	var pool := [["rifleman", 10.0]]
	if L >= 2: pool.append_array([["rpg", 3 + L * 0.3], ["mg", 3.0]])
	if L >= 3: pool.append_array([["grenadier", 3.0], ["officer", 1.5]])
	if L >= 4: pool.append(["sniper", 2.0])
	if L >= 7: pool.append(["heavy", 1 + L * 0.1])
	var tot := 0.0
	for p in pool: tot += p[1]
	var v: float = r.call() * tot
	for p in pool:
		v -= p[1]
		if v <= 0: return p[0]
	return "rifleman"
