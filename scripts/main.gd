extends Node3D
## Last Line: the war runs by itself; the hive is led by synapse creatures you can kill with test shells.
## The four marines are parked: run with --squad to get the old mode back (leaderless tide, ammunition timer).

var field: Field
var tide: Tide
var war: War
var squad: Squad                 # null unless --squad
var hive: Hive                   # null with --squad
var marks: HiveMarks
var _shells: Array = []          # test shells on their way: when, where
var ui: CanvasLayer
var lost: Label
var cam: FlyCam
var hud: Label
var news: Label
var help: Label
var paused := false
var rate := 1.0
var sun: DirectionalLight3D

func arg(name: String, def: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + name + "="): return a.split("=", true, 1)[1]
	return def

func _ready() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = int(arg("seed", "40000"))
	_sky()
	field = Field.new(); add_child(field); field.build(rng)
	tide = Tide.new(); add_child(tide); tide.hurt = float(arg("hurt", str(tide.hurt))); tide.prefill = float(arg("prefill", "0.6" if _parked() else "0.35")); tide.setup(field, int(arg("n", "200000")))
	war = War.new(); add_child(war); war.ammo_time = float(arg("ammo", "400" if _parked() else "0"))
	if not _parked(): hive = Hive.new(); add_child(hive); hive.setup(field, tide, war, int(arg("synapse", "8")))
	war.setup(field, tide, rng)
	cam = FlyCam.new(); cam.ground = field.ground; cam.trench_z = func(x: float) -> float: return field.line_z(0, x)
	add_child(cam); cam.make_current()
	_hud()
	if hive:
		marks = HiveMarks.new(); marks.hive = hive; marks.cam = cam; ui.add_child(marks); ui.move_child(marks, 0)
		cam.dist = 190.0; cam.far_out = 330.0
	else:
		squad = Squad.new(); add_child(squad); squad.setup(field, tide, war, ui)
		squad.fell.connect(func(i: int) -> void:
			war.log_lines.append("%d:%02d  Brother %d has fallen" % [int(war.clock) / 60, int(war.clock) % 60, i + 1])
			if squad.standing().is_empty(): lost.show())
	_mode(true); centre()
	var t := arg("test", "")
	if t != "": add_child((load("res://tests/%s.gd" % t) as GDScript).new())

## True when the old marines mode was asked for.
func _parked() -> bool: return OS.get_cmdline_user_args().has("--squad")

func _sky() -> void:
	var env := Environment.new()
	var sky := Sky.new(); var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.10, 0.085, 0.09); sm.sky_horizon_color = Color(0.46, 0.33, 0.25); sm.sky_curve = 0.13
	sm.ground_bottom_color = Color(0.46, 0.33, 0.25); sm.ground_horizon_color = Color(0.46, 0.33, 0.25); sm.sun_angle_max = 12
	sky.sky_material = sm; env.background_mode = Environment.BG_SKY; env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.42, 0.45, 0.55); env.ambient_light_energy = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC; env.tonemap_exposure = 1.15
	env.glow_enabled = true; env.glow_intensity = 0.7; env.glow_hdr_threshold = 1.1
	env.fog_enabled = true; env.fog_light_color = Color(0.46, 0.33, 0.25); env.fog_density = 0.0012; env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	sun = DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-24, -148, 0); sun.light_color = Color(1.0, 0.76, 0.54); sun.light_energy = 2.0
	sun.shadow_enabled = arg("shadows", "1") == "1"; sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 260; add_child(sun)

func centre() -> void:
	if squad: cam.focus = squad.centre()
	elif hive.target >= 0:
		var a := hive._aim(); cam.focus = Vector3(a.x, 0, a.y - 60.0)
	else: cam.focus = Vector3(0, 0, -90)

func _mode(tactical: bool) -> void:
	cam.set_tactical(tactical)
	help.text = (HELP_SQUAD if squad else HELP_HIVE) if tactical else HELP_FLY

const HELP_SQUAD := "Left click or drag select   Shift adds   1-4 one marine   5 whole squad\nRight click advance   Double right click run   Hold and pull to choose facing (Shift: run, Ctrl: ignore the ground)\nWASD pan   Wheel zoom   Q/E turn   C centre on squad   F free camera      Space pause   T speed   R restart   H hide text"
const HELP_HIVE := "Left click: a heavy shell where you point, or on the marked creature (a test tool, not the final weapon)\nBugs: purple = led by a synapse creature, pale = in shock, dark = leaderless\nWASD pan   Wheel zoom   Q/E turn   C jump to the attack   F free camera      Space pause   T speed   R restart   H hide text"
const HELP_FLY := "WASD fly   Q/E down/up   Shift fast   Hold right mouse to look   Wheel fly speed   F back to command\n1 command   2 trench   3 gate   4 in the tide      Space pause   T speed x1/x2/x4   R restart   H hide text"

