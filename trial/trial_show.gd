class_name TrialShow extends Works
## What the test field looks like, and its buttons. The carnifex and the lascannon are rough stand-ins, built from a few shapes. Reads the field, never changes it.

const TRACERS := 1500
const DEAD := 60
var f: Trial
var _mats: Array[ShaderMaterial] = []
var _men: MultiMesh
var _dead: MultiMesh
var _tr: MultiMesh
var _ti := 0
var _di := 0
var _data := PackedFloat32Array()
var _tex: ImageTexture
var _beams: Array = []
var _mgs: Array[Node3D] = []
var _las: Node3D
var _t := 0.0
var _low := PackedFloat32Array()
var _shade: ShaderMaterial
var _near := true
var ui: CanvasLayer
var info: Label
var aim: Label
var ask: Button
var ring: MeshInstance3D
static var asked := false        # what they are after is written on the screen: only if you want it

func _multi(mesh: Mesh, count: int, m: ShaderMaterial) -> MultiMesh:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = mesh; mm.instance_count = count; mm.custom_aabb = AABB(Vector3(-200, -60, -600), Vector3(400, 330, 700))
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = m; add_child(mi); _mats.append(m); return mm

func start(trial: Trial) -> void:
	f = trial; land = f.land; var h := f.horde; _mats.append(h.darts.material_override)
	var mats := []; var meshes := []
	for kind: String in ["gaunt_hive", "termagant_b"]:
		for s: String in Art.STEPS:
			var g := ShaderMaterial.new(); Art.dress("%s_%s" % [kind, s], g, true); g.set_shader_parameter("tint", 0.0); g.set_shader_parameter("gun", kind != "gaunt_hive")
			mats.append(g); meshes.append(Art.mesh("%s_%s" % [kind, s])); _mats.append(g)
	var c := Crowd.new(); add_child(c); c.setup(h, meshes, mats)
	var n := f.watch.men.size(); _data.resize(n * 4); _low.resize(n); _tex = ImageTexture.create_from_image(Image.create_from_data(n, 1, false, Image.FORMAT_RGBAF, _data.to_byte_array()))
	_shade = ShaderMaterial.new(); Art.dress("guard_krieg_near", _shade, false); _shade.set_shader_parameter("feet", _tex); _shade.set_shader_parameter("has_feet", true); _men = _multi(Art.mesh("guard_krieg_near"), n, _shade)
	var d := ShaderMaterial.new(); Art.dress("guard_krieg_near", d, false); _dead = _multi(Art.mesh("guard_krieg_near"), DEAD, d); for i in DEAD: _dead.set_instance_transform(i, Looks.AWAY)
	_tr = _multi(Shapes.quad(0, -1), TRACERS, Shapes.mat("res://shaders/round.gdshader")); for i in TRACERS: _tr.set_instance_custom_data(i, Color(-100, 1, 0, 0))
	_trench(); _nests()
	for b in f.bodies:
		b.node = Warriors.one(Overmind.KINDS[b.kind], b.slot * 0.31) if b.kind < 3 else _beast(); add_child(b.node); b.node.visible = b.alive
	for i in 3: var mi := MeshInstance3D.new(); var x := BoxMesh.new(); x.size = Vector3(0.16, 0.16, 1); mi.mesh = x; var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; m.albedo_color = Color(4, 0.5, 0.25); mi.material_override = m; mi.visible = false; add_child(mi); _beams.append([mi, m, -9.0])
	_screen()

func _trench() -> void:
	var w := PackedVector2Array(); for i in 53: var x := -52.0 + 2.0 * i; w.append(Vector2(x, land.trench(x)))
	for k in w.size() - 1:
		var p := w[k]; var q := w[k + 1]; var a := Vector2(0, -1); var g0 := _h(p); var g1 := _h(q); var bags := Watch.GUNS.any(func(x: float) -> bool: return absf(x - (p.x + q.x) * 0.5) < BAGS); var s := "b" if bags else "a"
		_side(p, q, a, a, g0, g1, 0.85, 2.05, s, true); _side(p, q, -a, -a, g0, g1, 1.0, 2.05, s, false)
		_add("step_" + s, _piece(p + a * 0.25, q + a * 0.25, g0 + RISE, g1 + RISE, -a)); _add("board", _piece(p - a * WALK, q - a * WALK, g0 + 0.01, g1 + 0.01, -a))
	for m: String in laid: _put(m, laid[m])

