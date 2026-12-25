class_name Works extends Node3D
## What the trenches are lined with and what stands in them, laid along the ground as it was dug. Looks only.
## Pieces from art/works.py: 2 m long, x along the trench, +Z towards the men. Far away each has a version of a few triangles.

const LONG := 2.0
const RISE := 0.75           # the men's posts are this far above the bottom
const CELL := 48.0           # m, the pieces are drawn in squares of this size
const NEAR := 75.0           # m from the camera to the middle of a square: from there on the simple versions
const WALK := 0.72           # m behind the middle of a fighting trench: the boards the men walk on
const BAGS := 4.5            # m round a machine gun the walls are of sandbags; elsewhere of planks
const NO_FAR := ["board", "picket", "trestle"]
const NO_SHADOW := ["wall", "step", "boar"]      # the earth behind them throws it already
var b: Battle
var land: Land
var laid := {}               # piece -> transforms
var _aside := {}             # 1 m cell -> how a man who walks there is moved to be on the boards
var _posts := {}             # 4 m cell -> posts

func setup(battle: Battle, gun: String, mortar: String, field: String) -> void:
	b = battle; land = b.land; var plan := b.plan
	for p in b.men.posts: _posts.get_or_add(Vector2i(floori(p.at.x / 4.0), floori(p.at.z / 4.0)), []).append(p)
	var rings := plan.dug.size() - plan.forts.size(); var links := plan.lines.size() + plan.links.size()
	for n in plan.dug.size():
		var fights := n < plan.lines.size() or n >= rings; var broad := 0.0
		if n >= plan.lines.size() and n < links: broad = 0.8 if plan.wide[n - plan.lines.size()] else 0.0
		elif n >= links and n < rings: broad = float((n - links) % 2)
		_line(plan.dug[n], fights, broad)
	for n: String in laid: _put(n, laid[n])
	_guns(gun, mortar, field); _stores(b.get_parent()); _loads()

## How far from where the battle has him a walking man is drawn.
func aside(p: Vector3) -> Vector3: return _aside.get(Vector2i(floori(p.x), floori(p.z)), Vector3.ZERO)

## In squares, so that only what is close is drawn in full.
func _put(n: String, at: Array) -> void: _spread(at, Art.mesh(n), Art.prop(n), 0.0, 0.0 if not (n in NO_FAR or n + "_far" in FAR) else NEAR, not n.left(4) in NO_SHADOW); if n + "_far" in FAR: _spread(at, Art.mesh(n + "_far"), Art.prop(n + "_far"), NEAR, 0.0, false)
const FAR := ["wall_a_far", "wall_b_far", "lip_a_far", "lip_b_far", "step_a_far", "step_b_far", "stack_far", "stump_far", "tent_far", "awning_far"]
func _spread(at: Array, mesh: Mesh, mat: Material, from: float, to: float, shadow: bool) -> void:
	var by := {}; for t: Transform3D in at: by.get_or_add(Vector2i(floori(t.origin.x / CELL), floori(t.origin.z / CELL)), []).append(t)
	for c: Vector2i in by:
		var l: Array = by[c]; var mid := Vector3((c.x + 0.5) * CELL, land.ground((c.x + 0.5) * CELL, (c.y + 0.5) * CELL), (c.y + 0.5) * CELL); var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh; mm.instance_count = l.size()
		for i in l.size(): mm.set_instance_transform(i, Transform3D(l[i].basis, l[i].origin - mid))
		mm.custom_aabb = AABB(Vector3(-CELL * 0.5 - 2, -25, -CELL * 0.5 - 2), Vector3(CELL + 4, 50, CELL + 4))      # the same for near and far, so that one starts where the other ends
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = mat; mi.position = mid; mi.visibility_range_begin = from; mi.visibility_range_end = to
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)

func _add(n: String, t: Transform3D) -> void: laid.get_or_add(n, []).append(t)
func _h(p: Vector2) -> float: return land.ground(p.x, p.y)

func _post(p: Vector2, r: float) -> Garrison.Post:
	var c := Vector2i(floori(p.x / 4.0), floori(p.y / 4.0)); var best: Garrison.Post = null
	for i in [-1, 0, 1]: for j in [-1, 0, 1]: for o: Garrison.Post in _posts.get(c + Vector2i(i, j), []): var d := p.distance_to(Vector2(o.at.x, o.at.z)); if d < r and o.gun < 0 and not o.rest: r = d; best = o
	return best

