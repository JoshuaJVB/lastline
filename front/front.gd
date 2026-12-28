class_name Front extends Node3D
## The land, the defence the Guard worked out for it, and the battle for it. Runs itself.
static var number := 1
var land: Land
var plan: Defence
var cam: FlyCam
var ui: CanvasLayer
var help: Label
var info: Label
var view := 0
var _over: Array[Node3D] = []
var took := 0
var fight: Battle
var news: Label
var strip: Strip

func arg(n: String, def: String) -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--" + n + "="): return a.split("=", true, 1)[1]
	return def

func _ready() -> void:
	Main.sky(self, arg("shadows", "1") == "1")
	ui = CanvasLayer.new(); add_child(ui)
	info = _label(Control.PRESET_TOP_LEFT, Vector2(16, 12)); help = _label(Control.PRESET_BOTTOM_LEFT, Vector2(16, -136)); info.text = "The Guard is choosing its ground..."
	var up := -150.0
	for to: Array in _doors():
		var go := Button.new(); go.text = to[0]; go.focus_mode = Control.FOCUS_NONE; go.add_theme_font_size_override("font_size", 16); go.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT); go.grow_horizontal = Control.GROW_DIRECTION_BEGIN; go.grow_vertical = Control.GROW_DIRECTION_BEGIN; go.offset_left = -18; go.offset_right = -18; go.offset_top = up; go.offset_bottom = up; up -= 42.0
		go.pressed.connect(_open.bind(to[1])); ui.add_child(go)
	cam = FlyCam.new(); cam.ground = func(_x: float, _z: float) -> float: return 0.0
	cam.trench_z = func(_x: float) -> float: return 0.0
	add_child(cam); cam.make_current(); cam.set_process(false)
	if arg("land", "") != "" and number == 1: number = int(arg("land", str(number)))
	await get_tree().process_frame; await get_tree().process_frame
	var t := Time.get_ticks_msec()
	land = _new_land(); add_child(land); land.make(number); var t1 := Time.get_ticks_msec()
	plan = _new_plan(); plan.plan(land); land.dug_by(plan); var t2 := Time.get_ticks_msec(); land.show_ground(); land.show_trees(); _build(); took = Time.get_ticks_msec() - t; print("FRONT times land %d plan %d show %d ms" % [t1 - t, t2 - t1, took - (t2 - t)])
	cam.ground = land.ground; cam.trench_z = func(x: float) -> float: return plan.z_at(0, x)
	cam.far_out = 700.0; cam.rear = 880.0; cam.set_tactical(true); overview(); cam._place(1.0); cam.set_process(true); _overlay(); show_view(0); _battle()
	help.text = "Left click a shell (test tool)   - / + smaller or bigger flood   J where the fighting is worst   V gun cover / mortars / off\nN another land   R again   L the two-trench test   Space pause   T speed   H hide text\nWASD pan   Wheel zoom   Q/E turn   C whole front   2 from the front trench   F free camera\nTop right: men in each sector: point at a box to see that trench on the ground, click to go there; hold Alt to point at trenches on the ground; the line under them is ammunition, red when short\nA sector turns from green to orange as its men lose their nerve"
	var tst := arg("test", ""); if tst != "": add_child((load("res://tests/%s.gd" % tst) as GDScript).new())

# what another place has to itself: scarp/scarp.gd
func _new_land() -> Land: return Land.new()
func _new_plan() -> Defence: return Defence.new()
func _new_strip() -> Strip: return Strip.new(fight)
func _rules(_b: Battle) -> void: pass
func _doors() -> Array: return [["Test field: carnifexes against a lascannon", "res://scenes/trial.tscn"], ["New ground: the cliff wall", "res://scenes/scarp.tscn"]]

func overview() -> void: cam.set_tactical(true); cam.focus = Vector3(0, 0, -200); cam.dist = 500.0; cam.turn = 0.0      # all of the front, and the ground the swarm gathers on

func _open(scene: String) -> void: get_tree().change_scene_to_file(scene)
func _label(p: int, o: Vector2) -> Label:
	var l := Label.new(); l.set_anchors_preset(p); l.position += o; l.add_theme_font_size_override("font_size", 17); l.add_theme_color_override("font_outline_color", Color.BLACK); l.add_theme_constant_override("outline_size", 5); ui.add_child(l); return l

