class_name Works extends Node3D
## What the trenches are lined with and what stands in them, laid along the ground as it was dug. Looks only.
## Pieces from art/works.py: 2 m long, x along the trench, +Z towards the men.

const LONG := 2.0
const RISE := 0.75           # the men's posts are this far above the bottom
var b: Battle
var land: Land
var laid := {}               # piece -> transforms

func setup(battle: Battle, style: String, gun: String, mortar: String, field: String) -> void:
	b = battle; land = b.land
	for l in b.plan.lines.size(): _line(b.plan.lines[l], style, l)
	for n: String in laid: _put(n, laid[n])
	_guns(gun, mortar, field); _stores(b.get_parent())

func _put(n: String, at: Array) -> void:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = Art.mesh(n); mm.instance_count = at.size(); for i in at.size(): mm.set_instance_transform(i, at[i])
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = Art.prop(n); add_child(mi)

func _add(n: String, t: Transform3D) -> void: laid.get_or_add(n, []).append(t)
func _h(p: Vector2) -> float: return land.ground(p.x, p.y)

func _line(raw: PackedVector2Array, style: String, _l: int) -> void:
	var w := PackedVector2Array([raw[0]]); var need := LONG      # a point every 2 m
	for k in range(1, raw.size()):
		var a := raw[k - 1]; var d := a.distance_to(raw[k]); var s := 0.0
		while d - s >= need: s += need; w.append(a.lerp(raw[k], s / d)); need = LONG
		need -= d - s
	for k in w.size() - 1:
		var p := w[k]; var q := w[k + 1]; var t := (q - p) / LONG; var o := Vector2(t.y, -t.x).normalized(); if o.y > 0.0: o = -o
		var g0 := _h(p); var g1 := _h(q); if absf(g1 - g0) > 1.6: continue
		var left := 1.0 if Vector3(t.x, 0, t.y).cross(Vector3.UP).dot(Vector3(o.x, 0, o.y)) < 0.0 else -1.0      # so that x, y, z of a piece stay right-handed
		var front := _side(p, q, o, g0, g1, 0.85, 2.05, style, left, true); _side(p, q, -o, g0, g1, 1.0, 2.05, style, -left, false)
		if front:
			_add("step_" + style, _piece(p + o * 0.25, q + o * 0.25, g0 + RISE, g1 + RISE, Vector3.UP, -o, left)); _add("board", _piece(p - o * 0.72, q - o * 0.72, g0 + 0.06, g1 + 0.06, Vector3.UP, -o, left))

## x from one point to the next, y as given, z towards inward
func _piece(p: Vector2, q: Vector2, y0: float, y1: float, up: Vector3, inward: Vector2, left: float) -> Transform3D:
	var x := Vector3(q.x - p.x, y1 - y0, q.y - p.y) / LONG * left; return Transform3D(Basis(x, up, Vector3(inward.x, 0, inward.y)), Vector3((p.x + q.x) * 0.5, (y0 + y1) * 0.5, (p.y + q.y) * 0.5))

func _side(p: Vector2, q: Vector2, o: Vector2, g0: float, g1: float, foot: float, edge: float, style: String, left: float, lip: bool) -> bool:
	var m := (p + q) * 0.5; var g := (g0 + g1) * 0.5; var top0 := _h(p + o * edge) - g0; var top1 := _h(q + o * edge) - g1; var top := minf(_h(m + o * edge) - g, minf(top0, top1) + 0.3)
	if minf(top0, top1) < 0.55 or top < 0.7: return false      # a way through, or no trench
	var out := 0.0      # no earth may stick out of the wall
	for i in 11:
		var d := lerpf(foot - 0.3, edge, i / 10.0); var wall := top * (d - foot) / (edge - foot)
		for n in 7: var s := lerpf(-0.05, 1.05, n / 6.0); out = maxf(out, _h(p.lerp(q, s) + o * d) - lerpf(g0, g1, s) - wall)
	var f := foot - minf((out + 0.05) * (edge - foot) / top, 0.45); var up := Vector3(o.x * (edge - foot), top, o.y * (edge - foot))
	var x := Vector3(q.x - p.x, g1 - g0, q.y - p.y) / LONG * left; var n := x.cross(up).normalized(); _add("wall_" + style, Transform3D(Basis(x, up * (1.0 + minf(out + 0.05, 0.4) / top * 0.6) / 1.75, n), Vector3(m.x + o.x * f, g, m.y + o.y * f)))
	if lip: _add("lip_" + style, _piece(p + o * (edge + 0.12), q + o * (edge + 0.12), g0 + top0 + 0.05, g1 + top1 + 0.05, Vector3.UP, -o, left))
	return true

