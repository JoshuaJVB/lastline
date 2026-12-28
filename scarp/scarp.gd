class_name Scarp extends Node3D
## The cliff wall: the swarm finds its own way through, and the Guard holds the breach, the spur and the place where the canyon opens. Nobody commands it. Numbers are ours.

var land: ScarpLand
var horde: Horde
var cam: FlyCam
var ui: CanvasLayer
var info: Label
var clock := 0.0
var fixed := 0.0
var rise := 4.0                  # and so many more with every second. Ours: with 1100 all the time nothing falls but the spur, with 1900 the breach is gone in two and a half minutes; like this in three and a half
var inflow := 1300.0             # bugs a second. Ours: the front has 1880 on the same width and shoots most of them; there are places for 260000
var _mats: Array[ShaderMaterial] = []
var plan: Holdings
var men: Holders
var show_: ScarpShow
var news: Array[String] = []
var log_: Array[String] = []     # tests: all of it
var _said := {}                   # what -> when
var over := -1.0
var rng := RandomNumberGenerator.new()
var _shells: Array = []          # when, where, how wide
var _tubes: Array = []
var _bats: Array = []
var _cues: Array = []
var places: Array[Label] = []
var last: Label

func arg(n: String, def: String) -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--" + n + "="): return a.split("=", true, 1)[1]
	return def

func _ready() -> void:
	Main.sky(self, true); fixed = float(arg("fixed", "0")); inflow = float(arg("inflow", str(inflow))); rise = float(arg("rise", str(rise)))
	land = ScarpLand.new(); add_child(land); land.make(1); plan = Holdings.new(); plan.plan(land); land.settle(); land.show_ground(); land.show_things()
	cam = FlyCam.new(); cam.ground = land.ground; cam.trench_z = _none; add_child(cam); cam.make_current(); cam.far_out = 700.0; cam.rear = 700.0; cam.set_tactical(true); overview(); cam._place(1.0)
	horde = Horde.new(); horde.wide = -1.0; horde.gants = 0.22; horde.prefill = inflow * 34.0 / horde.n      # as many as come in while the first walk 250 m
	add_child(horde); horde.setup(land); for k in horde.cols.size(): horde.cols[k] = Vector4.ONE * 5000.0      # no trench anywhere
	_mats.append(horde.darts.material_override); (horde.darts.material_override as ShaderMaterial).set_shader_parameter("thin", 80.0);      # m: beyond it they shrink with distance, for this camera goes much further out than the front's
	horde.on_shots = _landed; horde.aims = 0.015; rng.seed = int(arg("seed", "7")); horde._frame = 0
	men = Holders.new(); men.setup(self, rng.seed); show_ = ScarpShow.new(); add_child(show_); show_.start(self)
	for m in plan.mortars: _tubes.append({"pos": m, "cool": rng.randf_range(2.0, 6.0), "cell": -1, "miss": 0.0})
	for b in plan.field.size() / 4: _bats.append({"cool": rng.randf_range(4.0, 11.0), "at": (plan.field[b * 4] + plan.field[b * 4 + 3]) * 0.5, "first": b * 4})
	var mats := []; var meshes := []
	for kind: String in ["gaunt_hive", "termagant_b"]:
		for s: String in Art.STEPS:
			var g := ShaderMaterial.new(); Art.dress("%s_%s" % [kind, s], g, true); g.set_shader_parameter("tint", 0.0); g.set_shader_parameter("gun", kind != "gaunt_hive")
			mats.append(g); meshes.append(Art.mesh("%s_%s" % [kind, s])); _mats.append(g)
	var c := Crowd.new(); add_child(c); c.setup(horde, meshes, mats); _screen()
	var t := arg("test", ""); if t != "" and ResourceLoader.exists("res://tests/%s.gd" % t): add_child((load("res://tests/%s.gd" % t) as GDScript).new())

func _none(_x: float) -> float: return 0.0
func overview() -> void: _look(Vector3(40, 10, -110), 420.0, PI)      # from the enemy's side the wall shows its face
func _look(at: Vector3, far: float, turn: float) -> void: cam.focus = at; cam.dist = far; cam.turn = turn

func say(what: String) -> void:      # the same thing again soon after is no news
	var s := "%d:%02d  %s" % [int(clock) / 60, int(clock) % 60, what]; log_.append(s); if clock - float(_said.get(what, -99.0)) < 40.0: return
	_said[what] = clock; news.append(s); if news.size() > 5: news.pop_front()

