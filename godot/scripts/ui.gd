# الواجهة العربية: القائمة، الشريط العلوي، الأسلحة، المهمة، الرسائل، الإيقاف، نهاية المرحلة، الإعدادات، حول، التحديث
class_name UI
extends CanvasLayer

var game: Game
var font: Font
var bold: FontVariation
var root: Control
var screens = {}
var hud: Control
var toasts: VBoxContainer
var floaters: Control
var hit_rect: ColorRect
var banner: PanelContainer
var lbl = {}
var bars = {}
var slots: Array = []
var track_tank: Control
var track_target: Control
var track_bar: Control
var _hud_t = 0.0
var _hit = 0.0
var update_info = {}

const GOLD := Color("#c9a84c")
const BG := Color(0.05, 0.06, 0.05, 0.78)
const SITE := "https://ibraprogram.netlify.app/"
const TELEGRAM := "https://t.me/ibraprogram"
const TIKTOK := "https://www.tiktok.com/@ibraprogram"

func _init(g: Game) -> void:
	game = g

func _ready() -> void:
	layer = 10
	font = load("res://fonts/Cairo.ttf")
	bold = FontVariation.new(); bold.base_font = font; bold.variation_opentype = {"wght": 800}
	root = Control.new(); root.set_anchors_preset(Control.PRESET_FULL_RECT); root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = _theme(); root.layout_direction = Control.LAYOUT_DIRECTION_LTR
	add_child(root)
	_build_hud()
	_build_menu(); _build_pause(); _build_complete(); _build_settings(); _build_help(); _build_about()
	game.toast.connect(toast); game.floater.connect(_floater); game.completed.connect(_on_complete)
	game.level_started.connect(_on_level); game.hit_flash.connect(func(): _hit = 0.25)
	show_screen("menu")
	_check_update()

# ------------------------------------------------------------------ ثيم
func _theme() -> Theme:
	var th = Theme.new()
	th.default_font = font; th.default_font_size = 22
	var sb = StyleBoxFlat.new(); sb.bg_color = Color(0.12, 0.13, 0.1, 0.92); sb.border_color = GOLD.darkened(0.3); sb.set_border_width_all(2)
	sb.set_corner_radius_all(12); sb.content_margin_left = 22; sb.content_margin_right = 22; sb.content_margin_top = 10; sb.content_margin_bottom = 12
	var hv = sb.duplicate(); hv.bg_color = Color(0.2, 0.19, 0.12, 0.96); hv.border_color = GOLD
	var pr = sb.duplicate(); pr.bg_color = GOLD.darkened(0.45)
	var fo = hv.duplicate(); fo.border_color = Color.WHITE
	th.set_stylebox("normal", "Button", sb); th.set_stylebox("hover", "Button", hv); th.set_stylebox("pressed", "Button", pr); th.set_stylebox("focus", "Button", fo)
	th.set_color("font_color", "Button", Color(0.95, 0.93, 0.85)); th.set_color("font_hover_color", "Button", Color.WHITE)
	th.set_font_size("font_size", "Button", 26)
	var pn = StyleBoxFlat.new(); pn.bg_color = BG; pn.set_corner_radius_all(16); pn.border_color = Color(1, 1, 1, 0.08); pn.set_border_width_all(1)
	pn.content_margin_left = 28; pn.content_margin_right = 28; pn.content_margin_top = 22; pn.content_margin_bottom = 22
	pn.shadow_color = Color(0, 0, 0, 0.45); pn.shadow_size = 18
	th.set_stylebox("panel", "PanelContainer", pn)
	th.set_color("font_color", "Label", Color(0.95, 0.94, 0.9))
	th.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.6)); th.set_constant("shadow_offset_y", "Label", 2)
	return th

func _label(text: String, size := 22, col := Color(0.95, 0.94, 0.9), b := false) -> Label:
	var l = Label.new(); l.text = text; l.add_theme_font_size_override("font_size", size); l.add_theme_color_override("font_color", col)
	if b: l.add_theme_font_override("font", bold)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