func _put(mesh: Mesh, mat: Material, xf: Array[Transform3D]) -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = mat is ShaderMaterial; mm.mesh = mesh; mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
		if mm.use_custom_data: mm.set_instance_custom_data(i, Color(fposmod(i * 0.618, 1.0), 0, 0, 0))
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = mat; add_child(mi); return mi

func _solid(c: Color, rough := 0.9) -> StandardMaterial3D: var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = rough; return m
func _cube(s: Vector3) -> BoxMesh: var b := BoxMesh.new(); b.size = s; return b

func _build() -> void:
	var masts: Array[Transform3D] = []; var bags: Array[Transform3D] = []; var posts: Array[Transform3D] = []; var strands: Array[Transform3D] = []; var tubes: Array[Transform3D] = []; var crates: Array[Transform3D] = []; var cut: Array[Transform3D] = []
	for g in plan.guns:
		if g.fort >= 0: continue
		var gp := Vector3(g.pos.x, g.pos.y, g.pos.z)
		for a: float in [-1.0, -0.5, 0.5, 1.0]:
			var bb := Basis(Vector3.UP, -g.yaw - a); bags.append(Transform3D(bb, Vector3(gp.x, gp.y - 0.55, gp.z) + bb * Vector3(0, 0, -2.3)))
	for d in plan.dams: if int(d.x) % 2 == 0: bags.append(Transform3D(Basis(), plan.at(d + Vector2(0, -2.2), 0.2)))
	for f in plan.forts:             # a mast, and sandbags along the edge between the guns
		masts.append(Transform3D(Basis(), plan.at(f.c, 4.5)))
		for a in Defence.PITS * 2: var y := a * TAU / Defence.PITS / 2.0; bags.append(Transform3D(Basis(Vector3.UP, -y).scaled_local(Vector3(1.35, 1, 1)), plan.at(f.c + Vector2(sin(y), -cos(y)) * 6.2, 0.45 if a % 2 else 0.05)))      # low where a gun can stand
	for m in plan.mortars:
		for a: float in [-1.3, 1.3]: tubes.append(Transform3D(Basis(Vector3.RIGHT, -0.5), plan.at(Vector2(m.x + a, m.z), 0.7)))
		for a in 4: crates.append(Transform3D(Basis(Vector3.UP, a), plan.at(Vector2(m.x + a - 1.5, m.z + 5.5), 0.3)))
	for m in plan.artillery:
		for a in 3: crates.append(Transform3D(Basis(Vector3.UP, a), plan.at(Vector2(m.x + a * 1.1 - 1.1, m.z + 5.2), 0.3)))
	var heaps: Array[Transform3D] = []; var canvas: Array[Transform3D] = []
	var roofs: Array[Transform3D] = []; var cloth: Array[Transform3D] = []; var doors: Array[Transform3D] = []
	for y in plan.bays:
		var t := (y.b - y.a).normalized(); var turn := Basis(Vector3.UP, -t.angle()); var top := land.ground(y.mid.x, y.mid.y)
		if y.kind == "ammo": pass      # its crates come and go: Battle._draw_heaps
		elif y.kind == "aid": var q := y.mid - t * 2.0; cloth.append(Transform3D(turn * Basis(Vector3.RIGHT, 0.12), Vector3(q.x, top + 2.15, q.y)))
		else:
			roofs.append(Transform3D(turn, Vector3(y.mid.x, top + 2.0, y.mid.y)))
			for a: float in [-4.6, 4.6]: var q := y.mid + t * a + y.out * 2.35; doors.append(Transform3D(turn, Vector3(q.x, top + 0.7, q.y)))
	for d in plan.dumps.slice(0, plan.BATTERIES):
		for a in 14: heaps.append(Transform3D(Basis(Vector3.UP, 0.1 * sin(a * 3.0)), plan.at(Vector2(d.x + a % 5 * 1.3 - 2.6, d.z + a / 5 * 1.2 - 1.2), 0.4 + 0.75 * float(a % 3 == 1))))
	for d in plan.aid.slice(0, plan.BATTERIES):
		for a in 3: canvas.append(Transform3D(Basis(Vector3.UP, 0.06 * a), plan.at(Vector2(d.x + (a - 1) * 6.0, d.z - 3.0), 1.3)))
	for g in plan.camp.size() / 10: var c := plan.camp[g * 10 + 2]; for a: float in [-2.6, 2.6]: canvas.append(Transform3D(Basis(Vector3.UP, 1.57), plan.at(Vector2(c.x + a, c.z + 7.0), 1.3)))
	for w in plan.wire:
		for k in w.size() - 1:
			for row: float in [0.0, 3.0]:
				var a := plan.at(w[k] + Vector2(0, row), 0.55); var b := plan.at(w[k + 1] + Vector2(0, row), 0.55); posts.append(Transform3D(Basis(Vector3.FORWARD, sin(k * 5.0 + row) * 0.3), a))
				for h: float in [-0.25, 0.1, 0.45]:
					var u := a + Vector3(0, h, 0); var v := b + Vector3(0, h * 0.6 + 0.1, 0); strands.append(Transform3D(Basis.looking_at((v - u).normalized()).scaled_local(Vector3(1, 1, u.distance_to(v))), (u + v) * 0.5))
	for s in plan.stumps: cut.append(Transform3D(Basis(Vector3.UP, s.x), plan.at(Vector2(s.x, s.z), 0.2)))
	var iron := _solid(Color(0.05, 0.05, 0.055), 0.4); var wood := _solid(Color(0.13, 0.095, 0.065))
	_put(_cube(Vector3(1.4, 1.1, 0.7)), _solid(Color(0.30, 0.25, 0.17)), bags); _put(_cube(Vector3(0.3, 0.3, 1.9)), iron, tubes)
	_put(_cube(Vector3(4.2, 0.28, 4.6)), wood, roofs); _put(_cube(Vector3(6.0, 0.08, 4.6)), _solid(Color(0.42, 0.39, 0.30)), cloth); _put(_cube(Vector3(1.3, 1.5, 0.5)), _solid(Color(0.02, 0.018, 0.015)), doors)
	var tent := PrismMesh.new(); tent.size = Vector3(4.0, 2.6, 5.0); _put(tent, _solid(Color(0.36, 0.33, 0.25)), canvas); _put(_cube(Vector3(1.1, 0.75, 0.8)), _solid(Color(0.22, 0.24, 0.13)), heaps)
	_put(_cube(Vector3(0.12, 1.4, 0.12)), wood, posts); _put(_cube(Vector3(0.05, 0.05, 1.0)), _solid(Color(0.16, 0.13, 0.11), 0.6), strands); _put(_cube(Vector3(0.8, 0.5, 0.6)), wood, crates); _put(_cube(Vector3(0.45, 0.6, 0.45)), wood, cut); _put(_cube(Vector3(0.16, 9.0, 0.16)), iron, masts)