func _line(raw: PackedVector2Array, fights: bool, broad: float) -> void:
	if raw.size() < 3: return
	var w := PackedVector2Array([raw[0]]); var need := LONG      # a point every 2 m
	for k in range(1, raw.size()):
		var a := raw[k - 1]; var d := a.distance_to(raw[k]); var s := 0.0
		while d - s >= need: s += need; w.append(a.lerp(raw[k], s / maxf(d, 0.001))); need = LONG
		need -= d - s
	var side := PackedVector2Array()      # across the trench at every point, longer in a bend: there the pieces meet
	for k in w.size():
		var u := (w[k] - w[k - 1]).normalized() if k else (w[1] - w[0]).normalized(); var v := (w[k + 1] - w[k]).normalized() if k < w.size() - 1 else u; var t := (u + v).normalized(); side.append(Vector2(t.y, -t.x) / maxf(t.dot(u), 0.7))
	for k in w.size() - 1:
		var p := w[k]; var q := w[k + 1]; var m := (p + q) * 0.5; var a := side[k]; var c := side[k + 1]; var g0 := _h(p); var g1 := _h(q); if absf(g1 - g0) > 1.6: continue
		var post := _post(m, 7.0) if fights else null; var face := Vector2(-sin(post.out), -cos(post.out)) if post else Vector2(0, -1)
		if (a + c).dot(face) < 0.0: a = -a; c = -c
		var bags := false; for g in b.plan.guns: if Vector2(g.pos.x, g.pos.z).distance_to(m) < BAGS: bags = true; break
		for f in b.plan.forts: bags = bags or f.c.distance_to(m) < Defence.RING + 3.0
		var style := "b" if bags else "a"; var deep := b.plan._deep(m)
		var front := _side(p, q, a, c, g0, g1, 0.85 + broad, 2.05 + broad, style, fights); _side(p, q, -a, -c, g0, g1, (1.0 if fights else 0.85) + broad, 2.05 + broad, style, false)
		if not deep: continue
		if fights and (front or _post(m, 1.6) != null):
			_add("step_" + style, _piece(p + a * 0.25, q + c * 0.25, g0 + RISE, g1 + RISE, -a - c)); _add("board", _piece(p - a * WALK, q - c * WALK, g0 + 0.01, g1 + 0.01, -a - c)); _way(p, q, -(a + c).normalized() * WALK)
		else: _add("board", _piece(p, q, g0 + 0.01, g1 + 0.01, a + c)); _way(p, q, Vector2.ZERO)

func _way(p: Vector2, q: Vector2, o: Vector2) -> void:
	for i in 3: for e: Vector2 in [Vector2.ZERO, Vector2(0.6, 0), Vector2(-0.6, 0), Vector2(0, 0.6), Vector2(0, -0.6)]: var s := p.lerp(q, i * 0.5) + e; var c := Vector2i(s.floor()); if e == Vector2.ZERO or not _aside.has(c): _aside[c] = Vector3(o.x, 0.09, o.y)

## x from one point to the other, whichever way round keeps z towards inward.
func _piece(p: Vector2, q: Vector2, y0: float, y1: float, inward: Vector2) -> Transform3D:
	var x := Vector3(q.x - p.x, y1 - y0, q.y - p.y) / LONG; var z := Vector3(-x.z, 0, x.x).normalized(); if z.x * inward.x + z.z * inward.y < 0.0: x = -x; z = -z
	return Transform3D(Basis(x, z.cross(x).normalized(), z), Vector3((p.x + q.x) * 0.5, (y0 + y1) * 0.5, (p.y + q.y) * 0.5))