func _button(text: String, cb: Callable, w := 380) -> Button:
	var b = Button.new(); b.text = text; b.custom_minimum_size = Vector2(w, 54); b.pressed.connect(func(): Sfx.play("click"); cb.call())
	b.focus_mode = Control.FOCUS_ALL
	return b

func _screen(name: String, center := true) -> VBoxContainer:
	var holder = Control.new(); holder.set_anchors_preset(Control.PRESET_FULL_RECT); root.add_child(holder)
	var dim = ColorRect.new(); dim.color = Color(0, 0, 0, 0.35); dim.set_anchors_preset(Control.PRESET_FULL_RECT); holder.add_child(dim)
	var cc = CenterContainer.new(); cc.set_anchors_preset(Control.PRESET_FULL_RECT); holder.add_child(cc)
	var pc = PanelContainer.new(); cc.add_child(pc)
	var v = VBoxContainer.new(); v.add_theme_constant_override("separation", 14); v.alignment = BoxContainer.ALIGNMENT_CENTER; pc.add_child(v)
	screens[name] = holder
	return v

func show_screen(name: String) -> void:
	for k in screens: screens[k].visible = k == name
	hud.visible = name in ["", "pause", "complete"]
	var first = screens[name].find_children("*", "Button", true, false) if screens.has(name) else []
	if not first.is_empty(): (first[0] as Button).grab_focus.call_deferred()

# ------------------------------------------------------------------ القائمة الرئيسية
var btn_play: Button
var menu_info: Label
var update_btn: Button
func _build_menu() -> void:
	var holder = Control.new(); holder.set_anchors_preset(Control.PRESET_FULL_RECT); root.add_child(holder); screens["menu"] = holder
	var grad = TextureRect.new(); grad.set_anchors_preset(Control.PRESET_FULL_RECT)
	var gt = GradientTexture2D.new(); var gr = Gradient.new(); gr.colors = PackedColorArray([Color(0, 0, 0, 0.82), Color(0, 0, 0, 0.0)]); gt.gradient = gr
	gt.fill_from = Vector2(1, 0.5); gt.fill_to = Vector2(0.35, 0.5); grad.texture = gt; grad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(grad)
	var v = VBoxContainer.new(); v.add_theme_constant_override("separation", 9); v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.anchor_left = 1; v.anchor_right = 1; v.anchor_top = 0; v.anchor_bottom = 1; v.offset_left = -560; v.offset_right = -90; v.offset_top = 30; v.offset_bottom = -30
	holder.add_child(v)
	var title = _label("IBRA TANK", 84, GOLD, true); v.add_child(title)
	title.add_theme_constant_override("outline_size", 8); title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	v.add_child(_label("دبابة الجيش العراقي — حرّر محافظات العراق", 24, Color(0.9, 0.9, 0.85)))
	var flag = TextureRect.new(); flag.texture = Art.iraq_flag(); flag.custom_minimum_size = Vector2(120, 80); flag.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	flag.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; v.add_child(flag)
	btn_play = _button("ابدأ اللعب", func(): _start(false), 470); v.add_child(btn_play)
	v.add_child(_button("لعبة جديدة", func(): _start(true), 470))
	v.add_child(_button("طريقة اللعب", func(): show_screen("help"), 470))
	v.add_child(_button("الإعدادات", func(): show_screen("settings"), 470))
	v.add_child(_button("حول", func(): show_screen("about"), 470))
	v.add_child(_button("خروج", func(): get_tree().quit(), 470))
	menu_info = _label("", 18, Color(0.85, 0.85, 0.8)); v.add_child(menu_info)
	update_btn = _button("", func(): OS.shell_open(update_info.get("url", "https://github.com/" + Data.REPO + "/releases")), 470)
	update_btn.visible = false; update_btn.add_theme_color_override("font_color", Color("#9ff09a")); v.add_child(update_btn)
	var ver = _label("الإصدار " + Data.VERSION + " · Godot", 16, Color(1, 1, 1, 0.55)); v.add_child(ver)
	refresh_menu()

