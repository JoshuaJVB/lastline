class_name ScarpShow extends Works
## What the Guard on the cliff wall looks like: trenches, guns, men, shots and shells. Reads the battle, never changes it.

const TRACERS := 1500
const DEAD := 1000
const BURSTS := 160
var f: Scarp
var _men: MultiMesh
var _dead: MultiMesh
var _tr: MultiMesh
var _bl: MultiMesh
var _ti := 0
var _di := 0
var _bi := 0
var _data := PackedFloat32Array()
var _low := PackedFloat32Array()
var _tex: ImageTexture
var _shade: ShaderMaterial
var _shade2: ShaderMaterial
var _near := true
var _mgs: Array[Node3D] = []
var tubes: Array[Node3D] = []        # the field guns' barrels, which kick back
var _light: Array[OmniLight3D] = []
var _t := 0.0

func _multi(mesh: Mesh, count: int, m: ShaderMaterial) -> MultiMesh:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = mesh; mm.instance_count = count; mm.custom_aabb = AABB(Vector3(-600, -60, -600), Vector3(1200, 330, 1700))
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = m; add_child(mi); f._mats.append(m); return mm

func start(s: Scarp) -> void:
	f = s; land = f.land; var n := f.men.men.size(); _data.resize(n * 4); _low.resize(n); _tex = ImageTexture.create_from_image(_img())
	_shade = ShaderMaterial.new(); Art.dress("guard_krieg_near", _shade, false); _shade.set_shader_parameter("feet", _tex); _shade.set_shader_parameter("has_feet", true); _men = _multi(Art.mesh("guard_krieg_near"), n, _shade)
	_shade2 = ShaderMaterial.new(); Art.dress("guard_krieg_near", _shade2, false); _dead = _multi(Art.mesh("guard_krieg_near"), DEAD, _shade2); for i in DEAD: _dead.set_instance_transform(i, Looks.AWAY)
	_tr = _multi(Shapes.quad(0, -1), TRACERS, Shapes.mat("res://shaders/round.gdshader")); for i in TRACERS: _tr.set_instance_custom_data(i, Color(-100, 1, 0, 0))
	_bl = _multi(Shapes.quad(-1, -1), BURSTS, Shapes.mat("res://shaders/blast.gdshader")); for i in BURSTS: _bl.set_instance_custom_data(i, Color(-1000, 0, 0, 1))
	for i in 8: var o := OmniLight3D.new(); o.light_color = Color(1.0, 0.55, 0.2); o.omni_range = 30; o.light_energy = 0; add_child(o); _light.append(o)
	for t in f.plan.trenches: _trench(t)
	for m: String in laid: _put(m, laid[m])
	_stand()

func _img() -> Image: return Image.create_from_data(_data.size() / 4, 1, false, Image.FORMAT_RGBAF, _data.to_byte_array())

func _trench(t: Holdings.Ditch) -> void:
	var w := t.pts
	for k in w.size() - 1:
		var p := w[k]; var q := w[k + 1]; var u := (q - p).normalized(); var a := t.out[k] / maxf(t.out[k].dot(Vector2(u.y, -u.x)), 0.7); var c := t.out[k + 1] / maxf(t.out[k + 1].dot(Vector2(u.y, -u.x)), 0.7); var g0 := _h(p); var g1 := _h(q); var m := (p + q) * 0.5
		var s := "b" if f.plan.guns.any(func(g: Holdings.Gun) -> bool: return Vector2(g.pos.x, g.pos.z).distance_to(m) < BAGS) else "a"
		_side(p, q, a, c, g0, g1, 0.85, 2.05, s, true); _side(p, q, -a, -c, g0, g1, 1.0, 2.05, s, false)
		_add("step_" + s, _piece(p + a * 0.25, q + c * 0.25, g0 + RISE, g1 + RISE, -a - c)); _add("board", _piece(p - a * WALK, q - c * WALK, g0 + 0.01, g1 + 0.01, -a - c))

func _stand() -> void:
	var decks := []; var legs := []
	for g in f.plan.guns:
		var n := Node3D.new(); n.position = g.pos; add_child(n); _swap(n, "mg_b"); _mgs.append(n); var s := Node3D.new(); s.position = g.pos; s.rotation.y = -g.face; add_child(s); _swap(s, "mg_b_stand")
		var y := Basis(Vector3.UP, -g.face); var top := g.pos.y - 1.10; var gap := 0.0      # the gunner stands higher than the step: what is in the air there gets a floor, as in works.gd
		for o: Vector3 in [Vector3(0.44, 0, -0.45), Vector3(-0.44, 0, -0.45), Vector3(0, 0, 0.7), Vector3(0, 0, 1.32)]: var q := g.pos + y * o; gap = maxf(gap, top - land.ground(q.x, q.z))
		if gap < 0.12: continue
		decks.append(Transform3D(y, Vector3(g.pos.x, top, g.pos.z)))
		for z: float in [-0.5, 0.75, 1.6]:
			var low := top; for x: float in [-0.93, 0.93]: var q := g.pos + y * Vector3(x, 0, z); low = minf(low, land.ground(q.x, q.z))
			if top - 0.2 - low > 0.05: legs.append(Transform3D(y * Basis.from_scale(Vector3(1, top - 0.2 - low + 0.1, 1)), g.pos + y * Vector3(0, -1.30, z)))
	_put("deck", decks); _put("trestle", legs); var at := []
	for m in f.plan.mortars: for a: float in [-1.3, 1.3]: at.append(Transform3D(Basis(), Vector3(m.x + a, land.ground(m.x + a, m.z), m.z)))
	_put("mortar_b", at)
	for p in f.plan.field: var n := Node3D.new(); n.position = p; add_child(n); _swap(n, "field_b"); var t := Node3D.new(); t.position = Vector3(0, 1.5, 0); t.rotation.x = 0.5; n.add_child(t); _swap(t, "field_b_tube"); tubes.append(t)

