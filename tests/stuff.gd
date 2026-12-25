extends Node3D
## Trench pieces, guns and stores (art/works.py) in the battle's own light.  --shot=mg|mortar|field|trench|stores|<piece>,<piece>  -> _scratch/stuff_*.jpg
var cam: Camera3D
var clock := 0.0
func arg(n: String, def: String) -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--" + n + "="): return a.split("=", true, 1)[1]
	return def
func piece(n: String, at: Transform3D, under: Node3D = self) -> MeshInstance3D: var mi := MeshInstance3D.new(); mi.mesh = Art.mesh(n); mi.material_override = Art.prop(n); mi.transform = at; under.add_child(mi); return mi
func label(s: String, p: Vector3, size := 0.0035) -> void: var l := Label3D.new(); l.text = s; l.font_size = 40; l.pixel_size = size; l.position = p; l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.outline_size = 10; add_child(l)
## men: [transform, job, low, progress, aim]
func men(rows: Array) -> void:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = Art.mesh("guard_krieg_near"); mm.instance_count = rows.size(); var m := ShaderMaterial.new(); Art.dress("guard_krieg_near", m, false); var d := PackedFloat32Array()
	for i in rows.size(): var r: Array = rows[i]; mm.set_instance_transform(i, r[0]); mm.set_instance_custom_data(i, Color(fposmod(i * 0.618 + 0.2, 1.0), 0, 0, 0)); d.append_array([0.0, r[3], r[4] + 4.0 * floorf(r[2] * 40.0), r[1]])
	m.set_shader_parameter("feet", ImageTexture.create_from_image(Image.create_from_data(rows.size(), 1, false, Image.FORMAT_RGBAF, d.to_byte_array()))); m.set_shader_parameter("has_feet", true)
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = m; add_child(mi)
func snap(n: String) -> void:
	for i in 4: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_jpg("res://_scratch/stuff_%s.jpg" % n, 0.9)
func _ready() -> void:
	Main.sky(self, true); cam = Camera3D.new(); add_child(cam); cam.far = 3000; cam.near = 0.05
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(600, 600); g.mesh = pm; var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.36, 0.30, 0.25); gm.roughness = 1.0; g.material_override = gm; add_child(g); var keep := get_children()
	for shot in arg("shot", "mg").split(","):
		for c in get_children(): if not c in keep: c.free()
		cam.fov = 32; var back := Basis(Vector3.UP, 0.62)      # the camera is on the enemy's side, where the sun is
		match shot:
			"mg", "mgback":
				var b := Basis(Vector3.UP, 0.75 if shot == "mg" else 2.5)
				for i in 3: var n: String = "mg_" + "abc"[i]; var x := Transform3D(b, Vector3(2.6 - i * 2.6, 1.1, 0)); piece(n, x); men([[x * Transform3D(Basis(), Vector3(0, -1.19 + 0.09, 1.32)), 2.0, 0.25, 0.0, 1.0]]); label("Machine gun %s\n%d triangles" % ["ABC"[i], Art.tris(n)], Vector3(2.6 - i * 2.6, 2.25, 0))
				cam.look_at_from_position(Vector3(0, 2.0, -8.2), Vector3(0, 1.0, 0))
			"mortar":
				for i in 2: var n: String = "mortar_" + "ab"[i]; var x := Transform3D(Basis(Vector3.UP, -0.9), Vector3(1.6 - i * 3.2, 0, 0)); piece(n, x); men([[x * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0.60, 0, -0.42)), 6.0, 0.0, 1.0, 0.0]]); label("Mortar %s\n%d triangles" % ["AB"[i], Art.tris(n)], Vector3(1.6 - i * 3.2, 2.35, 0))
				cam.look_at_from_position(Vector3(0, 1.9, -6.8), Vector3(0, 1.05, 0))
			"field", "fieldback":
				var b := Basis(Vector3.UP, 0.85 if shot == "field" else 2.4)
				for i in 2:
					var n: String = "field_" + "ab"[i]; var x := Transform3D(b, Vector3(3.6 - i * 7.2, 0, 0)); piece(n, x); piece(n + "_tube", x * Transform3D(Basis(Vector3.RIGHT, 0.32), Vector3(0, 1.5, 0))); label("Field gun %s\n%d triangles" % ["AB"[i], Art.tris(n) + Art.tris(n + "_tube")], Vector3(3.6 - i * 7.2, 3.4, 0), 0.006)
					men([[x * Transform3D(Basis(), Vector3(-0.62, 0, 1.35)), 8.0, 1.0, 0.0, 0.0], [x * Transform3D(Basis(Vector3.UP, 0.9), Vector3(1.75, 0, 1.5)), 7.0, 0.3, 0.0, 0.0]])
				cam.look_at_from_position(Vector3(0, 3.4, -15.0), Vector3(0, 1.4, 0))
			"stores": var k := 0; for n: String in ["crate", "shells", "door", "board"]: piece(n, Transform3D(Basis(Vector3.UP, PI + 0.5), Vector3(2.8 - k * 1.9, 0, 0))); label("%d triangles" % Art.tris(n), Vector3(2.8 - k * 1.9, 2.6, 0)); k += 1; cam.look_at_from_position(Vector3(0, 2.6, -7.5), Vector3(0, 0.9, 0))
			"trench":
				for i in 3:
					var c: String = "abc"[i]; var o := Vector3(2.9 - i * 2.9, 0, 0)
					for q: Array in [["wall_", Basis(Vector3.RIGHT, -0.25), Vector3(0, 0.0, 0.5)], ["lip_", Basis(), Vector3(0, 1.75, 1.0)], ["step_", Basis(), Vector3(0, 0.75, -0.4)]]: piece(q[0] + c, Transform3D(Basis(Vector3.UP, PI) * q[1], o + q[2]))
					label("Trench %s" % "ABC"[i], o + Vector3(0, 2.5, 0.8))
				cam.look_at_from_position(Vector3(1.5, 2.5, -6.8), Vector3(0, 0.95, 0))
		await snap(shot)
	get_tree().quit()
