extends Node
## The strongpoints: what each sees and hits, and whether men can get in and out. --drill=1: the whole front starts back on them, nobody goes forward again, a line every 10 s. --shots=1: pictures (2: during the drill, --at=s).
func _ready() -> void:
	var m: Front = get_parent(); var p := m.plan; var f := m.fight; var g := f.men; f.paused = true
	for n in p.forts.size() if m.arg("drill", "") == "" else 0:
		var o := p.forts[n]; var up := 0; var steps := 0; var jump := 0.0; var posts: Array = g.fposts[n]
		for q: int in posts:                     # from the fourth line in, and out again
			var e := g.posts[q]; var was := g.pos[0]; var st := g.state[0]; var wy := g.why[0]; var a := g.nearest(3, Vector2(o.c.x + 30.0, 0)); var l := p.lines[3][a]
			g.pos[0] = Vector3(l.x, 0, l.y); g._walk_to(0, e.line, e.idx, Vector2(e.at.x, e.at.z), Garrison.JOB); var w := g.way[0].duplicate()
			g.pos[0] = e.at; g._walk_to(0, 3, a, l, Garrison.JOB); w.append_array(g.way[0]); g.pos[0] = was; g.state[0] = st; g.why[0] = wy
			for k in range(1, w.size()): steps += 1; var d := w[k].distance_to(w[k - 1]); jump = maxf(jump, d); up += int(absf(m.land.ground(w[k].x, w[k].y) - m.land.ground(w[k - 1].x, w[k - 1].y)) > 0.9 * maxf(d, 0.6))
		var hit := 0; var all := 0; var own := 0; var back := 0; var backs := 0      # ground round it that the guns can hit: its own, and those of all strongpoints
		for a in 24: for r: float in [16.0, 25.0, 40.0, 60.0, 80.0]:
			var q := o.c + Vector2.from_angle(a * TAU / 24.0) * r; if absf(q.x) > 440.0: continue
			var mine := false; var any := false
			for u in p.guns: if u.fort >= 0 and _hits(m, u, q): any = true; mine = mine or Vector2(u.pos.x, u.pos.z).distance_to(o.c) < 9.0
			all += 1; hit += int(any); own += int(mine); if q.y > o.c.y + 5.0: backs += 1; back += int(mine)
		print("FORTS land %d no %d line %d at %s, a bug standing in the front trench within 120 m in view %.0f%%, second %.0f%%, on the ground 20 m before the front %.0f%%: sees %.0f%% of what is round it, a trench there would %.0f%% | within 80 m its guns hit %.0f%% (behind it %.0f%%), all strongpoints %.0f%% | %d posts, men %d | steps too steep %d of %d, longest %.1f m" % [Front.number, n + 1, o.line + 1, o.c.round(), 100.0 * _over(m, o.c, 0, 0.0, 1.5), 100.0 * _over(m, o.c, 1, 0.0, 1.5), 100.0 * _over(m, o.c, 0, -20.0, 1.0), 100 * o.view, 100 * o.flat, 100.0 * own / all, 100.0 * back / maxi(backs, 1), 100.0 * hit / all, posts.size(), g.inside(n).size(), up, steps, jump])
	var gaps := []
	for n in 6: var x := (p.forts[n].c.x + p.forts[n + 1].c.x) * 0.5; gaps.append(p.guns.filter(func(u: Defence.Gun) -> bool: return u.fort >= 0 and _hits(m, u, Vector2(x, p.z_at(4, x)))).size())
	print("FORTS guns %d; strongpoint guns that hit the middle of each gap: %s; links %d" % [p.guns.size(), gaps, p.links.size()])
	if m.arg("shots", "") == "1": await _shots(m, "f")
	if m.arg("sides", "") == "1": _sides(g); get_tree().quit(); return
	if m.arg("drill", "") == "": get_tree().quit(); return
	if m.arg("shots", "") == "": f.visible = false; m.land.visible = false
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); f.paused = false; _back(g); var next := 10.0; var shot := false
	g.share = float(m.arg("share", str(g.share))); g.gain = float(m.arg("gain", str(g.gain))); var got := [0.0, 0.0, 0.0]; var tick := 0.0
	while f.clock < float(m.arg("secs", "200")):
		g.fell.fill(f.clock); await get_tree().process_frame
		if f.clock > tick: tick += 1.0; for n in 7: _cover(g, n, got)
		if f.clock >= next:
			next += 10.0; print("DRILL land %d %3d | in each %s, guns manned %d | threat %s | held %s | bugs %d through %d | rushes at trench/storm/past %s | dead %d, guns moved %d, cut off %s" % [Front.number, f.clock, range(7).map(func(n): return g.inside(n).size()), Array(g.crewed).slice(-42).count(1), range(7).map(func(n): return int(Array(g.threat[n]).reduce(func(a, x): return a + x, 0.0))), "".join(Array(g.held).map(func(x): return str(x))), f.horde.alive(), f.horde.leaked(), f.went, g.lost_men, g.did["guns moved"], g.cut]); print("NEAR %s | seen %s" % [range(7).map(func(n): return _bugs(g, n, 45.0, true)), range(7).map(func(n): return _bugs(g, n, 130.0, false))])
		if m.arg("shots", "") == "2" and not shot and f.clock > float(m.arg("at", "110")): shot = true; f.paused = true; await _shots(m, "d"); f.paused = false
	print("COVER land %d gain %.2f share %.2f: guns on the direction a bug comes from: as they stand %.2f, had they never moved %.2f | moves %d, dead %d, in each %s" % [Front.number, g.gain, g.share, got[1] / got[0], got[2] / got[0], g.moves.size(), g.lost_men, range(7).map(func(n): return g.inside(n).size())])
	for n in 7: print("MOVES no %d, cells watched %d: " % [n + 1, g._round[n].size()], " ".join(g.moves.filter(func(e): return e[1] == n).map(func(e): return "%d:%d>%d" % [e[0], e[2], e[3]])))
	print("DRILL log ", " ".join(g.log.map(func(e): return "%d:%s%d>%d" % [e[0], e[1], e[2] + 1, e[3] + 1]))); get_tree().quit()