func shot(o: Vector3, d: Vector3, heavy: bool) -> void:
	_tr.set_instance_transform(_ti, Transform3D(Basis(d, Vector3.UP, Vector3.BACK), o)); _tr.set_instance_custom_data(_ti, Color(f.clock, maxf(d.length() / 260.0, 0.03), float(heavy), 0)); _ti = (_ti + 1) % TRACERS

func burst(p: Vector3, size_: float, dark: float, light: bool) -> void:
	_bl.set_instance_transform(_bi, Transform3D(Basis(), p)); _bl.set_instance_custom_data(_bi, Color(f.clock, size_, fposmod(_bi * 0.618, 1.0), dark)); _bi = (_bi + 1) % BURSTS; if not light: return
	var best := _light[0]; for l in _light: if l.light_energy < best.light_energy: best = l
	best.position = p + Vector3(0, 4, 0); best.light_energy = 12.0

func corpse(p: Vector3) -> void:
	var s := fposmod(_di * 0.618, 1.0); _dead.set_instance_transform(_di, Transform3D(Basis(Vector3.UP, s * TAU) * Basis(Vector3.RIGHT, PI * 0.5), Vector3(p.x, maxf(land.ground(p.x, p.z), p.y - 0.4) + 0.25, p.z))); _dead.set_instance_custom_data(_di, Color(s, 0, 0, 1)); _di = (_di + 1) % DEAD

func draw() -> void:
	var dt := f.clock - _t; _t = f.clock; var h := f.men
	for l in _light: l.light_energy *= exp(-7.0 * dt)
	for t in tubes: t.position.z = move_toward(t.position.z, 0.0, 1.2 * dt)
	var c := get_viewport().get_camera_3d().global_position; var far := c.y - land.ground(clampf(c.x, -440, 440), clampf(c.z, -490, 930)) > Looks.HIGH; var nm := "guard_krieg_" + ("far" if far else "near")
	if far == _near: _near = not far; for e: Array in [[_men, _shade], [_dead, _shade2]]: e[0].mesh = Art.mesh(nm); Art.dress(nm, e[1], false)
	for m in h.men:
		var j := m.i * 4; if m.hp <= 0.0: _men.set_instance_transform(m.i, Looks.AWAY); continue
		var p := m.pos; var y := m.yaw; var goes := (m.state == Holders.GO or m.state == Holders.LEAVE) and m.wait <= 0.0; var low := h.low(m) and not goes; _low[m.i] = move_toward(_low[m.i], float(low), dt * (2.2 if low else 3.5)); var job := 0.0; var kick := 0.0; var fresh := h.clock - m.up
		var g := m.post.gun if m.post and m.state == Holders.POST else -1
		if g >= 0: y = -h.gun_yaw[g]; p = f.plan.guns[g].pos + Basis(Vector3.UP, y) * Looks.GRIP; p.y = clampf(land.ground(p.x, p.z), p.y, p.y + 0.36); job = 2.0; kick = 0.12 + 0.2 * fposmod(f.clock * 37.0 + g * 0.61, 1.0) if h.fires[g] else 0.0
		elif not goes: kick = maxf(0.49 - fresh * 4.0, 0.0)
		_men.set_instance_transform(m.i, Transform3D(Basis(Vector3.UP, y), p)); _men.set_instance_custom_data(m.i, Color(fposmod(m.i * 0.618, 1.0), float(goes), 0, 0))
		_data[j] = fposmod(_data[j] + (Garrison.RUN * dt / 2.6 if goes else 0.0), 1.0); _data[j + 1] = Garrison.RUN if goes else 0.0; _data[j + 2] = (0.0 if goes or m.state == Holders.SERVE and fresh > 3.0 else 1.0) + floorf(_low[m.i] * 40.0) * 4.0; _data[j + 3] = job + kick
	_tex.update(_img())
	for g in f.plan.guns: _mgs[g.n].rotation = Vector3(0, -h.gun_yaw[g.n], 0) if g.post.man and g.post.man.state == Holders.POST else Vector3(-0.4, -g.face, 0.2)