func _tint(cells: Array, col: Color) -> Node3D:
	var m := StandardMaterial3D.new(); m.albedo_color = col; m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.no_depth_test = true
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k: int in cells:
		var c := plan.cell_pos(k); var h := Defence.TG * 0.46; var q := []
		for o: Vector2 in [Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, h)]: q.append(plan.at(c + o, 0.4))
		for i: int in [0, 1, 2, 0, 2, 3]: st.add_vertex(q[i])
	var mi := MeshInstance3D.new(); mi.mesh = st.commit() if cells.size() else null; mi.material_override = m; add_child(mi); return mi

## Test-bench colours, off by default.
func _overlay() -> void:
	var by := [[], [], [], []]
	for k in plan.weight.size(): if plan.weight[k] > 0.0: by[mini(plan.cover[k], 3)].append(k)
	_over = [_tint(by[1], Color(1.0, 0.8, 0.2, 0.16)), _tint(by[2], Color(1.0, 0.55, 0.1, 0.30)), _tint(by[3], Color(1.0, 0.25, 0.05, 0.42)), _tint(by[0], Color(0.2, 0.5, 1.0, 0.22))]
	var rings := Node3D.new(); add_child(rings); _over.append(rings)
	for m in plan.marks:
		var t := TorusMesh.new(); t.inner_radius = 11.0; t.outer_radius = 12.0; var mi := MeshInstance3D.new(); mi.mesh = t; mi.position = m + Vector3(0, 1.5, 0); var mt := _solid(Color(0.4, 0.8, 1.0)); mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mt.no_depth_test = true; mi.material_override = mt; rings.add_child(mi)

