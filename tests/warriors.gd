extends Node3D
## The Warrior mockups side by side in the battle's light, with a gaunt and a guardsman for size.  scenes/warriors.tscn -- [--film=1]  -> _scratch/wa_*.jpg
var cam: Camera3D; var all: Array[Node3D] = []
func arg(n: String, def: String) -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--" + n + "="): return a.split("=", true, 1)[1]
	return def
func still(mesh: Mesh, m: ShaderMaterial, x: Transform3D, data: Color) -> void:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = mesh; mm.instance_count = 1; mm.set_instance_transform(0, x); mm.set_instance_custom_data(0, data); var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = m; mi.custom_aabb = AABB(Vector3(-50, -5, -50), Vector3(100, 20, 100)); add_child(mi)
func snap(n: String) -> void:
	for i in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw; var im := get_viewport().get_texture().get_image(); im.save_jpg("res://_scratch/wa_%s.jpg" % n, 0.9)
func place(turn: float, gap: float) -> void: for i in 3: all[i].transform = Transform3D(Basis(Vector3.UP, turn), Vector3((i - 1) * gap, 0, 0))
func acts(v: Vector4) -> void: for n in all: Warriors.act(n, v)
func _ready() -> void:
	AudioServer.set_bus_mute(0, true); Main.sky(self, true); var g := MeshInstance3D.new(); var p := PlaneMesh.new(); p.size = Vector2(400, 400); g.mesh = p; var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.2, 0.165, 0.13); gm.roughness = 0.95; g.material_override = gm; add_child(g)
	cam = Camera3D.new(); cam.fov = 32; add_child(cam); cam.make_current(); for i in 3: var n := Warriors.one(Warriors.KINDS[i], i * 0.31 + 0.1); add_child(n); all.append(n)
	if arg("film", "") != "":
		var gap := 5.2; cam.look_at_from_position(Vector3(0, 3.0, 17.0), Vector3(0, 1.5, 0))
		for k in 96:      # walks, stops and looks about, rears up, dies
			var t := k / 12.0; Warriors.time(t); var go := clampf(3.0 - t, 0.0, 1.0); var up := smoothstep(4.2, 4.8, t) * (1.0 - smoothstep(6.0, 6.5, t)); var dead := clampf((t - 6.8) / 0.9, 0.0, 1.0); var lie := smoothstep(0.35, 1.0, dead); place(0.95, gap)
			for n in all: n.basis = n.basis * Basis(Vector3.BACK, 1.42 * lie); n.position.y = 0.42 * lie
			acts(Vector4(minf(t, 2.5) * 5.0 / 3.6, go, up, dead)); await get_tree().process_frame; await RenderingServer.frame_post_draw; var im := get_viewport().get_texture().get_image(); im.resize(640, 360, Image.INTERPOLATE_LANCZOS); im.save_jpg("res://_scratch/wafilm_%03d.jpg" % k, 0.92)
		get_tree().quit(); return
	var gd := ShaderMaterial.new(); Art.dress("guard_krieg_near", gd, false); still(Art.mesh("guard_krieg_near"), gd, Transform3D(Basis(Vector3.UP, 2.6), Vector3(-7.0, 0, 1.0)), Color(0.3, 0, 0, 0)); var gt := ShaderMaterial.new(); Art.dress("gaunt_hive_near", gt, true); gt.set_shader_parameter("tint", 0.0); still(Art.mesh("gaunt_hive_near"), gt, Transform3D(Basis(Vector3.UP, 0.5), Vector3(7.0, 0, 1.0)), Color(0.8, 0.4, 0, 0))
	acts(Vector4(0.12, 0.35, 0.0, 0.0)); place(0.45, 4.4); cam.look_at_from_position(Vector3(0, 2.6, 15.5), Vector3(0, 1.75, 0)); await snap("front")
	place(PI * 0.5, 5.6); cam.look_at_from_position(Vector3(0, 2.2, 17.5), Vector3(0, 1.6, 0)); await snap("side"); place(PI - 0.6, 4.8); cam.look_at_from_position(Vector3(0, 4.0, 16.5), Vector3(0, 1.6, 0)); await snap("back")
	acts(Vector4(0.0, 0.0, 1.0, 0.0)); place(0.5, 4.4); cam.look_at_from_position(Vector3(0, 1.8, 15.5), Vector3(0, 1.9, 0)); await snap("roar")
	for i in 3: acts(Vector4(0.12, 0.0, 0.0, 0.0)); place(0.35, 8.0); cam.look_at_from_position(Vector3((i - 1) * 8.0 + 0.6, 3.0, 5.6), Vector3((i - 1) * 8.0, 2.35, 0)); await snap("face_%d" % i)
	get_tree().quit()
