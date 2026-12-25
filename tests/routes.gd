extends Node
## How long are the ways through the trenches, in metres walked per metre as the crow flies, and where do the metres go?
func _len(w: PackedVector2Array) -> float:
	var s := 0.0
	for i in range(1, w.size()): s += w[i].distance_to(w[i - 1])
	return s
func _ready() -> void:
	var m: Front = get_parent(); var g := m.fight.men; var p := m.plan; m.fight.paused = true
	for l in Defence.LINES: print("ROUTES line %d: %.0f m walked for 880" % [l, _len(p.lines[l])])
	for f in 4:
		var a := 0.0; var b := 0.0
		for n in p.links.size(): if p.link_from[n] == f: a += _len(p.links[n]); b += p.links[n][0].distance_to(p.links[n][-1])
		print("ROUTES links behind line %d: walked/straight %.2f, straight %.0f m each" % [f, a / b, b / p.link_from.count(f)])
	for what in ["forward dump to guns of lines 0-1", "resting behind the third to the front", "resting behind the last to the front"]:
		var walk := 0.0; var crow := 0.0; var n := 0; var worst := 0.0
		for k in 200:
			var a: Vector2; var o: Garrison.Post
			if what.begins_with("forward"):
				var d := p.dumps[4 + k % 8]; a = Vector2(d.x, d.z); var near := g.posts.filter(func(q): return q.gun >= 0 and q.line < 2 and absf(q.at.x - d.x) < 60.0)
				if near.is_empty(): continue
				o = near[k % near.size()]
			else: var q := (0 if "third" in what else 110) + k % 110; a = Vector2(p.reserve[q].x, p.reserve[q].z); var near := g.posts.filter(func(e): return e.line == 0 and not e.rest and absf(e.at.x - a.x) < 40.0); o = near[k % near.size()]
			var i := 0; g.pos[i] = Vector3(a.x, 0, a.y); g._walk_to(i, o.line, o.idx, Vector2(o.at.x, o.at.z), Garrison.JOB); var w := g.way[i].duplicate(); w.insert(0, a); var c := a.distance_to(Vector2(o.at.x, o.at.z)); walk += _len(w); crow += c; worst = maxf(worst, _len(w)); n += 1
		print("ROUTES %s: %.0f m walked, %.0f m straight, worst %.0f m" % [what, walk / n, crow / n, worst])
	get_tree().quit()
