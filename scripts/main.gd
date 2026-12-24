extends Node3D
## Last Line, step 1: the war runs by itself, you fly around it.

var field: Field
var tide: Tide
var war: War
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
	tide = Tide.new(); add_child(tide); tide.prefill = float(arg("prefill", "0.6")); tide.setup(field, int(arg("n", "200000")))
	war = War.new(); add_child(war); war.ammo_time = float(arg("ammo", str(war.ammo_time))); war.setup(field, tide, rng)
	cam = FlyCam.new(); cam.ground = field.ground; cam.trench_z = func(x: float) -> float: return field.line_z(0, x)
	add_child(cam); cam.make_current()
	_hud()
	var t := arg("test", "")
	if t != "": add_child((load("res://tests/%s.gd" % t) as GDScript).new())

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

func _hud() -> void:
	var cl := CanvasLayer.new(); add_child(cl)
	var mk := func(anchor: int, pos: Vector2) -> Label:
		var l := Label.new(); l.set_anchors_preset(anchor); l.position += pos; l.add_theme_font_size_override("font_size", 17)
		l.add_theme_color_override("font_outline_color", Color.BLACK); l.add_theme_constant_override("outline_size", 5); cl.add_child(l); return l
	hud = mk.call(Control.PRESET_TOP_LEFT, Vector2(16, 12))
	news = mk.call(Control.PRESET_TOP_RIGHT, Vector2(-330, 12))
	help = mk.call(Control.PRESET_BOTTOM_LEFT, Vector2(16, -62))
	help.text = "WASD fly   Q/E down/up   Shift fast   Hold right mouse to look   Wheel fly speed\n1 command   2 trench   3 gate   4 in the tide      Space pause   T speed x1/x2/x4   R restart   H hide text"

func _unhandled_key_input(e: InputEvent) -> void:
	if not e.pressed or e.echo: return
	match (e as InputEventKey).physical_keycode:
		KEY_SPACE: paused = not paused
		KEY_T: rate = 1.0 if rate >= 4.0 else rate * 2.0
		KEY_R: get_tree().reload_current_scene()
		KEY_H:
			for l in [hud, news, help]: l.visible = not l.visible

func _process(delta: float) -> void:
	if not paused:
		var dt := minf(delta, 1.0 / 30.0)
		for i in int(rate): war.step(dt); tide.step(dt)
	var lines := ""
	for l in 3: lines += "\nLine %d   %2d/16 sectors   %4d men" % [l + 1, war.line_held(l), war.line_men(l)]
	hud.text = "%d:%02d%s\nXenos on the field  %d\nKilled  %d\nBroken through  %d%s\nAmmunition  %d%%\n%d fps" % [int(war.clock) / 60, int(war.clock) % 60,
		"  PAUSED" if paused else ("  x%d" % int(rate) if rate > 1 else ""), tide.alive, tide.killed, tide.leaked, lines, int(war.ammo() * 100.0), Engine.get_frames_per_second()]
	news.text = "\n".join(war.log_lines.slice(-6))
