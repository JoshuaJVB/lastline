extends Node
## Nerve and gun crews, by hand, in seconds. --part=run: one squad on the front line loses its nerve; do they leave the trench, get to the rallying place, calm down and take posts again?
## --part=crew: a mortar crew and a gun crew die; does the gun fall silent, and does somebody from the camp take over?  --shots=1 pictures of the run
var m: Front
var bad := 0
func ok(n: String, v: bool) -> void: print("NERVE %s %s" % ["ok  " if v else "FAIL", n]); bad += int(not v)
func until(t: float) -> void:
	while m.fight.clock < t: await get_tree().process_frame
func shot(n: String) -> void:
	if m.arg("shots", "") == "": return
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("res://_scratch/nerve_%s.jpg" % n, 0.85)
func _ready() -> void:
	m = get_parent(); var f := m.fight; var g := f.men
	if m.arg("part", "") == "battle":      # pictures: the first squad of six or more that runs after --at=180
		m.fight.visible = true; while not g.fled.any(func(e): return e[0] > float(m.arg("at", "180")) and e[4] >= 6): await get_tree().process_frame
		var e: Array = g.fled.filter(func(e): return e[0] > float(m.arg("at", "180")) and e[4] >= 6)[0]; m.cam.set_tactical(true); m.cam.focus = Vector3(e[5], 0, e[6] + 14.0); m.cam.dist = 75.0; m.cam._place(1.0)
		await until(e[0] + 5.5); print("NERVE %s" % [e]); await shot("battle"); get_tree().quit(); return
	f.inflow = 0.0; f.horde.prefill = 0.0; await until(2.0)
	if m.arg("part", "run") == "run": await _runs(f, g)
	else: await _crew(f, g)
	print("NERVE done, %d bad" % bad); get_tree().quit()
func _runs(f: Battle, g: Garrison) -> void:
	var t := -1; for n in g.teams.size(): if t < 0 and g.teams[n].line == 0 and absf(g.pos[g.teams[n].men[0]].x) < 80.0: t = n
	var e := g.teams[t]; var men := e.men.duplicate(); var from := g.pos[men[0]]; var near := range(g.teams.size()).filter(func(n): return n != t and not g.teams[n].resting and g.pos[g.teams[n].men[0]].distance_to(from) < 45.0)
	m.cam.set_tactical(true); m.cam.focus = from + Vector3(0, 0, 45); m.cam.dist = 90.0; m.cam._place(1.0)
	e.nerve = 0.0
	g._run(t, e); var t0 := f.clock; ok("the squads beside it take fright: %s" % [near.map(func(n): return snappedf(g.teams[n].nerve, 0.01))], near.all(func(n): return g.teams[n].nerve < 1.0))
	await until(t0 + 7.0); await shot("run"); ok("all have left the trench", men.all(func(i): return g.post[i] < 0 and g.pos[i].z > from.z + 8.0))
	while f.clock < t0 + 90.0 and men.any(func(i): return g.state[i] == Garrison.GO): await get_tree().process_frame
	ok("at the rallying place after %.0f s, furthest %.1f m from it" % [f.clock - t0, men.map(func(i): return Vector2(g.pos[i].x, g.pos[i].z).distance_to(e.rally)).max()], men.all(func(i): return Vector2(g.pos[i].x, g.pos[i].z).distance_to(e.rally) < 9.0)); await shot("rally")
	while f.clock < t0 + 150.0 and e.ran: await get_tree().process_frame
	ok("calm again after %.0f s, nerve %.2f" % [f.clock - t0, e.nerve], not e.ran); await until(f.clock + 60.0)
	ok("with a post again: %d of %d" % [men.filter(func(i): return g.post[i] >= 0).size(), men.size()], men.all(func(i): return g.post[i] >= 0 or g.takes[i] >= 0))
func _crew(f: Battle, g: Garrison) -> void:
	var a := 0; var b: int = m.plan.mortars.size(); var spare := g.in_camp(); var bodies := g.lost_men
	for n in [a, b]:
		ok("gun %d is served by %d" % [n, g.serving(n)], g.serving(n) == g.crews[n].men.size())
		for i in g.crews[n].men.duplicate(): g.crews[n].men[g.crews[n].men.find(i)] = -1; g.crew_of[i] = -1; g._gone(i)
		ok("with its men gone nobody serves it", g.serving(n) == 0)
	var t0 := f.clock; f._tubes[a].cool = 0.0; await until(t0 + 1.0); ok("the mortar is silent", f._tubes[a].cell == -1 and f._tubes[a].cool <= 1.0)
	while f.clock < t0 + 200.0 and (g.serving(a) < 2 or g.serving(b) < 3): await get_tree().process_frame
	ok("new men there after %.0f s: %d and %d" % [f.clock - t0, g.serving(a), g.serving(b)], g.serving(a) == 2 and g.serving(b) == 3)
