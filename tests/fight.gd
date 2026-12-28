extends Node
## A whole battle: a line of numbers every 20 s, the officers' log at the end.  --secs=300 --shots=back|forward|taken --nth=1 (four pictures of that event); --shots=wait (bugs in cover, then their rush)
var m: Front
var next := 0.0
var secs := 300.0
var worst := 0.0
var ms := 0.0
var frames := 0
var t0 := 0
var shooting := false
var stood := 0      # frames a Warrior stood waiting, and how many of them in plain sight
var bare := 0
var crowd := 0      # most squads running at once
var full := 0       # most men there ever were
func _mid(a: PackedFloat32Array) -> float: var b := Array(a); b.sort(); return b[b.size() / 2]
func _film(e: Array) -> void:
	var f := m.fight; var x := m.fight.men.mid(e[2]); var l: int = maxi(e[3] - 1, 0) if e[1] == "back" else e[3]; m.cam.focus = Vector3(x, 0, (m.plan.z_at(l, x) + m.plan.z_at(mini(l + 1, Garrison.LAST), x)) * 0.5); m.cam.dist = 100.0; m.cam._place(1.0)
	if e[1] == "wait": var w := f.hive.branches[e[4]]; m.cam.focus = Vector3(w.place.x, 0, w.place.y + 15.0); m.cam.dist = 120.0; m.cam._place(1.0)
	for k in 4:
		if e[1] == "wait" and k == 1:
			while f.hive.branches[e[4]].rush <= 0.0 and f.clock < 200.0: await get_tree().process_frame
			e[0] = f.clock - 3.0
		while f.clock < e[0] + [1.5, 6.0, 12.0, 20.0][k]: await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("res://_scratch/%s%d.jpg" % [e[1], k], 0.85)
	get_tree().quit()
func _ready() -> void: m = get_parent(); secs = float(m.arg("secs", "300")); t0 = Time.get_ticks_msec(); if m.arg("shots", "") == "": m.fight.visible = false; m.land.visible = false; DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)      # only the numbers count: nothing drawn, same battle
func _process(d: float) -> void:
	var f := m.fight; if not f.horde.vis.is_empty(): for w in f.hive.broods: if f.hive.living(w) > 0 and w.mode == Overmind.WAIT: stood += 1; var c := m.land.cell_of(w.pos); bare += int(f.horde.vis[c.y * Field.GW + c.x] != 0)
	frames += 1; ms += d; worst = maxf(worst, d)
	crowd = maxi(crowd, f.men.running()); if frames % 30 == 0: full = maxi(full, f.men.count())
	if f.clock >= next:
		next += 20.0; var h := f.horde; var w := []; for q in 4: var r := f.hive.branches[q]; w.append("%d/%d" % [r.waiting, f.hive.broods.reduce(func(a, u): return a + (h.led(u.q) if u.branch == q else 0), 0)])
		print("FIGHT %3d | men %d dead %d | bugs %d lying %d killed %d through %d | held %s | cover/led %s rushes %d | shaken %d ran %d | mortars %d guns %d | %.1f ms worst %.0f" % [f.clock, f.men.count(), f.men.lost_men, h.alive(), h.out[5], h.killed(), h.leaked(), "".join(Array(f.men.held).map(func(x): return str(x))), " ".join(w), f.hive.rushes, f.men.shaky(), f.men.running(), f.men.at_work(false), f.men.at_work(true), 1000.0 * ms / frames, 1000 * worst]); worst = 0.0; ms = 0.0; frames = 0
	if not shooting and m.arg("shots", "") == "wait":
		for q in 4: if f.hive.branches[q].waiting > 700 and f.hive.branches[q].forward and not shooting: shooting = true; _film([f.clock, "wait", m.fight.men.sec_of(f.hive.branches[q].place.x), 0, q])
	elif not shooting and m.arg("shots", "") != "":
		var hits := f.men.log.filter(func(e): return e[1] == m.arg("shots", ""))
		if hits.size() >= int(m.arg("nth", "1")): shooting = true; _film(hits[int(m.arg("nth", "1")) - 1])
	if f.clock > secs or f.over:
		var c := {}; for e in f.men.log: c[e[1]] = c.get(e[1], 0) + 1
		print("FIGHT hive land %d: %s | broods standing %d of %d" % [Front.number, f.hive.did, f.hive.broods.filter(func(u): return f.hive.living(u) > 0).size(), f.hive.broods.size()])
		print("FIGHT end %d s land %d: %s | deaths gun/rifle/shell, not led %s, led %s | men left %d | rushes at trench/storm/past/pinned %s | in the strongpoints %s | Warriors standing in plain sight %.0f%% of the time | salvoes seen/map %s | real %d s" % [f.clock, Front.number, c, f.horde.why().slice(0, 3), f.horde.why().slice(4, 7), f.men.count(), f.hive.went, range(7).map(func(n): return f.men.inside(n).size()), 100.0 * bare / maxi(stood, 1), f.fired, (Time.get_ticks_msec() - t0) / 1000])
		var by := []; for e in f.men.log: by.append("%d:%s%d" % [e[0], {"back": "B", "forward": "F", "taken": "T", "failed": "X", "broken": "#", "cut off": "c", "reached": "r", "lost": "L", "manned": "M"}[e[1]], e[2] + 1])
		var g := f.men; print("FIGHT rear land %d: %s | squads %d, strength %d, camp %d | guns: rounds left lowest %d, middle %d; ran dry %d of %d, %d s in all, held their fire to save rounds %d s" % [Front.number, g.did, g.teams.filter(func(t): return t.men.size() > 0).size(), g.strength(), g.in_camp(), Array(g.ammo).min(), _mid(g.ammo), Array(g.dry).filter(func(x): return x > 0.0).size(), g.dry.size(), Array(g.dry).reduce(func(a, x): return a + x, 0.0), g.thrift])
		var per := {}; for u in g.plan.guns.size(): var w := "line %d" % (g.plan.guns[u].line + 1) if g.plan.guns[u].fort < 0 else "strongpoint %d" % (g.plan.guns[u].fort + 1); per[w] = per.get(w, []) + [int(g.spent[u] / 100.0)]
		print("FIGHT rounds land %d, hundreds each gun fired: " % Front.number, " | ".join(per.keys().map(func(w): per[w].sort(); return "%s %s" % [w, per[w]])), " | forward dumps ", Array(g.stock), " | strongpoint stores ", Array(g.cellar))
		print("FIGHT nerve land %d: ran %d, rallied %d, ran again %d, most at once %d | crews: men lost %d, wiped out %d, pulled back %d | most places used %d of %d | runs %s" % [Front.number, g.did["squads ran"], g.did.rallied, g.did["ran again"], crowd, g.did["crewmen lost"], g.did["crews wiped out"], g.did["crews pulled back"], full, Garrison.MAX, " ".join(g.fled.map(func(e): return "%d:%d/%d(%d)" % [e[0], e[2] + 1, e[3] + 1, e[4]]))])
		print("FIGHT log ", " ".join(by)); get_tree().quit()
