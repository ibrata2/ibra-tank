# قلب اللعبة: الدبابة، الأسلحة، القذائف، الأعداء، الحطام، الصناديق، الخبرة، الجنود العراقيين، الكاميرا
# (منقول من game.js بنسخة الويب بنفس القيم والإحساس، مع فيزياء Jolt للجثث والشظايا والأبراج)
class_name Game
extends Node3D

signal toast(msg: String, kind: String)
signal floater(pos: Vector3, text: String, col: Color)
signal completed(info: Dictionary)
signal level_started(L: int, region: Dictionary, time: Dictionary)
signal hit_flash

var world: World
var fx: FX
var cam: Camera3D
var tank: TankModel
var headlight: SpotLight3D
var mission: Mission

var state = "menu"   # menu | play | paused | complete
var t = 0.0

# ---------------- اللاعب
var px = 8.0; var py = 0.0; var vx = 0.0; var facing = 1.0; var aim = 0.1
var hp = 320.0; var hit_t = 99.0; var disabled = 0.0; var wi = 0; var recoil_k = 0.0; var slope = 0.0
var cd: Array[float] = []
var burst: Array = []
var dust_t = 0.0; var last_vx = 0.0; var acc_s = 0.0
var firing = false

# ---------------- المرحلة
var level = 1
var length = 400.0
var enemies: Array = []
var projs: Array = []
var crates: Array = []
var friends: Array = []
var posts: Array = []
var flags: Array = []
var extra: Array = []
var beams: Array = []
var spawns: Array = []
var level_kills = 0; var vehicle_kills = 0; var level_time = 0.0; var xp_gained = 0
var shake = 0.0; var cam_x = 0.0; var cam_y = 0.0; var reinforce_t = 20.0
var last_boom = Vector2(-1e9, -1e9)
var seed_counter = 1
var traj: MultiMeshInstance3D
var proj_meshes = {}

const FEEL := {"small": [0.14, 0.0, 3, 0.35], "medium": [0.38, 0.06, 9, 0.7], "heavy": [0.72, 0.1, 18, 1.0]}
const SEATS := [Vector3(-2.7, 1.8, 0.75), Vector3(-2.7, 1.8, -0.75), Vector3(-1.7, 1.78, 1.45), Vector3(-1.7, 1.78, -1.45)]
const POST_Z := -3.4
const VEH_HALF := 3.6
const TRAJ_N := 48

# وحدة (جندي/سيارة/دبابة/هليكوبتر)
class Unit:
	var kind = "soldier"; var type = "rifleman"
	var m: Node3D
	var x = 0.0; var y = 0.0; var z = 0.0
	var hp = 10.0; var max_hp = 10.0; var facing = -1.0
	var pref = 15.0; var cd = 1.0; var burst = 0; var w = 0.9; var h = 1.9; var xp = 10
	var dead = false; var dead_t = 0.0; var remove = false
	var vx = 0.0; var speed = 2.0; var aim = 0.0
	var stop_t = 0.0; var stagger = 0.0; var hit_dir = 1.0
	var convoy = false; var unloaded = false; var from_behind = false
	var alt = 0.0; var hover = 0.0; var falling = false; var fall_vx = 0.0; var fall_spin = 0.0; var vy = 0.0
	var smoke_t = 0.0; var burn_t = 0.0; var shove = {}; var sinking = false
	var fire_snd: AudioStreamPlayer3D
	var turret_body: RigidBody3D
	var throw_t = 0.0; var moving = 0.0

class Proj:
	var owner = "player"; var kind = "shell"
	var x = 0.0; var y = 0.0; var z = 0.0; var vx = 0.0; var vy = 0.0; var vz = 0.0
	var g = 9.8; var dmg = 0.0; var splash = 0.0; var size = 1.0; var homing = false; var split = false
	var life = 6.0; var trail_t = 0.0
	var mesh: Node3D

func _ready() -> void:
	world = World.new(); add_child(world)
	fx = FX.new(); fx.world = world; add_child(fx)
	cam = Camera3D.new(); cam.fov = 36; cam.far = 1500; cam.near = 0.5; add_child(cam); cam.current = true
	tank = TankModel.new(); tank.setup(true); add_child(tank)
	headlight = SpotLight3D.new(); headlight.light_energy = 0; headlight.spot_range = 60; headlight.spot_angle = 26; headlight.light_color = Color("#fff3d0")
	headlight.shadow_enabled = true
	add_child(headlight)
	for i in Data.WEAPONS.size(): cd.append(0.0)
	Sfx.attach_world(self)
	_build_proj_meshes()
	_build_traj()
	world.apply_quality(Save.S.quality)

# ====================================================================== أدوات
func ground(x: float) -> float: return world.height_at(x)
func slope_at(x: float, d := 2.8) -> float: return world.slope_at(x, d)
func stats() -> Dictionary: return Save.stats()
func level_mul() -> float: return 1.0 + 0.09 * ((mission.L if mission else Save.S.level) - 1)
func say(msg: String, kind := "ok") -> void: toast.emit(msg, kind)

# ====================================================================== المرحلة
func clear_level() -> void:
	for e in enemies:
		if is_instance_valid(e.m): e.m.queue_free()
		if e.turret_body and is_instance_valid(e.turret_body): e.turret_body.queue_free()
	for p in projs:
		if is_instance_valid(p.mesh): p.mesh.queue_free()
	for c in crates: c.node.queue_free()
	for f in friends:
		if is_instance_valid(f.m): f.m.queue_free()
		if is_instance_valid(f.marker): f.marker.queue_free()
	for n in flags + extra:
		if is_instance_valid(n): n.queue_free()
	for b in beams: b.mesh.queue_free()
	enemies.clear(); projs.clear(); crates.clear(); friends.clear(); flags.clear(); extra.clear(); beams.clear(); spawns.clear(); posts.clear()
	fx.clear()

func build_level(L: int) -> void:
	clear_level()
	level = L
	mission = Mission.new(self, L)
	length = mission.length
	world.build(L, length, L * 131 + 7)
	var st = stats()
	px = 8.0; vx = 0.0; facing = 1.0; hp = st.max_hp; disabled = 0.0; burst.clear(); aim = 0.08
	for i in cd.size(): cd[i] = 0.0
	tank.set_tier(st.tier)
	py = ground(px)
	tank.position = Vector3(px, py, 0)
	headlight.light_energy = 6.0 if world.night else 0.0
	if not Save.S.unlocked[wi]: wi = 0
	cam_x = px + 8; cam_y = py + 5
	level_kills = 0; vehicle_kills = 0; level_time = 0.0; xp_gained = 0; reinforce_t = 25.0
	mission.setup()
	# خطة الأعداء
	var R = Data.rng(L * 977 + 3)
	var rf = func() -> float: return R.f()
	var x = 42.0
	while x < length - 12:
		var n = 1 + int(R.f() * minf(6.0, 1.5 + L * 0.55))
		var sold = []
		for i in n: sold.append(Data.soldier_type_for(L, rf))
		spawns.append({"x": x, "soldiers": sold})
		if L >= 3 and R.f() < 0.1 + L * 0.025: spawns.append({"x": x + 8, "vehicle": "jeep"})
		if L >= 5 and R.f() < 0.06 + L * 0.015: spawns.append({"x": x + 10, "vehicle": "truck"})
		if L >= 6 and R.f() < 0.05 + L * 0.015: spawns.append({"x": x + 12, "vehicle": "apc"})
		if L >= 8 and R.f() < 0.04 + L * 0.012: spawns.append({"x": x + 14, "vehicle": "tank"})
		if L >= 9 and R.f() < 0.03 + L * 0.01: spawns.append({"x": x + 6, "vehicle": "heli"})
		x += maxf(14.0, 30.0 - L * 0.8) + R.f() * 18.0
	# غنائم: حطام فيه معدات + صناديق
	var first_locked: int = Save.S.unlocked.find(false)
	for i in mission.loot_plan.size():
		var lx: float = mission.loot_plan[i]
		var wk: String = "veh_wreck_pickup" if R.f() < 0.5 else "veh_wreck_car"
		var w = world.spawn_static(wk, Vector3(lx, ground(lx), -3.4), R.f() * 0.6 - 0.3)
		if w: extra.append(w); _burn_static(w)
		spawn_crate(lx + 1.5, "weapon" if (i == 0 and first_locked >= 0) else ("parts" if R.f() < 0.5 else "ammo"))
	x = 60.0
	while x < length:
		spawn_crate(x, ["ammo", "repair", "parts"][int(R.f() * 3) % 3])
		x += 70.0 + R.f() * 60.0
	Sfx.ambience(world.biome.get("weather", "") != "", true)
	level_started.emit(L, world.region, world.time)

func _burn_static(n: Node3D) -> void:
	var m = StandardMaterial3D.new(); m.albedo_color = Color(0.16, 0.14, 0.13); m.roughness = 1.0
	for mi in n.find_children("*", "MeshInstance3D", true, false): (mi as MeshInstance3D).material_override = m

func start() -> void:
	build_level(Save.S.level)
	state = "play"
	say("اجمع الصحة والأسلحة وقطع التطوير بالمرور عليها", "blue")