func refresh_menu() -> void:
	var S = Save.S
	btn_play.text = ("متابعة — المرحلة %d" % S.level) if S.level > 1 else "ابدأ اللعب"
	var un = 0
	for u in S.unlocked: un += 1 if u else 0
	menu_info.text = ("مستوى الدبابة %d · الأسلحة المفتوحة %d/6 · مجموع القتلى %d" % [S.plv, un, S.kills]) if S.level > 1 else ""

func _start(fresh: bool) -> void:
	if fresh:
		Save.reset_progress()
		game.tank.set_tier(0)
	game.start()
	show_screen("")

# ------------------------------------------------------------------ الشريط العلوي (HUD)
func _build_hud() -> void:
	hud = Control.new(); hud.set_anchors_preset(Control.PRESET_FULL_RECT); hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hud)
	hit_rect = ColorRect.new(); hit_rect.set_anchors_preset(Control.PRESET_FULL_RECT); hit_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vm = ShaderMaterial.new(); var sh = Shader.new()
	sh.code = "shader_type canvas_item; uniform float k = 0.0; void fragment(){ vec2 d = UV - 0.5; float v = smoothstep(0.25, 0.75, length(d) * 1.3); COLOR = vec4(0.8, 0.05, 0.02, v * k); }"
	vm.shader = sh; hit_rect.material = vm; hud.add_child(hit_rect)
	# أعلى اليمين: المرحلة والمكان + الصحة والخبرة
	var top = PanelContainer.new(); top.position = Vector2(0, 0)
	top.anchor_left = 1; top.anchor_right = 1; top.offset_left = -560; top.offset_right = -18; top.offset_top = 16
	hud.add_child(top)
	var tv = VBoxContainer.new(); tv.add_theme_constant_override("separation", 6); top.add_child(tv)
	var row = HBoxContainer.new(); tv.add_child(row)
	lbl.lvl = _label("المرحلة 1", 26, GOLD, true); lbl.lvl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; row.add_child(lbl.lvl)
	lbl.env = _label("", 19, Color(0.85, 0.85, 0.8)); lbl.env.size_flags_horizontal = Control.SIZE_EXPAND_FILL; lbl.env.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT; row.add_child(lbl.env)
	bars.hp = _bar(tv, Color("#d8473a"), Color("#7fdc6a")); lbl.hp = bars.hp.get_child(1)
	bars.xp = _bar(tv, GOLD.darkened(0.1), GOLD); lbl.xp = bars.xp.get_child(1); lbl.xp.text_direction = Control.TEXT_DIRECTION_RTL
	var row2 = HBoxContainer.new(); tv.add_child(row2)
	lbl.kills = _label("☠ 0", 20, Color(1, 0.8, 0.75)); row2.add_child(lbl.kills)
	lbl.spd = _label("0 كم/س", 18, Color(0.85, 0.85, 0.8)); lbl.spd.size_flags_horizontal = Control.SIZE_EXPAND_FILL; row2.add_child(lbl.spd)
	lbl.aim = _label("", 18, Color(0.85, 0.85, 0.8)); row2.add_child(lbl.aim)
	lbl.pass = _label("", 18, Color("#9ff09a")); row2.add_child(lbl.pass)
	# أعلى اليسار: المهمة + شريط التقدم
	var obj = PanelContainer.new(); obj.offset_left = 18; obj.offset_top = 16; obj.offset_right = 700
	hud.add_child(obj)
	var ov = VBoxContainer.new(); obj.add_child(ov)
	lbl.objc = _label("", 17, GOLD); lbl.objc.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; ov.add_child(lbl.objc)
	var rt = RichTextLabel.new(); rt.bbcode_enabled = true; rt.fit_content = true; rt.scroll_active = false; rt.custom_minimum_size = Vector2(640, 0)
	rt.add_theme_font_size_override("normal_font_size", 22); rt.add_theme_font_override("bold_font", bold); rt.add_theme_font_size_override("bold_font_size", 22)
	rt.add_theme_font_override("normal_font", font); rt.add_theme_font_override("italics_font", font); rt.add_theme_font_size_override("italics_font_size", 18)
	rt.text_direction = Control.TEXT_DIRECTION_RTL
	ov.add_child(rt); lbl.obj = rt
	track_bar = Control.new(); track_bar.custom_minimum_size = Vector2(640, 18); ov.add_child(track_bar)
	var tb = ColorRect.new(); tb.color = Color(1, 1, 1, 0.15); tb.set_anchors_preset(Control.PRESET_FULL_RECT); tb.offset_top = 7; tb.offset_bottom = -7; track_bar.add_child(tb)
	track_tank = _dot(Color("#7fdc6a")); track_bar.add_child(track_tank)
	track_target = _dot(GOLD); track_bar.add_child(track_target)
	# أسفل: الأسلحة
	var wb = HBoxContainer.new(); wb.add_theme_constant_override("separation", 8)
	wb.anchor_left = 0.5; wb.anchor_right = 0.5; wb.anchor_top = 1; wb.anchor_bottom = 1; wb.offset_top = -112; wb.offset_bottom = -18; wb.offset_left = -470; wb.offset_right = 470
	wb.alignment = BoxContainer.ALIGNMENT_CENTER; wb.layout_direction = Control.LAYOUT_DIRECTION_LTR
	hud.add_child(wb)
	for i in Data.WEAPONS.size():
		var w: Dictionary = Data.WEAPONS[i]
		var p = PanelContainer.new(); p.custom_minimum_size = Vector2(140, 90)
		var sb = StyleBoxFlat.new(); sb.bg_color = BG; sb.set_corner_radius_all(10); sb.border_color = Color(1, 1, 1, 0.12); sb.set_border_width_all(2)
		sb.content_margin_left = 8; sb.content_margin_right = 8; sb.content_margin_top = 4; sb.content_margin_bottom = 4
		p.add_theme_stylebox_override("panel", sb)
		var v = VBoxContainer.new(); v.add_theme_constant_override("separation", 0); p.add_child(v)
		var k = _label(str(i + 1), 15, Color(1, 1, 1, 0.55)); k.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT; v.add_child(k)
		v.add_child(_label(w.short, 19, Color.WHITE, true))
		var am = _label("", 17, GOLD); v.add_child(am)
		var cdr = ColorRect.new(); cdr.color = Color(0, 0, 0, 0.5); cdr.mouse_filter = Control.MOUSE_FILTER_IGNORE; p.add_child(cdr)
		var lock = _label("🔒 %s" % w.short, 17, Color(1, 1, 1, 0.55)); lock.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; p.add_child(lock)
		p.gui_input.connect(func(ev): if ev is InputEventMouseButton and ev.pressed: game.select_weapon(i))
		wb.add_child(p)
		slots.append({"p": p, "sb": sb, "am": am, "cd": cdr, "lock": lock, "v": v})
	lbl.disabled = _label("", 30, Color("#ff9a7a"), true); lbl.disabled.set_anchors_preset(Control.PRESET_CENTER); lbl.disabled.offset_top = -160
	lbl.disabled.offset_left = -400; lbl.disabled.offset_right = 400; hud.add_child(lbl.disabled)
	toasts = VBoxContainer.new(); toasts.anchor_left = 0.5; toasts.anchor_right = 0.5; toasts.anchor_top = 1; toasts.anchor_bottom = 1
	toasts.offset_left = -420; toasts.offset_right = 420; toasts.offset_top = -330; toasts.offset_bottom = -130; toasts.alignment = BoxContainer.ALIGNMENT_END
	toasts.add_theme_constant_override("separation", 8); toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(toasts)
	floaters = Control.new(); floaters.set_anchors_preset(Control.PRESET_FULL_RECT); floaters.mouse_filter = Control.MOUSE_FILTER_IGNORE; hud.add_child(floaters)
	banner = PanelContainer.new(); banner.anchor_left = 0.5; banner.anchor_right = 0.5; banner.anchor_top = 0.3; banner.anchor_bottom = 0.3
	banner.offset_left = -360; banner.offset_right = 360; banner.modulate.a = 0; hud.add_child(banner)
	var bv = VBoxContainer.new(); banner.add_child(bv)
	lbl.b1 = _label("", 22, Color(0.85, 0.85, 0.8)); bv.add_child(lbl.b1)
	lbl.b2 = _label("", 50, GOLD, true); bv.add_child(lbl.b2)
	lbl.b3 = _label("", 24, Color.WHITE); bv.add_child(lbl.b3)

