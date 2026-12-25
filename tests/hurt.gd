extends "res://tests/posts.gd"
## Close pictures of the wounded, the dead and the men who fetch them, in a real battle.  --test=hurt [--only=down,aid,dead]  ->  _scratch/post_*.jpg
func _ready() -> void:
	m = get_parent(); var f := m.fight; var g := f.men; for c in [m.info, m.help, m.news, m.strip]: c.visible = false
	cam = Camera3D.new(); cam.fov = 40; cam.near = 0.1; cam.far = 2000; add_child(cam); cam.make_current(); cam.position = Vector3(0, 60, 60)
	var got := [0]; var only: String = m.arg("only", ""); var swarm: Crowd = f.find_children("*", "Crowd", true, false)[0]
	var find := func(ok: Callable) -> bool:
		for i in g.hands.size() if ok.get_argument_count() == 2 else Garrison.MAX:
			if (ok.call(g.hands[i], i) if ok.get_argument_count() == 2 else ok.call(i)): got[0] = i; return true
		return false
	var clear := func(p: Vector3) -> Vector3:      # the side from which most of him can be seen
		var best := Vector3.ZERO; var least := 1e9
		for a in 16:
			var d := Vector3(sin(a * TAU / 16), 0, cos(a * TAU / 16)); var worst := -1e9
			for r: float in [1.0, 2.0, 3.0, 4.0]: worst = maxf(worst, m.land.ground(p.x + d.x * r, p.z + d.z * r) - p.y - r * 0.6)
			if worst < least: least = worst; best = d
		return best * 4.0 + Vector3.UP * 3.0
	var man := func(i: int) -> Vector3: return f._men.get_instance_transform(i).origin
	for s: Array in [
		["bearers_out", func(h, _i: int) -> bool: return h.bearer and h.man >= 0 and h.target >= 0 and h.stage == 1 and g.state[h.man] == Garrison.GO],
		["bearers_full", func(h, _i: int) -> bool: return h.bearer and h.man >= 0 and h.full and g.state[h.man] == Garrison.GO],
		["down", func(i: int) -> bool: return g.state[i] == Garrison.DOWN],
		["limping", func(i: int) -> bool: return g.state[i] == Garrison.GO and g.why[i] == Garrison.HURT],
		["aid", func(i: int) -> bool: return g.state[i] == Garrison.POST and g.why[i] == Garrison.HURT]]:
		if only != "" and not s[0] in only.split(","): continue
		Engine.time_scale = 2.0; var ok: bool = await until(func() -> bool: return find.call(s[1]), 200.0); Engine.time_scale = 1.0
		if not ok: print("HURT no ", s[0], " by ", f.clock); continue
		await get_tree().process_frame; var i: int = g.hands[got[0]].man if s[0].begins_with("bearers") else got[0]; var p: Vector3 = man.call(i) + Vector3(0, 0.7, 0)
		print("HURT %s at %.0f s, man %d" % [s[0], f.clock, i]); swarm.visible = false; await shot(s[0], p, clear.call(p) if s[0] != "aid" else clear.call(p) * Vector3(0.8, 0.3, 0.8))
	swarm.visible = false; var best := 0; var most := -1      # or there is nothing to be seen but bugs
	for i in f._dead.instance_count:
		var p := f._dead.get_instance_transform(i).origin; if p.y < -50.0: continue
		var n := 0; for j in f._dead.instance_count: if f._dead.get_instance_transform(j).origin.distance_squared_to(p) < 16.0: n += 1
		if n > most: most = n; best = i
	var p := f._dead.get_instance_transform(best).origin + Vector3(0, 0.3, 0); print("HURT %d dead together" % most); if most > 0: await shot("dead", p, clear.call(p))
	print("HURT done"); get_tree().quit()
