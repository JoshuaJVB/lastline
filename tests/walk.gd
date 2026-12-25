extends Node
## Rides beside one man who is on his way and saves a picture every step; checks that a foot on the ground stays where it is.  --how=3.2|5 (his speed)  --from=20  --n=36
func _foot(ph: float, v: float) -> Vector2:      # as in guard.gdshader
	var duty := 0.8 / (1.0 + 0.32 * v); var p := fposmod(ph, 1.0); return Vector2(0.4 * (1.0 - 2.0 * p / duty), 0.0) if p < duty else Vector2(0, 1)
func _ready() -> void:
	var m: Front = get_parent(); var f := m.fight; var g := f.men; var how := float(m.arg("how", "3.2")); var looks: Looks = f.get_children().filter(func(c): return c is Looks)[0]
	m.info.visible = false; m.help.visible = false; m.news.visible = false; m.strip.visible = false; m.cam.set_process(false); m.cam.fov = 40.0
	while f.clock < float(m.arg("from", "20")): await get_tree().process_frame
	var who := -1; var tries := 0
	while who < 0 and tries < 4000:
		tries += 1
		for i in Garrison.MAX:
			var v := looks._data[i * 4 + 1]
			if g.state[i] == Garrison.GO and absf(v - how) < 0.05 and int(g.walked[i]) + 14 < g.way[i].size():
				var side := Basis(Vector3.UP, g.yaw[i]).x; var ahead := -Basis(Vector3.UP, g.yaw[i]).z; var clear := true
				for a in 6: for o: float in [1.2, 2.4, 3.6, 4.8]: var c := g.pos[i] + ahead * a * 1.1 + side * o; clear = clear and absf(m.land.ground(c.x, c.z) - g.pos[i].y) < 0.55
				for j in Garrison.MAX: if j != i and g.state[j] != Garrison.NONE: var e := g.pos[j] - g.pos[i]; clear = clear and not (e.dot(side) > 0.3 and e.dot(side) < 5.5 and absf(e.dot(ahead)) < 5.0)
				if clear: who = i; break
		if who < 0: await get_tree().process_frame
	if who < 0: print("WALK nobody goes at ", how); get_tree().quit(1); return
	var last := [null, null]; var slid := 0.0; var ground := 0.0; var worst := 0.0; var yaw: float = g.yaw[who]
	for k in int(m.arg("n", "36")):
		await get_tree().process_frame
		if g.state[who] != Garrison.GO: print("WALK he has arrived"); break
		yaw = lerp_angle(yaw, g.yaw[who], 0.15); var p := g.pos[who]; var c := p + Basis(Vector3.UP, yaw) * Vector3(4.6, 1.3, -0.4); c.y = maxf(c.y, m.land.ground(c.x, c.z) + 0.5)
		m.cam.position = c; m.cam.look_at(p + Vector3(0, 0.95, 0)); var bs := Basis(Vector3.UP, g.yaw[who])
		for l in 2:
			var q := _foot(looks._data[who * 4] + 0.5 * l, looks._data[who * 4 + 1]); if q.y > 0.0: last[l] = null; continue
			var at := p + bs * Vector3(0, 0, -q.x)
			if last[l] != null: var e: float = Vector2(at.x - last[l].x, at.z - last[l].z).length(); slid += e; worst = maxf(worst, e); ground += f.fixed * looks._data[who * 4 + 1]
			last[l] = at
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().get_region(Rect2i(340, 60, 600, 600)).save_jpg("res://_scratch/walk_%s_%02d.jpg" % [m.arg("how", "3.2"), k], 0.9)
	print("WALK man %d at %.2f m/s, why %d: feet on the ground slid %.3f m while he went %.2f m (%.1f%%), worst step %.3f m" % [who, looks._data[who * 4 + 1], g.why[who], slid, ground, 100.0 * slid / maxf(ground, 0.01), worst]); get_tree().quit()