func _bar(parent: Control, bg: Color, fg: Color) -> Control:
	var c = Control.new(); c.custom_minimum_size = Vector2(0, 26); parent.add_child(c)
	var pb = ProgressBar.new(); pb.set_anchors_preset(Control.PRESET_FULL_RECT); pb.show_percentage = false; pb.max_value = 1.0; pb.step = 0.0001
	var b1 = StyleBoxFlat.new(); b1.bg_color = Color(0, 0, 0, 0.45); b1.set_corner_radius_all(7)
	var b2 = StyleBoxFlat.new(); b2.bg_color = fg; b2.set_corner_radius_all(7)
	pb.add_theme_stylebox_override("background", b1); pb.add_theme_stylebox_override("fill", b2)
	pb.fill_mode = ProgressBar.FILL_END_TO_BEGIN
	c.add_child(pb)
	var l = _label("", 16, Color.WHITE, true); l.set_anchors_preset(Control.PRESET_FULL_RECT); l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; c.add_child(l)
	l.text_direction = Control.TEXT_DIRECTION_LTR
	c.set_meta("pb", pb); c.set_meta("fg", fg); c.set_meta("bg", bg)
	return c

func _dot(c: Color) -> Control:
	var p = Panel.new(); p.size = Vector2(16, 16); var sb = StyleBoxFlat.new(); sb.bg_color = c; sb.set_corner_radius_all(8); sb.border_color = Color.BLACK; sb.set_border_width_all(2)
	p.add_theme_stylebox_override("panel", sb); p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p