var note := ""
func _battle() -> void:
	fight = Battle.new(); _rules(fight); fight.gants = float(arg("gants", str(fight.gants))); fight.aims = float(arg("aims", str(fight.aims))); fight.inflow = float(arg("inflow", str(fight.inflow))); fight.enough = int(arg("enough", str(fight.enough))); fight.fixed = float(arg("fixed", "0")); fight.belt = float(arg("belt", "0")); fight.idle = arg("idle", "") != ""; fight.fear = arg("fear", "1") == "1"; fight.nervy = float(arg("nervy", "1")); fight.rate = float(arg("speed", "1")); add_child(fight); fight.setup(land, plan, int(arg("seed", str(randi() % 1000))))
	strip = _new_strip(); strip.cam = cam; strip.set_anchors_preset(Control.PRESET_TOP_RIGHT); strip.position += Vector2(-352, 24); ui.add_child(strip)
	news = _label(Control.PRESET_TOP_RIGHT, Vector2(-392, 132)); news.add_theme_font_size_override("font_size", 14)

func _process(_d: float) -> void:
	if fight == null: return
	var m := fight.men; info.text = "%d:%02d%s\nGuardsmen  %d     fallen  %d\nSquads resting  %d     men in camp  %d     wounded  %d\nSquads shaken  %d     running  %d\nMachine guns empty  %d     low  %d\nMortars firing  %d of %d     field guns  %d of %d\nBugs  %d     killed  %d\nWarriors  %d     killed  %d\nThrough the last line  %d\nFlood  %d a second%s" % [int(fight.clock) / 60, int(fight.clock) % 60, "  PAUSED" if fight.paused else ("  x%d" % int(fight.rate) if fight.rate > 1.0 else ""), m.strength(), m.lost_men, m.teams.reduce(func(a, t): return a + int(t.resting), 0), m.in_camp(), m.wounded(), m.shaky(), m.running(), m.short(0.001), m.short(0.25), m.at_work(false), plan.mortars.size(), m.at_work(true), plan.artillery.size(), fight.horde.alive(), fight.horde.killed(), fight.hive.alive(), fight.hive.did["warriors lost"], fight.horde.leaked(), fight.inflow, note]
	news.text = "\n".join(fight.news)

func _unhandled_input(e: InputEvent) -> void:
	if fight and cam.tactical and e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: fight.shell(cam.ground_at(e.position), 7.0, 0.9, true)

func show_view(v: int) -> void:
	view = v % 3
	for i in 5: _over[i].visible = (view == 1 and i < 3) or (view == 2 and i >= 3)
	note = ["", "\nYellow to red: ground one, two, three or more machine guns can hit", "\nBlue: no machine gun reaches it.  Rings: spots the mortars have aimed at in advance"][view]

func _unhandled_key_input(e: InputEvent) -> void:
	if not e.pressed or e.echo or _over.is_empty(): return
	match (e as InputEventKey).physical_keycode:
		KEY_V: show_view(view + 1)
		KEY_N: number += 1; get_tree().reload_current_scene()
		KEY_L: get_tree().change_scene_to_file("res://scenes/lab.tscn")
		KEY_F: cam.set_tactical(not cam.tactical)
		KEY_2: cam.go(KEY_2)
		KEY_C: overview()
		KEY_R: get_tree().reload_current_scene()
		KEY_J: cam.set_tactical(true); cam.focus = fight.hottest(); cam.dist = 95.0
		KEY_EQUAL, KEY_KP_ADD: fight.inflow = minf(fight.inflow + 100.0, 4000.0)
		KEY_MINUS, KEY_KP_SUBTRACT: fight.inflow = maxf(fight.inflow - 100.0, 0.0)
		KEY_SPACE: fight.paused = not fight.paused
		KEY_T: fight.rate = 1.0 if fight.rate >= 4.0 else fight.rate * 2.0
		KEY_H: info.visible = not info.visible; for c: Control in [help, news, strip]: c.visible = info.visible