func _swap(n: Node3D, piece: String) -> void:
	for c in n.get_children(): if c is MeshInstance3D: c.visible = false
	var mi := MeshInstance3D.new(); mi.mesh = Art.mesh(piece); mi.material_override = Art.prop(piece); n.add_child(mi)

func _guns(gun: String, mortar: String, field: String) -> void:
	for n in b._guns: _swap(n, "mg_" + gun)
	for t in b._field: _swap(t, "field_%s_tube" % field); _swap(t.get_parent(), "field_" + field)
	var at := []; for m in b.plan.mortars: for a: float in [-1.3, 1.3]: at.append(Transform3D(Basis(), Vector3(m.x + a, land.ground(m.x + a, m.z), m.z)))
	_put("mortar_" + mortar, at)

## The plain blocks of front/front.gd, each with the piece that takes its place: size -> [piece, turn and shift]
func _stores(fr: Node) -> void:
	var up := Basis(); var by := {Vector3(1.4, 1.1, 0.7): ["stack", up, 0.0], Vector3(0.8, 0.5, 0.6): ["crate", up, -0.28], Vector3(1.1, 0.75, 0.8): ["crate", Basis.from_scale(Vector3(1.38, 1.8, 1.7)), -0.375], Vector3(1.3, 1.5, 0.5): ["door", up, -0.70], Vector3(0.45, 0.6, 0.45): ["stump", up, 0.0], Vector3(0.12, 1.4, 0.12): ["picket", up, 0.0]}
	for c in fr.get_children():
		if not (c is MultiMeshInstance3D and c.multimesh.mesh is BoxMesh): continue
		var size: Vector3 = c.multimesh.mesh.size
		for k: Vector3 in by:
			if not size.is_equal_approx(k): continue
			var at := []; for i in c.multimesh.instance_count: at.append(c.multimesh.get_instance_transform(i) * Transform3D(by[k][1], Vector3(0, by[k][2], 0)))
			if by[k][0] == "stack": at = at.map(_firm).filter(func(t: Transform3D) -> bool: return t.origin.y > -90.0)
			_put(by[k][0], at); c.visible = false
		if size.is_equal_approx(Vector3(0.05, 0.05, 1.0)):      # wire: three strands each time, the middle one becomes a coil
			var at := []; for i in range(1, c.multimesh.instance_count, 3): at.append(c.multimesh.get_instance_transform(i))
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = _coil(); mm.instance_count = at.size(); for i in at.size(): mm.set_instance_transform(i, at[i])
			var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; var rusty := StandardMaterial3D.new(); rusty.albedo_color = Color(0.050, 0.036, 0.028); rusty.roughness = 0.8; mi.material_override = rusty; add_child(mi); c.material_override = rusty; var x: BoxMesh = c.multimesh.mesh.duplicate(); x.size = Vector3(0.018, 0.018, 1.0); c.multimesh.mesh = x

## A stack of sandbags that would hang over the trench is pushed away from it, until there is ground under it.
func _firm(t: Transform3D) -> Transform3D:
	for d: float in [0.0, 0.3, -0.3, 0.6, -0.6, 0.9, -0.9, 1.3, -1.3]:
		var o := t.origin + t.basis.z.normalized() * d; var low := 1e9; for e: float in [-0.55, 0.0, 0.55]: low = minf(low, _h(Vector2(o.x, o.z) + Vector2(t.basis.x.x, t.basis.x.z) * e))
		if low > t.origin.y - 0.95: return Transform3D(t.basis, Vector3(o.x, minf(t.origin.y, low + 0.45), o.z))
	return Transform3D(t.basis, Vector3(0, -100, 0))

## Barbed wire in loops, 1 m long; it is pulled out to whatever length is needed.
static func _coil() -> ArrayMesh:
	var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES); var turns := 7; var steps := 9; var pt := func(i: float) -> Vector3: var a := i * TAU / steps; return Vector3(cos(a) * 0.36, sin(a) * 0.36 - 0.05, i / (turns * steps) - 0.5)
	for i in turns * steps:
		var a: Vector3 = pt.call(float(i)); var b_: Vector3 = pt.call(i + 1.0); var o := Vector3(a.x, a.y, 0).normalized() * 0.011
		for q: Vector3 in [o, Vector3(0, 0, 0.003)]: s.set_normal(Vector3.UP); for v: Vector3 in [a - q, b_ - q, b_ + q, a - q, b_ + q, a + q]: s.add_vertex(v)
		if i % 3 == 0: for v: Vector3 in [a + o * 5.0, a - o * 5.0, a + Vector3(0, 0.012, 0.004)]: s.add_vertex(v)
	return s.commit()