func _process(dt: float) -> void:
	_hit = maxf(0.0, _hit - dt)
	(hit_rect.material as ShaderMaterial).set_shader_parameter("k", _hit * 3.0)
	if game.state == "play" and Input.is_action_just_pressed("ui_cancel"): pause(true)
	elif game.state == "paused" and Input.is_action_just_pressed("ui_cancel") and screens.pause.visible: pause(false)
	_update_floaters(dt)
	if not hud.visible: return
	_hud_t -= dt
	if _hud_t > 0: return
	_hud_t = 0.06
	var st = Save.stats(); var S = Save.S
	var hpk: float = game.hp / st.max_hp
	var pb: ProgressBar = bars.hp.get_meta("pb"); pb.value = hpk
	(pb.get_theme_stylebox("fill") as StyleBoxFlat).bg_color = Color("#d8473a").lerp(Color("#7fdc6a"), clampf(hpk * 1.4 - 0.2, 0, 1))
	lbl.hp.text = "إصلاح…" if game.disabled > 0 else "%d / %d" % [ceili(game.hp), st.max_hp]
	var xpb: ProgressBar = bars.xp.get_meta("pb"); xpb.value = float(S.xp) / Save.xp_need(S.plv)
	lbl.xp.text = "مستوى الدبابة %d  ·  الخبرة %d من %d" % [S.plv, int(S.xp), Save.xp_need(S.plv)]
	lbl.kills.text = "☠ %d" % game.level_kills
	lbl.spd.text = "%d كم/س" % roundi(absf(game.vx) * 3.6)
	lbl.aim.text = "زاوية المدفع %d°" % roundi(rad_to_deg(game.aim))
	var riders = 0
	for f in game.friends: riders += 1 if f.state == "ride" else 0
	lbl.pass.text = ("🪖 على الدبابة: %d" % riders) if riders > 0 else ""
	if game.mission:
		lbl.obj.text = game.mission.text()
		lbl.objc.text = "مهمة %d / %d" % [mini(game.mission.idx + 1, game.mission.objs.size()), game.mission.objs.size()]
		var w = track_bar.size.x
		track_tank.position = Vector2(w - clampf(game.px / game.length, 0, 1) * w - 8, 1)
		var tx = game.mission.target_x()
		track_target.visible = tx != null
		if tx != null: track_target.position = Vector2(w - clampf(tx / game.length, 0, 1) * w - 8, 1)
	for i in slots.size():
		var s: Dictionary = slots[i]; var w: Dictionary = Data.WEAPONS[i]
		var un: bool = S.unlocked[i]
		(s.sb as StyleBoxFlat).border_color = GOLD if i == game.wi else Color(1, 1, 1, 0.12)
		(s.sb as StyleBoxFlat).bg_color = Color(0.22, 0.19, 0.08, 0.85) if i == game.wi else BG
		s.am.text = "" if not un else ("∞" if w.ammo < 0 else str(int(S.ammo[i])))
		s.lock.visible = not un; s.v.visible = un
		s.p.modulate.a = 1.0 if un else 0.55
		var c: float = clampf(game.cd[i] / (w.reload * st.reload), 0, 1)
		s.cd.size = Vector2(s.p.size.x, s.p.size.y * c); s.cd.position = Vector2(0, s.p.size.y * (1 - c))
	lbl.disabled.text = ("الدبابة متضررة — إصلاح تلقائي %d" % ceili(game.disabled)) if game.disabled > 0 else ""