func _side(p: Vector2, q: Vector2, a: Vector2, c: Vector2, g0: float, g1: float, foot: float, edge: float, style: String, lip: bool) -> bool:
	var m := (p + q) * 0.5; var o := (a + c) * 0.5; var g := (g0 + g1) * 0.5; var top0 := _h(p + a * edge) - g0; var top1 := _h(q + c * edge) - g1; var top := minf(_h(m + o * edge) - g, minf(top0, top1) + 0.3)
	if minf(top0, top1) < 0.55 or top < 0.7: return false      # a way through, or no trench
	var out := 0.0      # no earth may stick out of the wall
	for i in 11:
		var d := lerpf(foot - 0.3, edge, i / 10.0); var wall := top * (d - foot) / (edge - foot)
		for n in 5: var s := n * 0.25; out = maxf(out, _h(p.lerp(q, s) + a.lerp(c, s) * d) - lerpf(g0, g1, s) - wall)
	var back := minf((out + 0.05) * (edge - foot) / top, 0.6); var f := foot - back; var up := Vector3(o.x * (edge - foot), top, o.y * (edge - foot)) * (1.0 + minf(out + 0.05, 0.4) / top * 0.6)
	var x0 := (q + c * f) - (p + a * f); var x1 := (q + c * (edge - back)) - (p + a * (edge - back)); var x2 := x1 if x1.length() > x0.length() else x0      # as long as its longer edge
	var x := Vector3(x2.x, g1 - g0, x2.y) / LONG; if x.cross(up).dot(Vector3(o.x, 0, o.y)) > 0.0: x = -x
	_add("wall_" + style, Transform3D(Basis(x, up / 1.75, x.cross(up).normalized()), Vector3(m.x + o.x * f, g, m.y + o.y * f)))
	if lip: _add("lip_" + style, _piece(p + a * (edge + 0.12), q + c * (edge + 0.12), g0 + top0 + 0.05, g1 + top1 + 0.05, -o))
	return true

func _swap(n: Node3D, piece: String, alone := true) -> void:
	if alone: for c in n.get_children(): if c is MeshInstance3D: c.visible = false
	var mi := MeshInstance3D.new(); mi.mesh = Art.mesh(piece); mi.material_override = Art.prop(piece); n.add_child(mi)

func _guns(gun: String, mortar: String, field: String) -> void:
	for n in b._guns: _swap(n, "mg_" + gun); if gun == "b": _swap(n, "mg_b_stand", false); b.looks._stands.append(n.get_child(-1))
	for t in b._field: _swap(t, "field_%s_tube" % field); _swap(t.get_parent(), "field_" + field)
	var decks := []; var legs := []      # the guns look over the edge, higher than the step: what stands in the air there gets a floor
	for g in b.plan.guns:
		var y := Basis(Vector3.UP, -g.yaw); var top := g.pos.y - 1.10; var gap := 0.0
		for o: Vector3 in [Vector3(0.44, 0, -0.45), Vector3(-0.44, 0, -0.45), Vector3(0, 0, 0.7), Vector3(0, 0.0, 1.32)]: var q := g.pos + y * o; gap = maxf(gap, top - land.ground(q.x, q.z))
		if gap < 0.12: continue
		decks.append(Transform3D(y, Vector3(g.pos.x, top, g.pos.z)))
		for z: float in [-0.5, 0.75, 1.6]:
			var low := top; for x: float in [-0.93, 0.93]: var q := g.pos + y * Vector3(x, 0, z); low = minf(low, land.ground(q.x, q.z))
			if top - 0.2 - low > 0.05: legs.append(Transform3D(y * Basis.from_scale(Vector3(1, top - 0.2 - low + 0.1, 1)), g.pos + y * Vector3(0, -1.30, z)))
	_put("deck", decks); _put("trestle", legs)
	var at := []; for m in b.plan.mortars: for a: float in [-1.3, 1.3]: at.append(Transform3D(Basis(), Vector3(m.x + a, land.ground(m.x + a, m.z), m.z)))
	_put("mortar_" + mortar, at)

