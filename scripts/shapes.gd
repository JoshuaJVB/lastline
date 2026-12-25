class_name Shapes
## Greybox figures built in code: few triangles each, because the tide draws them by the hundred thousand.

static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	st.set_normal((c - a).cross(b - a).normalized())
	for v in [a, b, c]:
		st.set_color(col)
		st.add_vertex(v)

static func _octa(st: SurfaceTool, c: Vector3, r: Vector3, tilt: float, col: Color) -> void:
	var b := Basis(Vector3.RIGHT, tilt)
	var p := [Vector3(r.x, 0, 0), Vector3(0, r.y, 0), Vector3(0, 0, r.z)]
	for i in 8:
		var s := Vector3(1 if i & 1 else -1, 1 if i & 2 else -1, 1 if i & 4 else -1)
		var x: Vector3 = c + b * (p[0] * s.x)
		var y: Vector3 = c + b * (p[1] * s.y)
		var z: Vector3 = c + b * (p[2] * s.z)
		if s.x * s.y * s.z > 0: _tri(st, x, z, y, col)
		else: _tri(st, x, y, z, col)

static func box(st: SurfaceTool, c: Vector3, s: Vector3, col: Color) -> void:
	var h := s * 0.5
	for ax in 3:
		for sg in [-1.0, 1.0]:
			var n := Vector3.ZERO; n[ax] = sg
			var u := Vector3.ZERO; u[(ax + 1) % 3] = 1.0
			var v := n.cross(u)
			var o := c + n * h
			var a := o - u * h - v * h
			var b := o + u * h - v * h
			var d := o + u * h + v * h
			var e := o - u * h + v * h
			_tri(st, a, d, b, col); _tri(st, a, e, d, col)

## Hunched, scythe-armed runner, facing +Z. Colour channels are part ids (see xeno.gdshader).
static func xeno() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var shell := Color(1, 0.5, 0); var flesh := Color(0, 0.5, 0); var claw := Color(0, 0.5, 1)
	_octa(st, Vector3(0, 0.95, 0), Vector3(0.34, 0.36, 0.85), -0.25, shell)
	_octa(st, Vector3(0, 1.22, 0.85), Vector3(0.19, 0.20, 0.46), 0.25, shell)
	for s: float in [-1.0, 1.0]:
		_tri(st, Vector3(0.26 * s, 1.40, 0.55), Vector3(0.38 * s, 1.68, 0.80), Vector3(0.32 * s, 0.85, 1.45), claw)
		var l := Color(0, 0.5 + 0.5 * s, 0)
		_tri(st, Vector3(0.18 * s, 1.0, -0.25), Vector3(0.30 * s, 0.85, 0.15), Vector3(0.40 * s, 0.0, -0.05), l)
		var l2 := Color(0, 0.5 - 0.5 * s, 0)
		_tri(st, Vector3(0.18 * s, 1.0, 0.35), Vector3(0.30 * s, 0.9, 0.60), Vector3(0.48 * s, 0.0, 0.70), l2)
	_tri(st, Vector3(-0.12, 0.95, -0.7), Vector3(0.12, 0.95, -0.7), Vector3(0, 0.75, -1.7), flesh)
	return st.commit()

## Guardsman, 1.8 m, facing -Z (toward the enemy). UV.x marks the legs, which bend at the knee (guard.gdshader).
static func guard() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cloth := Color(0.34, 0.30, 0.20); var armour := Color(0.20, 0.26, 0.17)
	for s: float in [-1.0, 1.0]:
		st.set_uv(Vector2(1.5 + 0.5 * s, 0)); box(st, Vector3(0.12 * s, 0.645, 0), Vector3(0.18, 0.39, 0.22), cloth); box(st, Vector3(0.12 * s, 0.224, 0), Vector3(0.175, 0.448, 0.21), cloth)
	st.set_uv(Vector2.ZERO)
	box(st, Vector3(0, 1.13, 0), Vector3(0.50, 0.60, 0.32), armour)
	box(st, Vector3(0, 1.16, 0.25), Vector3(0.34, 0.42, 0.20), cloth)
	box(st, Vector3(0, 1.56, 0), Vector3(0.20, 0.22, 0.22), Color(0.62, 0.45, 0.34))
	box(st, Vector3(0, 1.70, 0), Vector3(0.31, 0.16, 0.34), armour)
	box(st, Vector3(0.05, 1.28, -0.42), Vector3(0.44, 0.12, 0.42), cloth)
	box(st, Vector3(0.12, 1.36, -0.60), Vector3(0.07, 0.12, 0.95), Color(0.07, 0.07, 0.07))
	return st.commit()

