extends Node
## What the Guard made of a piece of land, and pictures.  --land=n --shots=1
func _ready() -> void:
	var m: Front = get_parent(); var p := m.plan; var l := m.land
	var up := 0
	for z in range(-498, 219): up += int(l.river_y(z + 1.0) < l.river_y(z)) + int(l.height[(z + 500) * Field.W + int(l.river_x(z) + 450.5)] > l.river_y(z) + 2.6)
	var loose := 0
	for k in p.links.size():
		var a := p.links[k][0]; var b := p.links[k][-1]; var i := p.link_from[k]
		for q: Array in [[a, i], [b, i + 1]]:
			var d := 99.0
			for v in p.lines[q[1]]: d = minf(d, v.distance_to(q[0]))
			loose += int(d > 3.0)
	var left := [0, 0]; for k in p.links.size(): left[int(p.links[k][20].x > l.river_x(p.links[k][20].y))] += 1
	# walk every trench from end to end: how often would a man have to climb more than 0.7 m in one step, and how much of it hides him to the waist?
	var climb := 0; var open := 0; var steps := 0
	for n in p.dug.size():
		for k in range(1, p.dug[n].size()):
			var a := p.dug[n][k - 1]; var b := p.dug[n][k]; var bad := absf(l.ground(a.x, a.y) - l.ground(b.x, b.y)) > 0.7 or a.distance_to(b) > 1.6; climb += int(bad)
			if bad and m.arg("where", "") != "": print("FRONT climb trench %d point %d of %d at %s: %.2f m, bed %s" % [n, k, p.dug[n].size(), b, l.ground(b.x, b.y) - l.ground(a.x, a.y), not p._deep(b)])
			if p._deep(b): steps += 1; open += int(maxf(l.ground(b.x - 3, b.y), l.ground(b.x, b.y - 3)) - l.ground(b.x, b.y) < 0.8)
	var tight := [0, 0]; var count := [0, 0]
	for n in p.dug.size():
		for k in range(4, p.dug[n].size() - 4):
			var c := p.dug[n][k]
			if not p._deep(c): continue
			var side := (p.dug[n][k + 3] - p.dug[n][k - 3]).normalized().orthogonal(); var f := l.ground(c.x, c.y); var wide := 0.0
			for s: float in [-1.0, 1.0]:
				for q in 12:
					var e: Vector2 = c + side * s * q * 0.25
					if l.ground(e.x, e.y) > f + 0.6: break
					wide += 0.25
			count[int(n >= Defence.LINES)] += 1; tight[int(n >= Defence.LINES)] += int(wide < 1.5)
	print("LAND %d | narrower than 1.5 m: lines %.0f%%, links %.0f%%" % [Front.number, 100.0 * tight[0] / count[0], 100.0 * tight[1] / count[1]])
	print("LAND %d | trenches: steps too high or broken %d of %d, too shallow %.1f%%" % [Front.number, climb, steps, 100.0 * open / steps])
	# the same number of guns, spaced evenly and pointing straight ahead
	var plain := PackedInt32Array(); plain.resize(p.weight.size())
	for i in Defence.LINES:
		var c: int = Defence.GUNS[i]
		for g in c:
			var e := p.at(Vector2(-Defence.HALF + (g + 0.5) * Defence.HALF * 2.0 / c, 0)); e.z = p.z_at(i, e.x); e.y = (l.ground(e.x, e.z - 6.0) + l.ground(e.x, e.z + 6.0)) * 0.5 + Defence.EYE + 0.1
			for k in plain.size():
				if p.weight[k] <= 0.0: continue
				var q := p.cell_pos(k); var v := Vector2(q.x - e.x, e.z - q.y)
				if v.length() < Defence.REACH and absf(atan2(v.x, v.y)) < Defence.ARC and l.sees(e, p.at(q, Defence.BUG)): plain[k] += 1
	var sw := 0.0; var sp := 0.0
	for k in plain.size(): if p.near_line(p.cell_pos(k), 0) < -6.0: sw += p.weight[k]; sp += p.weight[k] if plain[k] > 0 else 0.0
	print("LAND %d | evenly spaced guns would cover %.0f%%, the Guard's cover %.0f%%" % [Front.number, 100 * sp / sw, 100 * p.share(1)])
	print("LAND %d | river: blocked or uphill at %d places | links %d, loose ends %d, left/right of river %s | guns %s, %d field guns, %d mortars | ground covered by 1+ %.0f%% 2+ %.0f%% | front trench under fire from behind %.0f%% | mortar marks %d | men %d | %d ms" % [Front.number, up, p.links.size(), loose, left, range(Defence.LINES).map(func(i): return p.guns.filter(func(g): return g.line == i).size()), p.artillery.size(), p.mortars.size(), 100 * p.share(1), 100 * p.share(2), 100 * p.front_held(), p.marks.size(), p.men.size(), m.took])
	if m.arg("shots", "") != "":
		for v in 3: m.show_view(v); await _shot("%d_%d" % [Front.number, v])
		m.show_view(0); m.cam.dist = 130.0; m.cam.focus = Vector3(-160, 0, m.plan.z_at(0, -160) - 50.0); await _shot("%d_near" % Front.number)
		m.show_view(0); m.cam.dist = 120.0; m.cam.focus = Vector3(l.river_x(p.z_at(0, 0)), 0, p.z_at(0, 0) + 20.0); await _shot("%d_river" % Front.number)
		m.cam.go(KEY_2); await _shot("%d_man" % Front.number)
		var k := p.links[1]; m.cam.set_tactical(false); m.cam.position = p.at(k[k.size() / 2], 16.0) + Vector3(0, 0, 20); m.cam.look_at(p.at(k[0])); m.cam.position = p.at(k[k.size() / 2], 32.0) + Vector3(0, 0, 4); m.cam.look_at(p.at(k[k.size() / 2])); await _shot("%d_link" % Front.number)
	get_tree().quit()
func _shot(n: String) -> void:
	for i in 40: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_jpg("res://_scratch/f%s.jpg" % n, 0.88)
