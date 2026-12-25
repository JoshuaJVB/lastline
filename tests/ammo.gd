extends Node
## Pictures of the supply: the screen as it is, a forward dump half used, a gun that has run out.  --at=230
func _ready() -> void:
	var m: Front = get_parent(); var f := m.fight; var g := f.men
	while f.clock < float(m.arg("at", "230")): await get_tree().process_frame
	while g.empty.count(1) == 0: await get_tree().process_frame
	f.paused = true; m.overview(); await _shot("screen")
	for c: Control in [m.info, m.help, m.news, m.strip]: c.visible = false
	var d := -1; for n in 8: if g.stock[n] >= 1.0 and (d < 0 or absf(g.stock[n] - 9.0) < absf(g.stock[d] - 9.0)): d = n
	print("AMMO at %d: dumps %s, stores %s, empty guns %s" % [f.clock, g.stock, g.cellar, range(g.empty.size()).filter(func(n): return g.empty[n] == 1).map(func(n): return "%d on line %d" % [n, m.plan.guns[n].line + 1])])
	if d >= 0: var p := m.plan.dumps[d + 4]; m.cam.set_tactical(true); m.cam.focus = p; m.cam.dist = 38.0; await _shot("dump")
	var e := range(g.empty.size()).filter(func(n): return g.empty[n] == 1 and g._in_reach(n)); if e.size(): m.cam.set_tactical(true); m.cam.focus = m.plan.guns[e[0]].pos; m.cam.dist = 40.0; await _shot("empty")
	get_tree().quit()
func _shot(n: String) -> void:
	for i in 50: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_jpg("res://_scratch/ammo_%s.jpg" % n, 0.85)