## The plain blocks of front/front.gd, each with the piece that takes its place: size -> [piece, turn and shift]
func _stores(fr: Node) -> void:
	var up := Basis(); var by := {Vector3(1.4, 1.1, 0.7): ["stack", up, 0.0], Vector3(0.8, 0.5, 0.6): ["crate", up, -0.28], Vector3(1.1, 0.75, 0.8): ["crate", Basis.from_scale(Vector3(1.38, 1.8, 1.7)), -0.375], Vector3(1.3, 1.5, 0.5): ["door", up, -0.70], Vector3(4.2, 0.28, 4.6): ["roof", up, 0.0], Vector3(0.45, 0.6, 0.45): ["stump", up, 0.0], Vector3(0.12, 1.4, 0.12): ["picket", up, 0.0], Vector3(6.0, 0.08, 4.6): ["awning", up, 0.0]}
	for c in fr.get_children():
		if c is MultiMeshInstance3D and c.multimesh.mesh is PrismMesh: var at := []; for i in c.multimesh.instance_count: at.append(c.multimesh.get_instance_transform(i) * Transform3D(Basis(), Vector3(0, -1.3, 0))); _put("tent", at); c.visible = false
		if not (c is MultiMeshInstance3D and c.multimesh.mesh is BoxMesh): continue
		var size: Vector3 = c.multimesh.mesh.size
		for k: Vector3 in by:
			if not size.is_equal_approx(k): continue
			var at := []; for i in c.multimesh.instance_count: at.append(c.multimesh.get_instance_transform(i) * Transform3D(by[k][1], Vector3(0, by[k][2], 0)))
			if by[k][0] == "stack": at = at.map(_firm).filter(func(t: Transform3D) -> bool: return t.origin.y > -90.0)
			if by[k][0] == "stump": at = at.filter(func(t: Transform3D) -> bool: return not _in_pit(t.origin)).map(_rooted)
			_put(by[k][0], at); c.visible = false
			if by[k][0] == "picket": _spread(at, c.multimesh.mesh, c.material_override, NEAR, 0.0, false)
		if size.is_equal_approx(Vector3(0.05, 0.05, 1.0)):      # wire: three strands each time, the middle one becomes a coil
			var all := []; var coils := []; for i in c.multimesh.instance_count: all.append(c.multimesh.get_instance_transform(i)); if i % 3 == 1: coils.append(all[-1])
			var rusty := StandardMaterial3D.new(); rusty.albedo_color = Color(0.050, 0.036, 0.028); rusty.roughness = 0.8; var x := BoxMesh.new(); x.size = Vector3(0.018, 0.018, 1.0)
			_spread(coils, _coil(), rusty, 0.0, NEAR, true); _spread(all, x, rusty, 0.0, NEAR, false); _spread(all, c.multimesh.mesh, c.material_override, NEAR, 0.0, false); c.visible = false

## Pits were dug where trees had been: no stumps left in them.
func _in_pit(p: Vector3) -> bool: return b.plan.fort_at(Vector2(p.x, p.z)) != null or b.plan.mortars.any(func(m) -> bool: return Vector2(p.x - m.x, p.z - m.z).length() < 6.0) or b.plan.artillery.any(func(m) -> bool: return Vector2(p.x - m.x, p.z - m.z).length() < 6.0)

## On a slope a stump goes down to its lower side.
func _rooted(t: Transform3D) -> Transform3D:
	var low := t.origin.y - 0.2; for d: Vector2 in [Vector2(0.22, 0), Vector2(-0.22, 0), Vector2(0, 0.22), Vector2(0, -0.22)]: low = minf(low, _h(Vector2(t.origin.x, t.origin.z) + d))
	return Transform3D(t.basis, Vector3(t.origin.x, low + 0.2, t.origin.z))

## What carriers have on their backs: the same crate, as big as the box it takes the place of.
func _loads() -> void:
	for w: Array in [[b._load, Vector3(0.775, 1.0, 0.8), -0.21], [b._heap, Vector3(1.38, 1.8, 1.7), -0.375]]:
		var s := SurfaceTool.new(); s.append_from(Art.mesh("crate"), 0, Transform3D(Basis.from_scale(w[1]), Vector3(0, w[2], 0))); w[0].mesh = s.commit()
		for c in b.get_children(): if c is MultiMeshInstance3D and c.multimesh == w[0]: c.material_override = Art.prop("crate")

## The crates beside the machine guns stand on the platform, to the right of the gun, not under it. The battle says how many there are, four times a second.
func heaps() -> void:
	if Engine.get_process_frames() % 15: return
	var men := b.men; var first := b._heaps.size()
	for g in b.plan.guns.size(): for a in 2:
		if men.ammo[g] <= a * men.belt * 0.5 or men.carry[g] > 0.0: continue
		var u := b.plan.guns[g]; var y := Basis(Vector3.UP, -u.yaw); b._heap.set_instance_transform(first + g * 2 + a, Transform3D(y * Basis(Vector3.UP, PI * 0.5) * Basis.from_scale(Vector3(0.42, 0.5, 0.40)), u.pos + y * Vector3(0.84, -1.10 + 0.19 + 0.38 * a, 0.02)))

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
