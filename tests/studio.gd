extends Node3D
## Pictures of the figures in the battle's own light, without a battle.  --what=men|bugs|gants  --shot=close|side|back|far|run|blow|dead  --only=name
const NAMES := {"men": ["now", "krieg", "cadian"], "bugs": ["now", "hive", "ember"], "gants": ["hive", "a", "b", "c"]}
const CALLED := {"now": "today", "line": "Guard A", "grenadier": "Guard B", "bold": "Guard C", "runner": "Gaunt A", "stalker": "Gaunt B", "reaper": "Gaunt C", "hive": "Gaunt D", "ember": "Gaunt E", "krieg": "Guard D", "cadian": "Guard E", "a": "Termagant A", "b": "Termagant B", "c": "Termagant C"}
var cam: Camera3D
var sets: Array = []        # [multimesh, material, feet texture, base places, kind]
var clock := 0.0
func arg(n: String, def: String) -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--" + n + "="): return a.split("=", true, 1)[1]
	return def
func snap(n: String) -> void:
	for i in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("res://_scratch/%s.jpg" % n, 0.9)
func figures(mesh: Mesh, mat: ShaderMaterial, at: Array, kind: String) -> void:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = mesh; mm.instance_count = at.size()
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = mat; mi.custom_aabb = AABB(Vector3(-300, -5, -300), Vector3(600, 20, 600)); add_child(mi); sets.append([mm, mat, at, kind])
func label(s: String, p: Vector3) -> void: var l := Label3D.new(); l.text = s; l.font_size = 40; l.pixel_size = 0.0035; l.position = p; l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.outline_size = 10; add_child(l)
## speed: m/s the figure goes; blow: -1 none; dead
func pose(time: float, speed: float, blow: float, dead: float, aim: float, moves := false) -> void:
	for s: Array in sets:
		var mm: MultiMesh = s[0]; var feet := PackedFloat32Array()
		for i in mm.instance_count:
			var x: Transform3D = s[2][i]; var seed_ := fposmod(i * 0.618 + 0.3, 1.0); var run := Vector3(0, 0, speed * time) if moves else Vector3.ZERO
			if s[3] != "men":
				var sc := 0.9 + 0.35 * seed_; x = x.translated(x.basis.z * run.z) if dead < 0.5 else x * Transform3D(Basis(Vector3.RIGHT, 2.6 + seed_), Vector3(0, 0.15, 0)); x.basis = x.basis * sc; mm.set_instance_transform(i, x); mm.set_instance_custom_data(i, Color(time * speed * 1.9 / sc + seed_ * 6.28, seed_, blow, dead))
			else:
				x = x.translated(-x.basis.z * run.z); mm.set_instance_transform(i, x if dead < 0.5 else x * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.25, 0))); mm.set_instance_custom_data(i, Color(seed_, 0, 0, dead)); feet.append_array([seed_ + time * speed / (1.0 + 0.32 * speed), (float(arg("prog", "0")) if float(arg("job", "0")) > 5.0 else speed), aim + 4.0 * floorf(float(arg("low", "0")) * 40.0), float(arg("job", "0"))])
		if s[3] == "men": s[1].set_shader_parameter("feet", ImageTexture.create_from_image(Image.create_from_data(mm.instance_count, 1, false, Image.FORMAT_RGBAF, feet.to_byte_array()))); s[1].set_shader_parameter("has_feet", true); s[1].set_shader_parameter("t", time)
func mat(what: String, n: String, step_ := "near") -> ShaderMaterial:
	var m := ShaderMaterial.new(); if n == "now": m.shader = load("res://shaders/%s.gdshader" % ("xeno" if what != "men" else "guard")); m.set_shader_parameter("tint", 0.0); return m
	if n in Art.GANTS: Art.dress("termagant_%s_%s" % [n, step_], m, true); m.set_shader_parameter("gun", true); m.set_shader_parameter("tint", 0.0); return m
	if n in Art.BUGS: Art.dress("gaunt_%s_%s" % [n, step_], m, true); m.set_shader_parameter("tint", 0.0); return m
	if n in Art.MEN: Art.dress("guard_%s_%s" % [n, step_], m, false); return m
	if what != "men": Figures.bug_material(n, m); m.set_shader_parameter("tint", 0.0)
	else: m.shader = load("res://shaders/man.gdshader")
	return m
func what_now(what: String, i: int, many: int, gap: float, turn: float, shot: String, m: ShaderMaterial) -> void:
	var bug := what != "men"; var mesh := Shapes.xeno() if bug else Shapes.guard(); var x := (i - (many - 1) * 0.5) * gap; var at := []; var r := RandomNumberGenerator.new(); r.seed = 5; var cx := (i - (many - 1) * 0.5) * (22.0 if bug else 9.0)
	if shot != "far": at = [Transform3D(Basis(Vector3.UP, turn + (PI if bug else 0.0)), Vector3(-x, 0, 0))]
	elif bug: for k in 130: at.append(Transform3D(Basis(Vector3.UP, r.randf_range(-0.35, 0.35)), Vector3(cx + r.randf_range(-9, 9), 0, r.randf_range(-20, 14))))
	else: for k in 10: at.append(Transform3D(Basis(Vector3.UP, r.randf_range(-0.3, 0.3) + (0.0 if k < 5 else 1.4)), Vector3(cx + (k % 5) * 1.5 - 3.0, 0, -3.0 + k / 5 * 6.0 + r.randf_range(-0.6, 0.6))))
	figures(mesh, m, at, what)
	if shot != "far": label("today\n%d triangles" % (mesh.surface_get_array_len(0) / 3), Vector3(-x, 2.55 if bug else 2.15, 0))
	else: label("today", Vector3(cx, 5, -24) if bug else Vector3(cx, 3, -6)); (get_child(get_child_count() - 1) as Label3D).pixel_size = 0.03 if bug else 0.014