# ------------------------------------------------------------------ رسائل
func toast(msg: String, kind := "ok") -> void:
	var col = {"ok": Color("#9ff09a"), "warn": Color("#ffb08a"), "gold": GOLD, "blue": Color("#8ac8ff")}.get(kind, Color.WHITE)
	var p = PanelContainer.new()
	var sb = StyleBoxFlat.new(); sb.bg_color = Color(0.05, 0.06, 0.05, 0.82); sb.set_corner_radius_all(12); sb.border_color = col; sb.border_width_right = 5
	sb.content_margin_left = 18; sb.content_margin_right = 18; sb.content_margin_top = 6; sb.content_margin_bottom = 8
	p.add_theme_stylebox_override("panel", sb)
	var l = _label(msg, 22, col); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; p.add_child(l)
	toasts.add_child(p)
	while toasts.get_child_count() > 4: toasts.get_child(0).queue_free(); toasts.remove_child(toasts.get_child(0))
	p.modulate.a = 0
	var tw = create_tween(); tw.tween_property(p, "modulate:a", 1.0, 0.2); tw.tween_interval(2.6); tw.tween_property(p, "modulate:a", 0.0, 0.5); tw.tween_callback(p.queue_free)

var _fl: Array = []
func _floater(pos: Vector3, text: String, col: Color) -> void:
	var l = _label(text, 26, col, true); l.add_theme_constant_override("outline_size", 6); l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	floaters.add_child(l); _fl.append({"l": l, "p": pos, "life": 1.2})
func _update_floaters(dt: float) -> void:
	var i = _fl.size() - 1
	while i >= 0:
		var f: Dictionary = _fl[i]; f.life -= dt; f.p.y += dt * 1.5
		if f.life <= 0: f.l.queue_free(); _fl.remove_at(i); i -= 1; continue
		if game.cam.is_position_behind(f.p): f.l.visible = false
		else:
			var sp = game.cam.unproject_position(f.p)
			f.l.position = sp - f.l.size * 0.5; f.l.modulate.a = minf(1.0, f.life * 2)
		i -= 1

func _on_level(L: int, region: Dictionary, time: Dictionary) -> void:
	lbl.lvl.text = "المرحلة %d" % L
	lbl.env.text = "%s · %s" % [region.name, time.name]
	lbl.b1.text = "المرحلة %d · محافظة %s" % [L, region.gov]; lbl.b2.text = region.name; lbl.b3.text = time.name
	banner.modulate.a = 0
	var tw = create_tween(); tw.tween_property(banner, "modulate:a", 1.0, 0.5); tw.tween_interval(2.8); tw.tween_property(banner, "modulate:a", 0.0, 0.8)

