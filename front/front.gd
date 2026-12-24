class_name Front extends Node3D
## The land, and the defence the Guard worked out for it. No fighting yet: this is for looking at.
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

func arg(n: String, def: String) -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--" + n + "="): return a.split("=", true, 1)[1]
	return def

func _ready() -> void:
	Main.sky(self, arg("shadows", "1") == "1")
	ui = CanvasLayer.new(); add_child(ui)
	info = _label(Control.PRESET_TOP_LEFT, Vector2(16, 12)); help = _label(Control.PRESET_BOTTOM_LEFT, Vector2(16, -62)); info.text = "The Guard is choosing its ground..."
	cam = FlyCam.new(); cam.ground = func(_x: float, _z: float) -> float: return 0.0
	cam.trench_z = func(_x: float) -> float: return 0.0
	add_child(cam); cam.make_current(); cam.set_process(false)
	if arg("land", "") != "" and number == 1: number = int(arg("land", str(number)))
	await get_tree().process_frame; await get_tree().process_frame
	var t := Time.get_ticks_msec()
	land = Land.new(); add_child(land); land.make(number); var t1 := Time.get_ticks_msec()
	plan = Defence.new(); plan.plan(land); var t2 := Time.get_ticks_msec(); land.show_ground(); land.show_trees(); _build(); took = Time.get_ticks_msec() - t; print("FRONT times land %d plan %d show %d ms" % [t1 - t, t2 - t1, took - (t2 - t)])
	cam.ground = land.ground; cam.trench_z = func(x: float) -> float: return plan.z_at(0, x)
	cam.far_out = 420.0; cam.set_tactical(true); overview(); cam._place(1.0); cam.set_process(true); _overlay(); show_view(0)
	help.text = "V what the guns cover / what the mortars are laid on / off     N another piece of land     L the two-trench test, then the old battle\nWASD pan   Wheel zoom   Q/E turn   C whole front   2 from the front trench   F free camera   H hide text"
	var tst := arg("test", ""); if tst != "": add_child((load("res://tests/%s.gd" % tst) as GDScript).new())

func overview() -> void: cam.set_tactical(true); cam.focus = Vector3(0, 0, 10); cam.dist = 330.0; cam.turn = 0.0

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
	var men: Array[Transform3D] = []; var bags: Array[Transform3D] = []; var barrels: Array[Transform3D] = []; var bodies: Array[Transform3D] = []; var posts: Array[Transform3D] = []; var strands: Array[Transform3D] = []; var tubes: Array[Transform3D] = []; var crates: Array[Transform3D] = []; var cut: Array[Transform3D] = []
	for p in plan.men: men.append(Transform3D(Basis(Vector3.UP, sin(p.x * 7.0) * 0.4), p))
	for p in plan.reserve: men.append(Transform3D(Basis(Vector3.UP, sin(p.x * 3.0) * 1.2), p))
	for g in plan.guns:
		var b := Basis(Vector3.UP, -g.yaw); var y := land.ground(g.pos.x, g.pos.z); var gp := Vector3(g.pos.x, g.pos.y, g.pos.z)
		barrels.append(Transform3D(b, gp + b * Vector3(0, 0, -1.3))); bodies.append(Transform3D(b, gp + b * Vector3(0, -0.1, 0.3)))
		for a: float in [-0.7, 0.7]: men.append(Transform3D(b, Vector3(gp.x, gp.y - 1.65, gp.z) + b * Vector3(a, 0, 0.9)))
		for a: float in [-1.0, -0.5, 0.5, 1.0]:
			var bb := Basis(Vector3.UP, -g.yaw - a); bags.append(Transform3D(bb, Vector3(gp.x, gp.y - 0.55, gp.z) + bb * Vector3(0, 0, -2.3)))
	for d in plan.dams: if int(d.x) % 2 == 0: bags.append(Transform3D(Basis(), plan.at(d + Vector2(0, -2.2), 0.2)))
	for m in plan.mortars:
		for a: float in [-1.3, 1.3]: tubes.append(Transform3D(Basis(Vector3.RIGHT, -0.5), plan.at(Vector2(m.x + a, m.z), 0.7))); men.append(Transform3D(Basis(Vector3.UP, a), plan.at(Vector2(m.x + a, m.z + 1.2))))
		for a in 4: crates.append(Transform3D(Basis(Vector3.UP, a), plan.at(Vector2(m.x + a - 1.5, m.z + 5.5), 0.3)))
	for w in plan.wire:
		for k in w.size() - 1:
			for row: float in [0.0, 3.0]:
				var a := plan.at(w[k] + Vector2(0, row), 0.55); var b := plan.at(w[k + 1] + Vector2(0, row), 0.55); posts.append(Transform3D(Basis(Vector3.FORWARD, sin(k * 5.0 + row) * 0.3), a))
				for h: float in [-0.25, 0.1, 0.45]:
					var u := a + Vector3(0, h, 0); var v := b + Vector3(0, h * 0.6 + 0.1, 0); strands.append(Transform3D(Basis.looking_at((v - u).normalized()).scaled_local(Vector3(1, 1, u.distance_to(v))), (u + v) * 0.5))
	for s in plan.stumps: cut.append(Transform3D(Basis(Vector3.UP, s.x), plan.at(Vector2(s.x, s.z), 0.2)))
	_put(Shapes.guard(), Shapes.mat("res://shaders/guard.gdshader"), men)
	var iron := _solid(Color(0.05, 0.05, 0.055), 0.4); var wood := _solid(Color(0.13, 0.095, 0.065))
	_put(_cube(Vector3(0.22, 0.24, 2.4)), iron, barrels); _put(_cube(Vector3(0.45, 0.5, 0.9)), iron, bodies); _put(_cube(Vector3(1.4, 1.1, 0.7)), _solid(Color(0.30, 0.25, 0.17)), bags); _put(_cube(Vector3(0.3, 0.3, 1.9)), iron, tubes)
	_put(_cube(Vector3(0.12, 1.4, 0.12)), wood, posts); _put(_cube(Vector3(0.05, 0.05, 1.0)), _solid(Color(0.16, 0.13, 0.11), 0.6), strands); _put(_cube(Vector3(0.8, 0.5, 0.6)), wood, crates); _put(_cube(Vector3(0.45, 0.6, 0.45)), wood, cut)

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

func show_view(v: int) -> void:
	view = v % 3
	for i in 5: _over[i].visible = (view == 1 and i < 3) or (view == 2 and i >= 3)
	info.text = "Land %d" % number + ["", "\nYellow to red: ground one, two, three or more machine guns can hit", "\nBlue: no machine gun reaches it.  Rings: where the mortars are laid"][view]

func _unhandled_key_input(e: InputEvent) -> void:
	if not e.pressed or e.echo or _over.is_empty(): return
	match (e as InputEventKey).physical_keycode:
		KEY_V: show_view(view + 1)
		KEY_N: number += 1; get_tree().reload_current_scene()
		KEY_L: get_tree().change_scene_to_file("res://scenes/lab.tscn")
		KEY_F: cam.set_tactical(not cam.tactical)
		KEY_2: cam.go(KEY_2)
		KEY_C: overview()
		KEY_H: info.visible = not info.visible; help.visible = info.visible