func _nests() -> void:
	for g in f.watch.guns:
		var n := Node3D.new(); n.position = g.pos; add_child(n); _swap(n, "mg_b"); _mgs.append(n)
		var s := Node3D.new(); s.position = g.pos; add_child(s); _swap(s, "mg_b_stand")
	if f.watch.las: _las = _cannon(f.watch.las.pos); add_child(_las)

func _solid(c: Color, rough: float) -> StandardMaterial3D: var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = rough; return m
func _shape(to: Node3D, s: Vector3, p: Vector3, m: Material, r := Vector3.ZERO) -> void: var mi := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = s; mi.mesh = b; mi.material_override = m; mi.position = p; mi.rotation = r; to.add_child(mi)

## Stand-in: a long barrel on a tripod, its shield, and the pack that feeds it one shot at a time.
func _cannon(p: Vector3) -> Node3D:
	var n := Node3D.new(); n.position = p; var iron := _solid(Color(0.09, 0.095, 0.10), 0.45); var green := _solid(Color(0.16, 0.18, 0.11), 0.8); var brass := _solid(Color(0.42, 0.28, 0.12), 0.4)
	var t := Node3D.new(); n.add_child(t); _shape(t, Vector3(0.15, 0.17, 2.5), Vector3(0, 0, -1.2), iron); _shape(t, Vector3(0.24, 0.26, 0.35), Vector3(0, 0, -2.4), brass); _shape(t, Vector3(0.36, 0.42, 1.1), Vector3(0, 0, 0.35), green); _shape(t, Vector3(1.5, 0.95, 0.06), Vector3(0, -0.02, -0.45), green, Vector3(-0.15, 0, 0))
	for a: float in [-0.7, 0.7, PI]: _shape(n, Vector3(0.09, 1.35, 0.09), Vector3(sin(a) * 0.45, -0.62, -cos(a) * 0.45), iron, Vector3(cos(a) * -0.6, 0, -sin(a) * 0.6))
	var g := land.ground(p.x + 1.5, p.z + 1.3); _shape(n, Vector3(0.7, 0.75, 0.55), Vector3(1.5, g + 0.4 - p.y, 1.3), green); _shape(n, Vector3(0.5, 0.1, 0.35), Vector3(1.5, g + 0.82 - p.y, 1.3), brass)
	var low := land.ground(p.x, p.z + 1.1); var top := maxf(low, p.y - 1.25); if top - low > 0.12: _shape(n, Vector3(2.4, top - low + 0.3, 1.5), Vector3(0, (top + low - 0.3) * 0.5 - p.y, 1.1), _solid(Color(0.15, 0.105, 0.068), 0.9))
	return n