# ------------------------------------------------------------------ الإيقاف ونهاية المرحلة
func _build_pause() -> void:
	var v = _screen("pause")
	v.add_child(_label("إيقاف مؤقت", 44, GOLD, true))
	v.add_child(_button("استمرار", func(): pause(false)))
	v.add_child(_button("طريقة اللعب", func(): show_screen("help")))
	v.add_child(_button("الإعدادات", func(): show_screen("settings")))
	v.add_child(_button("القائمة الرئيسية", func(): game.state = "menu"; game.clear_level(); game.build_level(Save.S.level); game.state = "menu"; Save.save(); refresh_menu(); show_screen("menu")))

func pause(p: bool) -> void:
	if p and game.state == "play":
		game.firing = false; game.state = "paused"; get_tree().paused = true; show_screen("pause")
	elif not p and game.state == "paused":
		game.state = "play"; get_tree().paused = false; show_screen("")

var cmp = {}
func _build_complete() -> void:
	var v = _screen("complete")
	cmp.title = _label("", 44, GOLD, true); v.add_child(cmp.title)
	cmp.sub = _label("", 22, Color(0.9, 0.9, 0.85)); v.add_child(cmp.sub)
	var grid = GridContainer.new(); grid.columns = 2; grid.add_theme_constant_override("h_separation", 60); grid.add_theme_constant_override("v_separation", 6); v.add_child(grid)
	for k in [["kills", "الأعداء المقضى عليهم"], ["vehicles", "الآليات المدمرة"], ["time", "الوقت"], ["xp", "الخبرة المكتسبة"], ["plv", "مستوى الدبابة"]]:
		var a = _label(k[1], 22); a.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; grid.add_child(a)
		var b = _label("", 24, Color.WHITE, true); b.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT; grid.add_child(b); cmp[k[0]] = b
	cmp.next = _label("", 20, Color("#9ff09a")); cmp.next.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; cmp.next.custom_minimum_size = Vector2(620, 0); v.add_child(cmp.next)
	v.add_child(_button("المرحلة التالية ⟵", _next))
	v.add_child(_button("القائمة الرئيسية", func(): game.build_level(Save.S.level); game.state = "menu"; refresh_menu(); show_screen("menu")))

func _on_complete(info: Dictionary) -> void:
	cmp.title.text = info.title; cmp.sub.text = info.sub
	cmp.kills.text = str(info.kills); cmp.vehicles.text = str(info.vehicles)
	cmp.time.text = "%d:%02d" % [int(info.time) / 60, int(info.time) % 60]
	cmp.xp.text = "+%d" % info.xp; cmp.plv.text = str(info.plv); cmp.next.text = info.next
	show_screen("complete")

func _next() -> void:
	game.build_level(Save.S.level); game.state = "play"; show_screen("")

# ------------------------------------------------------------------ الإعدادات / طريقة اللعب / حول
func _build_settings() -> void:
	var v = _screen("settings")
	v.add_child(_label("الإعدادات", 40, GOLD, true))
	var r1 = HBoxContainer.new(); v.add_child(r1)
	r1.add_child(_label("الصوت", 24)); var sl = HSlider.new(); sl.min_value = 0; sl.max_value = 1; sl.step = 0.05; sl.value = Save.S.volume; sl.custom_minimum_size = Vector2(360, 30)
	sl.value_changed.connect(func(x): Save.S.volume = x; Sfx.set_volume(x); Save.save()); r1.add_child(sl)
	var r2 = HBoxContainer.new(); v.add_child(r2)
	r2.add_child(_label("جودة الرسوم", 24))
	var ob = OptionButton.new(); ob.add_item("عالية"); ob.add_item("متوسطة"); ob.add_item("خفيفة"); ob.custom_minimum_size = Vector2(260, 50)
	ob.selected = ["high", "medium", "low"].find(Save.S.quality)
	ob.item_selected.connect(func(i): Save.S.quality = ["high", "medium", "low"][i]; game.world.apply_quality(Save.S.quality); Save.save()); r2.add_child(ob)
	var fs = CheckButton.new(); fs.text = "ملء الشاشة"; fs.button_pressed = Save.S.get("fullscreen", true)
	fs.toggled.connect(func(on): Save.S.fullscreen = on; Save.save(); apply_window()); v.add_child(fs)
	v.add_child(_button("رجوع", _back))

