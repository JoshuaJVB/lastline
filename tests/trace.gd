extends Node
## Holds a gate, samples every xenos near it each 0.1 s, and reports where bodies first appear behind the line.
func _ready() -> void:
	var m := get_parent(); var s: Squad = m.squad; var t: Tide = m.tide; var gx := float(m.arg("gate", "-75")); m.rate = 8.0
	for q in s.men: q.pos = Vector3(gx + (q.id - 1.5) * Squad.SPACING, 0, 160); q.path.clear()
	m.cam.focus = Vector3(gx, 0, 157); m.cam.dist = 40.0
	while m.war.clock < float(m.arg("from", "166")): await get_tree().process_frame
	m.rate = 1.0; var last := {}; var n := {"through the line": 0, "came round from behind": 0, "through solid wall": 0}; var ex: Array = []; var shot := false
	var end := float(m.arg("to", "178")); var spots := {}
	while m.war.clock < end and s.standing().size() == 4:
		await get_tree().process_frame
		var a: PackedFloat32Array = t._rd.buffer_get_data(t._buf[0]).to_float32_array(); var now := {}
		for i in t.n:
			var o := i * 12; var z := a[o + 2]
			if z < 145.0 or z > 180.0: continue
			var x := a[o]
			if absf(x - gx) > 25.0 or a[o + 3] != 1.0: continue
			now[i] = Vector2(x, z)
			if z > 160.5 and last.has(i) and last[i].y <= 160.5:
				var k := "through the line" if absf(x - gx) < 5.0 else "through solid wall"
				n[k] += 1; var b := snappedf(x - gx, 0.5); spots[b] = spots.get(b, 0) + 1
				if ex.size() < 6: ex.append([snapped(last[i], Vector2(.01, .01)), snapped(now[i], Vector2(.01, .01)), "big" if a[o + 9] > 0.5 else "small"])
			elif z > 160.5 and not last.has(i) and not last.is_empty(): n["came round from behind"] += 1
		last = now
		if not shot and m.war.clock > end - 4.0:
			shot = true; await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("res://_scratch/trace.jpg", 0.9)
	print("TRACE until %.1f: %s\nTRACE crossing x relative to gate centre: %s\nTRACE examples %s" % [m.war.clock, n, spots, ex])
	print("TRACE men ", s.men.map(func(q: Squad.Marine) -> String: return "%.2f,%.2f hp%d" % [q.pos.x - gx, q.pos.z, q.health]))
	get_tree().quit()