## Stand-in for the carnifex: hunched under heavy plates, four arms that end in scythes and crushing claws, 4.2 m high. Faces +Z.
func _beast() -> Node3D:
	var n := Node3D.new(); var flesh := Color(0.31, 0.245, 0.19); var shell := Color(0.055, 0.038, 0.07); var edge := Color(0.16, 0.12, 0.19); var horn := Color(0.10, 0.03, 0.03); var bone := Color(0.55, 0.48, 0.36)
	var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.roughness = 0.55
	var part := func(nm: String, at: Vector3, g: Forge) -> void: var p := Node3D.new(); p.name = nm; p.position = at; var mi := MeshInstance3D.new(); mi.mesh = g.done(); mi.material_override = m; p.add_child(mi); n.add_child(p)
	var b := Forge.new(); b.made(0, flesh); b.loft([[Vector3(0, 1.75, -1.3), 0.45, 0.4], [Vector3(0, 2.0, -0.7), 1.0, 0.85], [Vector3(0, 2.45, 0.2), 1.35, 1.05], [Vector3(0, 2.6, 0.95), 1.05, 0.85], [Vector3(0, 2.4, 1.45), 0.5, 0.45]], 8, true)
	for i in 5: var z := -1.35 + i * 0.52; var r: float = [0.75, 1.15, 1.45, 1.55, 1.25][i]; var y: float = [2.2, 2.65, 3.05, 3.25, 3.1][i]; b.made(0, shell if i % 2 else edge.lerp(shell, 0.6)); b.loft([[Vector3(0, y - 0.45, z - 0.45), r * 0.95, 0.65], [Vector3(0, y, z), r, 0.75], [Vector3(0, y + 0.05, z + 0.4), r * 0.8, 0.55]], 9)
	b.made(0, bone)
	for i in 4: for s: float in [-1.0, 1.0]: b.loft([[Vector3(0.55 * s, 3.3 + 0.12 * sin(i * 1.3), -0.8 + i * 0.5), 0.13, 0.13], [Vector3(0.7 * s, 4.15, -1.15 + i * 0.5), 0.0, 0.0]], 5)
	b.made(0, shell); b.loft([[Vector3(0, 1.8, -1.2), 0.45, 0.4], [Vector3(0, 1.35, -2.1), 0.3, 0.28], [Vector3(0, 1.0, -3.0), 0.16, 0.16], [Vector3(0, 1.05, -3.7), 0.42, 0.2], [Vector3(0, 1.1, -4.0), 0.0, 0.0]], 7, true); part.call("body", Vector3.ZERO, b)
	var h := Forge.new(); h.made(0, shell); h.loft([[Vector3(0, 0.25, -0.5), 0.5, 0.4], [Vector3(0, 0.3, 0.1), 0.52, 0.42], [Vector3(0, 0.1, 0.65), 0.33, 0.25], [Vector3(0, 0.0, 0.95), 0.16, 0.12]], 7); h.made(0, flesh); h.loft([[Vector3(0, -0.12, -0.2), 0.36, 0.2], [Vector3(0, -0.28, 0.45), 0.27, 0.14], [Vector3(0, -0.25, 0.85), 0.1, 0.06]], 6)
	h.made(0, bone); for s: float in [-1.0, 1.0]: h.loft([[Vector3(0.3 * s, -0.2, 0.5), 0.09, 0.09], [Vector3(0.36 * s, 0.05, 1.15), 0.06, 0.06], [Vector3(0.26 * s, 0.4, 1.4), 0.0, 0.0]], 5)
	part.call("head", Vector3(0, 2.35, 1.55), h)
	for s: float in [-1.0, 1.0]:
		var side := "l" if s < 0.0 else "r"
		var l := Forge.new(); l.made(0, flesh); l.loft([[Vector3(0, 0.2, 0), 0.5, 0.55], [Vector3(0.15 * s, -0.75, 0.4), 0.36, 0.38], [Vector3(0.12 * s, -1.3, -0.05), 0.24, 0.26], [Vector3(0.12 * s, -1.75, 0.05), 0.28, 0.26]], 7, true); l.made(0, shell); l.loft([[Vector3(0.3 * s, 0.25, 0.25), 0.3, 0.3], [Vector3(0.4 * s, -0.6, 0.6), 0.26, 0.24], [Vector3(0.2 * s, -0.95, 0.65), 0.0, 0.0]], 6)
		l.made(0, horn); for t: float in [-0.25, 0.05, 0.35]: l.loft([[Vector3((0.12 + t * 0.6) * s, -1.72, 0.1), 0.13, 0.13], [Vector3((0.12 + t) * s, -1.85, 0.75), 0.0, 0.0]], 5)
		part.call("leg_" + side, Vector3(0.75 * s, 1.88, -0.35), l)
		var u := Forge.new(); u.made(0, flesh); u.loft([[Vector3(0, 0, 0), 0.32, 0.32], [Vector3(0.75 * s, 0.35, 0.35), 0.24, 0.24], [Vector3(0.95 * s, 0.75, 0.85), 0.2, 0.2]], 7, true); u.made(0, horn); u.loft([[Vector3(0.95 * s, 0.75, 0.75), 0.17, 0.3], [Vector3(1.0 * s, 0.85, 1.6), 0.11, 0.28], [Vector3(0.85 * s, 0.2, 2.5), 0.06, 0.17], [Vector3(0.7 * s, -0.75, 2.9), 0.0, 0.0]], 6)
		part.call("up_" + side, Vector3(1.05 * s, 2.95, 0.75), u)
		var c := Forge.new(); c.made(0, flesh); c.loft([[Vector3(0, 0, 0), 0.28, 0.28], [Vector3(0.45 * s, -0.45, 0.35), 0.24, 0.24], [Vector3(0.35 * s, -0.55, 0.95), 0.27, 0.25]], 7, true); c.made(0, shell); for q: float in [-1.0, 1.0]: c.loft([[Vector3(0.35 * s, -0.55 + 0.16 * q, 0.9), 0.24, 0.17], [Vector3(0.35 * s, -0.55 + 0.34 * q, 1.35), 0.17, 0.13], [Vector3(0.3 * s, -0.55 + 0.08 * q, 1.85), 0.0, 0.0]], 6)
		part.call("low_" + side, Vector3(1.0 * s, 2.15, 0.85), c)
	return n

