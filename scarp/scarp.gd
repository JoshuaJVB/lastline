class_name Scarp extends Node3D
## The cliff wall by itself: the ground, and the swarm finding its way through. No Guard yet.

var land: ScarpLand
var horde: Horde
var cam: FlyCam
var ui: CanvasLayer
var info: Label
var clock := 0.0
var fixed := 0.0
var inflow := 1100.0             # bugs a second. Ours: the front has 1880 on the same width and shoots most of them; nobody shoots here, and there are places for 260000
var _mats: Array[ShaderMaterial] = []

func arg(n: String, def: String) -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--" + n + "="): return a.split("=", true, 1)[1]
	return def

func _ready() -> void:
	Main.sky(self, true); fixed = float(arg("fixed", "0")); inflow = float(arg("inflow", str(inflow)))
	land = ScarpLand.new(); add_child(land); land.make(1); land.show_ground(); land.show_things()
	cam = FlyCam.new(); cam.ground = land.ground; cam.trench_z = _none; add_child(cam); cam.make_current(); cam.far_out = 700.0; cam.rear = 700.0; cam.set_tactical(true); overview(); cam._place(1.0)
	horde = Horde.new(); horde.wide = -1.0; horde.gants = 0.22; horde.prefill = inflow * 34.0 / horde.n      # as many as come in while the first walk 250 m
	add_child(horde); horde.setup(land); for k in horde.cols.size(): horde.cols[k] = Vector4.ONE * 5000.0      # no trench anywhere
	_mats.append(horde.darts.material_override)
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

func _process(d: float) -> void:
	var dt := fixed if fixed > 0.0 else minf(d, 0.05); clock += dt
	horde.spawn_p = clampf(inflow * dt / maxf(horde.ready_(), 1000.0), 0.0, 1.0) if clock > 0.2 else 0.0
	horde.step(dt); for m in _mats: m.set_shader_parameter("t", clock)
	info.text = "%d:%02d   Bugs on the field: %d" % [int(clock) / 60, int(clock) % 60, horde.alive()]

## Bugs on the field in a square of the map, from the counts per 8 m. A few frames late.
func count(from: Vector2, to: Vector2) -> int:
	var s := 0; if horde.coarse.is_empty(): return 0
	for j in range(int((from.y + 500.0) / 8.0), int((to.y + 500.0) / 8.0)): for i in range(int((from.x + 450.0) / 8.0), int((to.x + 450.0) / 8.0)): s += horde.coarse[Horde.CW * Horde.CH + j * Horde.CW + i]
	return s

func _screen() -> void:
	ui = CanvasLayer.new(); add_child(ui); var box := VBoxContainer.new(); box.position = Vector2(16, 14); box.add_theme_constant_override("separation", 8); ui.add_child(box)
	info = Label.new(); info.add_theme_font_size_override("font_size", 17); info.add_theme_color_override("font_outline_color", Color.BLACK); info.add_theme_constant_override("outline_size", 5); box.add_child(info)
	var row := HBoxContainer.new(); box.add_child(row); _button(row, "The whole wall", overview)
	_button(row, "The breach", _look.bind(Vector3(25, 12, -120), 190.0, PI + 0.25)); _button(row, "The spur", _look.bind(Vector3(-150, 15, -300), 170.0, PI - 0.5)); _button(row, "The canyon", _look.bind(Vector3(318, 5, -140), 150.0, PI - 0.15)); _button(row, "Where the canyon ends", _look.bind(Vector3(250, 30, 215), 170.0, 0.2))
	_button(row, "Back to the front", _back)
func _back() -> void: get_tree().change_scene_to_file("res://scenes/front.tscn")
func _button(to: Control, what: String, does: Callable) -> void:
	var b := Button.new(); b.text = what; b.focus_mode = Control.FOCUS_NONE; b.add_theme_font_size_override("font_size", 15); b.pressed.connect(does); to.add_child(b)