func _process(d: float) -> void:
	var dt := fixed if fixed > 0.0 else minf(d, 0.05); clock += dt
	men.step(dt); _mortars(dt); _batteries(dt)
	for k in range(_shells.size() - 1, -1, -1):
		if clock >= _shells[k][0]: var p: Vector3 = _shells[k][1]; p.y = land.ground(p.x, p.z); horde.blasts.append(Vector4(p.x, p.y, p.z, _shells[k][2])); show_.burst(p, _shells[k][2] * 2.1, rng.randf_range(2.5, 4.0), true); _shells.remove_at(k)
	horde.spawn_p = clampf((inflow + rise * clock) * dt / maxf(horde.ready_(), 1000.0), 0.0, 1.0) if clock > 0.2 else 0.0
	horde.step(dt); for m in _mats: m.set_shader_parameter("t", clock)
	show_.draw(); _words()

func fire(o: Vector3, d: Vector3, far: float, punch: float) -> void:
	horde.rays.append(Vector4(o.x, o.y, o.z, far)); horde.rays.append(Vector4(d.x, d.y, d.z, punch)); horde.shots.append([o, d, far, punch])
func _landed(sent: Array, dist: Array, _who: Array, _at: Array) -> void:
	for i in sent.size():
		var s: Array = sent[i]; var heavy: bool = s[3] > 0.0; var end: float = dist[i] if dist[i] >= 0.0 else s[2]; if heavy: end = minf(end + 3.0, s[2])
		show_.shot(s[0], s[1] * end, heavy)

# --- mortars and field guns, by the front's rules (Battle): only on what somebody sees, and never near our own

func _seen(p: Vector2) -> bool:      # a few men look; nobody left on the spur means nobody sees the low ground
	var t := Vector3(p.x, land.ground(p.x, p.y) + 1.2, p.y)
	for n in 14:
		var m: Holders.Man = men.men[rng.randi() % men.men.size()]; if m.hp <= 0.0 or m.state != Holders.POST or Vector2(m.pos.x, m.pos.z).distance_to(p) > EYES: continue
		if land.sees(m.pos + Vector3(0, 1.5, 0), t): return true
	return false
const EYES := 330.0              # m a man makes out a crowd
func _safe(p: Vector2, r: float) -> bool: return not men.men.any(func(m: Holders.Man) -> bool: return m.hp > 0.0 and absf(m.pos.x - p.x) < r and absf(m.pos.z - p.y) < r)
func _crowd(c: int) -> int: return horde.coarse[Horde.CW * Horde.CH + c] if c >= 0 and c < Horde.CW * Horde.CH else 0
func _cell(p: Vector2) -> int: return clampi(int((p.y + 500.0) / 8.0), 0, Horde.CH - 1) * Horde.CW + clampi(int((p.x + 450.0) / 8.0), 0, Horde.CW - 1)
func _spot(c: int) -> Vector2: return Vector2(c % Horde.CW * 8.0 - 446.0, c / Horde.CW * 8.0 - 496.0)

func _mortars(dt: float) -> void:
	for q in _tubes.size():
		var t: Dictionary = _tubes[q]; t.cool -= dt; if t.cool > 0.0: continue
		var hands := men.serving(q); if hands == 0 or horde.coarse.is_empty(): t.cool = 1.0; t.cell = -1; continue
		t.cool = 2.0 / hands * Battle.TUBE_EVERY * rng.randf_range(0.8, 1.2); var best := 7.0; var cell := -1; var from := Vector2(t.pos.x, t.pos.z)
		for n in 40:
			var a := rng.randf() * TAU; var c := _cell(from + Vector2(cos(a), sin(a)) * rng.randf_range(45.0, 230.0)); var v := _crowd(c) * (1.6 if c == t.cell else 1.0)
			if v > best and _safe(_spot(c), 19.0) and _seen(_spot(c)): best = v; cell = c
		if cell < 0: t.cell = -1; t.cool = 0.7; continue
		t.miss = maxf(t.miss * 0.45, 1.5) if cell == t.cell else 9.0; t.cell = cell; var a := rng.randf() * TAU; var p: Vector2 = _spot(cell) + Vector2(cos(a), sin(a)) * t.miss
		show_.burst(t.pos + Vector3(0, 1.8, 0), 2.2, 1.2, false); _shells.append([clock + 1.6, Vector3(p.x, 0, p.y), Battle.SHELL_R])