func _hud() -> void:
	var cl := CanvasLayer.new(); add_child(cl); ui = cl
	var mk := func(anchor: int, pos: Vector2) -> Label:
		var l := Label.new(); l.set_anchors_preset(anchor); l.position += pos; l.add_theme_font_size_override("font_size", 17)
		l.add_theme_color_override("font_outline_color", Color.BLACK); l.add_theme_constant_override("outline_size", 5); cl.add_child(l); return l
	lost = mk.call(Control.PRESET_CENTER_TOP, Vector2(-300, 150)); lost.size = Vector2(600, 90); lost.hide()
	lost.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; lost.add_theme_font_size_override("font_size", 40)
	lost.text = "THE SQUAD HAS FALLEN\nR to try again"
	hud = mk.call(Control.PRESET_TOP_LEFT, Vector2(16, 12))
	news = mk.call(Control.PRESET_TOP_RIGHT, Vector2(-440, 12))
	help = mk.call(Control.PRESET_BOTTOM_LEFT, Vector2(16, -86))

func _unhandled_key_input(e: InputEvent) -> void:
	if not e.pressed or e.echo: return
	match (e as InputEventKey).physical_keycode:
		KEY_SPACE: paused = not paused
		KEY_T: rate = 1.0 if rate >= 4.0 else rate * 2.0
		KEY_F: _mode(not cam.tactical)
		KEY_C: if cam.tactical: centre()
		KEY_R: get_tree().reload_current_scene()
		KEY_H:
			for l in [hud, news, help]: l.visible = not l.visible

## Test tool: a shell lands 1.2 s after the click, led onto a creature if the click was on its mark.
func _unhandled_input(e: InputEvent) -> void:
	if hive == null or not cam.tactical or not (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT): return
	var best: Hive.Synapse = null; var bd := 34.0
	for s in hive.brood:
		if s.alive and marks.at(s) != Vector2.INF and marks.at(s).distance_to(e.position) < bd: bd = marks.at(s).distance_to(e.position); best = s
	_shells.append([war.clock + 1.2, best, _ground_at(e.position)])

func _ground_at(m: Vector2) -> Vector3:
	var o := cam.project_ray_origin(m); var d := cam.project_ray_normal(m); var t := 0.0
	while t < 1200.0:
		var p := o + d * t; var h := p.y - field.ground(p.x, p.z)
		if h < 0.1: return p
		t += maxf(h * 0.5, 0.3)
	return o + d * 1200.0

func _land() -> void:
	for k in range(_shells.size() - 1, -1, -1):
		if war.clock < _shells[k][0]: continue
		var s: Hive.Synapse = _shells[k][1]; var p: Vector3 = _shells[k][2]
		if s: p = Vector3(s.pos.x, 0, s.pos.y)
		war.explode(p, 11.0, true); _shells.remove_at(k)

func _process(delta: float) -> void:
	if not paused:
		var dt := minf(delta, 1.0 / 30.0)
		for i in int(rate): 
			war.step(dt)
			if squad: squad.step(dt)
			else: _land(); hive.step(dt)
			tide.step(dt)
	for a in field.arches:
		var show_it: bool = not cam.tactical or Vector2(cam.focus.x - a[0], cam.focus.z - 160.0).length() > 45.0
		a[1].visible = show_it; a[2].visible = show_it
	var c := cam.position; var f := cam.focus
	for w in field.towers:
		var hide_it := false
		if cam.tactical:
			for z: float in [155.0, 160.0, 165.0]:
				var u := (z - c.z) / (f.z - c.z) if absf(f.z - c.z) > 0.1 else -1.0
				if u > -0.15 and u < 1.0 and absf(lerpf(c.x, f.x, u) - w[0]) < 9.0 and lerpf(c.y, f.y, u) < 21.0: hide_it = true
			if absf(c.x - w[0]) < 6.0 and absf(c.z - 160.0) < 7.0 and c.y < 20.0: hide_it = true
		w[1].visible = not hide_it; w[2].visible = not hide_it
	if squad: squad.active = cam.tactical; squad.draw(delta)
	var lines := ""
	for l in 3: lines += "\nLine %d   %2d/16 sectors   %4d men" % [l + 1, war.line_held(l), war.line_men(l)]
	hud.text = "%d:%02d%s\nXenos on the field  %d\nKilled  %d\nBroken through  %d%s\n%s\n%d fps" % [int(war.clock) / 60, int(war.clock) % 60,
		"  PAUSED" if paused else ("  x%d" % int(rate) if rate > 1 else ""), tide.alive, tide.killed, tide.leaked, lines, ("Ammunition  %d%%\nSquad kills  %d" % [int(war.ammo() * 100.0), tide.bolt_kills]) if squad else "Led  %d   In shock  %d   Leaderless  %d" % [tide.linked, tide.shocked, tide.feral], Engine.get_frames_per_second()]
	news.text = "\n".join(war.log_lines.slice(-6))
