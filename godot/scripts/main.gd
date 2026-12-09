# نقطة البداية: اللعبة + الواجهة + أوامر الفحص التلقائي
extends Node

var args = {}
var game: Game
var ui: UI

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv = a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if args.has("test-world"): _test_world.call_deferred(); return
	game = Game.new(); add_child(game)
	game.process_mode = Node.PROCESS_MODE_PAUSABLE
	ui = UI.new(game); ui.process_mode = Node.PROCESS_MODE_ALWAYS; add_child(ui)
	if not args.has("windowed") and not args.has("test-play"): ui.apply_window()
	game.build_level(Save.S.level)
	game.state = "menu"
	if args.has("test-play"): _test_play.call_deferred()
	if args.has("test-menu"): _shot_after(float(args.get("t", "6")))

func _shot_after(sec: float) -> void:
	await get_tree().create_timer(sec).timeout
	_shot()
	get_tree().quit()

func _shot(suffix := "") -> void:
	var out: String = args.get("out", "user://shot.png")
	if suffix != "": out = out.get_basename() + "_" + suffix + ".png"
	get_viewport().get_texture().get_image().save_png(out); print("SHOT ", out)

func _log(s: String) -> void: print("TEST ", s)

# لعب تلقائي: يبدأ مرحلة، يمشي ويرمي، ويصور بلحظات محددة
func _test_play() -> void:
	var L = int(args.get("test-play", "1"))
	Save.S.level = L
	if args.has("plv"): Save.S.plv = int(args.plv)
	if args.has("unlock"): Save.S.unlocked = [true, true, true, true, true, true]; Save.S.ammo = [-1, -1, 12, 10, 8, 6]
	game.start(); ui.show_screen("")
	var times: Array = str(args.get("shots", "4,8")).split(",")
	var fps = float(Engine.physics_ticks_per_second) if Engine.max_fps == 0 else 20.0
	var frame0 = Engine.get_process_frames()
	var drive = float(args.get("drive", "1"))
	var fire_from = float(args.get("fire", "2"))
	var wpn = int(args.get("weapon", "0"))
	game.wi = wpn
	var shot_i = 0
	var fake_fps_dt = float(args.get("dt", "0"))
	if args.has("spawn"):
		for k in str(args.spawn).split(","):
			var sp = k.split(":")
			var x = game.px + float(sp[1])
			if sp[0] in ["jeep", "truck", "apc", "tank", "heli"]: game.spawn_vehicle(sp[0], x)
			else: game.spawn_soldier(x, sp[0])
	if args.has("aim"): game.aim = float(args.aim)
	while shot_i < times.size():
		await get_tree().process_frame
		var el = (Engine.get_process_frames() - frame0) / float(args.get("tfps", "20"))
		# قيادة: نضغط سهم يمين بالكود
		if drive > 0 and el > 0.5 and not Input.is_physical_key_pressed(KEY_D):
			var ev = InputEventKey.new(); ev.physical_keycode = KEY_D; ev.keycode = KEY_D; ev.pressed = true; Input.parse_input_event(ev)
		game.firing = el > fire_from
		if el >= float(times[shot_i]):
			_shot(str(shot_i)); shot_i += 1
			var alive = 0; var dead = 0
			for e in game.enemies:
				if e.dead: dead += 1
				else: alive += 1
			_log("t=%.1f px=%.1f hp=%d enemies=%d dead=%d kills=%d projs=%d debris=%d fps=%d obj=%s" % [el, game.px, game.hp, alive, dead, game.level_kills, game.projs.size(), game.fx.debris.size(), Engine.get_frames_per_second(), game.mission.cur().get("type", "-")])
	get_tree().quit()

func _test_world() -> void:
	var L = int(args.get("test-world", "1")); var cx = float(args.get("x", "40"))
	var w = World.new(); add_child(w); w.apply_quality(args.get("q", "high"))
	var t0 = Time.get_ticks_msec()
	w.build(L, minf(320 + L * 45, 1050), L * 131 + 7)
	print("BUILD ms=", Time.get_ticks_msec() - t0, " region=", w.region.name, " biome=", w.biome_id, " time=", w.time.name)
	var cam = Camera3D.new(); add_child(cam); cam.fov = 36
	var gy = w.height_at(cx)
	cam.transform = Transform3D(Basis(), Vector3(cx + 8, gy + 7.5, 25)).looking_at(Vector3(cx + 8, gy + 3, 0))
	var t: Node3D = load("res://gen/tank2.scn").instantiate(); add_child(t); t.position = Vector3(cx, gy, 0)
	t.rotation.z = w.slope_at(cx)
	w.follow(cx, gy)
	for i in 40: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(args.get("out", "user://w.png")); print("SHOT")
	get_tree().quit()