func level_complete() -> void:
	state = "complete"
	Sfx.play("mission")
	var bonus = 100 + Save.S.level * 25
	add_xp(bonus)
	var prev: int = Save.S.level
	Save.S.level += 1
	Save.S.best_level = maxi(int(Save.S.get("best_level", 1)), Save.S.level)
	Save.save()
	var nxt = Data.level_env(Save.S.level)
	completed.emit({"title": "تحرّرت %s!" % world.region.name, "sub": "المرحلة %d · محافظة %s — عاش العراق" % [prev, world.region.gov],
		"kills": level_kills, "vehicles": vehicle_kills, "time": level_time, "xp": xp_gained, "plv": Save.S.plv,
		"next": "المرحلة %d: %s (محافظة %s) — %s" % [Save.S.level, nxt.region.name, nxt.region.gov, nxt.time.name]})

# ====================================================================== الأعداء
func spawn_soldier(x: float, type: String, from_behind := false) -> Unit:
	var T: Dictionary = Data.SOLDIER_TYPES[type]
	var m = SoldierModel.new(); add_child(m)
	var models: Array = Data.ENEMY_MODEL[type]
	m.setup(models[seed_counter % models.size()], T.weapon, T.get("scale", 1.0))
	seed_counter += 1
	var R: Array = Data.RANGE[type]
	var e = Unit.new(); e.kind = "soldier"; e.type = type; e.m = m; e.x = x; e.y = ground(x)
	e.hp = T.hp * level_mul(); e.max_hp = e.hp; e.facing = -1
	e.pref = R[0] + randf() * (R[1] - R[0]); e.cd = 1 + randf() * 2; e.w = 0.9; e.h = m.height; e.xp = T.xp
	e.z = (randf() - 0.5) * 2.2; e.from_behind = from_behind
	m.position = Vector3(x, e.y, e.z)
	enemies.append(e)
	return e

func spawn_vehicle(kind: String, x: float) -> Unit:
	var b = world.biome
	var tint: Color = b.enemy
	var e = Unit.new(); e.kind = kind; e.x = x; e.y = ground(x); e.facing = -1; e.cd = 2 + randf() * 2
	match kind:
		"jeep":
			var vm = VehicleModel.new(); vm.setup("suv", tint); e.m = vm
			e.hp = 110; e.w = 4.6; e.h = 2.3; e.xp = 35; e.pref = 18 + randf() * 6; e.speed = 7
		"truck":
			var vm = VehicleModel.new(); vm.setup("truck", tint); e.m = vm
			e.hp = 150; e.w = 6.4; e.h = 3.0; e.xp = 40; e.pref = 26 + randf() * 6; e.speed = 5.5
		"apc":
			var vm = VehicleModel.new(); vm.setup("apc", tint); e.m = vm
			e.hp = 260; e.w = 7.0; e.h = 2.9; e.xp = 60; e.pref = 20 + randf() * 6; e.speed = 5
		"tank":
			var tm = TankModel.new(); tm.setup(false, tint); e.m = tm
			add_child(tm); tm.set_tier(mini(24, int(Save.S.level * 1.4) + randi() % 3))
			e.hp = 420; e.w = maxf(7.4, tm.length * 0.92); e.h = 3.0; e.xp = 100; e.pref = 22 + randf() * 6; e.speed = 4.2; e.aim = 0.1
		"heli":
			var vm = VehicleModel.new(); vm.setup("heli1", tint, 0.9); e.m = vm
			e.hp = 220; e.w = 7.5; e.h = 2.5; e.xp = 120; e.speed = 9; e.alt = 13 + randf() * 4; e.hover = randf() * 10
	if not e.m.is_inside_tree(): add_child(e.m)
	e.hp *= level_mul(); e.max_hp = e.hp
	e.m.position = Vector3(x, e.y, 0)
	e.m.call("set_facing", -1.0)
	if kind == "heli":
		e.fire_snd = AudioStreamPlayer3D.new(); e.fire_snd.stream = Sfx.streams.get("heli_loop"); e.fire_snd.unit_size = 18; e.fire_snd.volume_db = -6
		e.m.add_child(e.fire_snd); e.fire_snd.play()
	enemies.append(e)
	return e

func enemy_aabb(e: Unit) -> Rect2:
	if e.kind == "heli": return Rect2(e.x - e.w * 0.5, e.y - 1.3, e.w, 2.6)
	return Rect2(e.x - e.w * 0.5, e.y, e.w, e.h)

func feedback(tier: String, x: float, y: float, victim: Unit = null, dir := 0.0, metal := false) -> void:
	var f: Array = FEEL[tier]
	var near = clampf(1.15 - absf(x - px) / 75.0, 0.2, 1.0)
	shake = maxf(shake, f[0] * near)
	if victim:
		if f[1] > 0: victim.stop_t = maxf(victim.stop_t, f[1])
		victim.stagger = maxf(victim.stagger, f[3]); victim.hit_dir = dir if dir != 0 else (victim.hit_dir if victim.hit_dir != 0 else 1.0)
	for i in f[2]:
		var a = randf() * TAU; var v = (6.5 if metal else 4.0) * (0.4 + randf())
		if metal: fx.spawn("spark", {"x": x, "y": y, "z": 0.4, "vx": cos(a) * v + dir * 4, "vy": sin(a) * v + 3, "g": 18.0, "life": 0.12 + randf() * 0.18, "size0": 0.2, "size1": 0.04, "color": Color("#ffd9a0")})
		elif i % 3 == 0: fx.spawn("smoke", {"x": x, "y": y, "z": 0.3, "vx": cos(a) * v * 0.5 + dir * 2, "vy": absf(sin(a)) * v * 0.5, "life": 0.5, "size0": 0.3, "size1": 1.1, "alpha": 0.45, "color": world.biome.track, "drag": 2.0})

func damage_enemy(e: Unit, dmg: float, kx := 0.0, explosive := false) -> void:
	if e.dead: return
	e.hp -= dmg
	var veh = e.kind != "soldier"
	var tier = ("medium" if dmg >= 45 else "small") if veh else ("medium" if explosive else "small")
	feedback(tier, e.x, e.y + e.h * 0.55, e, kx, veh)
	if e.kind == "soldier":
		(e.m as SoldierModel).hit_flash()
		if e.hp > 0: (e.m as SoldierModel).act("hit")
	if e.hp <= 0: kill_enemy(e, kx, explosive)

func kill_enemy(e: Unit, kx: float, explosive: bool) -> void:
	e.dead = true; e.dead_t = 0
	level_kills += 1; Save.S.kills = int(Save.S.kills) + 1
	var xp = int(round(e.xp * (1 + Save.S.level * 0.05)))
	add_xp(xp)
	floater.emit(Vector3(e.x, e.y + e.h + 0.5, 0), "+%d XP" % xp, Color("#ffd76a"))
	if e.kind == "soldier":
		var dirx = kx if kx != 0 else (randf() - 0.5)
		var imp = Vector3(dirx * (9.0 if explosive else 3.0) + randf_range(-1, 1), 7 + randf() * 5 if explosive else 1.5, randf_range(-1.5, 1.5))
		(e.m as SoldierModel).ragdoll(imp, (randf() - 0.5) * (14.0 if explosive else 4.0))
		if randf() < 0.4: Sfx.at("scream", e.x, e.y + 1.5, -6, 0.15)
		if randf() < 0.1 + (0.5 if e.type == "officer" else 0.0): spawn_crate(e.x, "ammo" if randf() < 0.5 else "repair")
	else:
		vehicle_kills += 1
		var heli = e.kind == "heli"
		boom_fx(e.x, e.y if heli else e.y + 1.2, 1.2 if heli else 2.2, 5 if heli else 10, null if heli else world.biome.track)
		Sfx.explosion(1.4 if heli else 2.2, e.x, e.y)
		feedback("heavy", e.x, e.y + 1.4, null, kx, true)
		e.m.call("burn")
		e.smoke_t = 0; e.burn_t = 22
		e.fire_snd = e.fire_snd if heli else _fire_loop(e.m)
		if e.kind == "tank": _toss_turret(e)
		if heli:
			e.vy = 1.5; e.falling = true; e.fall_vx = (kx if kx != 0 else (e.facing if e.facing != 0 else 1.0)) * (2 + randf() * 2); e.fall_spin = (-1.0 if randf() < 0.5 else 1.0) * (2.5 + randf() * 2)
		var r = randf()
		spawn_crate(e.x, "weapon" if r < 0.25 else ("parts" if r < 0.5 else ("ammo" if r < 0.75 else "repair")))
	if mission: mission.on_kill(e)

func _fire_loop(parent: Node3D) -> AudioStreamPlayer3D:
	var p = AudioStreamPlayer3D.new(); p.stream = Sfx.streams.get("fire_loop"); p.unit_size = 10; p.volume_db = -4
	parent.add_child(p); p.position.y = 1.0; p.play()
	return p

