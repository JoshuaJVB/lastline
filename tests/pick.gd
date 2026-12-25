extends Node
## One frozen battle, every variant put into the same picture.  --at=60  (with --guard= --bug=)
func _ready() -> void:
	var m: Front = get_parent(); var f := m.fight; while f.clock < float(m.arg("at", "60")): await get_tree().process_frame
	f.paused = true; m.info.visible = false; m.help.visible = false; m.news.visible = false; m.strip.visible = false; var g := f.men
	var plain := Shapes.mat("res://shaders/xeno.gdshader"); plain.set_shader_parameter("tint", 0.0); var fine := f.horde.material_override; var men := []; var old := load("res://shaders/guard.gdshader"); var new := load("res://shaders/man.gdshader")
	for n: Node in f.get_children() + m.get_children(): if n is MultiMeshInstance3D and n.material_override is ShaderMaterial and n.material_override.shader == new: men.append(n)
	var crowd: Crowd = f.find_children("*", "Crowd", true, false)[0]; crowd.visible = false
	# the man with the most bugs 12 to 45 m in front of him, and the bugs there
	var best := -1; var at := Vector3.ZERO; var front := Vector3.ZERO
	for i in range(0, Garrison.MAX, 3):
		if g.state[i] != Garrison.POST or g.post[i] < 0 or g.posts[g.post[i]].rest: continue
		var n := 0; for z in [14, 22, 30, 38]: for x in [-8, 0, 8]: n += mini(f.horde.coarse[Horde.CW * Horde.CH + clampi(int((g.pos[i].z - z + 500) / 8), 0, 179) * Horde.CW + clampi(int((g.pos[i].x + x + 450) / 8), 0, 112)], 60)
		if n > best: best = n; at = g.pos[i]; front = at - Vector3(0, 0, 24)
	for v: Array in [["today", "", ""], ["A", "line", "runner"], ["B", "grenadier", "stalker"], ["C", "bold", "reaper"]]:
		var c: Crowd = null
		if v[2] != "":
			var mt := ShaderMaterial.new(); Figures.bug_material(v[2], mt); mt.set_shader_parameter("tint", 0.0); f.horde.material_override = mt; c = Crowd.new(); f.add_child(c); c.setup(f.horde, [Figures.bug(v[2]).done(), Figures.bug(v[2], 1).done(), Figures.bug(v[2], 2).done()], mt)
		else: f.horde.visible = true; f.horde.material_override = plain
		var mesh := Figures.man(v[1]).done() if v[1] != "" else Shapes.guard()
		for n in men: n.multimesh.mesh = mesh; n.material_override.shader = new if v[1] != "" else old
		for s: Array in [["men", at, 16.0], ["bugs", front, 26.0], ["both", at - Vector3(0, 0, 12), 62.0]]:
			m.cam.set_tactical(true); m.cam.focus = s[1]; m.cam.dist = s[2]; for i in 30: await get_tree().process_frame
			get_viewport().get_texture().get_image().save_jpg("res://_scratch/pick_%s_%s.jpg" % [s[0], v[0]], 0.92)
		if c: c.free()
	print("PICK done, %d bugs before the man" % best); get_tree().quit()