func apply_window() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if Save.S.get("fullscreen", true) else DisplayServer.WINDOW_MODE_MAXIMIZED)

func _back() -> void: show_screen("pause" if game.state == "paused" else "menu")

func _build_help() -> void:
	var v = _screen("help")
	v.add_child(_label("طريقة اللعب", 40, GOLD, true))
	var lines = [["→ ← أو D A", "تحريك الدبابة"], ["↑ ↓ أو W S أو عجلة الماوس", "رفع وتنزيل المدفع"], ["مسطرة المسافة أو كليك يسار", "إطلاق"],
		["1 - 6", "اختيار السلاح"], ["E / Tab", "السلاح التالي / السابق"], ["Esc", "إيقاف"],
		["", "مرّ على الصناديق حتى تاخذ صحة وذخيرة وأسلحة وقطع تطوير"], ["", "الدبابة تتطور كل ما تجمع خبرة، وكل 5 مستويات دبابة جديدة"]]
	var grid = GridContainer.new(); grid.columns = 2; grid.add_theme_constant_override("h_separation", 40); v.add_child(grid)
	for l in lines:
		var a = _label(l[0], 21, GOLD); a.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; grid.add_child(a)
		var b = _label(l[1], 21); b.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; grid.add_child(b)
	v.add_child(_button("رجوع", _back))

func _build_about() -> void:
	var v = _screen("about")
	v.add_child(_label("حول", 40, GOLD, true))
	v.add_child(_label("IBRA TANK", 34, Color.WHITE, true))
	v.add_child(_label("برمجة وتطوير ابراهيم الخزرجي", 28, GOLD, true))
	v.add_child(_button("🌐 موقع تطبيقاتي: ibraprogram.netlify.app", func(): OS.shell_open(SITE), 560))
	v.add_child(_button("✈ تيليكرام: t.me/ibraprogram", func(): OS.shell_open(TELEGRAM), 560))
	v.add_child(_button("♪ تيك توك: ibraprogram", func(): OS.shell_open(TIKTOK), 560))
	v.add_child(_label("الإصدار " + Data.VERSION, 18, Color(1, 1, 1, 0.6)))
	v.add_child(_label("فيزياء Jolt (MIT) · محرك Godot (MIT) · خط Cairo (OFL)", 16, Color(1, 1, 1, 0.45)))
	v.add_child(_button("رجوع", _back))

# ------------------------------------------------------------------ فحص التحديث
func _check_update() -> void:
	var http = HTTPRequest.new(); add_child(http); http.timeout = 12
	http.request_completed.connect(func(res, code, _h, body):
		if res != HTTPRequest.RESULT_SUCCESS or code != 200: return
		var list = JSON.parse_string(body.get_string_from_utf8())
		if not (list is Array): return
		for r in list:
			var tag: String = r.get("tag_name", "")
			if not tag.begins_with("godot-v"): continue
			var v = tag.trim_prefix("godot-v")
			if _newer(v, Data.VERSION):
				update_info = {"url": r.get("html_url", ""), "v": v}
				update_btn.text = "⬆ يتوفر إصدار جديد %s — اضغط للتحميل" % v; update_btn.visible = true
			break)
	http.request("https://api.github.com/repos/%s/releases?per_page=15" % Data.REPO, ["User-Agent: IBRA-TANK"])

static func _newer(a: String, b: String) -> bool:
	var pa = a.replace("-beta.", ".").split("."); var pb = b.replace("-beta.", ".").split(".")
	for i in maxi(pa.size(), pb.size()):
		var x = int(pa[i]) if i < pa.size() else 0; var y = int(pb[i]) if i < pb.size() else 0
		if x != y: return x > y
	return false
