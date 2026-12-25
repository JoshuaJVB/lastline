extends "res://tests/forts.gd"
## The bugs round one strongpoint during the drill: how far out, how fast, how near to a man, how many blows land.  --no=4 --from=138 --upto=156
func _ready() -> void:
	var m: Front = get_parent(); var f := m.fight; var g := f.men; var h := f.horde; var o := m.plan.forts[int(m.arg("no", "4"))]; f.visible = false; m.land.visible = false
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); _back(g); var next := float(m.arg("from", "138")); var k0 := clampi(int(m.arg("no", "4")) * 2, 0, 11)
	while f.clock < float(m.arg("upto", "156")):
		g.fell.fill(f.clock); await get_tree().process_frame
		if f.clock < next: continue
		next += 2.0; f.paused = true; var data := [PackedByteArray()]; RenderingServer.call_on_render_thread(func() -> void: data[0] = h._rd.buffer_get_data(h._buf[0]))
		while data[0].is_empty(): await get_tree().process_frame
		f.paused = false; var d: PackedFloat32Array = data[0].to_float32_array(); var by := {}; var close := 0; var strike := 0; var men := g.men_of(4, k0); var hurt := 0.0
		for i in men: hurt += g.hp[i]
		for i in h.n:
			var k := i * 16; if d[k + 3] != 1.0: continue
			var p := Vector2(d[k], d[k + 2]); var r := p.distance_to(o.c); if r > 60.0: continue
			var e: Array = by.get_or_add(int(r / 6.0) * 6, [0, 0.0, 0]); e[0] += 1; e[1] += Vector2(d[k + 4], d[k + 6]).length(); e[2] += int(d[k + 12] >= 0.0)
			if r < 16.0: for q in men: var l := Vector2(g.pos[q].x, g.pos[q].z).distance_to(p); if l < 1.7: strike += 1; break
		var say := []; for r in range(0, 60, 6): if by.has(r): say.append("%d m: %d (%.1f m/s, led %d)" % [r, by[r][0], by[r][1] / by[r][0], by[r][2]])
		print("PEEK %.0f s men %d health %.0f striking %d rush %s | %s" % [f.clock, men.size(), hurt, strike, f.leaders.map(func(w): return "%d" % w.rush if w.rush > 0.0 else "-"), ", ".join(say)])
	get_tree().quit()