# برج الدبابة المدمرة يطير بفيزياء حقيقية
func _toss_turret(e: Unit) -> void:
	var tm = e.m as TankModel
	if not tm.turret: return
	var tr = tm.turret
	var gx = tr.global_transform
	var rb = RigidBody3D.new(); rb.collision_layer = 4; rb.collision_mask = 1 | 4; rb.mass = 900
	var cs = CollisionShape3D.new(); var bx = BoxShape3D.new(); bx.size = Vector3(3.6, 1.0, 2.6); cs.shape = bx; cs.position = Vector3(0, 0.5, 0)
	rb.add_child(cs); add_child(rb); rb.global_transform = gx
	tr.get_parent().remove_child(tr); rb.add_child(tr); tr.transform = Transform3D.IDENTITY
	rb.linear_velocity = Vector3(randf_range(-3, 3), 11, randf_range(-2, 2)); rb.angular_velocity = Vector3(randf_range(-2, 2), randf_range(-2, 2), randf_range(-4, 4))
	e.turret_body = rb

func enemy_shoot(e: Unit, kind: String, from: Vector3, dmg_base: float) -> void:
	if e.kind == "soldier": (e.m as SoldierModel).act("shoot")
	var tx = px + (randf() - 0.5) * 3; var ty = py + 1.4 + randf() * 1.2
	var dx = tx - from.x; var dy = ty - from.y
	var dmg = dmg_base * (1 + 0.04 * (Save.S.level - 1))
	match kind:
		"bullet", "snipe":
			var sp = 90.0 if kind == "snipe" else 55.0
			var a = atan2(dy, dx) + (randf() - 0.5) * (0.01 if kind == "snipe" else 0.06)
			fire_proj({"owner": "enemy", "kind": "bullet", "x": from.x, "y": from.y, "z": e.z, "vx": cos(a) * sp, "vy": sin(a) * sp, "g": 0.5, "dmg": dmg})
			fx.muzzle(from.x, from.y, signf(dx), 0, 0.25)
			Sfx.at("enemy_bullet", from.x, from.y, -4, 0.15)
		"rocket":
			var sp = 26.0; var a = atan2(dy, dx) + (randf() - 0.5) * 0.05
			fire_proj({"owner": "enemy", "kind": "rocket", "x": from.x, "y": from.y, "vx": cos(a) * sp, "vy": sin(a) * sp, "g": 1.5, "dmg": dmg, "splash": 2.2})
			fx.muzzle(from.x, from.y, signf(dx), 0, 0.5)
			for k in 6: fx.spawn("smoke", {"x": from.x - signf(dx), "y": from.y, "vx": -signf(dx) * 4, "vy": 0.5, "life": 1.0, "size0": 0.6, "size1": 2.0, "alpha": 0.5, "color": Color(0.8, 0.8, 0.8), "drag": 1.5})
			Sfx.at("enemy_rocket", from.x, from.y, -2)
		"grenade", "shell", "autocannon":
			var v = 15.0 if kind == "grenade" else (42.0 if kind == "shell" else 48.0)
			var g = 12.0 if kind == "grenade" else 9.8
			var ang = ballistic(absf(dx), dy, v, g)
			var s = signf(dx)
			fire_proj({"owner": "enemy", "kind": "grenade" if kind == "grenade" else "shell", "x": from.x, "y": from.y, "vx": s * v * cos(ang), "vy": v * sin(ang), "g": g, "dmg": dmg,
				"splash": 3.0 if kind == "shell" else (2.6 if kind == "grenade" else 1.5), "size": 0.5 if kind == "autocannon" else 1.0})
			if kind != "grenade":
				fx.muzzle(from.x, from.y, s, sin(ang), 1.0 if kind == "shell" else 0.4)
				Sfx.at("enemy_shell" if kind == "shell" else "enemy_bullet", from.x, from.y, -1)
			else: Sfx.at("grenade_throw", from.x, from.y)

static func ballistic(dx: float, dy: float, v: float, g: float) -> float:
	var v2 = v * v
	var disc = v2 * v2 - g * (g * dx * dx + 2 * dy * v2)
	if disc < 0: return PI / 4
	return atan((v2 - sqrt(disc)) / (g * maxf(0.1, dx)))

func update_enemies(dt: float) -> void:
	var alive = 0
	for e in enemies:
		if not e.dead: alive += 1
	var i = spawns.size() - 1
	while i >= 0:
		var s: Dictionary = spawns[i]
		if px > s.x - 46 and alive < mini(36, 14 + Save.S.level):
			var x = maxf(s.x, px + 27)
			if s.has("vehicle"): spawn_vehicle(s.vehicle, x + 6)
			else:
				var k = 0
				for tp in s.soldiers: spawn_soldier(x + k * 2.2 + randf(), tp); k += 1
			spawns.remove_at(i)
		i -= 1
	if Save.S.level >= 4 and alive < mini(24, int(6 + Save.S.level * 0.5)):
		reinforce_t -= dt
		if reinforce_t <= 0:
			reinforce_t = maxf(12.0, 30.0 - Save.S.level)
			if px > 60:
				for k in 1 + Save.S.level / 6: spawn_soldier(px - 26 - k * 2, Data.soldier_type_for(Save.S.level, randf), true)
	i = enemies.size() - 1
	while i >= 0:
		var e: Unit = enemies[i]
		if e.dead:
			_update_dead(e, dt)
			if e.remove: _free_unit(e); enemies.remove_at(i)
			i -= 1; continue
		if e.stop_t > 0:
			e.stop_t -= dt
			e.m.position.x = e.x + (randf() - 0.5) * 0.07
		elif e.kind == "soldier": _update_soldier(e, dt)
		elif e.kind == "heli": _update_heli(e, dt)
		else: _update_vehicle(e, dt)
		if e.stagger > 0:
			e.stagger = maxf(0.0, e.stagger - dt * 4.5)
			var k = e.stagger * e.stagger * (3 - 2 * e.stagger)
			if e.kind == "soldier":
				e.m.rotation.z = -e.hit_dir * k * 0.3
				if e.stop_t <= 0: e.x += e.hit_dir * k * dt * 1.6
			else: e.m.rotation.z += -e.hit_dir * k * (0.12 if e.kind == "heli" else 0.04)
		if not e.convoy and (e.x < px - 90 or e.x > px + 160):
			_free_unit(e); enemies.remove_at(i)
		i -= 1

func _free_unit(e: Unit) -> void:
	if is_instance_valid(e.m): e.m.queue_free()
	if e.turret_body and is_instance_valid(e.turret_body):
		var tb = e.turret_body
		var tw = create_tween(); tw.tween_property(tb, "position:y", tb.position.y - 3.0, 2.0); tw.tween_callback(tb.queue_free)

func _update_soldier(e: Unit, dt: float) -> void:
	var T: Dictionary = Data.SOLDIER_TYPES[e.type]
	var dx = px - e.x; var dist = absf(dx)
	e.facing = signf(dx) if dx != 0 else -1.0
	var moving = 0.0
	if dist > e.pref + 1.5: moving = e.facing
	elif dist < e.pref - 4 and e.type != "grenadier": moving = -e.facing * 0.6
	var speed: float = T.speed * (1 + Save.S.level * 0.02)
	e.x += moving * speed * dt
	e.y = ground(e.x)
	# الدبابة تدعس الجندي
	if dist < 3.4 and absf(vx) > 1.5 and disabled <= 0:
		damage_enemy(e, 9999, signf(vx), true); shake = maxf(shake, 0.15); return
	var sm = e.m as SoldierModel
	sm.set_facing(e.facing)
	sm.tick(dt, moving * speed * (1.0 if signf(moving) == e.facing else -1.0))
	e.m.position = Vector3(e.x, e.y, e.z)
	e.cd -= dt
	var R: Array = Data.RANGE[e.type]
	var in_range = dist < (R[1] + 3) and dist < 32
	if in_range and e.cd <= 0 and disabled <= 0:
		var from = sm.muzzle_pos()
		if T.has("burst"):
			enemy_shoot(e, T.proj, from, T.dmg)
			e.burst += 1
			if e.burst >= T.burst: e.burst = 0; e.cd = T.burstPause * (0.8 + randf() * 0.4)
			else: e.cd = T.fire
		else:
			if T.proj == "grenade":
				sm.act("throw")
				enemy_shoot(e, "grenade", Vector3(e.x + e.facing * 0.3, e.y + 2, e.z), T.dmg)
			else: enemy_shoot(e, T.proj, from, T.dmg)
			e.cd = T.fire * (0.7 + randf() * 0.6)