func _batteries(dt: float) -> void:
	for k in range(_cues.size() - 1, -1, -1):
		if clock < _cues[k][0]: continue
		var t := show_.tubes[_cues[k][1]]; _cues.remove_at(k); t.position.z = 0.9; show_.burst(t.global_transform * Vector3(0, 0, -5.0), 5.0, 1.2, false)
	for b in _bats:
		b.cool -= dt; if b.cool > 0.0: continue
		var ready := []; for g in 4: if rng.randf() * 3.0 < men.serving(plan.mortars.size() + b.first + g): ready.append(g)
		if ready.is_empty() or horde.coarse.is_empty(): b.cool = 2.0; continue
		b.cool = Battle.SALVO_EVERY * rng.randf_range(0.85, 1.15); var best := 40.0; var at := Vector2.INF
		for n in 50:
			var p: Vector2 = Vector2(b.at.x + rng.randf_range(-260, 260), b.at.z - rng.randf_range(90, 470)); var c: int = _cell(p); var v := 0.0; for j in range(-1, 2): for i in range(-1, 2): v += _crowd(c + j * Horde.CW + i)
			if v > best and _safe(p, 34.0) and _seen(p): best = v; at = p + Vector2(0, 8.0)
		if at == Vector2.INF: b.cool = 1.5; continue
		for g: int in ready:
			var p: Vector2 = at + Vector2((g - 1.5) * 13.0 + rng.randf_range(-6, 6), rng.randf_range(-9, 9)); var wait := g * 0.25 + rng.randf() * 0.15; _cues.append([clock + wait, b.first + g])
			if _safe(p, 15.0): _shells.append([clock + Battle.FLIGHT + wait, Vector3(p.x, 0, p.y), Battle.FIELD_R])

## Bugs on the field in a square of the map, from the counts per 8 m. A few frames late.
func count(from: Vector2, to: Vector2) -> int:
	var s := 0; if horde.coarse.is_empty(): return 0
	for j in range(int((from.y + 500.0) / 8.0), int((to.y + 500.0) / 8.0)): for i in range(int((from.x + 450.0) / 8.0), int((to.x + 450.0) / 8.0)): s += horde.coarse[Horde.CW * Horde.CH + j * Horde.CW + i]
	return s

func _screen() -> void:
	ui = CanvasLayer.new(); add_child(ui); var box := VBoxContainer.new(); box.position = Vector2(16, 14); box.add_theme_constant_override("separation", 8); ui.add_child(box)
	info = _label(box)
	for k in 3: places.append(_label(box))
	last = _label(box); last.modulate = Color(1.0, 0.86, 0.62)
	var row := HBoxContainer.new(); box.add_child(row); box.move_child(row, 1); _button(row, "The whole wall", overview)
	_button(row, "The breach", _look.bind(Vector3(25, 12, -120), 190.0, PI + 0.25)); _button(row, "The spur", _look.bind(Vector3(-150, 15, -300), 170.0, PI - 0.5)); _button(row, "The canyon", _look.bind(Vector3(318, 5, -140), 150.0, PI - 0.15)); _button(row, "Where the canyon ends", _look.bind(Vector3(250, 30, 215), 170.0, 0.2))
	_button(row, "Back to the front", _back)
func _back() -> void: get_tree().change_scene_to_file("res://scenes/front.tscn")
func _button(to: Control, what: String, does: Callable) -> void:
	var b := Button.new(); b.text = what; b.focus_mode = Control.FOCUS_NONE; b.add_theme_font_size_override("font_size", 15); b.pressed.connect(does); to.add_child(b)
func _label(to: Control) -> Label:
	var l := Label.new(); l.add_theme_font_size_override("font_size", 17); l.add_theme_color_override("font_outline_color", Color.BLACK); l.add_theme_constant_override("outline_size", 5); to.add_child(l); return l

func _words() -> void:
	info.text = "%d:%02d   Bugs on the field %d   killed %d   got past the wall %d" % [int(clock) / 60, int(clock) % 60, horde.alive(), horde.killed(), horde.leaked()]
	for k in 3:
		var held := []; for t in plan.trenches: if t.place == k: var up: int = t.secs.filter(func(s: Holdings.Section) -> bool: return not s.lost).size(); held.append("%s %s" % [t.name, "held" if up == t.secs.size() else "lost" if up == 0 else "partly lost"])
		places[k].text = "%s: %d men (%d at the start)   %s" % [Holdings.NAMES[k], men.living[k], men.born[k], ", ".join(held)]; places[k].modulate = Color(0.75, 0.95, 0.7) if held.all(func(h: String) -> bool: return h.ends_with("held")) else Color(1, 0.55, 0.4) if held.all(func(h: String) -> bool: return h.ends_with(" lost") and not h.contains("partly")) else Color(1, 0.85, 0.5)
	last.text = "\n".join(news); if over < 0.0 and men.living.max() == 0: over = clock; say("The wall is lost")