func shot(o: Vector3, d: Vector3, big: bool, heavy: bool) -> void:
	if big:
		var b: Array = _beams[0]; for e: Array in _beams: if e[2] < b[2]: b = e
		b[2] = f.clock; b[0].transform = Transform3D(Basis.looking_at(d.normalized()).scaled_local(Vector3(1, 1, d.length())), o + d * 0.5); return
	_tr.set_instance_transform(_ti, Transform3D(Basis(d, Vector3.UP, Vector3.BACK), o)); _tr.set_instance_custom_data(_ti, Color(f.clock, maxf(d.length() / 260.0, 0.03), float(heavy), 0)); _ti = (_ti + 1) % TRACERS

func corpse(p: Vector3) -> void:
	var s := fposmod(_di * 0.618, 1.0); _dead.set_instance_transform(_di, Transform3D(Basis(Vector3.UP, s * TAU) * Basis(Vector3.RIGHT, PI * 0.5), Vector3(p.x, maxf(land.ground(p.x, p.z), p.y - 0.4) + 0.25, p.z))); _dead.set_instance_custom_data(_di, Color(s, 0, 0, 1)); _di = (_di + 1) % DEAD

func draw() -> void:
	var dt := f.clock - _t; _t = f.clock; var w := f.watch; for m in _mats: m.set_shader_parameter("t", f.clock)
	Warriors.time(f.clock); var far := get_viewport().get_camera_3d().global_position.y > Looks.HIGH + 15.0; var nm := "guard_krieg_" + ("far" if far else "near")
	if far == _near: _near = not far; _men.mesh = Art.mesh(nm); Art.dress(nm, _shade, false); _dead.mesh = Art.mesh(nm); Art.dress(nm, _mats[_mats.find(_shade) + 1], false)
	for m in w.men:
		var j := m.i * 4; if m.hp <= 0.0: _men.set_instance_transform(m.i, Looks.AWAY); continue
		var gun: Watch.Gun = null; if m.gun >= 0 and not m.walks: gun = w.las if m.gun == 9 else w.guns[m.gun]
		var p := m.pos; var y := m.yaw; var low := w.low(m); _low[m.i] = move_toward(_low[m.i], float(low), dt * (2.2 if low else 3.5)); var job := 0.0; var kick := 0.0
		if gun and m.gun < 9: y = -gun.yaw; p = gun.pos + Basis(Vector3.UP, y) * Looks.GRIP; p.y = clampf(land.ground(p.x, p.z), p.y, p.y + 0.36); job = 2.0; kick = 0.12 + 0.2 * fposmod(f.clock * 37.0, 1.0) if gun.fires else 0.0
		elif gun: y = -gun.yaw; job = 8.0 if m == w.crew[0] else 0.0; _low[m.i] = maxf(_low[m.i], 0.6 if m != w.crew[0] else 0.0)
		elif not m.walks: kick = 0.49 if m.cool > Garrison.RIFLE_EVERY * 0.75 and w.clock - w.threats[4 + maxi(m.squad, 0)].fired < 1.0 else 0.0
		_men.set_instance_transform(m.i, Transform3D(Basis(Vector3.UP, y), p)); _men.set_instance_custom_data(m.i, Color(fposmod(m.i * 0.618, 1.0), float(m.walks), 0, 0))
		_data[j] = fposmod(_data[j] + (3.0 * dt / 1.96 if m.walks else 0.0), 1.0); _data[j + 1] = 3.0 if m.walks else 0.0; _data[j + 2] = (0.0 if m.walks else 1.0) + floorf(_low[m.i] * 40.0) * 4.0; _data[j + 3] = job + kick
	_tex.update(Image.create_from_data(w.men.size(), 1, false, Image.FORMAT_RGBAF, _data.to_byte_array()))
	for g in w.guns: _mgs[g.n].rotation = Vector3(0, -g.yaw, 0) if g.man and not g.man.walks else Vector3(-0.4, -g.yaw, 0.2) if not g.broken else Vector3(0.7, -g.yaw + 0.8, 1.2)
	if _las: (_las.get_child(0) as Node3D).rotation = Vector3(0, -w.las.yaw, 0) if w.threats[-1].men > 0 else Vector3(0.35, -w.las.yaw, 0.5 if w.las.broken else 0.0)
	for e: Array in _beams: var k: float = 1.0 - (f.clock - e[2]) / 0.45; e[0].visible = k > 0.0; e[1].albedo_color = Color(4.0, 0.45, 0.2) * maxf(k, 0.0)
	for b in f.bodies: if b.node.visible: _body(b, dt)
	_words()

