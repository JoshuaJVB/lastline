extends Node
## Looks for what a player would call 'massing in front of the guns': 8 m squares packed with led bugs in view of three men or more, up to 225 m away. Logs the worst, with pictures.
var data := PackedByteArray()
func _where(f: Battle, l: Land, h: Horde, d: PackedFloat32Array, a: Array) -> String:
	var t := {}; var men := 0; var guns := 0; var node := {}; var b0 := Vector3(d[a[0]], d[a[0] + 1] + 0.9, d[a[0] + 2])
	for k: int in a:
		var c := l.cell_of(Vector2(d[k], d[k + 2])); var v: int = h.vis[c.y * Field.GW + c.x]; var s := "hidden" if v == 0 else "seen"; t[s] = t.get(s, 0) + 1; node[int(d[k + 12])] = 1
	for i in Garrison.MAX: if f.men.state[i] == Garrison.POST: var e := f.men.pos[i] + Vector3(0, 1.35, -0.6); men += int(Vector2(e.x - b0.x, e.z - b0.z).length() < 225.0 and l.sees(e, b0))
	for g in f.plan.guns.size(): var v := b0 - f.plan.guns[g].pos; guns += int(f.men.crewed[g] and Vector2(v.x, v.z).length() < Defence.REACH and absf(atan2(v.x, -v.z) - f.plan.guns[g].yaw) < Defence.ARC and l.sees(f.plan.guns[g].pos, b0))
	return "[map %s, really in view of %d men %d guns, x %d, line z %d hold %d, leaders %s] " % [t, men, guns, b0.x, f.plan.z_at(0, b0.x), f.hold_z(b0.x), node.keys()]
func _ready() -> void:
	var m: Front = get_parent(); var f := m.fight; var l := m.land; var h := f.horde; var at := float(m.arg("from", "20")); var best := 0; var tot := {}; var looks := 0; var pics := 0
	while at < float(m.arg("upto", "200")):
		while f.clock < at: await get_tree().process_frame
		at += 3.0; looks += 1; f.paused = true; data = PackedByteArray()
		RenderingServer.call_on_render_thread(func() -> void: data = h._rd.buffer_get_data(h._buf[0]))
		while data.is_empty(): await get_tree().process_frame
		var d := data.to_float32_array(); var cells := {}
		for i in h.n:
			var k := i * 16
			if d[k + 3] != 1.0 or d[k + 12] < 0.0: continue
			var off := f.hold_z(d[k]) - d[k + 2]
			if off < 12.0 or off > 225.0: continue
			var c := Vector2i(int((d[k] + 450) / 8), int((d[k + 2] + 500) / 8)); if not cells.has(c): cells[c] = []
			cells[c].append(k)
		var worst: Vector2i; var wn := 0; var info := ""
		for c in cells:
			var a: Array = cells[c]; if a.size() < 40: continue
			var seen := 0; var sp := 0.0; var up := 0.0
			for t in 6:
				var k: int = a[t * a.size() / 6]; var b := Vector3(d[k], d[k + 1] + 0.9, d[k + 2]); var men := 0; sp += Vector2(d[k + 4], d[k + 6]).length() / 6.0; up += (d[k + 1] - l.ground(d[k], d[k + 2])) / 6.0
				for i in Garrison.MAX:
					if f.men.state[i] != Garrison.POST or men >= 3: continue
					var e := f.men.pos[i] + Vector3(0, 1.35, -0.6); if Vector2(e.x - b.x, e.z - b.z).length() < 225.0 and l.sees(e, b): men += 1
				seen += int(men >= 3)
			if seen < 3: continue
			var w := f.hive.branches[f.hive.broods[int(d[a[0] + 12])].branch]; var kind := ("rush " if w.rush > 0.0 else "no rush ") + ("still" if sp < 1.5 else "slow" if sp < 4.0 else "running"); tot[kind] = tot.get(kind, 0) + a.size()
			if a.size() > wn and sp < 4.0: wn = a.size(); worst = c; info = _where(f, l, h, d, a) + "%s, %.1f m/s, %.1f m up, held line %d, %d m from it, rush clock %.1f, waiting %d" % [kind, sp, up, f.men.held[Garrison.sec_of(d[a[0]])], f.hold_z(d[a[0]]) - d[a[0] + 2], w.rush, w.waiting]
		if wn > 60 and m.arg("say", "") != "": print("FIGHT  %d s: %d %s" % [f.clock, wn, info])
		if wn > maxi(best, 40) and pics < 3 and m.arg("shots", "") != "":
			best = wn; pics += 1; var p := Vector3(worst.x * 8 - 446.0, 0, worst.y * 8 - 496.0); m.cam.focus = p + Vector3(0, 0, 14); m.cam.dist = 75.0
			for i in 60: await get_tree().process_frame
			get_viewport().get_texture().get_image().save_jpg("res://_scratch/e%d_%d.jpg" % [Front.number, pics], 0.85)
			var man := -1; for i in Garrison.MAX: if f.men.state[i] == Garrison.POST and (man < 0 or f.men.pos[i].distance_to(p) < f.men.pos[man].distance_to(p)): man = i
			m.cam.set_tactical(false); m.cam.position = f.men.pos[man] + Vector3(0, 1.45, -0.7); m.cam.look_at(Vector3(p.x, l.ground(p.x, p.z) + 1.0, p.z)); m.cam.fov = 45.0
			for i in 30: await get_tree().process_frame
			get_viewport().get_texture().get_image().save_jpg("res://_scratch/e%d_%d_man.jpg" % [Front.number, pics], 0.85); m.cam.set_tactical(true)
			var prof := []; var e0 := m.cam.position; for s in range(0, 11): var q := f.men.pos[man].lerp(p, s / 10.0); prof.append(snappedf(l.ground(q.x, q.z), 0.1))
			print("FIGHT ground from the man (eyes at %.1f) to the mass, every tenth of %d m: %s" % [f.men.pos[man].y + 1.35, f.men.pos[man].distance_to(p), prof])
			print("FIGHT exposed e%d_%d at %d s: %d bugs in 8 m, %s" % [Front.number, pics, f.clock, wn, info])
		f.paused = false
	print("FIGHT exposed land %d, bugs packed in view per look: %s" % [Front.number, tot.keys().map(func(k): return "%s %d" % [k, tot[k] / looks])]); get_tree().quit()