func _update_vehicle(e: Unit, dt: float) -> void:
	var dx = px - e.x; var dist = absf(dx)
	var want = signf(dx) if dx != 0 else -1.0
	var move = 0.0
	if e.kind == "truck" and e.unloaded: move = 0.0
	elif dist > e.pref + 1: move = want
	elif dist < e.pref - 6: move = -want * 0.5
	e.vx = lerpf(e.vx, move * e.speed, dt * 1.5)
	e.x += e.vx * dt
	var pgap = e.w * 0.5 + maxf(VEH_HALF, tank.length * 0.46)
	if absf(px - e.x) < pgap: e.x = px - signf(dx) * pgap; e.vx = 0
	for o in enemies:
		if o == e or o.kind == "soldier" or o.kind == "heli" or o.falling or not is_instance_valid(o.m) or absf(o.m.position.z - e.z) > 2.6: continue
		var gap = (o.w + e.w) * 0.5 + 0.8; var d = o.x - e.x
		if absf(d) < gap and signf(d) == signf(px - e.x): e.x = o.x - signf(d) * gap; e.vx = 0
	e.y = ground(e.x)
	e.facing = want
	var sl = slope_at(e.x, e.w * 0.35)
	e.m.position = Vector3(e.x, e.y, e.z)
	e.m.call("set_facing", want)
	e.m.rotation.z = sl * want
	e.m.call("spin_wheels", e.vx * dt * want)
	if absf(e.vx) > 1 and randf() < dt * 8: fx.dust(e.x - want * e.w * 0.5, e.y, world.biome.track, 1.0, -e.vx * 0.3)
	e.cd -= dt
	if e.kind == "truck":
		if not e.unloaded and dist < e.pref + 3:
			e.unloaded = true
			for k in 3 + randi() % 3:
				var s = spawn_soldier(e.x - want * (3.5 + k * 1.2), Data.soldier_type_for(Save.S.level, randf)); s.z = 1
			say("شاحنة العدو أنزلت جنوداً!", "warn")
		return
	var from: Vector3 = e.m.call("muzzle_world")
	if e.kind == "tank" or e.kind == "apc":
		var tdx = absf(px - from.x); var tdy = (py + 1.5) - from.y
		var a = ballistic(tdx, tdy, 42, 9.8) if e.kind == "tank" else atan2(tdy, tdx)
		e.aim = lerpf(e.aim, clampf(a - sl * want, -0.15, 0.6), dt * 3)
		e.m.call("set_aim", e.aim)
	if dist < 34 and e.cd <= 0 and disabled <= 0:
		match e.kind:
			"jeep":
				enemy_shoot(e, "bullet", from, 1.3); e.burst += 1
				if e.burst >= 10: e.burst = 0; e.cd = 2.2
				else: e.cd = 0.09
			"apc":
				enemy_shoot(e, "autocannon", from, 4.5); e.burst += 1
				if e.burst >= 3: e.burst = 0; e.cd = 2.6
				else: e.cd = 0.25
			"tank":
				enemy_shoot(e, "shell", from, 18); e.cd = 3.6 + randf() * 1.5
				e.m.rotation.z += -want * 0.04

func _update_heli(e: Unit, dt: float) -> void:
	e.hover += dt
	var side = 1.0 if e.x > px else -1.0
	var tx = px + side * (14 + sin(e.hover * 0.4) * 6)
	e.x = lerpf(e.x, tx, dt * 0.5)
	var gy = ground(e.x)
	e.y = gy + e.alt + sin(e.hover * 1.3) * 0.8
	e.facing = -side
	e.m.position = Vector3(e.x, e.y, -1)
	e.m.call("set_facing", e.facing)
	e.m.rotation.z = (tx - e.x) * -0.01 * e.facing
	e.m.call("spin_rotors", dt)
	if randf() < dt * 4: fx.dust(e.x + randf_range(-4, 4), gy, world.biome.track, 1.2, randf_range(-3, 3))
	e.cd -= dt
	if e.cd <= 0 and absf(px - e.x) < 34:
		enemy_shoot(e, "rocket", e.m.call("muzzle_world"), 13)
		e.burst += 1
		if e.burst >= 2: e.burst = 0; e.cd = 3.5
		else: e.cd = 0.35

func _heli_impact(e: Unit, gy: float) -> void:
	e.falling = false; e.y = gy + 1; e.dead_t = minf(e.dead_t, 2.0)
	e.m.rotation.z = signf(e.fall_vx if e.fall_vx != 0 else 1.0) * 0.5
	boom_fx(e.x, gy, 3.4, 16, world.biome.track)
	Sfx.explosion(3.2, e.x, gy); fx.scorch(e.x, gy, 9)
	feedback("heavy", e.x, gy + 1.5, null, 0, true)
	if e.fire_snd: e.fire_snd.stream = Sfx.streams.get("fire_loop"); e.fire_snd.play()
	var R = 8.0
	for o in enemies:
		if o == e or o.dead: continue
		var d = absf(o.x - e.x) - o.w * 0.5
		if d < R and absf(o.y - gy) < 6: damage_enemy(o, (999.0 if o.kind == "soldier" else 260.0) * (1 - maxf(0, d) / R * 0.6), signf(o.x - e.x) if o.x != e.x else 1.0, true)
	if absf(px - e.x) < 6: damage_player(18)

func _shove_wreck(e: Unit, dt: float) -> void:
	if e.shove.is_empty():
		if e.kind == "soldier" or e.falling: return
		if absf(e.m.position.z) > 3 or absf(px - e.x) > e.w * 0.5 + 4.1 or absf(vx) < 0.4 or signf(e.x - px) != signf(vx): return
		var side = 1.0 if e.m.position.z > 0.3 else (-1.0 if e.m.position.z < -0.3 else (-1.0 if randf() < (0.25 if world.street else 0.5) else 1.0))
		var zs = -(2.9 + randf() * 0.6) if (side < 0 and world.street) else side * (5.5 + randf() * 2)
		e.shove = {"t": 0.0, "z0": e.m.position.z, "z1": zs, "x0": e.x, "x1": e.x + signf(vx) * (1 + randf() * 1.5), "r0": e.m.rotation.y, "r1": e.m.rotation.y + side * signf(vx) * (0.35 + randf() * 0.4)}
		Sfx.at("metal", e.x, e.y + 1); shake = maxf(shake, 0.22); vx *= 0.6
	var s: Dictionary = e.shove
	if s.t >= 1: return
	s.t = minf(1.0, s.t + dt * 1.6)
	var k: float = 1 - pow(1 - s.t, 3)
	e.x = s.x0 + (s.x1 - s.x0) * k
	e.m.position = Vector3(e.x, ground(e.x) + (1.0 if e.kind == "heli" else 0.0), s.z0 + (s.z1 - s.z0) * k)
	e.m.rotation.y = s.r0 + (s.r1 - s.r0) * k
	if randf() < dt * 25: fx.dust(e.x, ground(e.x), world.biome.track, 1.1, signf(vx) * 2)

func _update_dead(e: Unit, dt: float) -> void:
	e.dead_t += dt
	if e.kind == "soldier":
		if e.dead_t > 9.0:
			(e.m as SoldierModel).freeze_ragdoll()
			e.m.position.y -= dt * 0.5
			if e.dead_t > 12.0: e.remove = true
		return
	if e.falling:
		e.vy -= 13 * dt; e.y += e.vy * dt; e.x += e.fall_vx * dt
		e.m.rotation.z += dt * 1.4 * signf(e.fall_vx if e.fall_vx != 0 else 1.0); e.m.rotation.y += e.fall_spin * dt
		e.m.call("spin_rotors", dt, 0.3)
		if randf() < dt * 30: fx.spawn("fire", {"x": e.x + randf_range(-0.5, 0.5), "y": e.y + 0.3, "vy": 1.0, "life": 0.45, "size0": 1.6, "size1": 0.5})
		var gy = ground(e.x)
		var hit_top = false
		for o in enemies:
			if o == e or o.dead or o.kind == "heli": continue
			if absf(o.x - e.x) < o.w * 0.5 + 1.8 and e.y - 1 < o.y + o.h: hit_top = true; break
		if e.y < gy + 1 or hit_top: _heli_impact(e, maxf(gy, e.y - 1))
		e.m.position = Vector3(e.x, e.y, -1)
	e.smoke_t -= dt
	if e.smoke_t <= 0 and e.dead_t < e.burn_t:
		e.smoke_t = 0.07
		fx.spawn("smoke", {"x": e.x + randf_range(-1, 1), "y": e.y + 2, "z": randf_range(-0.5, 0.5), "vx": -0.6, "vy": 2.5, "life": 3.0, "size0": 1.0, "size1": 5.0, "alpha": 0.6, "color": Color(0.13, 0.13, 0.13), "drag": 0.2})
		if randf() < 0.5: fx.spawn("fire", {"x": e.x + randf_range(-1, 1), "y": e.y + 1.5, "vy": 1.5, "life": 0.5, "size0": 1.2, "size1": 0.4})
	if e.dead_t > e.burn_t and e.fire_snd and is_instance_valid(e.fire_snd): e.fire_snd.queue_free(); e.fire_snd = null
	if not e.falling and e.dead_t > 0.25: _shove_wreck(e, dt)
	if e.dead_t > 40: e.remove = true