## A made-up threat from one side: where do the guns end up, and do they come home again?
func _sides(g: Garrison) -> void:
	g.share = float(g.battle.get_parent().arg("share", str(g.share))); g.gain = float(g.battle.get_parent().arg("gain", str(g.gain))); g.crewed.fill(1); var f := g.plan.forts[3]
	for c: Array in [["nothing", 0.0, 0.0], ["front", 0.0, 900.0], ["right", 90.0, 900.0], ["behind", 180.0, 900.0], ["left", -90.0, 900.0], ["all round", 999.0, 900.0], ["a few on the left", -90.0, 25.0], ["nothing", 0.0, 0.0]]:
		for b in Garrison.DIRS: var y := absf(wrapf((b + 0.5) * TAU / Garrison.DIRS - deg_to_rad(c[1]), -PI, PI)); g.threat[3][b] = c[2] / 6.0 if y < 0.95 or c[1] > 900.0 else 0.0
		var was := g.moves.size(); var last := g.clock; var from := g.clock
		for s in 900: g.clock += 0.1; g._carry(0.1); if s % 10 == 0: g._move_guns(3, f); if g.moves.size() > was and g.moves[-1][0] >= g.clock - 0.05: last = g.clock
		print("SIDES %s: guns face %s | moves %d, the last after %.0f s" % [c[0], f.guns.map(func(u): return int(round(rad_to_deg(g.plan.guns[u].yaw)))), g.moves.size() - was, last - from])
func _cover(g: Garrison, n: int, got: Array) -> void:
	for b in Garrison.DIRS:
		var y := (b + 0.5) * TAU / Garrison.DIRS; got[0] += g.threat[n][b]
		for u in g.plan.forts[n].guns: if g.carry[u] <= 0.0 and absf(wrapf(y - g.plan.guns[u].yaw, -PI, PI)) <= Defence.ARC: got[1] += g.threat[n][b]
		for p: int in Defence.HOME: if absf(wrapf(y - p * TAU / Defence.PITS, -PI, PI)) <= Defence.ARC: got[2] += g.threat[n][b]
func _bugs(g: Garrison, n: int, r: float, any: bool) -> int:
	var s := 0; var c := g.plan.forts[n].c; var a := g.battle.horde.coarse
	for j in range(0, Horde.CH): for i in Horde.CW: if Vector2(i * 8.0 - 446.0, j * 8.0 - 496.0).distance_to(c) < r: s += a[j * Horde.CW + i + (Horde.CW * Horde.CH if any else 0)]
	return s
func _over(m: Front, c: Vector2, l: int, d: float, up: float) -> float:
	var got := 0; var all := 0; var ln := m.plan.lines[l]
	for h in range(0, ln.size(), 4): if absf(ln[h].x - c.x) < 120.0: var q := ln[h] + Vector2(0, d); all += 1; got += int(q.distance_to(c) < Defence.REACH and m.land.sees(m.plan.at(c, 1.1), m.plan.at(q, up)))
	return float(got) / all
func _hits(m: Front, u: Defence.Gun, q: Vector2) -> bool:
	var v := q - Vector2(u.pos.x, u.pos.z); return v.length() < Defence.REACH and absf(wrapf(atan2(v.x, -v.y) - u.yaw, -PI, PI)) <= Defence.ARC and m.land.sees(u.pos, m.plan.at(q, 1.2))
## Everybody is already there: men of the lines ahead fill the strongpoints, the rest are taken off.
func _back(g: Garrison) -> void:
	for k in Garrison.SECS:
		g.held[k] = Garrison.LAST
		for l in Garrison.LAST: for i in g.men_of(l, k):
			var o := g.open_post(Garrison.LAST, k, g.pos[i].x) if g.men_of(Garrison.LAST, k).size() < 30 else -1
			if o < 0: g._gone(i)
			else: g.free_(i); g.post[i] = o; g.posts[o].man = i; g.pos[i] = g.posts[o].at; g.state[i] = Garrison.POST; g.why[i] = Garrison.HOLD
func _shots(m: Front, pre: String) -> void:
	for c: Control in [m.info, m.help, m.news, m.strip]: c.visible = false
	var o := m.plan.forts[int(m.arg("no", "3"))].c
	for v: Array in [["whole", Vector3(0, 0, -40), 420.0], ["three", Vector3(o.x, 0, o.y - 10.0), 170.0], ["one", Vector3(o.x, 0, o.y), 42.0]]:
		m.cam.set_tactical(true); m.cam.focus = v[1]; m.cam.dist = v[2]
		for i in 40: await get_tree().process_frame
		get_viewport().get_texture().get_image().save_jpg("res://_scratch/%s_%s.jpg" % [pre, v[0]], 0.85)