func look(from: Vector3, to: Vector3, fov: float) -> void: cam.fov = fov; cam.look_at_from_position(from, to)
func _ready() -> void:
	Main.sky(self, true); cam = Camera3D.new(); add_child(cam); cam.far = 3000
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(600, 600); g.mesh = pm; var gm := ShaderMaterial.new(); gm.shader = Shader.new()
	gm.shader.code = "shader_type spatial; varying vec3 w; float h(vec2 p){return fract(sin(dot(p,vec2(12.9,78.2)))*43758.5);} float n(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.0-2.0*f);return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y);} void vertex(){w=VERTEX;} void fragment(){float a=n(w.xz*0.35)*0.5+n(w.xz*2.3)*0.3+n(w.xz*9.0)*0.2; ALBEDO=mix(vec3(0.13,0.105,0.085),vec3(0.27,0.225,0.175),a); ROUGHNESS=0.95; SPECULAR=0.12;}"
	g.material_override = gm; add_child(g)
	var what := arg("what", "men"); var names: Array = NAMES[what]; if arg("only", "") != "": names = [arg("only", "")]
	for shot in arg("shot", "close").split(","):
		for c in get_children(): if c is MultiMeshInstance3D or c is Label3D: c.queue_free()
		sets.clear(); var bug := what != "men"; var gap := 2.5 if bug else 1.5; var turn := {"close": 0.62, "side": PI * 0.5, "left": -PI * 0.5, "low": 0.62, "back": 2.6, "blow": 0.62, "run": PI * 0.5, "dead": 0.6}.get(shot, 0.0) as float; if arg("turn", "") != "": turn = float(arg("turn", ""))
		if bug: turn = -turn
		for i in names.size():
			var n: String = names[i]; var sculpt := n in Art.BUGS or n in Art.MEN or n in Art.GANTS; var step_ := arg("step", "middle" if shot == "far" and bug else "near"); var m := mat(what, n, step_); var x := (i - (names.size() - 1) * 0.5) * gap; if n == "now": what_now(what, i, names.size(), gap, turn, shot, m); continue
			var f: Forge; var mesh: Mesh; var word := "gaunt" if bug else "guard"
			if sculpt: mesh = Art.mesh("%s_%s_%s" % ["termagant" if n in Art.GANTS else word, n, step_])
			else: f = Figures.bug(n) if bug else Figures.man(n); mesh = Figures.bug(n, 1).done() if bug and shot == "far" else f.done()
			var text: String = CALLED[n] + "\n%d triangles" % (mesh.get_meta("tris") if sculpt else f.tris); if bug and not sculpt: text += "\nfar off %d, then %d" % [Figures.bug(n, 1).tris, Figures.bug(n, 2).tris]
			print("STUDIO ", n, " ", text.replace("\n", " "))
			if shot != "far":
				# men look to -Z, bugs to +Z; the camera stands at -Z, where the sun is
				figures(mesh, m, [Transform3D(Basis(Vector3.UP, turn + (PI if bug else 0.0)), Vector3(-x, 0, 0))], what)
				label(text, Vector3(-x, 2.55 if bug else 2.15, 0))
			else:
				var at := []; var r := RandomNumberGenerator.new(); r.seed = 5; var cx := (i - (names.size() - 1) * 0.5) * (22.0 if bug else 9.0)
				if bug: for k in 130: at.append(Transform3D(Basis(Vector3.UP, r.randf_range(-0.35, 0.35)), Vector3(cx + r.randf_range(-9, 9), 0, r.randf_range(-20, 14))))
				else: for k in 10: at.append(Transform3D(Basis(Vector3.UP, r.randf_range(-0.3, 0.3) + (0.0 if k < 5 else 1.4)), Vector3(cx + (k % 5) * 1.5 - 3.0, 0, -3.0 + k / 5 * 6.0 + r.randf_range(-0.6, 0.6))))
				figures(mesh, m, at, what); label(CALLED[n], Vector3(cx, 5, -24) if bug else Vector3(cx, 3, -6)); (get_child(get_child_count() - 1) as Label3D).pixel_size = 0.03 if bug else 0.014
		match shot:
			"far":
				for d: float in ([62.0, 44.0] if bug else [62.0, 24.0]):
					var pitch := lerpf(0.50, 0.85, clampf((d - 14.0) / 110.0, 0.0, 1.0)); cam.fov = 45.0; cam.basis = Basis(Vector3.RIGHT, -pitch); cam.position = cam.basis.z * d; pose(0.35, 6.5 if bug else 0.0, -0.4, 0.0, 1.0); await snap("%s_far%d" % [what, d])
			"run":
				look(Vector3(0, 1.3, -8.0 if bug else -5.0), Vector3(0, 1.25, 0), 38.0 if bug else 36.0)
				for k in int(arg("n", "24")): pose(k / 30.0, float(arg("speed", "7" if bug else "3.2")), -1.0 if what == "gants" else 0.0, 0.0, 0.0); await snap("%s_run_%02d" % [what, k])
			_:
				var d := 8.0 if bug else 5.0; if names.size() == 1 or arg("near", "") != "": d *= float(arg("near", "0.4"))
				look(Vector3(0, 1.75, -d), Vector3(0, 1.1, 0), 45.0); pose(0.35, 7.0 if bug and shot != "blow" else 0.0, {"blow": 0.6}.get(shot, -1.0 if what == "gants" else 0.0), 1.0 if shot == "dead" else 0.0, 1.0 if shot == "close" else 0.0); await snap("%s_%s" % [what, shot])
	get_tree().quit()