# ====================================================================== القذائف
func _build_proj_meshes() -> void:
	var glow = func(c: Color, e := 3.0) -> StandardMaterial3D:
		var m = StandardMaterial3D.new(); m.albedo_color = c; m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = e; m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		return m
	var shell = CapsuleMesh.new(); shell.radius = 0.11; shell.height = 0.77; shell.material = glow.call(Color("#ffdd88"), 4.0)
	var bullet = BoxMesh.new(); bullet.size = Vector3(1.2, 0.05, 0.05); bullet.material = glow.call(Color("#ffe9a0"), 6.0)
	var ebullet = BoxMesh.new(); ebullet.size = Vector3(1.2, 0.05, 0.05); ebullet.material = glow.call(Color("#ff6a4a"), 6.0)
	var rocket = CylinderMesh.new(); rocket.top_radius = 0.1; rocket.bottom_radius = 0.1; rocket.height = 0.8
	var rm = StandardMaterial3D.new(); rm.albedo_color = Color("#4a4a3a"); rm.metallic = 0.5; rm.roughness = 0.5; rocket.material = rm
	var gren = SphereMesh.new(); gren.radius = 0.13; gren.height = 0.26
	var gm = StandardMaterial3D.new(); gm.albedo_color = Color("#2f3a22"); gm.roughness = 0.7; gren.material = gm
	proj_meshes = {"shell": shell, "bullet": bullet, "ebullet": ebullet, "rocket": rocket, "grenade": gren, "bomblet": gren}

func fire_proj(o: Dictionary) -> void:
	var p = Proj.new()
	p.owner = o.get("owner", "player"); p.kind = o.get("kind", "shell")
	p.x = o.x; p.y = o.y; p.z = o.get("z", 0.0); p.vx = o.vx; p.vy = o.vy; p.vz = o.get("vz", 0.0)
	p.g = o.get("g", 9.8); p.dmg = o.get("dmg", 0.0); p.splash = o.get("splash", 0.0); p.size = o.get("size", 1.0); p.homing = o.get("homing", false)
	var mk = p.kind
	if mk == "cluster": mk = "shell"
	if mk == "bullet" and p.owner != "player": mk = "ebullet"
	var mi = MeshInstance3D.new(); mi.mesh = proj_meshes.get(mk, proj_meshes.shell)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var holder = Node3D.new(); holder.add_child(mi)
	if mk == "shell" or mk == "rocket": mi.rotation.z = PI / 2
	holder.scale = Vector3.ONE * p.size
	add_child(holder); holder.position = Vector3(p.x, p.y, p.z)
	p.mesh = holder
	projs.append(p)

func player_fire() -> void:
	if disabled > 0: return
	var W: Dictionary = Data.WEAPONS[wi]
	if not Save.S.unlocked[wi] or cd[wi] > 0: return
	if W.ammo >= 0 and Save.S.ammo[wi] <= 0:
		say("نفدت ذخيرة %s — اجمع صناديق الذخيرة" % W.name, "warn"); cd[wi] = 0.6; select_next(); return
	cd[wi] = W.reload * stats().reload
	if W.ammo >= 0: Save.S.ammo[wi] = int(Save.S.ammo[wi]) - 1
	for i in W.get("burst", 1): burst.append({"t": i * W.get("burstGap", 0.0), "wi": wi})

func muzzle_info() -> Dictionary:
	var m = tank.muzzle_world(); var b = tank.breech_world()
	var d = Vector2(m.x - b.x, m.y - b.y); d = d.normalized() if d.length() > 0.01 else Vector2(facing, 0)
	return {"x": m.x, "y": m.y, "dx": d.x, "dy": d.y}

func do_shot(i: int) -> void:
	var W: Dictionary = Data.WEAPONS[i]
	var m = muzzle_info()
	var dmg: float = W.dmg * stats().dmg
	if W.kind == "rail":
		rail_beam(m, dmg)
	else:
		var ang = atan2(m.dy, m.dx)
		if W.has("spread"): ang += (randf() - 0.5) * W.spread * 2
		if W.kind == "rocket": ang += (randf() - 0.5) * 0.08
		var sp: float = W.speed
		var ox = -m.dx * 4.5 if W.kind == "bullet" else 0.0; var oy = -m.dy * 4.5 - 0.1 if W.kind == "bullet" else 0.0
		fire_proj({"owner": "player", "kind": W.kind, "x": m.x + ox, "y": m.y + oy, "vx": cos(ang) * sp + vx * 0.3, "vy": sin(ang) * sp, "g": W.g, "dmg": dmg, "splash": W.get("splash", 0.0), "size": W.get("size", 1.0), "homing": W.get("homing", false)})
		fx.muzzle(m.x, m.y, m.dx, m.dy, 0.35 if W.kind == "bullet" else (0.5 if W.kind == "rocket" else W.get("size", 1.0)))
	recoil_k = maxf(recoil_k, W.recoil)
	if W.recoil > 0.5: shake = maxf(shake, 0.25 * W.recoil)
	var snd: String = W.sound
	if snd == "cannon" and W.get("size", 1.0) > 1.3: snd = "cannon_big"
	Sfx.at(snd, m.x, m.y, 2.0 if snd.begins_with("cannon") else -3.0, 0.05)

func rail_beam(m: Dictionary, dmg: float) -> void:
	var x: float = m.x; var y: float = m.y; var L = 0.0
	var hit = {}
	while L < 90:
		x = m.x + m.dx * L; y = m.y + m.dy * L
		if y < ground(x): break
		for e in enemies:
			if e.dead or hit.has(e): continue
			if enemy_aabb(e).has_point(Vector2(x, y)):
				hit[e] = true; damage_enemy(e, dmg, m.dx, true); fx.explosion(x, y, 0.6, 2)
		L += 0.4
	var beam = MeshInstance3D.new(); var cm = CylinderMesh.new(); cm.top_radius = 0.12; cm.bottom_radius = 0.12; cm.height = L
	var bm = StandardMaterial3D.new(); bm.albedo_color = Color("#7fe8ff"); bm.emission_enabled = true; bm.emission = Color("#7fe8ff"); bm.emission_energy_multiplier = 8
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; cm.material = bm
	beam.mesh = cm; beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var holder = Node3D.new(); holder.add_child(beam); beam.position.y = L * 0.5
	add_child(holder); holder.position = Vector3(m.x, m.y, 0); holder.rotation.z = atan2(m.dy, m.dx) - PI / 2
	beams.append({"mesh": holder, "mat": bm, "life": 0.35})
	for i in 20: fx.spawn("fire", {"x": m.x + m.dx * L * randf(), "y": m.y + m.dy * L * randf(), "vy": randf() * 2, "life": 0.5, "size0": 1.2, "size1": 0.2, "color": Color("#7fe8ff")})
	if y < ground(x) + 0.5: boom_fx(x, ground(x), 1.2, 3, world.biome.track); fx.scorch(x, ground(x), 3)
	fx.light(m.x, m.y, 40, 0.3, Color("#7fe8ff"), 8)

func boom_fx(x: float, y: float, size: float, debris_n: int, dust_col) -> void:
	last_boom = Vector2(x, t)
	fx.explosion(x, y, size, debris_n, dust_col)

func explode(x: float, y: float, radius: float, dmg: float, owner: String) -> void:
	if "--debug-boom" in OS.get_cmdline_user_args(): print("BOOM %s x=%.1f y=%.1f px=%.1f" % [owner, x, y, px])
	var size = maxf(0.4, radius / 3.2)
	var gy = ground(x)
	var near_ground = y - gy < 1.5
	boom_fx(x, maxf(y, gy), size, 5 if near_ground else 1, world.biome.track if near_ground else null)
	if near_ground and radius > 2: fx.scorch(x, gy, radius * 1.1)
	var dist = absf(x - px)
	Sfx.explosion(size, x, y)
	shake = maxf(shake, clampf(size * 0.42 - dist * 0.01, 0.0, 0.85))
	if owner == "player":
		for e in enemies:
			if e.dead: continue
			var r = enemy_aabb(e)
			var c = Vector2(clampf(x, r.position.x, r.end.x), clampf(y, r.position.y, r.end.y))
			var dd = c.distance_to(Vector2(x, y))
			if dd < radius: damage_enemy(e, dmg * (1 - dd / radius * 0.6), signf(e.x - x) if e.x != x else 1.0, true)
	else:
		var c2 = Vector2(clampf(x, px - 3.7, px + 3.7), clampf(y, py, py + 2.9))
		var dd2 = c2.distance_to(Vector2(x, y))
		if dd2 < radius: damage_player(dmg * (1 - dd2 / radius * 0.6))

