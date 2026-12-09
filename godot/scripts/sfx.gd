# الأصوات: أصوات بمكانها بالعالم (تتوزع يمين/يسار ويخفت البعيد) + أصوات الواجهة + حلقات المحرك والرياح
extends Node

const LOOPS := ["engine_loop", "tracks_loop", "wind_loop", "heli_loop", "fire_loop"]
var streams := {}
var pool3d: Array[AudioStreamPlayer3D] = []
var pool2d: Array[AudioStreamPlayer] = []
var engine: AudioStreamPlayer
var tracks: AudioStreamPlayer
var wind: AudioStreamPlayer
var world_root: Node3D
var _i3 := 0
var _i2 := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var d := DirAccess.open("res://audio")
	for f in d.get_files():
		var n := f.get_basename().trim_suffix(".wav")
		if f.ends_with(".wav") or f.ends_with(".wav.import"):
			if streams.has(n): continue
			var s: AudioStreamWAV = load("res://audio/%s.wav" % n)
			if s == null: continue
			if n in LOOPS:
				s = s.duplicate()
				s.loop_mode = AudioStreamWAV.LOOP_FORWARD
				s.loop_begin = 0
				s.loop_end = s.data.size() / 2
			streams[n] = s
	for i in 10:
		var p := AudioStreamPlayer.new(); p.bus = "Master"; add_child(p); pool2d.append(p)
	engine = _loop("engine_loop"); tracks = _loop("tracks_loop"); wind = _loop("wind_loop")
	set_volume(Save.S.get("volume", 0.8))

func _loop(n: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new(); p.stream = streams.get(n); p.volume_db = -80; add_child(p)
	return p

func set_volume(v: float) -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(v, 0.0001)))
	AudioServer.set_bus_mute(0, v <= 0.001)

func attach_world(root: Node3D) -> void:
	world_root = root
	pool3d.clear()
	for i in 28:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 22.0; p.max_distance = 220.0; p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
		root.add_child(p); pool3d.append(p)
	for p in [engine, tracks, wind]:
		if not p.playing: p.play()

# صوت بمكان (x, y) بالعالم
func at(n: String, x: float, y: float, vol := 0.0, pitch_var := 0.08) -> void:
	if not streams.has(n) or pool3d.is_empty(): return play(n, vol, pitch_var)
	var p := pool3d[_i3]; _i3 = (_i3 + 1) % pool3d.size()
	p.stream = streams[n]; p.position = Vector3(x, y, 0); p.volume_db = vol
	p.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var)
	p.play()

func play(n: String, vol := 0.0, pitch_var := 0.0) -> void:
	if not streams.has(n): return
	var p := pool2d[_i2]; _i2 = (_i2 + 1) % pool2d.size()
	p.stream = streams[n]; p.volume_db = vol; p.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var)
	p.play()

func explosion(size: float, x: float, y: float) -> void:
	at("explosion_l" if size > 1.8 else ("explosion_m" if size > 0.9 else "explosion_s"), x, y, lerpf(-4.0, 3.0, clampf(size / 3.0, 0, 1)), 0.12)

# المحرك والجنزير يتبعون سرعة الدبابة
func drive(speed: float, on: bool, dt: float) -> void:
	var s := clampf(absf(speed) / 9.0, 0.0, 1.0)
	var tgt_e := (-14.0 + s * 8.0) if on else -80.0
	var tgt_t := (-30.0 + s * 22.0) if on and s > 0.05 else -80.0
	engine.volume_db = lerpf(engine.volume_db, tgt_e, minf(1.0, dt * 4.0))
	engine.pitch_scale = lerpf(engine.pitch_scale, 0.8 + s * 0.65, minf(1.0, dt * 3.0))
	tracks.volume_db = lerpf(tracks.volume_db, tgt_t, minf(1.0, dt * 5.0))
	tracks.pitch_scale = 0.7 + s * 0.7

func ambience(windy: bool, on: bool) -> void:
	wind.volume_db = (-16.0 if windy else -26.0) if on else -80.0

func stop_world() -> void:
	for p in [engine, tracks, wind]: p.volume_db = -80
