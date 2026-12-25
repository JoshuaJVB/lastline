class_name Forge
## Low-triangle shapes for the figures, built in code. UV = what moves it (part, how far along), UV2 = what it is made of, see the shaders.

var st := SurfaceTool.new()
var tris := 0
var _p := Vector2.ZERO
var _m := Vector2.ZERO
var _c := Color.WHITE
func _init() -> void: st.begin(Mesh.PRIMITIVE_TRIANGLES)
func done() -> ArrayMesh: return st.commit()
func part(id: float, along := 0.0) -> Forge: _p = Vector2(id, along); return self
func made(of: float, c := Color.WHITE, shade := 1.0) -> Forge: _m = Vector2(of, shade); _c = c; return self

## ns: normals, or empty for flat. al: UV.y of each corner, or empty.
func tri(v: Array, out: Vector3, ns := [], al := []) -> void:
	var n: Vector3 = (v[2] - v[0]).cross(v[1] - v[0]); if n.length_squared() < 1e-10: return
	var idx := [0, 1, 2]; if n.dot(out) < 0.0: idx = [0, 2, 1]; n = -n
	n = n.normalized(); tris += 1
	for i: int in idx: st.set_normal(ns[i] if ns.size() else n); st.set_color(_c); st.set_uv(Vector2(_p.x, al[i] if al.size() else _p.y)); st.set_uv2(_m); st.add_vertex(v[i])

## A tube through rings [centre, half width, half height, (along)]. Width goes along x. A ring of size 0 is a point.
func loft(rings: Array, sides: int, smooth := false, ends := 3, spin := 0.5) -> void:
	var pts := []; var mids := []; var al := []
	for i in rings.size():
		var d: Vector3 = (rings[mini(i + 1, rings.size() - 1)][0] - rings[maxi(i - 1, 0)][0]).normalized(); var x := (Vector3.RIGHT - d * d.x)
		x = x.normalized() if x.length() > 0.1 else Vector3.UP; var y := x.cross(d).normalized(); var r := []
		for s in sides: var a := TAU * (s + spin) / sides; r.append(rings[i][0] + x * cos(a) * rings[i][1] + y * sin(a) * rings[i][2])
		pts.append(r); mids.append(rings[i][0]); al.append(rings[i][3] if rings[i].size() > 3 else _p.y)
	for i in rings.size() - 1:
		for s in sides:
			var t := (s + 1) % sides; var a: Vector3 = pts[i][s]; var b: Vector3 = pts[i][t]; var c: Vector3 = pts[i + 1][t]; var e: Vector3 = pts[i + 1][s]
			var out: Vector3 = (a + b + c + e) * 0.25 - (mids[i] + mids[i + 1]) * 0.5
			var ns := [(a - mids[i]).normalized(), (b - mids[i]).normalized(), (c - mids[i + 1]).normalized(), (e - mids[i + 1]).normalized()] if smooth else []
			tri([a, b, c], out, [ns[0], ns[1], ns[2]] if smooth else [], [al[i], al[i], al[i + 1]]); tri([a, c, e], out, [ns[0], ns[2], ns[3]] if smooth else [], [al[i], al[i + 1], al[i + 1]])
	for e in 2:
		if not ends & (1 << e): continue
		var i: int = 0 if e == 0 else rings.size() - 1; if rings[i][1] <= 0.0: continue
		var out: Vector3 = mids[i] - mids[1 if e == 0 else i - 1]
		for s in range(1, sides - 1): tri([pts[i][0], pts[i][s], pts[i][s + 1]], out, [], [al[i], al[i], al[i]])

func box(c: Vector3, s: Vector3, top := 1.0) -> void:
	loft([[c - Vector3(0, s.y * 0.5, 0), s.x * 0.7071, s.z * 0.7071], [c + Vector3(0, s.y * 0.5, 0), s.x * 0.7071 * top, s.z * 0.7071 * top]], 4)
## A plate with a ridge: front point, two sides, back point; the ridge stands up. 4 triangles, seen from outside only at its edge.
func plate(front: Vector3, back: Vector3, wide: float, drop: float, high: float) -> void:
	var m := front.lerp(back, 0.45); var top := m + Vector3(0, high, 0)
	for s: float in [-1.0, 1.0]:
		var side := m + Vector3(wide * s, -drop, 0); tri([front, side, top], Vector3(s, 1, 0.3)); tri([top, side, back], Vector3(s, 1, -0.3))
