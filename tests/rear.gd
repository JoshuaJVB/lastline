extends Node
## Is the country behind the third line laid out sensibly? Overlaps, steps too high, what the enemy can see. Three pictures with --shots=1.
func _ready() -> void:
	var m: Front = get_parent(); var p := m.plan; m.fight.paused = true; var near := 99.0; var tubes := 99.0; var step := 0; var steps := 0
	for n in p.links.size():
		if not p.wide[n]: continue
		for q in p.links[n]:
			for a in p.artillery: near = minf(near, q.distance_to(Vector2(a.x, a.z)))
			for a in p.mortars: tubes = minf(tubes, q.distance_to(Vector2(a.x, a.z)))
	for w: PackedVector2Array in p.links + p.bays.map(func(y): return y.path) + p.bays.map(func(y): return p._bar(y)):
		for k in range(1, w.size()): steps += 1; var up := absf(m.land.ground(w[k].x, w[k].y) - m.land.ground(w[k - 1].x, w[k - 1].y)); step += int(up > 0.75 * maxf(w[k].distance_to(w[k - 1]), 0.5))
	var clash := 0
	for y in p.bays:
		for z in p.bays: if z != y and z.mid.distance_to(y.mid) < 16.0: clash += 1
		for w in p.links: for q in w: if Geometry2D.get_closest_point_to_segment(q, y.a, y.b).distance_to(q) < 4.0: clash += 1; break
	var seen := {}
	for what: Array in [["road", Array(p.road).filter(func(q): return int(q.x) % 10 == 0)], ["dumps", p.dumps.slice(0, 4).map(func(v): return Vector2(v.x, v.z))], ["tents", p.aid.slice(0, 4).map(func(v): return Vector2(v.x, v.z))], ["camp", p.camp.map(func(v): return Vector2(v.x, v.z))]]:
		var s := 0.0; for q: Vector2 in what[1]: s += p._seen_from_enemy(q)
		seen[what[0]] = snappedf(s / what[1].size(), 0.01)
	print("REAR land %d: %d side trenches, worst %.1f, clashes %d | supply trench to nearest field gun %.0f m, mortar %.0f m | steps too high %d of %d | share the enemy sees: %s" % [Front.number, p.bays.size(), p.worst_bay, clash, near, tubes, step, steps, seen])
	if m.arg("shots", "") != "":
		m.info.visible = false; m.help.visible = false; m.news.visible = false; m.strip.visible = false; var c := p.bays[27 if p.bays.size() > 27 else 0].mid; var sup := p.links[6][0]
		for v: Array in [["whole", Vector3(0, 0, 40), 420.0], ["third", Vector3(sup.x, 0, sup.y + 25.0), 110.0], ["bay", Vector3(p.bays[5].mid.x, 0, p.bays[5].mid.y), 45.0]]:
			m.cam.set_tactical(true); m.cam.focus = v[1]; m.cam.dist = v[2]
			for i in 40: await get_tree().process_frame
			get_viewport().get_texture().get_image().save_jpg("res://_scratch/r_%s.jpg" % v[0], 0.85)
	get_tree().quit()
