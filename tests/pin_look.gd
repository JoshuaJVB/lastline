extends "res://tests/posts.gd"
## A stretch of trench pinned down, and the charge that follows: from behind the men, and from high up as the player sees it.  --test=pin_look [--from=100] -> _scratch/post_pin_*.jpg
func _ready() -> void:
	m = get_parent(); var f := m.fight; var g := f.men; for c in [m.info, m.help, m.strip]: c.visible = false
	cam = Camera3D.new(); cam.fov = 45; cam.near = 0.1; cam.far = 2000; add_child(cam); cam.make_current(); f.rate = 3
	var e: Array = []; var down := 0; var men_ := 0
	while e.is_empty() and f.clock < 330.0:
		await get_tree().process_frame
		if f.clock < float(m.arg("from", "100")): continue
		for r: Array in f.hive.rushed:
			var t: float = f.clock - r[0]; if r[2].z != 3.0 or t < 28.0 or t > 44.0: continue
			down = 0; men_ = 0
			for i in Garrison.MAX: if g.state[i] == Garrison.POST and g.post[i] >= 0 and absf(g.pos[i].x - r[2].x) < r[2].w and absf(g.pos[i].z - f.hold_z(g.pos[i].x)) < 12.0: men_ += 1; down += int(g.head_down(i))
			if men_ >= 8 and down * 10 >= men_ * 6: e = r; break
	if e.is_empty(): print("PINLOOK none"); get_tree().quit(); return
	f.rate = 1; for i in 10: await get_tree().process_frame
	f.paused = true; var x: float = e[2].x; var z := f.hold_z(x); var at := Vector3(x, m.land.ground(x, z) + 1.5, z)
	print("PINLOOK %.0f s, %.0f s into the rush, x %.0f line %d: %d of %d men down" % [f.clock, f.clock - e[0], x, g.held[Garrison.sec_of(x)], down, men_])
	await shot("pin_men", at, Vector3(4, 6, 14)); await shot("pin_high", at + Vector3(0, 0, -30), Vector3(0, 62, 62))
	f.paused = false; f.rate = 2; while f.clock - e[0] < 50.0: await get_tree().process_frame
	f.paused = true; await shot("pin_charge", at + Vector3(0, 0, -30), Vector3(0, 62, 62)); get_tree().quit()