func update_projectiles(dt: float) -> void:
	var i = projs.size() - 1
	while i >= 0:
		var p: Proj = projs[i]
		p.life -= dt
		if p.homing and p.owner == "player":
			var best: Unit = null; var bd = 1e9
			for e in enemies:
				if e.dead: continue
				var ddx = e.x - p.x
				if signf(ddx) != signf(p.vx) and absf(ddx) > 2: continue
				if absf(ddx) < bd and absf(ddx) < 60: bd = absf(ddx); best = e
			var sp = Vector2(p.vx, p.vy).length() + dt * 25
			var ang = atan2(p.vy, p.vx)
			if best and p.life < 5.7:
				var ty = best.y if best.kind == "heli" else best.y + best.h * 0.5
				var da = wrapf(atan2(ty - p.y, best.x - p.x) - ang, -PI, PI)
				ang += clampf(da, -3 * dt, 3 * dt)
			p.vx = cos(ang) * minf(sp, 55); p.vy = sin(ang) * minf(sp, 55)
		else: p.vy -= p.g * dt
		p.x += p.vx * dt; p.y += p.vy * dt; p.z += p.vz * dt
		p.mesh.position = Vector3(p.x, p.y, p.z)
		p.mesh.rotation.z = atan2(p.vy, p.vx)
		p.trail_t -= dt
		if p.trail_t <= 0:
			if p.kind == "rocket":
				p.trail_t = 0.02
				fx.spawn("fire", {"x": p.x, "y": p.y, "life": 0.15, "size0": 0.8, "size1": 0.2})
				fx.spawn("smoke", {"x": p.x, "y": p.y, "life": 1.2, "size0": 0.5, "size1": 2.2, "alpha": 0.45, "color": Color("#cfcac0"), "drag": 1.0})
			elif p.kind == "shell" or p.kind == "cluster":
				p.trail_t = 0.03
				fx.spawn("smoke", {"x": p.x, "y": p.y, "life": 0.6, "size0": 0.25 * p.size, "size1": 0.9 * p.size, "alpha": 0.35, "color": Color("#e0dacc")})
				fx.spawn("spark", {"x": p.x, "y": p.y, "life": 0.08, "size0": 0.9 * p.size, "size1": 0.3})
		if p.kind == "cluster" and not p.split and p.vy < 0:
			p.split = true
			for k in 7: fire_proj({"owner": "player", "kind": "bomblet", "x": p.x, "y": p.y, "vx": p.vx * 0.6 + (k - 3) * 2.6, "vy": 2 + randf() * 3, "g": 12.0, "dmg": p.dmg, "splash": p.splash})
			fx.explosion(p.x, p.y, 0.5, 0); Sfx.explosion(0.5, p.x, p.y)
			_remove_proj(i); i -= 1; continue
		var done = false
		var gy = ground(p.x)
		if p.owner == "player":
			for e in enemies:
				if e.dead: continue
				var r = enemy_aabb(e)
				var mg = 0.15 if p.kind == "bullet" else 0.55
				if p.x > r.position.x - mg and p.x < r.end.x + mg and p.y > r.position.y - 0.3 and p.y < r.end.y + mg:
					if p.splash > 0: explode(p.x, p.y, p.splash, p.dmg, "player")
					else:
						damage_enemy(e, p.dmg, signf(p.vx))
						fx.spawn("spark", {"x": p.x, "y": p.y, "vx": -p.vx * 0.05, "vy": 3, "life": 0.2, "size0": 0.6, "size1": 0.1})
						if e.kind != "soldier": Sfx.at("ping", p.x, p.y, -8, 0.2)
					done = true; break
		else:
			if p.x > px - 3.7 and p.x < px + 3.7 and p.y > py and p.y < py + 2.9:
				if p.splash > 0: explode(p.x, p.y, p.splash, p.dmg, "enemy")
				else:
					damage_player(p.dmg)
					fx.spawn("spark", {"x": p.x, "y": p.y, "vx": -p.vx * 0.04, "vy": 2, "life": 0.15, "size0": 0.5, "size1": 0.1})
					if randf() < 0.3: Sfx.at("ping", p.x, p.y, -10, 0.2)
				done = true
		if not done and p.y < gy:
			if p.splash > 0: explode(p.x, gy, p.splash, p.dmg, p.owner)
			else: fx.dust(p.x, gy, world.biome.track, 0.5)
			done = true
		if not done and (p.life <= 0 or absf(p.x - px) > 140): done = true
		if done: _remove_proj(i)
		i -= 1

func _remove_proj(i: int) -> void:
	projs[i].mesh.queue_free(); projs.remove_at(i)

# ====================================================================== اللاعب
func damage_player(d: float) -> void:
	if disabled > 0 or state != "play": return
	hp -= d * (1 - stats().armor)
	hit_t = 0
	hit_flash.emit()
	feedback("medium" if d >= 30 else "small", px, py + 2.2, null, 0, true)
	if hp <= 0:
		hp = 0; disabled = 4
		say("الدبابة متضررة! جاري الإصلاح التلقائي…", "warn")
		fx.explosion(px, py + 2, 1.2, 4); Sfx.explosion(1.5, px, py)

func add_xp(n: int) -> void:
	Save.S.xp = int(Save.S.xp) + n; xp_gained += n
	var leveled = false
	while Save.S.xp >= Save.xp_need(Save.S.plv):
		Save.S.xp -= Save.xp_need(Save.S.plv); Save.S.plv += 1; leveled = true
	if leveled:
		var st = stats()
		var prev_fam = tank.tier / 5
		hp = st.max_hp
		tank.set_tier(st.tier)
		Sfx.play("levelup")
		if st.tier / 5 > prev_fam: say("دبابة جديدة! %s — مستوى %d" % [Data.TANK_FAMILIES[st.tier / 5], Save.S.plv], "gold")
		else: say("تطوّرت الدبابة إلى مستوى %d — ضرر ودرع أقوى" % Save.S.plv, "gold")
		for i in 24: fx.spawn("spark", {"x": px + randf_range(-3.5, 3.5), "y": py + randf() * 3, "vy": 3 + randf() * 4, "life": 1.0, "size0": 0.6, "size1": 0.1, "color": Color("#ffd76a")})
		Save.save()

func select_weapon(i: int) -> void:
	if not Save.S.unlocked[i]: say("هذا السلاح مقفل — اجمع صندوق معدات من الحطام لفتحه", "warn"); return
	if wi != i: wi = i; Sfx.play("click")

func select_next(dir := 1) -> void:
	for k in range(1, Data.WEAPONS.size() + 1):
		var i = (wi + k * dir + Data.WEAPONS.size() * 2) % Data.WEAPONS.size()
		if Save.S.unlocked[i] and (Data.WEAPONS[i].ammo < 0 or Save.S.ammo[i] > 0): wi = i; Sfx.play("click"); return

func _key(k: Key) -> bool: return Input.is_physical_key_pressed(k)

func _tank_contact() -> void:
	for e in enemies:
		if e.kind == "soldier" or e.kind == "heli" or e.falling or not is_instance_valid(e.m): continue
		if absf(e.m.position.z) > 2.6: continue
		if e.dead and not e.shove.is_empty() and e.shove.t > 0.45: continue
		var gap = e.w * 0.5 + maxf(VEH_HALF, tank.length * 0.46); var d = e.x - px
		if absf(d) < gap:
			px = e.x - signf(d if d != 0 else -facing) * gap
			if signf(vx) == signf(d): vx *= 0.5 if e.dead else 0.0

func update_player(dt: float) -> void:
	var st = stats()
	var left = _key(KEY_LEFT) or _key(KEY_A); var right = _key(KEY_RIGHT) or _key(KEY_D)
	var up = _key(KEY_UP) or _key(KEY_W); var dn = _key(KEY_DOWN) or _key(KEY_S)
	var inp = (1.0 if right else 0.0) - (1.0 if left else 0.0)
	if disabled > 0:
		inp = 0; disabled -= dt
		if randf() < dt * 12: fx.spawn("smoke", {"x": px + randf_range(-1.5, 1.5), "y": py + 2.5, "vy": 2.0, "life": 2.0, "size0": 1.0, "size1": 4.0, "alpha": 0.6, "color": Color(0.2, 0.2, 0.2)})
		if disabled <= 0: hp = st.max_hp * 0.75; say("اكتمل الإصلاح — عدنا للقتال!", "ok")
	if inp != 0: facing = inp
	var sl = slope_at(px)
	var target: float = inp * st.speed * (1 - sin(sl) * inp * 0.6)
	vx = lerpf(vx, target, dt * (2.2 if inp != 0 else 3.5))
	px = clampf(px + vx * dt, 2.0, length + 25.0)
	if px <= 2.0 or px >= length + 25.0: vx = 0
	_tank_contact()
	py = ground(px)
	slope = lerpf(slope, sl, dt * 8)
	if disabled <= 0:
		if up: aim = minf(1.25, aim + dt * 0.9)
		if dn: aim = maxf(-0.25, aim - dt * 0.9)
	recoil_k = maxf(0.0, recoil_k - dt * 4)
	tank.position = Vector3(px, py, 0)
	tank.rotation.z = slope * facing + (recoil_k * 0.035 if recoil_k > 0.5 else 0.0)
	tank.set_facing(facing)
	tank.rotation.z = slope if facing > 0 else -slope
	tank.set_aim(aim)
	tank.recoil(recoil_k)
	tank.spin_wheels(vx * facing * dt)
	tank.wind(vx)
	var acc = (vx - last_vx) / dt * facing if dt > 0 else 0.0
	last_vx = vx; acc_s = lerpf(acc_s, acc, minf(1.0, dt * 8))
	var bump = sin(px * 2.3) * 0.035 + sin(px * 5.1 + 1.3) * 0.02
	tank.suspension(dt, acc_s, bump * minf(1.0, absf(vx) / 3.0))
	headlight.global_position = tank.global_position + Vector3(facing * 3.8, 1.4, 0)
	headlight.look_at(headlight.global_position + Vector3(facing * 20, -2, 0))
	dust_t -= dt
	if dust_t <= 0:
		dust_t = 0.05
		if absf(vx) > 1.2: fx.dust(px - facing * 3.2, py, world.biome.track, 1.2, -vx * 0.3)
		if randf() < 0.4: fx.spawn("smoke", {"x": px - facing * 3.9, "y": py + 1.5, "z": -0.6, "vx": -facing * 1.5, "vy": 1.0, "life": 1.2, "size0": 0.3, "size1": 1.6, "alpha": 0.3 + minf(0.3, absf(vx) * 0.05), "color": Color(0.33, 0.33, 0.33)})
	_update_combat(dt)

