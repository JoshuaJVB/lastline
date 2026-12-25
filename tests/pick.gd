extends Node
## One frozen battle, every variant put into the same picture.  --at=60  (with --guard= --bug=)
func _ready() -> void:
	var m: Front = get_parent(); var f := m.fight; while f.clock < float(m.arg("at", "60")): await get_tree().process_frame
	f.paused = true; m.info.visible = false; m.help.visible = false; m.news.visible = false; m.strip.visible = false; var g := f.men
	var plain := Shapes.mat("res://shaders/xeno.gdshader"); plain.set_shader_parameter("tint", 0.0); var fine := f.horde.material_override; var men := []; var old := load("res://shaders/guard.gdshader"); var new: Shader = load("res://shaders/%s.gdshader" % ("trooper" if m.arg("guard", Looks.GUARD) in Art.MEN else "man"))
	for n: Node in f.get_children() + m.get_children(): if n is MultiMeshInstance3D and n.material_override is ShaderMaterial and n.material_override.shader == new: men.append(n)
	f.find_children("*", "Looks", true, false)[0]._worn.clear(); var crowd: Crowd = f.find_children("*", "Crowd", true, false)[0]; crowd.visible = false
	# the man with the most bugs 12 to 45 m in front of him, and the bugs there
	var best := -1; var at := Vector3.ZERO; var front := Vector3.ZERO; var most := -1; var under := Vector3.ZERO
	for i in range(0, Garrison.MAX, 3):
		if g.state[i] != Garrison.POST or g.post[i] < 0 or g.posts[g.post[i]].rest: continue
		var n := 0; for z in [14, 22, 30, 38]: for x in [-8, 0, 8]: n += mini(f.horde.coarse[Horde.CW * Horde.CH + clampi(int((g.pos[i].z - z + 500) / 8), 0, 179) * Horde.CW + clampi(int((g.pos[i].x + x + 450) / 8), 0, 112)], 60)
		if n > most: most = n; under = g.pos[i]
		n -= 8 * f.horde.coarse[Horde.CW * Horde.CH + clampi(int((g.pos[i].z + 500) / 8), 0, 179) * Horde.CW + clampi(int((g.pos[i].x + 450) / 8), 0, 112)]
		for k in range(0, Garrison.MAX, 2): if g.state[k] == Garrison.POST and g.pos[k].distance_squared_to(g.pos[i]) < 40.0: n += 12      # some company
		if n > best: best = n; at = g.pos[i]; 
	var c_ := 0; var n_ := Horde.CW * Horde.CH; for k in n_: if f.horde.coarse[n_ + k] > f.horde.coarse[n_ + c_]: c_ = k
	front = Vector3(c_ % Horde.CW * 8.0 - 446.0, 0, c_ / Horde.CW * 8.0 - 496.0); front.y = m.land.ground(front.x, front.z)
	for v: Array in [["today", "", ""], ["D", "krieg", "hive"], ["E", "cadian", "ember"]]:
		var c: Crowd = null
		if v[2] != "":
			var ms := []; var ts := []; for s: String in Art.STEPS: var mt := ShaderMaterial.new(); var n := "gaunt_%s_%s" % [v[2], s]; Art.dress(n, mt, true); mt.set_shader_parameter("tint", 0.0); ms.append(Art.mesh(n)); ts.append(mt)
			c = Crowd.new(); f.add_child(c); c.setup(f.horde, ms, ts)
		else: f.horde.visible = true; f.horde.material_override = plain
		var mesh: Mesh = Art.mesh("guard_%s_near" % v[1]) if v[1] != "" else Shapes.guard()
		for n in men:
			n.multimesh.mesh = mesh
			if v[1] != "": Art.dress("guard_%s_near" % v[1], n.material_override, false)
			else: n.material_override.shader = old
		for s: Array in [["men", at, 13.0], ["bugs", front, 22.0], ["both", under - Vector3(0, 0, 8), 45.0]]:
			m.cam.set_tactical(true); m.cam.focus = s[1]; m.cam.dist = s[2]; for i in 30: await get_tree().process_frame
			get_viewport().get_texture().get_image().save_jpg("res://_scratch/pick_%s_%s.jpg" % [s[0], v[0]], 0.92)
		if c: c.free()
	print("PICK done, %d bugs before the man" % best); get_tree().quit()