## Space Marine, 2.4 m, facing -Z: huge shoulders, backpack, boltgun. Legs are separate so they can swing.
static func marine_body() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var blue := Color(0.13, 0.30, 0.82); var dark := Color(0.08, 0.16, 0.45); var gold := Color(0.85, 0.62, 0.18); var gun := Color(0.06, 0.06, 0.07)
	box(st, Vector3(0, 1.62, 0), Vector3(0.92, 0.72, 0.62), blue)
	box(st, Vector3(0, 1.66, -0.33), Vector3(0.50, 0.18, 0.06), gold)
	box(st, Vector3(0, 1.17, 0), Vector3(0.66, 0.28, 0.46), dark)
	box(st, Vector3(0, 2.17, -0.04), Vector3(0.34, 0.38, 0.40), blue)
	box(st, Vector3(0, 2.20, -0.26), Vector3(0.26, 0.07, 0.05), Color(1.0, 0.15, 0.08))
	box(st, Vector3(0, 1.80, 0.46), Vector3(0.78, 0.70, 0.36), dark)
	for s: float in [-1.0, 1.0]:
		box(st, Vector3(0.66 * s, 1.93, 0), Vector3(0.52, 0.46, 0.68), blue)
		box(st, Vector3(0.66 * s, 1.68, 0), Vector3(0.56, 0.08, 0.72), gold)
		box(st, Vector3(0.34 * s, 2.12, 0.50), Vector3(0.24, 0.24, 0.30), dark)
	box(st, Vector3(0.62, 1.48, -0.30), Vector3(0.26, 0.28, 0.66), blue)
	box(st, Vector3(-0.30, 1.48, -0.55), Vector3(0.70, 0.24, 0.26), blue)
	box(st, Vector3(0.38, 1.60, -0.78), Vector3(0.18, 0.32, 1.05), gun)
	box(st, Vector3(0.38, 1.38, -0.72), Vector3(0.13, 0.30, 0.20), gun)
	return st.commit()

static func marine_leg() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	box(st, Vector3(0, -0.28, 0), Vector3(0.38, 0.55, 0.44), Color(0.13, 0.30, 0.82))
	box(st, Vector3(0, -0.74, 0), Vector3(0.44, 0.50, 0.50), Color(0.13, 0.30, 0.82))
	box(st, Vector3(0, -0.98, -0.08), Vector3(0.46, 0.14, 0.68), Color(0.08, 0.16, 0.45))
	return st.commit()

## Synapse creatures, facing +Z. Placeholders: tall crested Warrior, floating big-headed Zoanthrope, winged Tyrant.
static func synapse(kind: int) -> Node3D:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bone := Color(0.62, 0.54, 0.44); var shell := Color(0.26, 0.05, 0.34); var glow := Color(1, 1, 1)
	var k: float = [1.7, 1.5, 2.7][kind]
	if kind == 1:
		_octa(st, Vector3(0, 1.9, 0.3) * k, Vector3(0.75, 0.62, 1.1) * k, 0.15, shell); _octa(st, Vector3(0, 0.9, -0.3) * k, Vector3(0.35, 0.95, 0.4) * k, 0.3, bone)
		_tri(st, Vector3(-0.25, 0.4, -0.4) * k, Vector3(0.25, 0.4, -0.4) * k, Vector3(0, -0.9, -1.3) * k, bone)
	else:
		_octa(st, Vector3(0, 1.75, 0) * k, Vector3(0.55, 0.75, 0.5) * k, 0.35, shell); _octa(st, Vector3(0, 2.6, 0.45) * k, Vector3(0.26, 0.28, 0.6) * k, 0.1, bone)
		_octa(st, Vector3(0, 3.0, -0.05) * k, Vector3(0.38, 0.2, 0.7) * k, 0.5, shell)
		for s: float in [-1.0, 1.0]:
			_octa(st, Vector3(0.35 * s, 0.65, 0) * k, Vector3(0.18, 0.72, 0.25) * k, -0.1, bone)
			_tri(st, Vector3(0.45 * s, 2.2, 0.1) * k, Vector3(0.95 * s, 2.9, 0.5) * k, Vector3(0.7 * s, 1.2, 1.9) * k, bone)
			_tri(st, Vector3(0.45 * s, 1.8, 0.1) * k, Vector3(0.9 * s, 1.6, 0.6) * k, Vector3(0.45 * s, 0.9, 1.4) * k, bone)
			if kind == 2: _tri(st, Vector3(0.2 * s, 2.3, -0.3) * k, Vector3(1.8 * s, 3.7, -0.9) * k, Vector3(1.6 * s, 1.5, -1.0) * k, shell)
		_tri(st, Vector3(-0.2, 1.2, -0.3) * k, Vector3(0.2, 1.2, -0.3) * k, Vector3(0, 0.3, -2.0) * k, shell)
	var mi := MeshInstance3D.new(); mi.mesh = st.commit()
	var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.roughness = 0.5
	m.emission_enabled = true; m.emission = Color(0.45, 0.12, 0.7); m.emission_energy_multiplier = 0.5; mi.material_override = m
	var n := Node3D.new(); n.add_child(mi)
	var l := OmniLight3D.new(); l.light_color = Color(0.7, 0.3, 1.0); l.omni_range = 16.0; l.light_energy = 5.0; l.position.y = 7.0; l.shadow_enabled = false; n.add_child(l)
	return n

static func quad(x0: float, y0: float) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v in [Vector3(x0, y0, 0), Vector3(1, y0, 0), Vector3(1, 1, 0), Vector3(x0, y0, 0), Vector3(1, 1, 0), Vector3(x0, 1, 0)]:
		st.add_vertex(v)
	return st.commit()

static func mat(path: String) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load(path); return m