func _update_combat(dt: float) -> void:
	var st = stats()
	hit_t += dt
	if hit_t > 4 and disabled <= 0: hp = minf(st.max_hp, hp + dt * (4 + Save.S.plv * 0.6))
	for i in cd.size(): cd[i] = maxf(0.0, cd[i] - dt)
	if _key(KEY_SPACE) or firing: player_fire()
	var i = burst.size() - 1
	while i >= 0:
		burst[i].t -= dt
		if burst[i].t <= 0: do_shot(burst[i].wi); burst.remove_at(i)
		i -= 1
	i = crates.size() - 1
	while i >= 0:
		var c: Dictionary = crates[i]
		c.t += dt
		var gy = ground(c.x)
		if c.y > gy: c.vy -= 18 * dt; c.y = maxf(gy, c.y + c.vy * dt)
		c.node.position = Vector3(c.x, c.y, 0)
		c.box.position.y = 0.6 + sin(c.t * 3) * 0.12
		c.box.rotation.y += dt
		c.ring.scale = Vector3.ONE * (1 + sin(c.t * 4) * 0.1)
		if absf(c.x - px) < 3.2 and disabled <= 0: collect_crate(c); c.node.queue_free(); crates.remove_at(i)
		i -= 1
	Sfx.drive(vx, state == "play", dt)
	_update_traj()

func _build_traj() -> void:
	var mm = MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = false
	var s = SphereMesh.new(); s.radius = 0.09; s.height = 0.18; s.radial_segments = 6; s.rings = 3
	var m = StandardMaterial3D.new(); m.albedo_color = Color(1, 0.84, 0.42, 0.8); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.emission_enabled = true; m.emission = Color(1, 0.84, 0.42); s.material = m
	mm.mesh = s; mm.instance_count = TRAJ_N
	traj = MultiMeshInstance3D.new(); traj.multimesh = mm; traj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(traj)

func _update_traj() -> void:
	var W: Dictionary = Data.WEAPONS[wi]
	var m = muzzle_info()
	traj.visible = state == "play" and disabled <= 0
	var mm = traj.multimesh
	traj.global_transform = Transform3D.IDENTITY
	if W.kind in ["rail", "bullet", "rocket"]:
		for i in TRAJ_N:
			var d = 1.0 + i * (1.6 if W.kind == "rail" else 0.9)
			mm.set_instance_transform(i, Transform3D(Basis(), Vector3(m.x + m.dx * d, m.y + m.dy * d, 0)))
	else:
		var x: float = m.x; var y: float = m.y; var tvx: float = m.dx * W.speed + vx * 0.3; var tvy: float = m.dy * W.speed
		var ended = false
		for i in TRAJ_N:
			if not ended:
				x += tvx * 0.07; y += tvy * 0.07; tvy -= W.g * 0.07
				if y < ground(x): y = ground(x) + 0.1; ended = true
			mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * (1.0 - i * 0.012)), Vector3(x, y, 0)))

# ====================================================================== الصناديق
const CRATE_COL := {"weapon": Color("#c9a84c"), "ammo": Color("#5f6b3a"), "repair": Color("#2e7d32"), "parts": Color("#3b6fb5")}
const CRATE_TXT := {"weapon": "سلاح", "ammo": "ذخيرة", "repair": "تصليح", "parts": "قطع تطوير"}
func spawn_crate(x: float, kind: String) -> void:
	var node = Node3D.new(); add_child(node)
	var box = MeshInstance3D.new(); var bm = BoxMesh.new(); bm.size = Vector3(1.0, 0.75, 0.75)
	var mat = StandardMaterial3D.new(); mat.albedo_color = CRATE_COL[kind]; mat.roughness = 0.7; mat.emission_enabled = true; mat.emission = CRATE_COL[kind]; mat.emission_energy_multiplier = 0.25
	bm.material = mat; box.mesh = bm; node.add_child(box)
	var lab = Label3D.new(); lab.text = CRATE_TXT[kind]; lab.font = load("res://fonts/Cairo.ttf"); lab.font_size = 64; lab.pixel_size = 0.008
	lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED; lab.position.y = 0.75; lab.outline_size = 12; lab.outline_modulate = Color(0, 0, 0, 0.7)
	lab.modulate = CRATE_COL[kind].lightened(0.45); box.add_child(lab)
	var ring = MeshInstance3D.new(); var tm = TorusMesh.new(); tm.inner_radius = 0.9; tm.outer_radius = 1.05
	var rm = StandardMaterial3D.new(); rm.albedo_color = CRATE_COL[kind]; rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; rm.emission_enabled = true; rm.emission = CRATE_COL[kind]; rm.emission_energy_multiplier = 2.5
	tm.material = rm; ring.mesh = tm; ring.position.y = 0.05; node.add_child(ring)
	crates.append({"x": x, "kind": kind, "node": node, "box": box, "ring": ring, "t": randf() * 6, "vy": 0.0, "y": ground(x) + 3})

func collect_crate(c: Dictionary) -> void:
	Sfx.play("pickup")
	var st = stats()
	match c.kind:
		"weapon":
			var idx: int = Save.S.unlocked.find(false)
			if idx >= 0:
				Save.S.unlocked[idx] = true; Save.S.ammo[idx] = Data.WEAPONS[idx].maxAmmo; wi = idx
				say("سلاح جديد: %s — اضغط %d للتبديل" % [Data.WEAPONS[idx].name, idx + 1], "gold")
			else: add_xp(80); refill_ammo(1.0); say("معدات تطوير! +80 XP وذخيرة كاملة", "gold")
		"ammo": refill_ammo(0.5); say("ذخيرة إضافية", "ok")
		"repair": hp = minf(st.max_hp, hp + st.max_hp * 0.4); say("تصليح +40٪", "ok")
		"parts":
			var n = 50 + Save.S.level * 12; add_xp(n); say("قطع تطوير من الحطام +%d XP" % n, "blue")
	floater.emit(Vector3(c.x, ground(c.x) + 3, 0), CRATE_TXT[c.kind], Color("#9ff09a"))
	Save.save()

func refill_ammo(frac: float) -> void:
	for i in Data.WEAPONS.size():
		var w: Dictionary = Data.WEAPONS[i]
		if Save.S.unlocked[i] and w.has("maxAmmo"): Save.S.ammo[i] = mini(w.maxAmmo, int(Save.S.ammo[i]) + int(ceil(w.maxAmmo * frac)))

# ====================================================================== الجنود العراقيين (مرافقة)
func build_post(x: float) -> Dictionary:
	var cp = world.spawn_static("bld_checkpoint", Vector3(x - 1, ground(x), -2.6))
	if cp: extra.append(cp)
	var guards = []
	for gc in [[-3.2, "rifleman"], [3.6, "mg"]]:
		var m = SoldierModel.new(); add_child(m)
		m.setup(Data.IRAQI_MODELS[(guards.size() + int(x)) % Data.IRAQI_MODELS.size()], "mg" if gc[1] == "mg" else "rifle")
		m.position = Vector3(x + gc[0], ground(x + gc[0]), POST_Z + 0.4); extra.append(m)
		guards.append({"m": m, "x": x + gc[0], "cd": 1 + randf(), "type": gc[1], "burst": 0})
	var post = {"x": x, "guards": guards}; posts.append(post)
	return post

func update_posts(dt: float) -> void:
	for p in posts:
		for g in p.guards:
			var tgt: Unit = null; var best = 46.0
			for e in enemies:
				if e.dead or e.kind == "heli": continue
				var d = absf(e.x - g.x)
				if d < best: best = d; tgt = e
			var sm: SoldierModel = g.m
			sm.rotation.y = (0.0 if tgt.x > g.x else PI) if tgt else -PI / 2 + 0.4
			sm.tick(dt, 0)
			g.cd -= dt
			if not tgt or g.cd > 0: continue
			var from = sm.muzzle_pos()
			var ty = tgt.y + (1.2 if tgt.kind == "soldier" else 1.4); var ddx = tgt.x - from.x
			var a = atan2(ty - from.y, ddx) + (randf() - 0.5) * 0.06; var sp = 70.0
			fire_proj({"owner": "player", "kind": "bullet", "x": from.x, "y": from.y, "z": from.z, "vz": -from.z / (absf(ddx) / sp + 0.01), "vx": cos(a) * sp, "vy": sin(a) * sp, "g": 0.5, "dmg": 4.0 if g.type == "mg" else 7.0})
			fx.muzzle(from.x, from.y, signf(ddx), 0, 0.5); Sfx.at("mg", from.x, from.y, -8, 0.1)
			sm.act("shoot")
			g.burst += 1
			if g.type == "mg" and g.burst < 5: g.cd = 0.12
			else: g.burst = 0; g.cd = 0.8 + randf() * 0.9