func _body(b: Trial.Body, dt: float) -> void:
	var dead := 0.0 if b.alive else clampf(b.fall / 0.9, 0.0, 1.0); var lie := smoothstep(0.35, 1.0, dead); b.up = move_toward(b.up, float(b.alive and f.clock - b.struck < 0.35), dt * 4.0)
	b.node.transform = Transform3D(Basis(Vector3.UP, b.yaw) * Basis(Vector3.BACK, 1.3 * lie), Vector3(b.pos.x, land.ground(b.pos.x, b.pos.y) + 0.4 * lie, b.pos.y)); var go := clampf(b.speed / 3.0, 0.0, 1.0)
	if b.kind < 3: Warriors.act(b.node, Vector4(b.steps, go, b.up, dead)); return
	var ph := b.steps * TAU; var br := sin(f.clock * 1.4 + b.slot)
	for c: Node3D in b.node.get_children():
		var s := -1.0 if String(c.name).ends_with("l") else 1.0; var kind := String(c.name).left(3); var sw := sin(ph + (0.0 if s < 0.0 else PI)) * go
		match kind:
			"bod": c.position.y = 0.10 * absf(sin(ph)) * go + 0.03 * br; c.rotation = Vector3(0.10 * go, 0, 0.05 * sin(ph) * go)
			"hea": c.rotation = Vector3(0.12 * go - 0.35 * b.up + 0.05 * br, 0.25 * sin(f.clock * 0.6 + b.slot * 2.0) * (1.0 - go), 0)
			"leg": c.rotation.x = -0.55 * sw; c.position.y = 1.88 + 0.22 * maxf(cos(ph + (0.0 if s < 0.0 else PI)), 0.0) * go
			"up_": c.rotation.x = 0.12 * sw - 0.9 * b.up + 0.05 * br + 0.25 * go
			"low": c.rotation.x = -0.18 * sw - 0.5 * b.up - 0.04 * br

# --- the screen: everything works with the mouse

func _screen() -> void:
	ui = CanvasLayer.new(); add_child(ui); var box := VBoxContainer.new(); box.position = Vector2(16, 14); box.add_theme_constant_override("separation", 8); ui.add_child(box)
	info = _text(box, 17); var row := HBoxContainer.new(); box.add_child(row); _text(row, 15).text = "Lascannon stands"
	for k: String in Trial.LAS: _button(row, k, func() -> void: Trial.las_at = k; get_tree().reload_current_scene(), k == Trial.las_at)
	row = HBoxContainer.new(); box.add_child(row); _text(row, 15).text = "The bugs are led"
	for k: String in ["By Warriors", "By nobody"]: _button(row, k, func() -> void: Trial.led = k == "By Warriors"; get_tree().reload_current_scene(), (k == "By Warriors") == Trial.led)
	row = HBoxContainer.new(); box.add_child(row); _button(row, "Again", func() -> void: Trial.round_ += 1; get_tree().reload_current_scene(), false)
	ask = _button(row, "Tell me what they are after", func() -> void: asked = not asked, false); _button(row, "Back to the front", func() -> void: get_tree().change_scene_to_file("res://scenes/front.tscn"), false)
	aim = _text(box, 17); ring = MeshInstance3D.new(); var t := TorusMesh.new(); t.inner_radius = 5.2; t.outer_radius = 5.7; ring.mesh = t; var m := _solid(Color(1.0, 0.75, 0.3), 1.0); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.no_depth_test = true; ring.material_override = m; add_child(ring)

func _text(to: Control, size_: int) -> Label:
	var l := Label.new(); l.add_theme_font_size_override("font_size", size_); l.add_theme_color_override("font_outline_color", Color.BLACK); l.add_theme_constant_override("outline_size", 5); to.add_child(l); return l
func _button(to: Control, what: String, does: Callable, on: bool) -> Button:
	var b := Button.new(); b.text = what; b.focus_mode = Control.FOCUS_NONE; b.add_theme_font_size_override("font_size", 15); if on: b.add_theme_color_override("font_color", Color(1.0, 0.8, 0.35)); b.text = "• " + what
	b.pressed.connect(does); to.add_child(b); return b

func _words() -> void:
	var c := int(f.ended if f.ended >= 0.0 else f.clock); info.text = "%d:%02d   Guardsmen %d of %d   Bugs killed %d%s" % [c / 60, c % 60, f.watch.alive(), f.watch.men.size(), f.horde.killed(), "\nThe trench has fallen" if f.ended >= 0.0 else ""]
	ask.text = "Hide what they are after" if asked else "Tell me what they are after"; aim.visible = asked; ring.visible = asked and f.leaders() > 0 and f.mind.plan != null and f.mind.plan.on >= 0 and f.ended < 0.0
	if asked: aim.text = f.mind.tell() if f.ended < 0.0 else ""; if ring.visible: ring.position = f.watch.threats[f.mind.plan.on].pos