func spawn_friend(x: float, with_post := true) -> Dictionary:
	var m = SoldierModel.new(); add_child(m)
	m.setup(Data.IRAQI_MODELS[friends.size() % Data.IRAQI_MODELS.size()], "rifle")
	var post = build_post(x) if with_post else {}
	var z = POST_Z if not post.is_empty() else 0.8
	m.position = Vector3(x, ground(x), z); m.rotation.y = PI * 0.75
	var marker = Label3D.new(); marker.text = "▼\nعراقي"; marker.font = load("res://fonts/Cairo.ttf"); marker.font_size = 72; marker.pixel_size = 0.009
	marker.modulate = Color("#5dff8a"); marker.outline_size = 14; marker.outline_modulate = Color(0, 0.2, 0.05, 0.8)
	marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED; marker.no_depth_test = true; marker.render_priority = 10
	add_child(marker)
	var f = {"x": x, "m": m, "marker": marker, "state": "wait", "t": randf() * 5, "seat": -1, "idx": friends.size(), "z": z, "home_z": z, "target": x}
	friends.append(f)
	return f

func board_friend(f: Dictionary) -> void:
	f.state = "ride"
	var used = {}
	for o in friends:
		if o.state == "ride" and o != f: used[o.seat] = true
	f.seat = 0
	for i in SEATS.size():
		if not used.has(i): f.seat = i; break
	var sm: SoldierModel = f.m
	sm.get_parent().remove_child(sm)
	tank.sprung.add_child(sm)
	sm.position = SEATS[f.seat]; sm.rotation = Vector3.ZERO
	sm.play("sit", 0.2)
	Sfx.play("pickup")
	say("صعد الجندي العراقي إلى الدبابة 🫡", "ok")

func drop_friend(f: Dictionary, x: float) -> void:
	f.state = "done"
	var sm: SoldierModel = f.m
	sm.get_parent().remove_child(sm); add_child(sm)
	sm.position = Vector3(px - facing * 2, ground(px), 2.2)
	sm.busy = 0; sm.cur = ""
	f.target = x + 1.5
	f.marker.visible = false

func update_friends(dt: float) -> void:
	for f in friends:
		f.t += dt
		var sm: SoldierModel = f.m
		if f.state == "wait":
			var y = ground(f.x)
			sm.position.y = y
			f.marker.position = Vector3(f.x, y + 3.6 + sin(f.t * 4) * 0.2, f.z)
			var near = absf(px - f.x) < 18
			var zt: float = 0.8 if absf(px - f.x) < 12 else f.home_z
			var walking = absf(zt - f.z) > 0.05
			f.z += signf(zt - f.z) * minf(absf(zt - f.z), dt * 2.6)
			sm.position.z = f.z
			if walking: sm.rotation.y = -PI / 2 if zt > f.z else PI / 2
			elif near: sm.rotation.y = 0.0 if px > f.x else PI
			sm.tick(dt, 2.0 if walking else 0.0)
			if mission and mission.can_board(f) and absf(px - f.x) < 6 and disabled <= 0: board_friend(f)
		elif f.state == "ride":
			f.marker.visible = false
			sm.tick(dt, 0)
		elif f.state == "done":
			var x = sm.position.x; var dx: float = f.target - x
			if absf(dx) > 0.2:
				var nx = x + signf(dx) * 2.4 * dt
				sm.position = Vector3(nx, ground(nx), sm.position.z)
				sm.rotation.y = 0.0 if dx > 0 else PI
				sm.tick(dt, 2.4)
			else:
				sm.rotation.y = -PI / 2 + 0.6
				if sm.cur != "salute": sm.play("salute")

# علم مهمة (تسليم أخضر، أو علم عراقي للدفاع ونهاية المنطقة)
func make_flag(x: float, iraqi: bool, h := 6.0) -> Node3D:
	var root = Node3D.new(); add_child(root); root.position = Vector3(x, ground(x), -1.5)
	var pole = MeshInstance3D.new(); var cm = CylinderMesh.new(); cm.top_radius = 0.05; cm.bottom_radius = 0.07; cm.height = h
	var pm = StandardMaterial3D.new(); pm.albedo_color = Color(0.85, 0.85, 0.82); pm.metallic = 0.8; pm.roughness = 0.35; cm.material = pm
	pole.mesh = cm; pole.position.y = h * 0.5; root.add_child(pole)
	var cloth = MeshInstance3D.new(); var q = PlaneMesh.new(); q.size = Vector2(2.4, 1.6); q.orientation = PlaneMesh.FACE_Z
	q.subdivide_width = 16; q.subdivide_depth = 4; q.center_offset = Vector3(1.2, 0, 0)
	var fm = ShaderMaterial.new(); fm.shader = load("res://shaders/flag.gdshader")
	if iraqi: fm.set_shader_parameter("flag_tex", Art.iraq_flag())
	else: fm.set_shader_parameter("flag_tex", _green_flag())
	cloth.mesh = q; cloth.material_override = fm; cloth.position.y = h - 0.85; root.add_child(cloth)
	var beam = MeshInstance3D.new(); var bc = CylinderMesh.new(); bc.top_radius = 1.4; bc.bottom_radius = 1.4; bc.height = 40
	var bmat = StandardMaterial3D.new(); bmat.albedo_color = Color(0.4, 1.0, 0.5, 0.06) if not iraqi else Color(1, 0.85, 0.4, 0.05)
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	bc.material = bmat; beam.mesh = bc; beam.position.y = 20; beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; root.add_child(beam)
	flags.append(root)
	return root

var _gflag: Texture2D
func _green_flag() -> Texture2D:
	if _gflag: return _gflag
	var img = Image.create(96, 64, false, Image.FORMAT_RGBA8); img.fill(Color("#2e7d32"))
	for y in range(26, 38):
		for x in range(30, 66): img.set_pixel(x, y, Color.WHITE)
	for y in range(14, 50):
		for x in range(42, 54): img.set_pixel(x, y, Color.WHITE)
	_gflag = ImageTexture.create_from_image(img)
	return _gflag

# ====================================================================== الكاميرا والحلقة
func update_camera(dt: float) -> void:
	if state == "menu":
		var cx = px + 2 + sin(t * 0.15) * 5
		cam.position = Vector3(cx + sin(t * 0.1) * 6, ground(px) + 4.5, 20 + cos(t * 0.12) * 3)
		cam.look_at(Vector3(px, ground(px) + 1.8, 0))
		world.follow(px, ground(px))
		return
	var vp = get_viewport().get_visible_rect().size
	cam.fov = lerpf(cam.fov, 46.0 if vp.x / vp.y < 1.4 else 36.0, dt * 4)
	var look = facing * 9 + vx * 0.6
	cam_x = lerpf(cam_x, px + look, dt * 2.2)
	var aim_lift = maxf(0.0, aim - 0.4) * 6
	cam_y = lerpf(cam_y, py + 5.5 + aim_lift, dt * 2.5)
	shake = maxf(0.0, shake - dt * 2.2)
	var s = shake * shake
	cam.position = Vector3(cam_x + (randf() - 0.5) * s * 1.2, cam_y + 2.6 + (randf() - 0.5) * s * 1.2, 36)
	cam.look_at(Vector3(cam_x, cam_y - 0.6, 0))
	world.follow(cam_x, cam_y)

func _process(dt_raw: float) -> void:
	var dt = minf(0.05, dt_raw)
	t += dt
	if state == "play":
		level_time += dt
		update_player(dt)
		update_enemies(dt)
		update_projectiles(dt)
		update_friends(dt)
		if not posts.is_empty(): update_posts(dt)
		if mission and state == "play": mission.update(dt)
	elif state == "menu":
		tank.set_facing(1); tank.set_aim(0.12 + sin(t * 0.5) * 0.05); tank.wind(1.5)
		tank.position = Vector3(px, ground(px), 0)
		traj.visible = false
		Sfx.drive(0, false, dt)
	else:
		Sfx.drive(0, false, dt)
	var i = beams.size() - 1
	while i >= 0:
		var b: Dictionary = beams[i]; b.life -= dt
		b.mat.albedo_color.a = b.life / 0.35
		b.mesh.scale = Vector3(b.life / 0.35 + 0.2, 1, b.life / 0.35 + 0.2)
		if b.life <= 0: b.mesh.queue_free(); beams.remove_at(i)
		i -= 1
	update_camera(dt)

func _unhandled_input(ev: InputEvent) -> void:
	if state != "play": return
	if ev is InputEventMouseButton:
		var mb = ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT: firing = mb.pressed
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP: aim = clampf(aim + 0.04, -0.25, 1.25)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN: aim = clampf(aim - 0.04, -0.25, 1.25)
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		var k = (ev as InputEventKey).physical_keycode
		if k >= KEY_1 and k <= KEY_6: select_weapon(k - KEY_1)
		elif k >= KEY_KP_1 and k <= KEY_KP_6: select_weapon(k - KEY_KP_1)
		elif k == KEY_E: select_next(1)
		elif k == KEY_TAB: select_next(-1)
